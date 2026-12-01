<script setup lang="ts">
import { onHide, onLaunch, onShareAppMessage, onShareTimeline, onShow } from '@dcloudio/uni-app'
import { markActive } from './utils/activity'
import { resetEntryPopups } from './utils/appEntry'
import { getSession, restoreSession } from './utils/session'
import { startUsageTracking, stopUsageTracking } from './utils/usage'

onLaunch(() => {
  // Do not intercept protected APIs in App.vue. On the first chooseImage call,
  // WeChat shows its native privacy dialog and resumes the original tap after
  // the user agrees. An App-level custom dialog is not reliably rendered over
  // every mini-program page and can leave the image picker blocked.
  // Visitors must be able to explore the home page before deciding whether to
  // log in. Privacy authorization is requested only by a protected action,
  // such as the user actively choosing phone-number quick login.
  restoreSession()
    .finally(() => setTimeout(() => uni.reLaunch({ url: '/pages/home/index' }), 0))
})

// 有效使用时长按前台停留 + 真实交互计算：进入前台开始计时，
// 每次交互刷新活跃时间，切到后台立即停止上报。
onShow(() => {
  resetEntryPopups()
  markActive()
  startUsageTracking()
})

onHide(() => stopUsageTracking())

// 全局分享兜底：未单独定义 onShareAppMessage/onShareTimeline 的页面也能转发与分享朋友圈。
// 已在页面内定义过分享逻辑的页面仍以各自实现为准。
onShareAppMessage(() => {
  const inviteCode = (getSession()?.user as any)?.inviteCode as string | undefined
  return {
    title: '来之间智造创作你的文创，注册双方都得积分',
    path: inviteCode ? `/pages/register/index?inviteCode=${encodeURIComponent(inviteCode)}` : '/pages/home/index',
    imageUrl: '/static/ui-design/activity/share-link.jpg',
  }
})
onShareTimeline(() => {
  const inviteCode = (getSession()?.user as any)?.inviteCode as string | undefined
  return {
    title: '来之间智造创作你的文创，注册双方都得积分',
    query: inviteCode ? `inviteCode=${encodeURIComponent(inviteCode)}` : '',
    imageUrl: '/static/ui-design/activity/share-link.jpg',
  }
})
</script>

<style lang="scss">
page {
  background: #ffffff;
  color: #292622;
  font-family: -apple-system, BlinkMacSystemFont, "PingFang SC", "Microsoft YaHei", sans-serif;
}
button::after { border: none; }
</style>
