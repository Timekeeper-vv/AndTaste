// 记录「本次进入小程序后，首页入口弹窗是否已经弹过」。
// App.onShow（冷启动或从后台回到前台）时复位，首页真正弹出后置位，
// 从而只在进入小程序时弹一次，页内来回切换不重复弹。
let shownThisEntry = false

export function resetEntryPopups() {
  shownThisEntry = false
}

export function shouldShowEntryPopups(): boolean {
  return !shownThisEntry
}

export function markEntryPopupsShown() {
  shownThisEntry = true
}
