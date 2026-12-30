#!/usr/bin/env bash
set -Eeuo pipefail

# Safe update for an existing ECS deployment. It deliberately keeps the
# database backup, runtime assets, and previous JAR outside the Git checkout.

APP_DIR="${APP_DIR:-/opt/smart_pig}"
BRANCH="${BRANCH:-main}"
BACKUP_ROOT="${BACKUP_ROOT:-/opt/smart_pig-backups}"
CANDIDATE_PORT="${CANDIDATE_PORT:-18080}"
FORCE_REDEPLOY="${FORCE_REDEPLOY:-0}"
SKIP_DB_INIT="${SKIP_DB_INIT:-1}"
BACKEND_ONLY="${BACKEND_ONLY:-1}"

# Alibaba Cloud legacy hosts may keep Java 7 as the shell default even when
# Corretto 17 is installed. Prefer the project runtime automatically.
if [ -z "${JAVA_HOME:-}" ] && [ -x /usr/lib/jvm/java-17-amazon-corretto/bin/java ]; then
  JAVA_HOME=/usr/lib/jvm/java-17-amazon-corretto
fi
if [ -n "${JAVA_HOME:-}" ] && [ -x "$JAVA_HOME/bin/java" ]; then
  export JAVA_HOME
  PATH="$JAVA_HOME/bin:$PATH"
  export PATH
  hash -r 2>/dev/null || true
fi
HEALTH_PATH="${HEALTH_PATH:-/actuator/health/readiness}"
APP_NAME="smart-pig"
SERVICE_UNIT="/etc/systemd/system/${APP_NAME}.service"

info(){ echo -e "\033[1;34m[INFO]\033[0m $*"; }
ok(){ echo -e "\033[1;32m[OK]\033[0m $*"; }
warn(){ echo -e "\033[1;33m[WARN]\033[0m $*"; }
die(){ echo -e "\033[1;31m[ERR]\033[0m $*" >&2; exit 1; }
need(){ command -v "$1" >/dev/null 2>&1 || die "缺少命令：$1"; }
run_root(){ if [ "$(id -u)" = 0 ]; then "$@"; else sudo "$@"; fi; }

[ -d "$APP_DIR/.git" ] || die "APP_DIR 不是 Git 仓库：$APP_DIR"
[ -f "$APP_DIR/.env" ] || die "找不到 $APP_DIR/.env；不会在未加载生产配置时更新"

for command in git curl gzip mysqldump mysql tar java timeout; do need "$command"; done
need systemctl

ROOT_DIR="$(cd "$APP_DIR" && pwd)"
git_repo(){ (cd "$ROOT_DIR" && git "$@"); }
ENV_FILE="$ROOT_DIR/.env"
MYSQL_ADMIN_PASSWORD_OVERRIDE="${MYSQL_ADMIN_PASSWORD:-}"
set -a
# shellcheck disable=SC1090
source "$ENV_FILE"
set +a
[ -n "$MYSQL_ADMIN_PASSWORD_OVERRIDE" ] && MYSQL_ADMIN_PASSWORD="$MYSQL_ADMIN_PASSWORD_OVERRIDE"
# Production builds must use the installed Corretto 17 even if an old
# JAVA_HOME value exists in the server .env file.
if [ -x /usr/lib/jvm/java-17-amazon-corretto/bin/java ]; then
  JAVA_HOME=/usr/lib/jvm/java-17-amazon-corretto
  export JAVA_HOME
  PATH="$JAVA_HOME/bin:$PATH"
  export PATH
  hash -r 2>/dev/null || true
fi

APP_PORT="${APP_PORT:-8080}"
DB_HOST="${DB_HOST:-127.0.0.1}"
DB_PORT="${DB_PORT:-3306}"
DB_NAME="${DB_NAME:-shixun}"
DB_USER="${DB_USER:-smart_pig}"
DB_PASSWORD="${DB_PASSWORD:-}"
MYSQL_ADMIN_USER="${MYSQL_ADMIN_USER:-root}"
MYSQL_ADMIN_PASSWORD="${MYSQL_ADMIN_PASSWORD:-}"
BACKEND_DIR="$ROOT_DIR/shixun"
STATIC_DIR="$BACKEND_DIR/src/main/resources/static"
STATIC_REL="shixun/src/main/resources/static"
CREATIVE_ASSET_PRIVATE_ROOT="${CREATIVE_ASSET_PRIVATE_ROOT:-$BACKEND_DIR/data/creative-assets}"
OLD_JAR_PATH=""
OLD_HEAD=""
BACKUP_DIR=""
DB_BACKUP=""
OLD_JAR_BACKUP=""
OLD_SERVICE_BACKUP=""
CANDIDATE_PID=""
BUILD_STARTED=0
NO_UPDATE=0

