package com.example.shixun.service;

import org.springframework.dao.DuplicateKeyException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;

/**
 * 好友邀新现金奖励：邀请现金收益账户、消费返佣、提现、任务计数。
 *
 * <p>提现规则（与活动详情页一致）：
 * ① 余额≥20元 ② 累计积分任务≥12次，两项同时满足才可提现；
 * 每次仅提取当前余额的30%；提现成功后清零累计任务次数（不消耗积分）；
 * 每日最多提交1次。</p>
 */
@Service
public class ConsumerInviteCashService {
    public static final BigDecimal MIN_WITHDRAW_BALANCE = new BigDecimal("20.00");
    public static final int MIN_TASK_COUNT = 12;
    public static final BigDecimal WITHDRAW_RATE = new BigDecimal("0.30");
    public static final BigDecimal COMMISSION_RATE = new BigDecimal("0.01");
    public static final int MAX_INVITEES = 200;

    private final JdbcTemplate jdbc;
    private final TransactionTemplate transactions;
    private final WechatTransferService wechatTransfer;

    public ConsumerInviteCashService(JdbcTemplate jdbc, PlatformTransactionManager transactionManager,
                                     WechatTransferService wechatTransfer) {
        this.jdbc = jdbc;
        this.transactions = new TransactionTemplate(transactionManager);
        this.wechatTransfer = wechatTransfer;
    }

    public void ensureAccount(long userId) {
        Integer count = jdbc.queryForObject("SELECT COUNT(*) FROM consumer_invite_cash_account WHERE user_id=?", Integer.class, userId);
        if (count != null && count > 0) return;
        try {
            jdbc.update("INSERT INTO consumer_invite_cash_account (user_id,balance,total_earned,total_withdrawn,task_count) VALUES (?,0,0,0,0)", userId);
        } catch (DuplicateKeyException concurrentInitialization) {
            // 并发首次访问时由另一请求创建，忽略即可。
        }
    }

    /** 账户余额 + 提现资格状态（供 C 端展示）。 */
    public Map<String, Object> account(long userId) {
        ensureAccount(userId);
        Map<String, Object> row = jdbc.queryForMap(
                "SELECT balance,total_earned totalEarned,total_withdrawn totalWithdrawn,task_count taskCount FROM consumer_invite_cash_account WHERE user_id=?",
                userId);
        BigDecimal balance = decimal(row.get("balance"));
        int taskCount = intValue(row.get("taskCount"));
        Map<String, Object> out = new LinkedHashMap<>(row);
        out.put("balance", balance);
        out.put("totalEarned", row.get("totalEarned"));
        out.put("totalWithdrawn", row.get("totalWithdrawn"));
        out.put("taskCount", taskCount);
        out.put("minWithdrawBalance", MIN_WITHDRAW_BALANCE);
        out.put("minTaskCount", MIN_TASK_COUNT);
        out.put("withdrawRatePercent", "30%");
        boolean balanceOk = balance.compareTo(MIN_WITHDRAW_BALANCE) >= 0;
        boolean taskOk = taskCount >= MIN_TASK_COUNT;
        out.put("balanceOk", balanceOk);
        out.put("taskOk", taskOk);
        out.put("canWithdraw", balanceOk && taskOk);
        out.put("withdrawnToday", withdrawnToday(userId));
        return out;
    }

    /**
     * 为邀请人记账返佣（实付金额的1%）。参与调用方事务，支付回调的幂等性
     * 由 payment_order 状态机保证；这里再按 order_no 做一次去重兜底。
     */
    public void recordCommission(long inviteeUserId, String orderNo, BigDecimal paidAmountYuan) {
        List<Map<String, Object>> rows = jdbc.queryForList(
                "SELECT inviter_id inviterId FROM consumer_points_invite_record WHERE invitee_id=? LIMIT 1", inviteeUserId);
        if (rows.isEmpty()) return;
        long inviterId = ((Number) rows.get(0).get("inviterId")).longValue();
        if (paidAmountYuan == null || paidAmountYuan.signum() <= 0) return;
        if (orderNo != null && !orderNo.isBlank()) {
            Integer existing = jdbc.queryForObject("SELECT COUNT(*) FROM consumer_invite_cash_ledger WHERE order_no=?", Integer.class, orderNo);
            if (existing != null && existing > 0) return;
        }
        BigDecimal commission = paidAmountYuan.multiply(COMMISSION_RATE).setScale(2, RoundingMode.HALF_UP);
        if (commission.signum() <= 0) return;
        ensureAccount(inviterId);
        jdbc.update("UPDATE consumer_invite_cash_account SET balance=balance+?,total_earned=total_earned+? WHERE user_id=?",
                commission, commission, inviterId);
        jdbc.update("INSERT INTO consumer_invite_cash_ledger (inviter_id,invitee_id,order_no,order_amount,commission) VALUES (?,?,?,?,?)",
                inviterId, inviteeUserId, orderNo, paidAmountYuan, commission);
    }

