<template>
  <view class="page">
    <view class="token-card">
      <view class="token-copy">
        <text class="token-label">Token　余额</text>
        <text class="token-balance">{{ balance }}</text>
        <text class="token-sub">创作消耗 Token · 充值或任务获取</text>
      </view>
      <text class="token-button" @tap="go('/pages/recharge/index')">＋ 充值</text>
    </view>

    <view class="checkin-section">
      <view class="checkin-head">
        <view class="checkin-head-copy">
          <text class="checkin-title">已累积签到 {{ streakDays }} 天</text>
          <text class="checkin-week">本周时间 {{ weekRange }}</text>
          <text class="checkin-note">连续签 7 天额外奖励 {{ seventhDayBonus }} 积分</text>
        </view>
        <text class="checkin-tag" :class="{ done: checkedIn }">{{ checkedIn ? '✓ 已签到' : '未签到' }}</text>
      </view>

      <view class="checkin-days">
        <view v-for="d in 7" :key="d" class="checkin-day">
          <view class="checkin-chip" :class="chipClass(d)">
            <text class="checkin-num">+{{ dailyPoints }}</text>
            <text v-if="d === 7" class="checkin-bonus">+{{ seventhDayBonus }}</text>
          </view>
          <text class="checkin-daylabel">{{ d }}天</text>
        </view>
      </view>

      <button v-if="!checkedIn" class="checkin-btn" :loading="busy" :disabled="busy" @tap="doCheckin">立即签到</button>
      <button v-else class="checkin-btn done" disabled>今日已签到</button>
    </view>

    <view class="section-heading"><text>每日任务</text></view>

    <view class="activity-list">
      <view v-for="item in otherEntries" :key="item.key" class="activity-card" @tap="onEntryTap(item)">
        <image class="activity-icon" :src="item.icon" mode="aspectFit" />
        <view class="activity-copy"><text class="activity-title">{{ item.title }}</text><text class="activity-desc">{{ item.desc }}</text></view>
        <text class="activity-go">跳转</text>
      </view>
    </view>

    <text class="footnote">活动积分 30 天内有效，快过期时会提醒你。部分活动每天有次数上限，以页面内提示为准。</text>

    <button class="share-btn" open-type="share">分享给好友，一起赚积分</button>
  </view>
</template>

<script setup lang="ts">
import { computed, ref } from 'vue'
import { onLoad, onShareAppMessage, onShareTimeline } from '@dcloudio/uni-app'
import { checkinToday, getActivityOverview } from '../../api/activities'