wait_http(){
  local url="$1" attempts="${2:-60}"
  for ((i=1; i<=attempts; i++)); do
    if curl -fsS --max-time 5 "$url" >/dev/null 2>&1; then return 0; fi
    sleep 2
  done
  return 1
}

wait_app_health(){
  local port="$1"
  wait_http "http://127.0.0.1:${port}${HEALTH_PATH}" 60 || wait_http "http://127.0.0.1:${port}/" 10
}

find_current_jar(){
  find "$BACKEND_DIR/target" -maxdepth 1 -type f -name '*.jar' \
    ! -name '*.original' ! -name '*sources.jar' -print -quit 2>/dev/null || true
}

archive_with_change_warning(){
  local label="$1" archive="$2" rc=0
  shift 2
  tar "$@" || rc=$?
  [ -s "$archive" ] || die "$label 备份为空：$archive"
  if [ "$rc" -gt 1 ]; then
    die "$label 备份失败（tar退出码 $rc）：$archive"
  elif [ "$rc" -eq 1 ]; then
    warn "$label 备份期间文件发生变化，已保留可读备份：$archive"
  fi
}

dump_database(){
  [ -n "$DB_PASSWORD" ] || die "DB_PASSWORD 为空，已停止更新"
  [[ "$DB_NAME" =~ ^[A-Za-z0-9_]+$ ]] || die "DB_NAME 格式不合法"
  DB_BACKUP="$BACKUP_DIR/${DB_NAME}.sql.gz"
  local dump_timeout="${MYSQLDUMP_TIMEOUT:-600}"
  info "备份 MySQL 数据库：$DB_NAME（超时保护 ${dump_timeout}s）"
  # 仅用 mysqldump 原生支持的参数；--single-transaction 已提供 InnoDB 一致性快照，
  # 超时保护由外层 timeout 命令实现（mysqldump 没有 --connect-timeout 选项，不能用）。
  local dump_common="--single-transaction --quick --routines --events --triggers --hex-blob --no-tablespaces --set-gtid-purged=OFF"
  local dump_rc=0
  if [[ "$DB_HOST" == "127.0.0.1" || "$DB_HOST" == "localhost" ]] && \
     [ -z "$MYSQL_ADMIN_PASSWORD" ] && run_root mysql -u"$MYSQL_ADMIN_USER" -e 'SELECT 1' >/dev/null 2>&1; then
    run_root timeout "$dump_timeout" mysqldump $dump_common -u"$MYSQL_ADMIN_USER" "$DB_NAME" \
      | gzip -9 > "$DB_BACKUP" || dump_rc=$?
  else
    if [ -n "$MYSQL_ADMIN_PASSWORD" ]; then
      MYSQL_PWD="$MYSQL_ADMIN_PASSWORD" timeout "$dump_timeout" mysqldump -h"$DB_HOST" -P"$DB_PORT" \
        -u"$MYSQL_ADMIN_USER" $dump_common "$DB_NAME" | gzip -9 > "$DB_BACKUP" || dump_rc=$?
    else
      [ -n "$DB_PASSWORD" ] || die "数据库备份需要 DB_PASSWORD；请检查 .env"
      MYSQL_PWD="$DB_PASSWORD" timeout "$dump_timeout" mysqldump -h"$DB_HOST" -P"$DB_PORT" \
        -u"$DB_USER" $dump_common "$DB_NAME" | gzip -9 > "$DB_BACKUP" || dump_rc=$?
    fi
  fi
  [ "$dump_rc" -eq 0 ] || die "mysqldump 备份失败（退出码 $dump_rc）；退出码 124 表示超时，通常是数据库有锁/长事务"
  [ -s "$DB_BACKUP" ] && gzip -t "$DB_BACKUP" || die "数据库备份为空或校验失败"
  chmod 600 "$DB_BACKUP"
  ok "数据库备份已校验：$DB_BACKUP"
}