    /** 积分任务（问答完成 / 红包雨领取）各记1次。 */
    public void incrementTask(long userId) {
        ensureAccount(userId);
        jdbc.update("UPDATE consumer_invite_cash_account SET task_count=task_count+1 WHERE user_id=?", userId);
    }

    public List<Map<String, Object>> ledger(long userId) {
        return jdbc.queryForList(
                "SELECT l.id,l.invitee_id inviteeId,l.order_no orderNo,l.order_amount orderAmount,l.commission,l.created_at createdAt "
                        + "FROM consumer_invite_cash_ledger l WHERE l.inviter_id=? ORDER BY l.id DESC LIMIT 50", userId);
    }

    public List<Map<String, Object>> withdrawals(long userId) {
        return jdbc.queryForList(
                "SELECT id,amount,status,reviewed_by reviewedBy,reviewed_at reviewedAt,created_at createdAt "
                        + "FROM consumer_invite_withdrawal WHERE user_id=? ORDER BY id DESC LIMIT 50", userId);
    }

    /**
     * 提现：双条件校验 + 30%额度 + 清任务次数 + 每日1次。
     * 免审核——直接调用微信「商家转账到零钱」，失败则自动回滚余额与任务次数。
     */
    public Map<String, Object> withdraw(long userId) {
        WithdrawalDraft draft = Objects.requireNonNull(transactions.execute(status -> {
            ensureAccount(userId);
            Map<String, Object> row = jdbc.queryForMap(
                    "SELECT balance,task_count taskCount FROM consumer_invite_cash_account WHERE user_id=? FOR UPDATE", userId);
            BigDecimal balance = decimal(row.get("balance"));
            int taskCount = intValue(row.get("taskCount"));
            if (withdrawnToday(userId) >= 1) throw new IllegalStateException("每日仅可申请提现1次，请明天再来");
            if (balance.compareTo(MIN_WITHDRAW_BALANCE) < 0) throw new IllegalStateException("邀请收益余额不足20元，暂不能提现");
            if (taskCount < MIN_TASK_COUNT) throw new IllegalStateException("累计积分任务完成不足12次，暂不能提现");
            BigDecimal amount = balance.multiply(WITHDRAW_RATE).setScale(2, RoundingMode.DOWN);
            if (amount.signum() <= 0) throw new IllegalStateException("当前可提现金额为0");
            String transferNo = newTransferNo();
            jdbc.update("INSERT INTO consumer_invite_withdrawal (user_id,amount,status,transfer_no,prior_task_count) VALUES (?,?,'processing',?,?)",
                    userId, amount, transferNo, taskCount);
            jdbc.update("UPDATE consumer_invite_cash_account SET balance=balance-?,total_withdrawn=total_withdrawn+?,task_count=0 WHERE user_id=?",
                    amount, amount, userId);
            return new WithdrawalDraft(transferNo, amount, taskCount, balance.subtract(amount));
        }));

        try {
            long amountFen = draft.amount().movePointRight(2).longValueExact();
            WechatTransferService.TransferResult result = wechatTransfer.transfer(userId, amountFen, draft.transferNo(), "邀请返现提现");
            String finalStatus = "SUCCESS".equals(result.state()) ? "approved" : "processing";
            jdbc.update("UPDATE consumer_invite_withdrawal SET status=?,transfer_bill_no=? WHERE transfer_no=?",
                    finalStatus, result.transferBillNo(), draft.transferNo());
            Map<String, Object> out = new LinkedHashMap<>();
            out.put("amount", draft.amount());
            out.put("remainingBalance", draft.remainingBalance());
            out.put("status", finalStatus);
            out.put("message", "提现成功，款项将转入微信零钱");
            return out;
        } catch (RuntimeException error) {
            transactions.execute(status -> {
                jdbc.update("UPDATE consumer_invite_cash_account SET balance=balance+?,total_withdrawn=total_withdrawn-?,task_count=? WHERE user_id=?",
                        draft.amount(), draft.amount(), draft.priorTaskCount(), userId);
                jdbc.update("UPDATE consumer_invite_withdrawal SET status='rejected' WHERE transfer_no=?", draft.transferNo());
                return null;
            });
            throw new IllegalStateException(error.getMessage() == null ? "提现失败，请稍后重试" : error.getMessage());
        }
    }