const balance = ref(0)
const inviteCode = ref('')
const checkin = ref<any>({})
const busy = ref(false)
const streakDays = computed(() => Number(checkin.value?.streakDays || 0))
const checkedIn = computed(() => Boolean(checkin.value?.checkedIn))
const dailyPoints = computed(() => Number(checkin.value?.dailyPoints || 240))
const seventhDayBonus = computed(() => Number(checkin.value?.seventhDayBonus || 500))
const streakInWeek = computed(() => {
  const s = streakDays.value
  if (s <= 0) return 0
  const mod = s % 7
  return mod === 0 ? 7 : mod
})
// 今天在 7 天周期中所处的位置（第几天）：已签到是 streakInWeek，未签到是下一天。
const todayInWeek = computed(() => {
  const s = streakInWeek.value
  if (checkedIn.value) return s
  if (s >= 7) return 1
  return s + 1
})
const weekRange = computed(() => {
  const today = new Date()
  const start = new Date(today)
  start.setDate(today.getDate() - Math.max(0, todayInWeek.value - 1))
  const end = new Date(start)
  end.setDate(start.getDate() + 6)
  const fmt = (d: Date) => `${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`
  return `${fmt(start)}~${fmt(end)}`
})
function chipClass(d: number) {
  const s = streakInWeek.value
  if (d === 7) return s >= 7 ? 'done' : 'bonus'
  if (d < todayInWeek.value) return 'done'
  if (d === todayInWeek.value) return 'active'
  return 'pending'
}
const entries = [
  { key: 'growth', icon: '/static/ui-design/activity/icon-06.png', title: '成长', desc: '在线时长、分享朋友圈、邀请好友得积分', path: '/pages/activities/growth/index' },
  { key: 'redpacket', icon: '/static/ui-design/activity/icon-03.png', title: '红包雨', desc: '每日 9:00 / 14:00 / 21:00 开场，随机 2–10 积分', path: '/pages/activities/redpacket/index' },
  { key: 'quiz', icon: '/static/ui-design/activity/icon-01.png', title: '有奖竞答', desc: '每轮答对得 100 积分，每日最多 3 轮', path: '/pages/activities/quiz/index' },
  { key: 'bounty', icon: '/static/ui-design/activity/bounty-badge.png', title: '文创设计悬赏令', desc: '提交文创作品，入选享销售分成与免费打样', path: '/pages/activities/bounty/index' },
  { key: 'invite', icon: '/static/ui-design/activity/icon-04.png', title: '邀请好友躺赚现金返佣（限时福利）', desc: '生成专属海报，好友注册得积分、消费返现金', path: '/pages/invite-cash/index' },
  { key: 'shareTimeline', icon: '/static/ui-design/activity/icon-05.png', title: '分享朋友圈', desc: '分享到朋友圈，好友扫码加入一起赚积分', path: '' },
]

const otherEntries = entries

function go(path: string) { uni.navigateTo({ url: path }) }

function onEntryTap(item: any) {
  if (item.key === 'shareTimeline') {
    uni.showModal({ title: '分享到朋友圈', content: '请点击右上角「···」，选择「分享到朋友圈」', showCancel: false, confirmText: '知道了' })
    return
  }
  go(item.path)
}

function toast(title: string) { uni.showToast({ title, icon: 'none' }) }

async function doCheckin() {
  if (busy.value) return
  busy.value = true
  try {
    const result = await checkinToday()
    toast(`签到成功 +${result.points} 积分`)
    const refreshed = await getActivityOverview()
    checkin.value = refreshed?.checkin || {}
    balance.value = Number(refreshed?.creditAccount?.balance ?? refreshed?.balance ?? 0) || 0
  } catch (e: any) { toast(e?.message || '签到失败，请稍后再试') }
  finally { busy.value = false }
}

onLoad(async () => {
  try {
    const result = await getActivityOverview()
    balance.value = Number(result?.creditAccount?.balance ?? result?.balance ?? 0) || 0
    inviteCode.value = String(result?.invite?.code ?? '') || ''
    checkin.value = result?.checkin || {}
  } catch { /* keep 0 */ }
})

onShareAppMessage(() => ({
  title: '来之间智造创作文创，注册双方都得积分',
  path: `/pages/register/index${inviteCode.value ? `?inviteCode=${encodeURIComponent(inviteCode.value)}` : ''}`,
}))
onShareTimeline(() => ({
  title: '积分活动，签到、答题、悬赏赢积分',
  query: inviteCode.value ? `inviteCode=${encodeURIComponent(inviteCode.value)}` : '',
}))
</script>

