<template>
  <view class="page">
    <view class="hero">
      <text class="eyebrow">POINTS ACTIVITIES</text>
      <text class="balance">当前积分 {{ balance }}</text>
    </view>

    <view class="activity-list">
      <view v-for="item in entries" :key="item.key" class="activity-card" @tap="onEntryTap(item)">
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
import { ref } from 'vue'
import { onLoad, onShareAppMessage, onShareTimeline } from '@dcloudio/uni-app'
import { getActivityOverview } from '../../api/activities'

const balance = ref(0)
const inviteCode = ref('')
const entries = [
  { key: 'checkin', icon: '/static/ui-design/activity/icon-02.png', title: '每日签到', desc: '每日签到 +240 积分，连续 7 天额外 +500', path: '/pages/activities/checkin/index' },
  { key: 'growth', icon: '/static/ui-design/activity/icon-06.png', title: '成长', desc: '在线时长、分享朋友圈、邀请好友得积分', path: '/pages/activities/growth/index' },
  { key: 'redpacket', icon: '/static/ui-design/activity/icon-03.png', title: '红包雨', desc: '每日 9:00 / 14:00 / 21:00 开场，随机 2–10 积分', path: '/pages/activities/redpacket/index' },
  { key: 'quiz', icon: '/static/ui-design/activity/icon-01.png', title: '有奖竞答', desc: '每轮答对得 100 积分，每日最多 3 轮', path: '/pages/activities/quiz/index' },
  { key: 'bounty', icon: '/static/ui-design/activity/bounty-badge.png', title: '文创设计悬赏令', desc: '提交文创作品，入选享销售分成与免费打样', path: '/pages/activities/bounty/index' },
  { key: 'invite', icon: '/static/ui-design/activity/icon-04.png', title: '邀请好友躺赚现金返佣（限时福利）', desc: '生成专属海报，好友注册得积分、消费返现金', path: '/pages/invite-cash/index' },
  { key: 'shareTimeline', icon: '/static/ui-design/activity/icon-05.png', title: '分享朋友圈', desc: '分享到朋友圈，好友扫码加入一起赚积分', path: '' },
]

function go(path: string) { uni.navigateTo({ url: path }) }

function onEntryTap(item: any) {
  if (item.key === 'shareTimeline') {
    uni.showModal({ title: '分享到朋友圈', content: '请点击右上角「···」，选择「分享到朋友圈」', showCancel: false, confirmText: '知道了' })
    return
  }
  go(item.path)
}

onLoad(async () => {
  try {
    const result = await getActivityOverview()
    balance.value = Number(result?.creditAccount?.balance ?? result?.balance ?? 0) || 0
    inviteCode.value = String(result?.invite?.code ?? '') || ''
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
.hero{display:flex;flex-direction:column;padding:12rpx 4rpx 28rpx}
.eyebrow{color:#498b77;font-size:18rpx;font-weight:800}
.title{margin-top:8rpx;font-size:42rpx;font-weight:800}
.balance{margin-top:10rpx;color:#5f7f70;font-size:23rpx}
.activity-list{display:flex;flex-direction:column;gap:16rpx}
.activity-card{display:flex;align-items:center;gap:22rpx;padding:28rpx 26rpx;border:1rpx solid #e4eae5;border-radius:18rpx;background:#fff;box-shadow:0 8rpx 24rpx rgba(32,56,46,.05)}
.activity-icon{width:76rpx;height:76rpx;flex:none}
.activity-copy{display:flex;min-width:0;flex:1;flex-direction:column;gap:8rpx}
.activity-title{font-size:28rpx;font-weight:800;color:#2b3a31}
.activity-desc{color:#7d8982;font-size:20rpx;line-height:1.5}
.activity-go{flex:none;padding:12rpx 22rpx;border-radius:26rpx;background:#e6f2ec;color:#177b68;font-size:20rpx;font-weight:700}
.footnote{display:block;margin:22rpx 5rpx;color:#8b958f;font-size:17rpx;line-height:1.6}
.share-btn{height:88rpx;margin-top:26rpx;border-radius:44rpx;background:#087f6c;color:#fff;font-size:27rpx;font-weight:750;line-height:88rpx}.share-btn::after{border:0}
</style>
