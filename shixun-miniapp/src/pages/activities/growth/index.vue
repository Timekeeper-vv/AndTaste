<template>
  <view class="page">
    <view class="section">
      <view class="section-head"><text>使用时长</text><text>{{ usage?.minutes || 0 }} 分钟 · 今日 +{{ usage?.points || 0 }} 分</text></view>
      <text class="description">创作、提交、生产、渠道页面每分钟 +{{ usage?.pointsPerMinute || 5 }} 积分，每日上限 {{ usage?.dailyPointCap || 1000 }} 分；离开 3 分钟视为中断。</text>
      <view class="growth-bar"><view class="growth-fill" :style="{ width: usageProgress + '%' }" /></view>

      <view class="section-head sub-head"><text>分享朋友圈</text><text>每日一次 +{{ share?.points || 80 }} 分</text></view>
      <text class="description">点击右上角「···」分享到朋友圈，然后回到本页领取积分。</text>
      <button class="primary" :disabled="busy || !shareTriggered" @tap="claimShare">{{ shareTriggered ? '我已分享，领取积分' : '请先分享到朋友圈' }}</button>

      <view class="section-head sub-head"><text>邀请好友</text><text>好友注册双方都有积分</text></view>
      <text class="description">好友注册得 {{ invite?.inviteePoints || 240 }} 积分，你得 {{ invite?.inviterPoints || 80 }} 积分，每日上限 3 次。</text>
      <text class="invite-meta">已邀请 {{ invite?.invitedCount || 0 }} 人 · 累计 +{{ invite?.pointsEarned || 0 }} 分</text>
      <button class="primary" open-type="share">邀请好友一起赚积分</button>
      <button class="primary cash" @tap="openInviteCash">邀请返现 · 生成海报 / 提现</button>
    </view>
  </view>
</template>

<script setup lang="ts">
import { computed, ref } from 'vue'
import { onLoad, onShareAppMessage, onShareTimeline } from '@dcloudio/uni-app'
import { claimShareReward, getActivityOverview } from '../../../api/activities'

const usage = ref<any>({})
const share = ref<any>({})
const invite = ref<any>({})
const busy = ref(false)
const shareTriggered = ref(false)
const usageProgress = computed(() => {
  const cap = Number(usage.value?.dailyPointCap || 1000)
  return Math.max(0, Math.min(100, Math.round(Number(usage.value?.points || 0) / cap * 100)))
})

function toast(title: string) { uni.showToast({ title, icon: 'none' }) }
async function load() {
  try {
    const result = await getActivityOverview()
    usage.value = result?.usage || {}
    share.value = result?.share || {}
    invite.value = result?.invite || {}
  } catch (error: any) { toast(error?.message || '活动信息加载失败') }
}

async function run<T>(action: () => Promise<T>) {
  if (busy.value) return
  busy.value = true
  try { return await action() } catch (error: any) { toast(error?.message || '操作失败，请稍后重试') }
  finally { busy.value = false; await load() }
}

async function claimShare() {
  if (!shareTriggered.value) return toast('请先点右上角「···」分享到朋友圈')
  await run(async () => {
    const result = await claimShareReward('timeline')
    toast(`分享奖励 +${result.points} 积分`)
  })
}
function openInviteCash() { uni.navigateTo({ url: '/pages/invite-cash/index' }) }
function inviteSharePath() {
  const code = String(invite.value?.code || '')
  return `/pages/register/index${code ? `?inviteCode=${encodeURIComponent(code)}` : ''}`
}
onShareAppMessage(() => ({ title: '来之间智造创作你的文创，注册双方都得积分', path: inviteSharePath() }))
onShareTimeline(() => {
  shareTriggered.value = true
  return { title: '来之间智造创作你的文创，注册双方都得积分', query: invite.value?.code ? `inviteCode=${encodeURIComponent(String(invite.value.code))}` : '' }
})

onLoad(load)
</script>

<style scoped lang="scss">
.page{min-height:100vh;padding:0 28rpx calc(54rpx + env(safe-area-inset-bottom));box-sizing:border-box;background:#f5f7f4;color:#242a27}
.section{padding:26rpx 22rpx;border:1rpx solid #e4eae5;border-radius:18rpx;background:#fff;box-shadow:0 8rpx 24rpx rgba(32,56,46,.05)}
.section-head{display:flex;align-items:center;justify-content:space-between;gap:10rpx;font-size:28rpx;font-weight:800}
.section-head text:last-child{color:#648477;font-size:19rpx;font-weight:600}
.description{display:block;margin-top:14rpx;color:#7d8982;font-size:21rpx;line-height:1.65}
.primary{height:82rpx;margin-top:24rpx;border:0;border-radius:14rpx;background:#087f6c;color:white;font-size:24rpx;font-weight:750;line-height:82rpx}
.primary[disabled]{opacity:.55}
.primary.cash{background:#b8842f}
.growth-bar{height:14rpx;margin-top:22rpx;border-radius:7rpx;background:#edf2ee;overflow:hidden}
.growth-fill{height:100%;border-radius:7rpx;background:linear-gradient(90deg,#2f9b7d,#79c7a8)}
.sub-head{margin-top:32rpx;padding-top:24rpx;border-top:1rpx solid #edf0ed}
.invite-meta{display:block;margin-top:14rpx;color:#718b7e;font-size:19rpx}
.primary::after{border:0}
</style>
