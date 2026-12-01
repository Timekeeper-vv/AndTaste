<template>
  <view class="page">
    <view class="section">
      <view class="section-head"><text>每日签到</text><text>已连续 {{ streakDays }} 天</text></view>
      <text class="description">每日签到 +{{ dailyPoints }} 积分；连续签到满 7 天，当天额外 +{{ seventhDayBonus }} 积分。</text>

      <view class="streak-row">
        <view v-for="d in 7" :key="d" class="streak-cell" :class="{ active: d <= streakInWeek }">
          <text class="streak-day">{{ d }}天</text>
          <text class="streak-plus">+{{ d === 7 ? dailyPoints + seventhDayBonus : dailyPoints }}</text>
        </view>
      </view>

      <button v-if="!checkedIn" class="primary" :loading="busy" :disabled="busy" @tap="doCheckin">立即签到</button>
      <button v-else class="primary done" disabled>今日已签到</button>
    </view>
  </view>
</template>

<script setup lang="ts">
import { computed, ref } from 'vue'
import { onLoad } from '@dcloudio/uni-app'
import { checkinToday, getActivityOverview } from '../../../api/activities'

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

function toast(title: string) { uni.showToast({ title, icon: 'none' }) }

async function load() {
  try {
    const result = await getActivityOverview()
    checkin.value = result?.checkin || {}
  } catch (e: any) { toast(e?.message || '签到信息加载失败') }
}

async function doCheckin() {
  if (busy.value) return
  busy.value = true
  try {
    const result = await checkinToday()
    toast(`签到成功 +${result.points} 积分`)
    await load()
  } catch (e: any) { toast(e?.message || '签到失败，请稍后再试') }
  finally { busy.value = false }
}

onLoad(load)
</script>

<style scoped lang="scss">
.page{min-height:100vh;padding:0 28rpx calc(54rpx + env(safe-area-inset-bottom));box-sizing:border-box;background:#f5f7f4;color:#242a27}
.section{padding:26rpx 22rpx;border:1rpx solid #e4eae5;border-radius:18rpx;background:#fff;box-shadow:0 8rpx 24rpx rgba(32,56,46,.05)}
.section-head{display:flex;align-items:center;justify-content:space-between;gap:10rpx;font-size:28rpx;font-weight:800}
.section-head text:last-child{color:#648477;font-size:19rpx;font-weight:600}
.description{display:block;margin-top:14rpx;color:#7d8982;font-size:21rpx;line-height:1.65}
.streak-row{display:grid;grid-template-columns:repeat(7,1fr);gap:10rpx;margin-top:24rpx}
.streak-cell{display:flex;flex-direction:column;align-items:center;gap:8rpx;padding:18rpx 0;border:1rpx solid #e4eae5;border-radius:12rpx;background:#fafcfa}
.streak-cell.active{border-color:#2f9b7d;background:#e6f2ec}
.streak-day{color:#8a948e;font-size:19rpx}.streak-cell.active .streak-day{color:#177b68;font-weight:800}
.streak-plus{color:#b8842f;font-size:19rpx;font-weight:700}
.primary{height:82rpx;margin-top:26rpx;border:0;border-radius:14rpx;background:#087f6c;color:#fff;font-size:24rpx;font-weight:750;line-height:82rpx}
.primary.done{background:#c3ccc6}
.primary::after{border:0}
</style>