    /**
     * 应用微信转账的最终结果：成功标记已到账；失败则回滚余额与任务次数。
     * 只处理 processing 状态，天然幂等。
     */
    public void applyTransferResult(String outBillNo, String state, String transferBillNo) {
        if (blank(outBillNo)) return;
        List<Map<String, Object>> rows = jdbc.queryForList(
                "SELECT id,user_id userId,amount,prior_task_count priorTaskCount,status FROM consumer_invite_withdrawal WHERE transfer_no=?", outBillNo);
        if (rows.isEmpty()) return;
        Map<String, Object> row = rows.get(0);
        if (!"processing".equals(String.valueOf(row.get("status")))) return;
        long id = ((Number) row.get("id")).longValue();
        long userId = ((Number) row.get("userId")).longValue();
        BigDecimal amount = decimal(row.get("amount"));
        int priorTaskCount = intValue(row.get("priorTaskCount"));

        if ("SUCCESS".equals(state)) {
            jdbc.update("UPDATE consumer_invite_withdrawal SET status='approved',transfer_bill_no=COALESCE(NULLIF(?,''),transfer_bill_no),reviewed_at=NOW() WHERE id=?",
                    nullToEmpty(transferBillNo), id);
        } else if ("FAIL".equals(state) || "CANCELING".equals(state)) {
            transactions.execute(status -> {
                jdbc.update("UPDATE consumer_invite_cash_account SET balance=balance+?,total_withdrawn=total_withdrawn-?,task_count=? WHERE user_id=?",
                        amount, amount, priorTaskCount, userId);
                jdbc.update("UPDATE consumer_invite_withdrawal SET status='rejected',reviewed_at=NOW() WHERE id=?", id);
                return null;
            });
        }
    }

    /** 定时兜底：查询仍在 processing 的提现单，用微信查询接口确认最终状态。 */
    @Scheduled(fixedDelay = 60000, initialDelay = 60000)
    public void reconcilePendingWithdrawals() {
        if (!wechatTransfer.enabled()) return;
        List<Map<String, Object>> pending = jdbc.queryForList(
                "SELECT transfer_no transferNo FROM consumer_invite_withdrawal WHERE status='processing' AND created_at < DATE_SUB(NOW(), INTERVAL 1 MINUTE) LIMIT 50");
        for (Map<String, Object> row : pending) {
            String transferNo = String.valueOf(row.get("transferNo"));
            try {
                WechatTransferService.TransferResult result = wechatTransfer.queryTransfer(transferNo);
                applyTransferResult(transferNo, result.state(), result.transferBillNo());
            } catch (RuntimeException ignored) {
                // 微信未开通或网络抖动时静默跳过，下次定时再试。
            }
        }
    }

    private static String newTransferNo() {
        return "INV" + System.currentTimeMillis() + UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    }

    private record WithdrawalDraft(String transferNo, BigDecimal amount, int priorTaskCount, BigDecimal remainingBalance) {}

    private int withdrawnToday(long userId) {
        Integer count = jdbc.queryForObject(
                "SELECT COUNT(*) FROM consumer_invite_withdrawal WHERE user_id=? AND DATE(created_at)=CURDATE() AND status<>'rejected'", Integer.class, userId);
        return count == null ? 0 : count;
    }

    private static boolean blank(String value) { return value == null || value.isBlank(); }

    private static String nullToEmpty(String value) { return value == null ? "" : value; }

    private static BigDecimal decimal(Object value) {
        return value == null ? BigDecimal.ZERO : new BigDecimal(String.valueOf(value));
    }

    private static int intValue(Object value) {
        return value == null ? 0 : ((Number) value).intValue();
    }
}
