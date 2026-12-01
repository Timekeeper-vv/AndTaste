<template>
  <view class="page">
    <view class="hero">
      <text class="eyebrow">INVITE &amp; EARN</text>
      <text class="title">邀请好友，躺赚现金返佣</text>
      <text class="balance">现金收益余额 ¥{{ balance }}</text>
    </view>

    <view class="poster-wrap">
      <canvas canvas-id="posterCanvas" class="poster-canvas" :style="{ width: posterW + 'px', height: posterH + 'px' }"></canvas>
      <image v-if="posterImage" :src="posterImage" mode="widthFix" class="poster-preview" />
      <image v-else src="/static/ui-design/activity/share-poster-1.jpg" mode="widthFix" class="poster-preview" />
    </view>
    <canvas canvas-id="linkCanvas" class="link-canvas" :style="{ width: linkW + 'px', height: linkH + 'px' }"></canvas>

    <view class="share-actions">
      <button class="action save" @tap="savePoster">保存图片</button>
      <button class="action primary" open-type="share">分享给好友</button>
    </view>
    <view class="timeline-hint" @tap="shareTimeline">分享到朋友圈：请点右上角「···」选择「分享到朋友圈」</view>

    <view class="section">
      <view class="section-head"><text>现金提现</text><text>{{ taskCount }}/12 任务 · 每日1次</text></view>
      <text class="desc">余额≥20元 且 累计积分任务≥12次 可提现；每次提取余额的30%，免审核直接到账微信零钱，提现后任务次数清零（不消耗积分）。</text>
      <view class="withdraw-row">
        <view class="withdraw-copy"><text class="w-amount">可提 ¥{{ withdrawable }}</text><text class="w-meta">已提现 ¥{{ totalWithdrawn }} · 累计返佣 ¥{{ totalEarned }}</text></view>
        <button class="claim" @tap="onWithdraw">申请提现</button>
      </view>
      <view v-for="w in withdrawals" :key="w.id" class="withdrawal-item">¥{{ w.amount }} · {{ statusLabel(w.status) }} · {{ String(w.createdAt || '').slice(0, 10) }}</view>
      <view v-if="ledger.length" class="ledger-head">最近返佣</view>
      <view v-for="l in ledger" :key="l.id" class="withdrawal-item">+¥{{ l.commission }} · 好友消费 ¥{{ l.orderAmount }} · {{ String(l.createdAt || '').slice(0, 10) }}</view>
    </view>

    <view class="detail-link" @tap="openRules">了解活动详情 ›</view>

    <view v-if="showNotice" class="modal-mask" @tap="showNotice = false">
      <view class="modal" @tap.stop>
        <text class="modal-title">提现须知</text>
        <text class="modal-sub">本次提现校验条件：</text>
        <text class="modal-line">邀请收益余额 ≥ 20 元</text>
        <text class="modal-line">累计积分任务完成 ≥ 12 次</text>
        <text class="modal-line check">✓ 每次可提取当前收益余额的30%</text>
        <text class="modal-line check">✓ 提现仅清零累计任务次数，不消耗积分</text>
        <text class="modal-line">每日仅可申请提现1次，免审核，直接到账微信零钱</text>
        <button class="modal-btn" @tap="showNotice = false">我知道了</button>
      </view>
    </view>
  </view>
</template>

<script setup lang="ts">
import { ref, getCurrentInstance } from 'vue'
import { onLoad, onShareAppMessage, onShareTimeline } from '@dcloudio/uni-app'
import { getInviteCashAccount, getInviteCashLedger, getInviteCashWithdrawals, withdrawInviteCash, getMiniProgramEntryCode } from '../../api/activities'
import { requireSession } from '../../utils/session'

const instance = getCurrentInstance()
const account = ref<any>(null)
const ledger = ref<any[]>([])
const withdrawals = ref<any[]>([])
const posterImage = ref('')
const linkImage = ref('')
const showNotice = ref(false)
const posterW = 600
const posterH = 929
const linkW = 500
const linkH = 367
const qrX = 435
const qrY = 706
const qrSize = 87

const balance = ref(0)
const totalEarned = ref(0)
const totalWithdrawn = ref(0)
const taskCount = ref(0)
const withdrawable = ref(0)

function toast(title: string) { uni.showToast({ title, icon: 'none' }) }
function statusLabel(status: string) { return ({ processing: '打款中', approved: '已到账', rejected: '已退回', pending: '处理中' } as Record<string, string>)[status] || status }

function fillAccount() {
  const a = account.value || {}
  balance.value = Number(a.balance || 0)
  totalEarned.value = Number(a.totalEarned || 0)
  totalWithdrawn.value = Number(a.totalWithdrawn || 0)
  taskCount.value = Number(a.taskCount || 0)
  withdrawable.value = Math.floor(balance.value * 30) / 100
}

