<template>
  <view class="page">
    <view class="section">
      <view class="section-head"><text>悬赏任务</text><text>{{ selectedTask ? taskSubmissionCount(selectedTask.id) : submissions.length }}/5 件</text></view>
      <view v-if="!tasks.length" class="empty">当前没有开放投稿的任务</view>
      <view v-for="task in tasks" :key="task.id" class="task-row" @tap="selectedTask = task"><text class="task-title">{{ task.title }}</text><text class="description">{{ task.brief }}</text><text class="task-meta">审核通过可得 {{ task.rewardAmount }} 积分 · 截稿 {{ task.deadline || '待公布' }}</text></view>

      <view v-if="selectedTask" class="task-form">
        <text class="form-title">提交作品 · {{ selectedTask.title }}</text>
        <input v-model="form.productName" class="field" placeholder="产品名称（必填）" />
        <input v-model="form.productCategory" class="field" placeholder="作品品类（必填）" />
        <textarea v-model="form.productFeatures" class="field area" placeholder="特色功能（必填）" />
        <input v-model="form.artifactPrototype" class="field" placeholder="文物原型 / 灵感来源（必填）" />
        <textarea v-model="form.productDescription" class="field area" placeholder="产品介绍（必填）" />
        <input v-model.trim="form.idCard" class="field" maxlength="18" placeholder="身份证号（必填，18 位，用于奖励发放实名核验）" />
        <input v-model.trim="form.contactPhone" class="field" maxlength="11" type="number" placeholder="手机号（必填，11 位，用于打样快递联络）" />
        <view class="upload-guide">全色三视图必交：正面、侧面、背面。每张仅支持 JPG，1–3 MB。</view>
        <view v-for="(label, index) in viewLabels" :key="label" class="upload" @tap="pickArtwork(index)"><text>{{ label }} · {{ uploadedAssets[index]?.title || '选择 JPG 图片' }}</text><text>{{ uploadedAssets[index] ? '已添加' : '选择文件' }}</text></view>
        <button class="primary" :disabled="busy || uploadedAssets.length !== 3 || uploadedAssets.some(item => !item) || taskSubmissionCount(selectedTask.id) >= 5" @tap="sendSubmission">提交投稿</button>
      </view>

      <view v-for="item in submissions" :key="item.id" class="submission-status">{{ item.productName }} · {{ statusLabel(item.status) }}</view>
      <view v-for="voucher in vouchers" :key="voucher.id" class="voucher">免费树脂打样 1 件，含 1 次快递 · {{ voucher.productName }} · 有效至 {{ String(voucher.expiresAt || '').slice(0, 10) }} · {{ voucher.status === 'available' ? '待使用' : voucher.status }}</view>
      <view v-for="rev in revenues" :key="rev.revenueId" class="voucher">销售分成 {{ rev.shareRate }}% · {{ rev.productName }} · 待结算 ¥{{ rev.pendingAmount }} · 已结算 ¥{{ rev.settledAmount }}</view>
    </view>
  </view>
</template>

<script setup lang="ts">
import { ref } from 'vue'
import { onLoad } from '@dcloudio/uni-app'
import { getBountyTasks, getMyBountyRevenue, getMyBountySubmissions, getMySampleVouchers, submitBountyTask } from '../../../api/activities'
import { createMultiViewBundle, uploadReference } from '../../../api/creative'

const tasks = ref<any[]>([])
const submissions = ref<any[]>([])
const vouchers = ref<any[]>([])
const revenues = ref<any[]>([])
const selectedTask = ref<any>(null)
const uploadedAssets = ref<any[]>([])
const viewLabels = ['正面', '侧面', '背面']
const form = ref({ productName: '', productCategory: '', productFeatures: '', artifactPrototype: '', productDescription: '', idCard: '', contactPhone: '' })
const busy = ref(false)

function toast(title: string) { uni.showToast({ title, icon: 'none' }) }
function statusLabel(status: string) { return ({ pending_review: '审核中', approved: '已通过', rejected: '未通过' } as Record<string, string>)[status] || status }
function taskSubmissionCount(taskId: number) { return submissions.value.filter(item => Number(item.taskId) === Number(taskId)).length }

async function load(autoselect = false) {
  try {
    tasks.value = await getBountyTasks()
    submissions.value = await getMyBountySubmissions()
    vouchers.value = await getMySampleVouchers()
    revenues.value = await getMyBountyRevenue()
  } catch {
    tasks.value = []; submissions.value = []; vouchers.value = []; revenues.value = []
  }
  if (autoselect && tasks.value.length && !selectedTask.value) selectedTask.value = tasks.value[0]
}

