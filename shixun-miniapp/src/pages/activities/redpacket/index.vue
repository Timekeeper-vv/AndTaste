<template>
  <view class="page">
    <view class="section">
      <text class="description">每日 9:00、14:00、21:00 开场，每次随机领取 2–10 积分，每人每场限一次，每场限量 100 份。</text>
      <view v-for="event in redPackets" :key="event.slot" class="event-row">
        <view><text class="event-title">{{ Number(event.slot) }}:00 场</text><text class="event-meta">已领取 {{ event.claimedCount }}/{{ event.packetLimit }}</text></view>
        <button class="claim" :disabled="event.status !== 'open' || busy" @tap="claim(event.slot)">{{ packetLabel(event) }}</button>
      </view>
      <view v-if="!redPackets.length" class="empty">暂无红包场次</view>
    </view>
  </view>
</template>

<script setup lang="ts">
import { ref } from 'vue'
import { onLoad } from '@dcloudio/uni-app'
import { claimRedPacket, getCurrentRedPackets } from '../../../api/activities'

const redPackets = ref<any[]>([])
const busy = ref(false)

function toast(title: string) { uni.showToast({ title, icon: 'none' }) }
function packetLabel(event: any) {
  return ({ upcoming: '即将开始', open: '抢红包', claimed: '已领取', sold_out: '已抢完', closed: '已结束' } as Record<string, string>)[event.status] || '抢红包'
}

async function load() {
  try { redPackets.value = await getCurrentRedPackets() } catch { redPackets.value = [] }
}

async function run<T>(action: () => Promise<T>) {
  if (busy.value) return
  busy.value = true
  try { return await action() } catch (error: any) { toast(error?.message || '操作失败，请稍后重试') }
  finally { busy.value = false; await load() }
}

async function claim(slot: string) {
  await run(async () => {
    const result = await claimRedPacket(slot)
    toast(`抢到 ${result.points} 积分`)
  })
}

onLoad(load)
</script>

<style scoped lang="scss">
.page{min-height:100vh;padding:0 28rpx calc(54rpx + env(safe-area-inset-bottom));box-sizing:border-box;background:#f5f7f4;color:#242a27}
.section{padding:26rpx 22rpx;border:1rpx solid #e4eae5;border-radius:18rpx;background:#fff;box-shadow:0 8rpx 24rpx rgba(32,56,46,.05)}
.section-head{display:flex;align-items:center;justify-content:space-between;gap:10rpx;font-size:28rpx;font-weight:800}
.section-head text:last-child{color:#648477;font-size:19rpx;font-weight:600}
.description{display:block;margin-top:14rpx;color:#7d8982;font-size:21rpx;line-height:1.65}
.event-row{display:flex;align-items:center;justify-content:space-between;gap:14rpx;padding:18rpx 0;border-top:1rpx solid #edf0ed}
.event-row:first-of-type{margin-top:18rpx}
.event-row view{display:flex;flex-direction:column;gap:7rpx}
.event-title{font-size:24rpx;font-weight:750}
.event-meta{color:#87928c;font-size:18rpx}
.claim{min-width:142rpx;height:64rpx;border-radius:32rpx;background:#e3f4ed;color:#177b68;font-size:20rpx;line-height:64rpx}
.claim[disabled]{color:#8c9690;background:#eff1ef}
.empty{padding:44rpx 0;color:#8a948e;font-size:21rpx;text-align:center}
.claim::after{border:0}
</style>