<style scoped lang="scss">
.page{min-height:100vh;padding:0 28rpx calc(54rpx + env(safe-area-inset-bottom));box-sizing:border-box;background:#f5f7f4;color:#242a27}
.token-card{display:flex;align-items:center;justify-content:space-between;margin:12rpx 0 27rpx;padding:24rpx 28rpx;border-radius:28rpx;background:linear-gradient(110deg,#0ccbb0,#003e35);color:#fff}
.token-copy{display:flex;min-width:0;flex-direction:column}
.token-label{font-size:19rpx;opacity:.92}
.token-balance{margin-top:4rpx;font-size:49rpx;font-weight:700;line-height:1.1}
.token-sub{margin-top:2rpx;color:#b8f6e8;font-size:17rpx}
.token-button{flex:none;padding:12rpx 22rpx;border-radius:30rpx;background:#0ce4c0;color:#003e35;font-size:21rpx;font-weight:800}
.section-heading{margin:30rpx 6rpx 16rpx}
.section-heading text{color:#2b3a31;font-size:28rpx;font-weight:800}
.activity-list{display:flex;flex-direction:column;gap:16rpx}
.activity-card{display:flex;align-items:center;gap:22rpx;padding:28rpx 26rpx;border:1rpx solid #e4eae5;border-radius:18rpx;background:#fff;box-shadow:0 8rpx 24rpx rgba(32,56,46,.05)}
.activity-icon{width:76rpx;height:76rpx;flex:none}
.activity-copy{display:flex;min-width:0;flex:1;flex-direction:column;gap:8rpx}
.activity-title{font-size:28rpx;font-weight:800;color:#2b3a31}
.activity-desc{color:#7d8982;font-size:20rpx;line-height:1.5}
.activity-go{flex:none;padding:12rpx 22rpx;border-radius:26rpx;background:#e6f2ec;color:#177b68;font-size:20rpx;font-weight:700}
.checkin-section{display:flex;flex-direction:column;gap:20rpx;padding:28rpx 26rpx;border:1rpx solid #e4eae5;border-radius:18rpx;background:#fff;box-shadow:0 8rpx 24rpx rgba(32,56,46,.05)}
.checkin-head{display:flex;align-items:center;justify-content:space-between;gap:12rpx}
.checkin-head-copy{display:flex;min-width:0;flex-direction:column;gap:6rpx}
.checkin-title{color:#2b3a31;font-size:30rpx;font-weight:800}
.checkin-week{color:#8a948e;font-size:20rpx}
.checkin-note{color:#7d8982;font-size:20rpx;line-height:1.5}
.checkin-tag{flex:none;color:#8a948e;font-size:20rpx;font-weight:600}
.checkin-tag.done{color:#177b68}
.checkin-days{display:flex;align-items:flex-start;gap:8rpx}
.checkin-day{display:flex;flex:1;min-width:0;flex-direction:column;align-items:center;gap:8rpx}
.checkin-chip{display:flex;width:100%;min-height:88rpx;flex-direction:column;align-items:center;justify-content:center;border-radius:12rpx;border:2rpx solid #e0e7e1;background:#fafcfa;box-sizing:border-box}
.checkin-chip.done{background:#3fbf9a;border-color:#3fbf9a}
.checkin-chip.active{background:#177b68;border-color:#177b68}
.checkin-chip.bonus{background:#fdf7ea;border-color:#e6b45c}
.checkin-num{color:#5f7268;font-size:18rpx;font-weight:700;line-height:1.2}
.checkin-chip.done .checkin-num,.checkin-chip.active .checkin-num{color:#fff}
.checkin-chip.bonus .checkin-num{color:#b8842f}
.checkin-bonus{color:#b8842f;font-size:16rpx;font-weight:700;line-height:1.2}
.checkin-chip.done .checkin-bonus,.checkin-chip.active .checkin-bonus{color:#fff}
.checkin-daylabel{color:#8a948e;font-size:18rpx}
.checkin-btn{height:76rpx;margin-top:4rpx;border:0;border-radius:14rpx;background:#087f6c;color:#fff;font-size:23rpx;font-weight:750;line-height:76rpx}
.checkin-btn.done{background:#c3ccc6}
.checkin-btn::after{border:0}
.footnote{display:block;margin:22rpx 5rpx;color:#8b958f;font-size:17rpx;line-height:1.6}
.share-btn{height:88rpx;margin-top:26rpx;border-radius:44rpx;background:#087f6c;color:#fff;font-size:27rpx;font-weight:750;line-height:88rpx}.share-btn::after{border:0}
</style>
