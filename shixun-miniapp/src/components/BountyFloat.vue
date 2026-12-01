<template>
  <view class="bounty-float" @tap="openBounty">
    <image class="bounty-float-img" src="/static/ui-design/activity/bounty-badge.png" mode="aspectFit" />
  </view>
</template>

<script setup lang="ts">
import { requireSession } from '../utils/session'

function openBounty() {
  if (!requireSession()) return
  uni.navigateTo({ url: '/pages/activities/bounty/index' })
}
</script>

<style scoped lang="scss">
.bounty-float {
  position: fixed;
  right: 26rpx;
  bottom: calc(170rpx + env(safe-area-inset-bottom));
  z-index: 1200;
  width: 128rpx;
  height: 128rpx;
}
.bounty-float-img {
  width: 100%;
  height: 100%;
}
</style>
