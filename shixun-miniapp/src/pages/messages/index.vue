<template>
  <view class="page">
    <view class="mini-top">
      <view class="back" @tap="goBack"><text>‹</text></view>
      <text class="mini-title">消息通知</text>
      <view class="back-placeholder"></view>
    </view>

    <view v-if="loading" class="state"><text>加载中…</text></view>
    <view v-else-if="messages.length === 0" class="state">
      <text class="state-icon">✉</text>
      <text class="state-title">暂无消息</text>
      <text class="state-sub">审核结果、订单进度、活动通知会显示在这里</text>
    </view>
    <view v-else class="list">
      <view v-for="(msg, i) in messages" :key="i" class="msg-item">
        <view class="msg-head"><text class="msg-title">{{ msg.title }}</text><text class="msg-time">{{ msg.time }}</text></view>
        <text class="msg-body">{{ msg.content }}</text>
      </view>
    </view>
  </view>
</template>

<script setup lang="ts">
import { ref } from 'vue'
import { onLoad } from '@dcloudio/uni-app'

interface Notice {
  title: string
  content: string
  time: string
}

const messages = ref<Notice[]>([])
const loading = ref(false)

function goBack() {
  const pages = getCurrentPages()
  if (pages.length > 1) uni.navigateBack()
  else uni.reLaunch({ url: '/pages/home/index' })
}

onLoad(() => {
  // TODO: 接入后端「用户消息」接口后，在此拉取消息列表。
  // 例如：messages.value = await getUserNotifications()
})
</script>

<style scoped lang="scss">
.page{position:relative;min-height:100vh;background:#f7f7f3;color:#263d33}
.mini-top{position:sticky;top:0;z-index:10;display:flex;align-items:center;justify-content:space-between;height:calc(100rpx + env(safe-area-inset-top));padding:calc(20rpx + env(safe-area-inset-top)) 28rpx 12rpx;box-sizing:content-box;background:#f7f7f3}
.back,.back-placeholder{display:grid;place-items:center;width:60rpx;height:60rpx}
.back{font-size:48rpx;color:#315f4b;line-height:1}
.mini-title{font-size:32rpx;font-weight:750;color:#293f35}
.state{display:flex;align-items:center;justify-content:center;padding:160rpx 48rpx;flex-direction:column;gap:18rpx}
.state-icon{display:grid;place-items:center;width:120rpx;height:120rpx;border-radius:32rpx;background:#e8efe9;color:#8aa298;font-size:56rpx}
.state-title{color:#3a5145;font-size:30rpx;font-weight:750}
.state-sub{margin-top:-6rpx;color:#96a199;font-size:22rpx;text-align:center;line-height:1.6}
.list{padding:8rpx 28rpx calc(60rpx + env(safe-area-inset-bottom))}
.msg-item{display:flex;flex-direction:column;gap:12rpx;padding:26rpx 28rpx;margin-bottom:16rpx;border:1rpx solid #e0e7e1;border-radius:18rpx;background:#fff}
.msg-head{display:flex;align-items:baseline;justify-content:space-between;gap:16rpx}
.msg-title{color:#31493d;font-size:26rpx;font-weight:750}
.msg-time{flex:none;color:#a2aca6;font-size:20rpx}
.msg-body{color:#7d8a82;font-size:22rpx;line-height:1.6}
</style>