backup_runtime_data(){
  local env_backups=() verification_files=()
  info "备份 .env、应用配置和运行时资产"
  cp -p "$ENV_FILE" "$BACKUP_DIR/env"
  if [ -f "$BACKEND_DIR/application-local.properties" ]; then
    cp -p "$BACKEND_DIR/application-local.properties" "$BACKUP_DIR/application-local.properties"
  fi
  if [ -f "$SERVICE_UNIT" ]; then
    run_root cp -p "$SERVICE_UNIT" "$BACKUP_DIR/smart-pig.service"
    OLD_SERVICE_BACKUP="$BACKUP_DIR/smart-pig.service"
  fi
  if [ -d "$CREATIVE_ASSET_PRIVATE_ROOT" ]; then
    local parent name
    parent="$(dirname "$CREATIVE_ASSET_PRIVATE_ROOT")"
    name="$(basename "$CREATIVE_ASSET_PRIVATE_ROOT")"
    archive_with_change_warning "creative-assets" "$BACKUP_DIR/creative-assets.tgz" \
      -C "$parent" -czf "$BACKUP_DIR/creative-assets.tgz" "$name"
  fi
  if [ -d "$ROOT_DIR/secrets" ]; then
    archive_with_change_warning "secrets" "$BACKUP_DIR/secrets.tgz" \
      -C "$ROOT_DIR" -czf "$BACKUP_DIR/secrets.tgz" secrets
  fi
  shopt -s nullglob
  env_backups=("$ROOT_DIR"/.env.*)
  if [ "${#env_backups[@]}" -gt 0 ]; then
    archive_with_change_warning ".env 历史备份" "$BACKUP_DIR/env-history.tgz" \
      -C "$ROOT_DIR" -czf "$BACKUP_DIR/env-history.tgz" "${env_backups[@]##*/}"
  fi
  verification_files=("$ROOT_DIR"/shixun-vue/public/*.txt)
  if [ "${#verification_files[@]}" -gt 0 ]; then
    archive_with_change_warning "域名校验文件" "$BACKUP_DIR/verification-files.tgz" \
      -C "$ROOT_DIR/shixun-vue/public" -czf "$BACKUP_DIR/verification-files.tgz" \
      "${verification_files[@]##*/}"
  fi
  shopt -u nullglob
  if [ -d "$STATIC_DIR/generated" ]; then
    archive_with_change_warning "static/generated" "$BACKUP_DIR/static-generated.tgz" \
      -C "$STATIC_DIR" -czf "$BACKUP_DIR/static-generated.tgz" generated
  fi
  if [ -d "$STATIC_DIR/uploads" ]; then
    archive_with_change_warning "static/uploads" "$BACKUP_DIR/static-uploads.tgz" \
      -C "$STATIC_DIR" -czf "$BACKUP_DIR/static-uploads.tgz" uploads
  fi
  if [ -d "$STATIC_DIR" ]; then
    # Build replaces only these web-bundle files. generated/uploads stay live.
    archive_with_change_warning "static bundle" "$BACKUP_DIR/static-bundle.tgz" \
      -C "$STATIC_DIR" --exclude='./generated' --exclude='./uploads' \
      -czf "$BACKUP_DIR/static-bundle.tgz" .
  fi
  chmod 600 "$BACKUP_DIR"/* 2>/dev/null || true
}

prepare_backup(){
  umask 077
  mkdir -p "$BACKUP_ROOT"
  BACKUP_DIR="$BACKUP_ROOT/$(date +%Y%m%d-%H%M%S)"
  mkdir "$BACKUP_DIR"
  OLD_HEAD="$(git_repo rev-parse HEAD)"
  OLD_JAR_PATH="$(find_current_jar)"
  [ -n "$OLD_JAR_PATH" ] || die "找不到当前运行 JAR；请先完成一次 production 部署"
  cp -p "$OLD_JAR_PATH" "$BACKUP_DIR/$(basename "$OLD_JAR_PATH")"
  OLD_JAR_BACKUP="$BACKUP_DIR/$(basename "$OLD_JAR_PATH")"
  git_repo status --short > "$BACKUP_DIR/git-status-before.txt"
  printf '%s\n' "$OLD_HEAD" > "$BACKUP_DIR/git-head-before.txt"
  dump_database
  backup_runtime_data
}

normalize_generated_static_changes(){
  local tracked_dirty path static_dirty=0
  tracked_dirty="$({
    git_repo diff --name-only
    git_repo diff --cached --name-only
  } | sort -u)"
  [ -n "$tracked_dirty" ] || {
    info "未检测到已跟踪代码改动；服务器本地运行文件将原地保留"
    return 0
  }
  while IFS= read -r path; do
    [ -n "$path" ] || continue
    case "$path" in
      "$STATIC_REL"|"$STATIC_REL"/*) static_dirty=1 ;;
      *) die "服务器存在已跟踪的业务代码改动，已停止：$path" ;;
    esac
  done <<< "$tracked_dirty"
  if [ "$static_dirty" -eq 1 ]; then
    [ -f "$BACKUP_DIR/static-bundle.tgz" ] || die "静态资源备份缺失，拒绝清理工作区"
    warn "检测到前端构建产物改动；已备份后恢复 Git 静态目录，保留 generated/uploads 和顶层校验 txt 文件"
    find "$STATIC_DIR" -mindepth 1 -maxdepth 1 \
      ! -name generated ! -name uploads ! -name '*.txt' -exec rm -rf -- {} +
    git_repo checkout HEAD -- "$STATIC_REL"
    git_repo reset HEAD -- "$STATIC_REL" >/dev/null 2>&1 || true
  fi
  git_repo diff --quiet && git_repo diff --cached --quiet || \
    die "已跟踪代码改动未能安全恢复，更新已停止"
  info "未跟踪的服务器运行文件保持原样，不参与 Git 更新"
}

fetch_branch(){
  local fetch_ok=0
  for attempt in 1 2 3; do
    if git_repo fetch origin "$BRANCH"; then
      fetch_ok=1
      break
    fi
    warn "GitHub 拉取失败，第 ${attempt} 次重试"
    sleep $((attempt * 3))
  done
  [ "$fetch_ok" -eq 1 ] || die "无法从 GitHub 获取 origin/$BRANCH，当前服务未切换；请稍后重试"
}

update_code(){
  normalize_generated_static_changes
  info "获取 origin/$BRANCH，并仅允许快进更新"
  fetch_branch
  local remote_head
  # Older Git versions on Alibaba Cloud may update FETCH_HEAD without
  # refreshing the remote-tracking ref, so use the just-fetched commit.
  remote_head="$(git_repo rev-parse FETCH_HEAD)"
  local merge_base
  merge_base="$(git_repo merge-base "$OLD_HEAD" "$remote_head")"
  [ "$merge_base" = "$OLD_HEAD" ] || \
    die "远端不是当前版本的快进更新，未修改服务器代码；请人工检查分支"
  if [ "$(git_repo symbolic-ref --short HEAD 2>/dev/null || true)" != "$BRANCH" ]; then
    if git_repo show-ref --verify --quiet "refs/heads/$BRANCH"; then
      git_repo checkout "$BRANCH"
    else
      git_repo checkout -b "$BRANCH" --track "origin/$BRANCH"
    fi
  fi
  git_repo pull --ff-only origin "$BRANCH"
  if [ "$(git_repo rev-parse HEAD)" = "$OLD_HEAD" ] && [ "$FORCE_REDEPLOY" != "1" ]; then
    NO_UPDATE=1
    printf '%s\n' "$OLD_HEAD" > "$BACKUP_DIR/git-head-after.txt"
    info "origin/$BRANCH 没有新提交，不重启线上服务"
    return
  fi
  printf '%s\n' "$(git_repo rev-parse HEAD)" > "$BACKUP_DIR/git-head-after.txt"
  ok "代码已快进更新：$OLD_HEAD -> $(git_repo rev-parse --short HEAD)"
}

start_candidate(){
  local candidate_log="$BACKUP_DIR/candidate.log"
  if command -v lsof >/dev/null 2>&1 && \
     [ -n "$(lsof -nP -iTCP:"$CANDIDATE_PORT" -sTCP:LISTEN -t 2>/dev/null || true)" ]; then
    die "候选端口 $CANDIDATE_PORT 已被占用；未切换正式服务"
  fi
  info "在 127.0.0.1:$CANDIDATE_PORT 启动候选版本做健康检查"
  cd "$BACKEND_DIR"
  nohup env SERVER_ADDRESS=127.0.0.1 \
    SPRING_PROFILES_ACTIVE=local SPRING_FLYWAY_ENABLED=false \
    java ${JAVA_OPTS:--Xms512m -Xmx1536m -XX:+UseG1GC -Dfile.encoding=UTF-8 -Duser.timezone=Asia/Shanghai} \
    -jar "$NEW_JAR_PATH" --server.port="$CANDIDATE_PORT" --server.address=127.0.0.1 \
    --app.scheduling.enabled=false > "$candidate_log" 2>&1 &
  CANDIDATE_PID="$!"
  for _ in {1..60}; do
    if ! kill -0 "$CANDIDATE_PID" 2>/dev/null; then
      tail -100 "$candidate_log" >&2 || true
      die "候选版本进程提前退出；旧服务仍保持运行"
    fi
    if curl -fsS --max-time 5 "http://127.0.0.1:${CANDIDATE_PORT}${HEALTH_PATH}" >/dev/null 2>&1; then
      ok "候选版本健康检查通过"
      return
    fi
    sleep 2
  done
  tail -100 "$candidate_log" >&2 || true
  die "候选版本健康检查超时；旧服务仍保持运行"
}

stop_candidate(){
  [ -n "$CANDIDATE_PID" ] || return 0
  kill "$CANDIDATE_PID" 2>/dev/null || true
  for _ in {1..20}; do
    ps -p "$CANDIDATE_PID" >/dev/null 2>&1 || break
    sleep 1
  done
  kill -9 "$CANDIDATE_PID" 2>/dev/null || true
  CANDIDATE_PID=""
}

restore_old_service(){
  [ -n "$OLD_JAR_BACKUP" ] || return 0
  warn "正在恢复旧 JAR 和 systemd 服务；不会回滚数据库"
  run_root systemctl stop "$APP_NAME" >/dev/null 2>&1 || true
  run_root cp -p "$OLD_JAR_BACKUP" "$OLD_JAR_PATH"
  if [ -n "$OLD_SERVICE_BACKUP" ] && [ -f "$OLD_SERVICE_BACKUP" ]; then
    run_root cp -p "$OLD_SERVICE_BACKUP" "$SERVICE_UNIT"
    run_root systemctl daemon-reload || true
  fi
  run_root systemctl start "$APP_NAME" >/dev/null 2>&1 || true
  if wait_app_health "$APP_PORT"; then
    ok "旧版本已恢复并通过健康检查"
  else
    warn "旧版本已尝试恢复，但健康检查未通过；请查看 journalctl -u $APP_NAME"
  fi
}

on_exit(){
  local rc="$?"
  trap - EXIT
  set +e
  stop_candidate
  if [ "$rc" -ne 0 ]; then
    if [ "$BUILD_STARTED" -eq 1 ]; then
      restore_old_service
    fi
    if [ -n "$BACKUP_DIR" ]; then
      warn "更新失败；数据库和运行文件备份保留在：$BACKUP_DIR"
      warn "不要直接导入数据库备份覆盖线上库；如确需恢复，请先停止写入并人工确认备份时间点"
    fi
  fi
  if [ "$rc" -eq 0 ]; then
    ok "安全更新完成；备份保留在：$BACKUP_DIR"
  fi
  exit "$rc"
}
trap on_exit EXIT

[ "$CANDIDATE_PORT" != "$APP_PORT" ] || die "CANDIDATE_PORT 不能和 APP_PORT 相同"
case "$BACKUP_ROOT" in
  "$ROOT_DIR"|"$ROOT_DIR"/*) die "BACKUP_ROOT 不能放在代码仓库内：$BACKUP_ROOT" ;;
esac
run_root systemctl cat "$APP_NAME.service" >/dev/null 2>&1 || die "找不到 $APP_NAME.service；请先执行一次 production 部署"

info "预检查 GitHub 连接"
fetch_branch
prepare_backup
update_code
[ "$NO_UPDATE" -eq 0 ] || exit 0

if [ "$SKIP_DB_INIT" = "1" ]; then
  warn "已按参数跳过数据库初始化；本次仅更新应用代码"
else
info "初始化数据库账号和非破坏性迁移准备"
  bash "$ROOT_DIR/scripts/aliyun-start.sh" init-db
fi

BUILD_STARTED=1
if [ "$BACKEND_ONLY" = "1" ]; then
  info "仅构建 Spring Boot 后端（跳过网页端 npm 构建）"
  cd "$BACKEND_DIR"
  chmod +x mvnw
  ./mvnw -Dmaven.test.skip=true clean package
else
  bash "$ROOT_DIR/scripts/aliyun-start.sh" build
fi
NEW_JAR_PATH="$(find_current_jar)"
[ -n "$NEW_JAR_PATH" ] || die "新版本构建后找不到 JAR"
start_candidate
stop_candidate

info "候选版本已验证，切换 systemd 正式服务"
bash "$ROOT_DIR/scripts/aliyun-start.sh" service
wait_app_health "$APP_PORT" || die "正式服务切换后健康检查失败"

printf '%s\n' "$(date -Is)" > "$BACKUP_DIR/success.txt"
ok "正式服务已运行在 127.0.0.1:$APP_PORT"