async function load() {
  try {
    const result = await getInviteCashAccount()
    account.value = result
    fillAccount()
    drawPoster()
    drawLink()
  } catch (e: any) { toast(e?.message || '加载失败') }
  try { ledger.value = await getInviteCashLedger() } catch { ledger.value = [] }
  try { withdrawals.value = await getInviteCashWithdrawals() } catch { withdrawals.value = [] }
}

const posterBackgrounds = [
  '/static/ui-design/activity/share-poster-1.jpg',
  '/static/ui-design/activity/share-poster-2.jpg',
  '/static/ui-design/activity/share-poster-3.jpg',
]

function writeQrToTempFile(dataUrl: string): string {
  const base64 = String(dataUrl).replace(/^data:image\/[a-zA-Z]+;base64,/, '')
  const wxAny = (globalThis as any).wx
  const dir = (wxAny && wxAny.env && wxAny.env.USER_DATA_PATH) || ''
  const path = `${dir}/mini-entry-code-${Date.now()}.png`
  uni.getFileSystemManager().writeFileSync(path, base64, 'base64')
  return path
}

async function drawPoster() {
  const posterBg = posterBackgrounds[Math.floor(Math.random() * posterBackgrounds.length)]
  let qrPath = '/static/ui-design/activity/mini-code.png'
  try {
    const result = await getMiniProgramEntryCode()
    if (result?.qrCodeDataUrl) qrPath = writeQrToTempFile(result.qrCodeDataUrl)
  } catch { /* 后端未生成小程序码时回退到静态码 */ }

  const ctx = uni.createCanvasContext('posterCanvas', instance?.proxy)
  const W = posterW, H = posterH
  ctx.drawImage(posterBg, 0, 0, W, H)
  // 盖住原海报右下角的示例二维码，再放我们自己的小程序码
  ctx.setFillStyle('#ffffff')
  ctx.fillRect(qrX - 5, qrY - 5, qrSize + 10, qrSize + 10)
  ctx.drawImage(qrPath, qrX, qrY, qrSize, qrSize)
  ctx.draw(false, () => {
    uni.canvasToTempFilePath({
      canvasId: 'posterCanvas',
      width: W, height: H, destWidth: W, destHeight: H,
      success: res => { posterImage.value = res.tempFilePath },
      fail: () => { posterImage.value = '' },
    }, instance?.proxy)
  })
}

function drawLink() {
  const ctx = uni.createCanvasContext('linkCanvas', instance?.proxy)
  const W = linkW, H = linkH
  ctx.drawImage('/static/ui-design/activity/share-link.jpg', 0, 0, W, H)
  ctx.draw(false, () => {
    uni.canvasToTempFilePath({
      canvasId: 'linkCanvas',
      width: W, height: H, destWidth: W, destHeight: H,
      success: res => { linkImage.value = res.tempFilePath },
      fail: () => { linkImage.value = '' },
    }, instance?.proxy)
  })
}

function openRules() { uni.navigateTo({ url: '/pages/invite-cash/rules' }) }

function savePoster() {
  if (!posterImage.value) return toast('海报生成中，请稍后')
  uni.saveImageToPhotosAlbum({
    filePath: posterImage.value,
    success: () => toast('已保存到相册'),
    fail: (err: any) => {
      if (String(err?.errMsg || '').includes('auth')) {
        uni.showModal({ title: '需要相册权限', content: '请在设置中允许保存图片到相册', confirmText: '去设置', success: r => { if (r.confirm) uni.openSetting({}) } })
      } else {
        toast('保存失败，请重试')
      }
    },
  })
}

function shareTimeline() {
  uni.showModal({ title: '分享到朋友圈', content: '请点击右上角「···」，选择「分享到朋友圈」', showCancel: false, confirmText: '知道了' })
}

function onWithdraw() {
  if (!account.value) return
  if (!account.value.canWithdraw) { showNotice.value = true; return }
  uni.showModal({
    title: '提现确认',
    content: `本次可提现 ¥${withdrawable.value.toFixed(2)}（余额30%），将直接转入微信零钱，提现后任务次数清零。`,
    confirmText: '确认提现',
    success: async result => {
      if (!result.confirm) return
      try {
        const res = await withdrawInviteCash()
        toast(res?.message || '提现申请已提交')
        await load()
      } catch (e: any) {
        if (/余额|任务|每日|提现/.test(String(e?.message || ''))) { showNotice.value = true }
        else toast(e?.message || '提现失败，请稍后重试')
      }
    },
  })
}

