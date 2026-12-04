// 记录「入口弹窗今天是否已经弹过」。
// 每天第一次进入小程序（登录）时弹一次签到/征集/邀请弹窗；
// 同一天内再次进入、切后台再回来、页内来回切换都不重复弹。
let shownThisEntry = false

const DAILY_KEY = 'smart_pig_entry_popups_date'

function todayKey(): string {
  return new Date().toLocaleDateString('en-CA', { timeZone: 'Asia/Shanghai' })
}

export function resetEntryPopups() {
  shownThisEntry = false
}

export function shouldShowEntryPopups(): boolean {
  if (shownThisEntry) return false
  const lastShown = uni.getStorageSync(DAILY_KEY)
  return String(lastShown) !== todayKey()
}

export function markEntryPopupsShown() {
  shownThisEntry = true
  uni.setStorageSync(DAILY_KEY, todayKey())
}
