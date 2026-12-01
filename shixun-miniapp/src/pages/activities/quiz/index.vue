<template>
  <view class="page">
    <view class="section">
      <view class="section-head"><text>答题赚积分</text><text>{{ quiz?.sessionsUsed || 0 }}/3 轮</text></view>
      <template v-if="question">
        <text class="question-count">第 {{ (Number(session?.currentPosition) || 0) + 1 }} / 7 题</text>
        <text class="question">{{ question.question }}</text>
        <view v-for="(label, key) in options" :key="key" :class="['option', selected === key && 'option-selected', locked && 'option-locked']" @tap="choose(String(key))"><text class="option-letter">{{ key }}</text><text>{{ label }}</text></view>
        <button class="primary" :disabled="!selected || locked || busy" @tap="submitAnswer">{{ locked ? `${countdown} 秒后可重选` : '确认答案' }}</button>
      </template>
      <template v-else>
        <text class="description">每轮 7 道四选一，全部答对奖励 100 积分。答错等待 3 秒后可重选，每天最多 3 轮、每轮间隔 2 小时。</text>
        <button class="primary" :disabled="busy || Number(quiz?.sessionsUsed || 0) >= 3" @tap="beginQuiz">{{ Number(quiz?.sessionsUsed || 0) >= 3 ? '今日答题次数已用完' : '开始答题' }}</button>
      </template>
    </view>

    <view v-if="showPointsReceived" class="points-mask" @tap="showPointsReceived = false">
      <image class="points-image" src="/static/ui-design/activity/activity-points-received.png" mode="widthFix" @tap="showPointsReceived = false" />
    </view>
  </view>
</template>

<script setup lang="ts">
import { computed, onUnmounted, ref } from 'vue'
import { onLoad } from '@dcloudio/uni-app'
import { answerQuiz, getActivityOverview, startQuiz } from '../../../api/activities'

const quiz = ref<any>({})
const session = ref<any>(null)
const question = computed(() => session.value?.question || null)
const options = computed(() => ({ A: question.value?.optionA, B: question.value?.optionB, C: question.value?.optionC, D: question.value?.optionD }))
const selected = ref('')
const busy = ref(false)
const locked = ref(false)
const countdown = ref(0)
const showPointsReceived = ref(false)
let timer: ReturnType<typeof setInterval> | null = null

function toast(title: string) { uni.showToast({ title, icon: 'none' }) }
async function load() {
  try {
    const result = await getActivityOverview()
    quiz.value = result?.quiz || {}
    session.value = result?.quiz?.session || null
  } catch (error: any) { toast(error?.message || '活动信息加载失败') }
}

async function run<T>(action: () => Promise<T>) {
  if (busy.value) return
  busy.value = true
  try { return await action() } catch (error: any) { toast(error?.message || '操作失败，请稍后重试') }
  finally { busy.value = false; await load() }
}

async function beginQuiz() {
  await run(async () => { session.value = await startQuiz(); selected.value = '' })
}
async function submitAnswer() {
  if (!session.value?.id || !selected.value) return
  await run(async () => {
    const result = await answerQuiz(Number(session.value.id), selected.value)
    selected.value = ''
    if (!result.correct) {
      locked.value = true; countdown.value = 3
      if (timer) clearInterval(timer)
      timer = setInterval(() => { countdown.value -= 1; if (countdown.value <= 0) { locked.value = false; if (timer) clearInterval(timer); timer = null } }, 1000)
      toast('答错了，3秒后可以重新选择')
    } else if (result.completed) { session.value = null; showPointsReceived.value = true }
    else { session.value = { ...session.value, currentPosition: result.position - 1, question: result.question }; toast('回答正确') }
  })
}
function choose(option: string) { if (!locked.value) selected.value = option }

onLoad(load)
onUnmounted(() => { if (timer) clearInterval(timer) })
</script>

<style scoped lang="scss">
.page{min-height:100vh;padding:0 28rpx calc(54rpx + env(safe-area-inset-bottom));box-sizing:border-box;background:#f5f7f4;color:#242a27}
.section{padding:26rpx 22rpx;border:1rpx solid #e4eae5;border-radius:18rpx;background:#fff;box-shadow:0 8rpx 24rpx rgba(32,56,46,.05)}
.section-head{display:flex;align-items:center;justify-content:space-between;gap:10rpx;font-size:28rpx;font-weight:800}
.section-head text:last-child{color:#648477;font-size:19rpx;font-weight:600}
.description{display:block;margin-top:14rpx;color:#7d8982;font-size:21rpx;line-height:1.65}
.primary{height:82rpx;margin-top:24rpx;border:0;border-radius:14rpx;background:#087f6c;color:white;font-size:24rpx;font-weight:750;line-height:82rpx}
.primary[disabled]{opacity:.55}
.question-count{display:block;margin:24rpx 0 8rpx;color:#4e8b78;font-size:19rpx}
.question{display:block;margin:16rpx 0 22rpx;font-size:27rpx;font-weight:750;line-height:1.55}
.option{display:flex;align-items:center;gap:13rpx;margin-top:11rpx;padding:18rpx 14rpx;border:1rpx solid #e3e9e4;border-radius:13rpx;color:#48524c;font-size:21rpx}
.option-selected{border-color:#258b74;background:#eef8f3}
.option-locked{opacity:.62}
.option-letter{display:grid;width:38rpx;height:38rpx;place-items:center;border-radius:50%;background:#e9f0eb;color:#347964;font-weight:800}
.points-mask{position:fixed;inset:0;z-index:1300;display:flex;align-items:center;justify-content:center;padding:0 60rpx;background:rgba(15,28,22,.94)}
.points-image{display:block;width:520rpx;max-width:84vw}
.primary::after{border:0}
</style>