onShareAppMessage(() => {
  const code = String(account.value?.invite?.code || '').trim()
  return {
    title: '来之间智造创作文创，注册双方都得积分，好友消费返现金',
    path: `/pages/register/index${code ? `?inviteCode=${encodeURIComponent(code)}` : ''}`,
    imageUrl: linkImage.value || undefined,
  }
})
onShareTimeline(() => {
  const code = String(account.value?.invite?.code || '').trim()
  return {
    title: '邀请好友，躺赚现金返佣',
    query: code ? `inviteCode=${encodeURIComponent(code)}` : '',
    imageUrl: posterImage.value || undefined,
  }
})

onLoad(() => {
  if (!requireSession()) return
  void load()
})
</script>

<style scoped lang="scss">
.page{min-height:100vh;padding:32rpx 28rpx calc(54rpx + env(safe-area-inset-bottom));box-sizing:border-box;background:#f5f7f4;color:#242a27}
.hero{display:flex;flex-direction:column;padding:14rpx 4rpx 24rpx}.eyebrow{color:#498b77;font-size:18rpx;font-weight:800;letter-spacing:2rpx}.title{margin-top:8rpx;font-size:40rpx;font-weight:800}.balance{margin-top:12rpx;color:#b8842f;font-size:24rpx;font-weight:750}
.poster-wrap{position:relative;overflow:hidden;border-radius:20rpx;background:#e7efe9;box-shadow:0 10rpx 28rpx rgba(32,56,46,.08)}
.poster-canvas{position:fixed;left:-9999px;top:0}
.link-canvas{position:fixed;left:-9999px;top:0}
.poster-preview{display:block;width:100%}
.qr-overlay{position:absolute;left:72.5%;top:76%;width:14.5%}
.poster-placeholder{display:flex;align-items:center;justify-content:center;height:480rpx;color:#8a948e;font-size:24rpx}
.share-actions{display:grid;grid-template-columns:1fr 1fr;gap:20rpx;margin-top:24rpx}
.action{height:86rpx;margin:0;border-radius:44rpx;font-size:26rpx;font-weight:750;line-height:86rpx}.action::after{border:0}
.save{background:#e3f4ed;color:#177b68}.primary{background:#087f6c;color:#fff}
.timeline-hint{margin-top:18rpx;color:#7d8982;font-size:21rpx;text-align:center;text-decoration:underline}
.section{margin-top:30rpx;padding:26rpx 24rpx;border-radius:18rpx;background:#fff;box-shadow:0 8rpx 24rpx rgba(32,56,46,.05)}
.section-head{display:flex;align-items:center;justify-content:space-between;gap:10rpx;font-size:28rpx;font-weight:800}.section-head text:last-child{color:#648477;font-size:19rpx;font-weight:600}
.desc{display:block;margin-top:14rpx;color:#7d8982;font-size:21rpx;line-height:1.65}
.withdraw-row{display:flex;align-items:center;justify-content:space-between;gap:16rpx;margin-top:22rpx;padding-top:22rpx;border-top:1rpx solid #edf0ed}
.withdraw-copy{display:flex;flex-direction:column;gap:8rpx}.w-amount{color:#1b775e;font-size:32rpx;font-weight:800}.w-meta{color:#8a948e;font-size:19rpx}
.claim{min-width:180rpx;height:70rpx;margin:0;border-radius:35rpx;background:#e3f4ed;color:#177b68;font-size:24rpx;line-height:70rpx}.claim::after{border:0}
.withdrawal-item{padding:15rpx 0;border-top:1rpx solid #f0f3f0;color:#68766f;font-size:21rpx}.ledger-head{margin-top:22rpx;padding-top:20rpx;border-top:1rpx solid #edf0ed;color:#1b775e;font-size:23rpx;font-weight:800}
.detail-link{margin:26rpx 4rpx;color:#498b77;font-size:23rpx;font-weight:700;text-align:center}
.modal-mask{position:fixed;inset:0;z-index:999;display:flex;align-items:center;justify-content:center;background:rgba(15,28,22,.55)}
.modal{display:flex;width:600rpx;flex-direction:column;padding:38rpx 36rpx 30rpx;border-radius:24rpx;background:#fff}
.modal-title{font-size:32rpx;font-weight:800;color:#263d33}.modal-sub{margin-top:14rpx;color:#5f7268;font-size:23rpx}.modal-line{margin-top:14rpx;color:#5f7268;font-size:23rpx;line-height:1.5}.modal-line.check{color:#177b68}
.modal-btn{height:80rpx;margin-top:28rpx;border-radius:40rpx;background:#087f6c;color:#fff;font-size:26rpx;font-weight:700;line-height:80rpx}.modal-btn::after{border:0}
</style>