async function run<T>(action: () => Promise<T>) {
  if (busy.value) return
  busy.value = true
  try { return await action() } catch (error: any) { toast(error?.message || '操作失败，请稍后重试') }
  finally { busy.value = false; await load() }
}

function pickArtwork(index: number) {
  uni.chooseImage({
    count: 1,
    sizeType: ['original'],
    success: async (result) => {
      const localPath = result.tempFilePaths?.[0]
      if (!localPath) return
      await run(async () => {
        const file = (result as any).tempFiles?.[0]
        const name = String(file?.name || localPath).toLowerCase()
        const size = Number(file?.size || 0)
        if (!name.endsWith('.jpg') && !name.endsWith('.jpeg')) throw new Error('三视图仅支持 JPG 格式')
        if (size < 1_048_576 || size > 3_145_728) throw new Error('每张图片大小必须为 1–3 MB')
        const uploaded = await uploadReference(localPath)
        uploadedAssets.value[index] = { ...uploaded, localName: name }
        toast(`${viewLabels[index]}图片已上传`)
      })
    },
  })
}

async function sendSubmission() {
  if (!selectedTask.value || uploadedAssets.value.length !== 3 || uploadedAssets.value.some(item => !item?.assetId)) return toast('请先上传正面、侧面和背面三张图片')
  const required = Object.values(form.value).every(value => String(value).trim())
  if (!required) return toast('请填写全部作品信息')
  if (!/^\d{17}[\dXx]$/.test(form.value.idCard)) return toast('身份证号必须为 18 位，请核对后再提交')
  if (!/^1\d{10}$/.test(form.value.contactPhone)) return toast('手机号必须为 11 位，请核对后再提交')
  await run(async () => {
    const ids = uploadedAssets.value.map(item => Number(item.assetId))
    const bundle = await createMultiViewBundle({ inputAssetId: ids[0], viewCount: 3, productName: form.value.productName, material: '树脂', images: [{ view: 'front', assetId: ids[0] }, { view: 'left', assetId: ids[1] }, { view: 'back', assetId: ids[2] }] })
    await submitBountyTask(Number(selectedTask.value.id), { ...form.value, assetId: ids[0], bundleId: Number(bundle.id || bundle.bundleId), viewAssetIds: ids })
    toast('投稿已提交')
    selectedTask.value = null; uploadedAssets.value = []
    form.value = { productName: '', productCategory: '', productFeatures: '', artifactPrototype: '', productDescription: '', idCard: '', contactPhone: '' }
  })
}

onLoad(() => load(true))
</script>

<style scoped lang="scss">
.page{min-height:100vh;padding:0 28rpx calc(54rpx + env(safe-area-inset-bottom));box-sizing:border-box;background:#f5f7f4;color:#242a27}
.section{padding:26rpx 22rpx;border:1rpx solid #e4eae5;border-radius:18rpx;background:#fff;box-shadow:0 8rpx 24rpx rgba(32,56,46,.05)}
.section-head{display:flex;align-items:center;justify-content:space-between;gap:10rpx;font-size:28rpx;font-weight:800}
.section-head text:last-child{color:#648477;font-size:19rpx;font-weight:600}
.description{display:block;margin-top:14rpx;color:#7d8982;font-size:21rpx;line-height:1.65}
.primary{height:82rpx;margin-top:24rpx;border:0;border-radius:14rpx;background:#087f6c;color:white;font-size:24rpx;font-weight:750;line-height:82rpx}
.primary[disabled]{opacity:.55}
.task-row{display:flex;flex-direction:column;margin-top:18rpx;padding:18rpx 0;border-top:1rpx solid #edf0ed}
.task-title,.form-title{font-size:24rpx;font-weight:800}
.task-meta{margin-top:11rpx;color:#4d8874;font-size:19rpx}
.empty{padding:44rpx 0;color:#8a948e;font-size:21rpx;text-align:center}
.task-form{margin-top:22rpx;padding-top:18rpx;border-top:1rpx solid #e8ede9}
.field{box-sizing:border-box;width:100%;height:76rpx;margin-top:12rpx;padding:0 16rpx;border:1rpx solid #e0e7e1;border-radius:11rpx;background:#fbfcfa;font-size:21rpx}
.area{height:112rpx;padding-top:15rpx}
.upload-guide{margin-top:16rpx;color:#7d8982;font-size:19rpx;line-height:1.5}
.upload{display:flex;align-items:center;justify-content:space-between;gap:10rpx;margin-top:13rpx;padding:17rpx 14rpx;border:1rpx dashed #79a995;border-radius:12rpx;color:#4b806b;font-size:18rpx}
.submission-status,.voucher{padding:13rpx 0;border-top:1rpx solid #edf0ed;color:#68766f;font-size:19rpx}
.voucher{color:#3f7c65}
.primary::after{border:0}
</style>
