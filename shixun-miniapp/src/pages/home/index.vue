<template>
  <view class="page">
    <view class="topbar"><view class="brand"><image class="brand-seal" src="/static/ui-design/brand-logo.png" mode="scaleToFill" /></view><view class="top-actions"><view v-if="loggedIn" class="credit-chip" @tap="go('/pages/recharge/index')"><image class="credit-icon" src="/static/ui-design/activity/points-bolt.png" mode="aspectFit" /><text>{{ credits }}</text></view><view class="notice-entry" @tap="go('/pages/messages/index')"><image class="notice-icon" src="/static/ui-design/activity/notice-bell.png" mode="aspectFit" /></view></view></view>

    <scroll-view scroll-y class="page-scroll" :show-scrollbar="false">
      <view class="content">
        <swiper class="hero-swiper" circular autoplay :interval="4000" :duration="450" indicator-dots indicator-active-color="#d2a75d" indicator-color="rgba(255,255,255,.35)">
          <swiper-item @tap="openBounty">
            <image class="banner-img" src="/static/ui-design/activity/banner-museum.jpg" mode="aspectFill" />
          </swiper-item>
          <swiper-item @tap="openActivities">
            <image class="banner-img" src="/static/ui-design/activity/banner-task.jpg" mode="aspectFill" />
          </swiper-item>
          <swiper-item @tap="openInviteCash">
            <image class="banner-img" src="/static/ui-design/activity/banner-invite.jpg" mode="aspectFill" />
          </swiper-item>
          <swiper-item @tap="openBannerVideo">
            <video
              class="banner-video"
              :src="bannerVideoUrl"
              poster="/static/ui-design/activity/banner-tutorial.jpg"
              autoplay
              loop
              muted
              object-fit="cover"
              :controls="false"
              :show-center-play-btn="false"
              :show-play-btn="false"
              :enable-progress-gesture="false"
            />
          </swiper-item>
        </swiper>

        <view class="section-head path-heading"><view><text>创意工坊</text></view><text class="history-link" @tap="openConversationHistory">历史对话 ›</text></view>
        <view class="creation-entry primary-entry" @tap="startConversation"><view class="entry-copy"><view class="creation-title"><text>说出你的想法，让</text><text>创意</text><text>从这里开始…</text></view><scroll-view scroll-x class="chips"><view v-for="(chip, index) in ['食品饮品','文房器物','生活日用','潮流玩具']" :key="chip" class="chip"><view class="chip-dot"></view><text class="chip-label">{{ chip }}</text></view></scroll-view><view class="prompt-input"><image class="prompt-plus" src="/static/ui-design/activity/workshop-plus.png" mode="aspectFit" /><view class="prompt-box"><text class="prompt-placeholder">说说你想做什么...</text></view><image class="prompt-send" src="/static/ui-design/activity/workshop-upload.png" mode="aspectFit" /></view></view></view>

        <view class="secondary-entry-grid">
          <view class="creation-entry secondary-entry product-entry" @tap="openProductMaking">
            <image class="secondary-entry-art" src="/static/ui-design/product-making-entry-hd.jpg" mode="widthFix" />
            <view class="entry-title-cover"></view>
            <text class="entry-title">产品智造</text>
          </view>
          <view class="creation-entry secondary-entry works-entry" @tap="openCommercial">
            <image class="secondary-entry-art" src="/static/ui-design/channel-cooperation-entry-hd.jpg" mode="widthFix" />
          </view>
        </view>

        <view class="section-head campaign-heading"><view><text>馆方征集 · 投稿通道</text></view><text>全部征集 ›</text></view>
        <view class="home-campaign" v-for="(task,index) in campaignsPreview" :key="task.id" @tap="openBounty"><view class="home-campaign-art-frame"><image class="home-campaign-art" :src="campaignImage(index)" mode="scaleToFill" /></view><view class="home-campaign-copy"><text>{{ task.title }}</text><text>馆藏文物原创设计 · 文创转化</text><text>作品审核通过 · +{{ task.rewardAmount }} 积分</text></view><text class="home-campaign-points">+{{ task.rewardAmount }}</text></view>
        <view class="inspiration-head"><text>灵感库</text><text @tap="openWorks">寻找灵感 ›</text></view><scroll-view scroll-x class="inspiration-scroll"><view v-for="(asset,index) in inspirationAssets" :key="asset.id || index" class="inspiration-card" @tap="openWorks"><image v-if="inspirationSrc(asset)" :src="inspirationSrc(asset)" mode="aspectFill"/><view v-else class="inspiration-placeholder">灵感</view><text>{{ asset.title || ['藏戏面具摆件','猫猫公交吊坠','双尾虎擦手巾'][index % 3] }}</text></view></scroll-view>
        <view v-if="isProfessional" class="management-workspace">
          <view class="section-head management-heading"><view><text>管理工作台</text><text>集中处理</text></view></view>
          <view class="workspace-entry" @tap="openProfessional">
            <view class="workspace-icon"><text>▦</text></view>
            <view class="workspace-copy"><text>专业工作台</text><text>作品管理 · 生产流程 · 历史记录</text><view class="workspace-stats"><text>{{ assetCount }} 件作品</text><text>{{ commercialRequestCount }} 条申请</text></view></view>
            <text class="workspace-arrow">›</text>
          </view>
        </view>
      </view>
    </scroll-view>

    <BountyFloat />

    <view class="bottom-nav"><view class="nav-item active" @tap="refreshHome"><image class="nav-icon" src="/static/ui-design/activity/tab-home.png" mode="aspectFit" /></view><view class="nav-item works-tab" @tap="openWorks"><image class="nav-icon" src="/static/ui-design/activity/tab-works.png" mode="aspectFit" /></view><view class="nav-item" @tap="openProfile"><image class="nav-icon" src="/static/ui-design/activity/tab-mine.png" mode="aspectFit" /></view></view>

    <view v-if="showOnboarding" class="spotlight-mask">
      <view class="spotlight-hole" :style="holeStyle"></view>
      <view class="spotlight-bubble" :class="{ above: !bubbleBelow }" :style="bubbleStyle">
        <view class="spotlight-arrow" :class="{ above: !bubbleBelow }"></view>
        <text class="spotlight-step">{{ onboardingStep + 1 }} / {{ onboardingSteps.length }}</text>
        <text class="spotlight-title">{{ onboardingSteps[onboardingStep].title }}</text>
        <text class="spotlight-desc">{{ onboardingSteps[onboardingStep].desc }}</text>
        <view class="spotlight-actions">
          <text class="spotlight-skip" @tap="skipOnboarding">跳过</text>
          <view class="spotlight-nav">
            <text v-if="onboardingStep > 0" class="spotlight-prev" @tap="prevOnboarding">上一步</text>
            <view class="spotlight-next" @tap="nextOnboarding">{{ onboardingStep >= onboardingSteps.length - 1 ? '完成' : '下一步' }}</view>
          </view>
        </view>
      </view>
    </view>

    <view v-if="showSignupPopup" class="invite-popup-mask" @tap="closeSignupPopup">
      <image v-if="checkedInToday" class="popup-image" src="/static/ui-design/activity/activity-signup-calendar.png" mode="widthFix" @tap="closeSignupPopup" />
      <view v-else-if="signupReward === null" class="invite-popup" @tap.stop>
        <text class="invite-popup-title">每日签到领积分</text>
        <text class="invite-popup-line">每日签到 +240 积分</text>
        <text class="invite-popup-line">连续满 7 天额外奖励 500 积分</text>
        <text class="invite-popup-note">※赠送积分 30 天内有效，快过期时会提醒你</text>
        <view class="invite-popup-primary" @tap="doSignup">立即签到</view>
      </view>
      <image v-else class="popup-image" src="/static/ui-design/activity/activity-signup-success.png" mode="widthFix" @tap="closeSignupPopup" />
    </view>

    <view v-if="showCollectPopup" class="invite-popup-mask" @tap="closeCollectPopup">
      <image class="popup-image" src="/static/ui-design/activity/activity-collect-popup.png" mode="widthFix" @tap="openCollectTasks" />
    </view>

    <view v-if="showInvitePopup" class="invite-popup-mask" @tap="closeInvitePopup">
      <image class="popup-image" src="/static/ui-design/activity/activity-invite-popup.png" mode="widthFix" @tap="openInvitePoster" />
    </view>

    <view v-if="showExpiringPopup" class="invite-popup-mask" @tap="closeExpiringPopup">
      <view class="invite-popup" @tap.stop>
        <text class="invite-popup-title">积分即将过期</text>
        <text class="invite-popup-line">你有 {{ expiringAmount }} 积分将在 3 天内过期</text>
        <text class="invite-popup-line">请尽快使用，过期后将自动失效</text>
        <view class="invite-popup-primary" @tap="closeExpiringPopup">知道了</view>
      </view>
    </view>

    <view v-if="showVideoOverlay" class="video-overlay" @tap="closeBannerVideo">
      <video
        class="overlay-video"
        :src="bannerVideoUrl"
        autoplay
        controls
        object-fit="contain"
      />
      <view class="video-close" @tap.stop="closeBannerVideo">✕</view>
    </view>
  </view>
</template>

<script setup lang="ts">
import { computed, ref } from 'vue'
import { onLoad, onShareAppMessage, onShareTimeline, onShow } from '@dcloudio/uni-app'
import { deleteConversation, getAssetPreviewAccess, getAssets, getConversations, getCredits, getProductionRequests, type ConversationSession } from '../../api/creative'
import { apiUrl } from '../../api/client'
import { getCommercialRequests } from '../../api/commercial'
import { checkinToday, getActivityOverview, getBountyTasks } from '../../api/activities'
import { getSession, requireSession } from '../../utils/session'
import { markEntryPopupsShown, resetEntryPopups, shouldShowEntryPopups } from '../../utils/appEntry'
import BountyFloat from '../../components/BountyFloat.vue'

const user = ref(getSession()?.user)
const credits = ref(0)
const assets = ref<any[]>([])
const conversations = ref<ConversationSession[]>([])
const bountyTasks = ref<any[]>([])
const deletingConversationId = ref<number | null>(null)
const productionRequests = ref<any[]>([])
const commercialRequests = ref({ quoteRequests: [] as any[], consignmentApplications: [] as any[], selectionDemands: [] as any[] })
const refreshing = ref(false)
let quizPromptRequested = false
const heroVisualUrl = ref('')
const showVideoOverlay = ref(false)
// banner 视频已托管到服务器静态目录，用远程地址避免占用小程序主包体积
const bannerVideoUrl = 'https://api.andtaste.com/banner-video.mp4'
const inspirationPreviewUrls = ref<Record<string, string>>({})
const creatorMode = ref<'amateur' | 'professional'>(readCreatorMode())
const inspirationFallbacks = [
  { id: 'design-mask', title: '藏戏面具摆件', localUrl: '/static/ui-design/inspiration-mask.jpg' },
  { id: 'design-cat', title: '猫猫公交吊坠', localUrl: '/static/ui-design/inspiration-cat.jpg' },
  { id: 'design-tiger', title: '双尾虎擦手巾', localUrl: '/static/ui-design/work-tiger.jpg' },
]

const loggedIn = computed(() => Boolean(user.value))
const isProfessional = computed(() => creatorMode.value === 'professional')
const campaignsPreview = computed(() => bountyTasks.value.slice(0, 2))
const inspirationAssets = computed(() => {
  const live = assets.value.filter(asset => asset?.assetType === 'image').slice(0, 6)
  return live.length ? live : inspirationFallbacks
})
const campaignImage = (index: number) => index % 2 ? '/static/ui-design/campaign-drum.jpg' : '/static/ui-design/campaign-bronze.jpg'
const assetCount = computed(() => assets.value.length)
const commercialRequestCount = computed(() => productionRequests.value.length
  + commercialRequests.value.quoteRequests.length
  + commercialRequests.value.consignmentApplications.length
  + commercialRequests.value.selectionDemands.length)
const latestVisualAsset = computed(() => [...assets.value]
  .filter(asset => asset?.id && ['image', 'model'].includes(String(asset?.assetType || '')))
  .sort((left, right) => requestTime(right) - requestTime(left))[0] || null)

function requestTime(item: any) {
  const value = item?.updatedAt || item?.createdAt || item?.submittedAt || item?.reviewedAt || ''
  const timestamp = Date.parse(String(value))
  return Number.isFinite(timestamp) ? timestamp : 0
}

function readCreatorMode(): 'amateur' | 'professional' {
  return (uni.getStorageSync('creation_context') || {}).creatorMode === 'professional' ? 'professional' : 'amateur'
}

function go(url: string) {
  uni.navigateTo({ url })
}

function startConversation() {
  if (!requireSession()) return
  go('/pages/conversation-create/index?new=1')
}

function startNewConversation() {
  if (!requireSession()) return
  go('/pages/conversation-create/index?new=1')
}

function openConversation(session: ConversationSession) {
  if (!requireSession() || !session?.id) return
  go(`/pages/conversation-create/index?sessionId=${encodeURIComponent(String(session.id))}`)
}

function openConversationHistory() {
  if (!requireSession()) return
  go('/pages/conversation-create/index?history=1')
}

function openBounty() {
  if (!requireSession()) return
  go('/pages/activities/bounty/index')
}

function openBannerVideo() {
  showVideoOverlay.value = true
}

function closeBannerVideo() {
  showVideoOverlay.value = false
}

function removeConversation(session: ConversationSession) {
  if (!session?.id || deletingConversationId.value) return
  uni.showModal({
    title: '删除历史对话',
    content: '只删除这段对话记录，不会删除作品、生产模拟图或 3D 模型。',
    confirmText: '删除',
    confirmColor: '#b45f4a',
    success: async result => {
      if (!result.confirm) return
      deletingConversationId.value = Number(session.id)
      try {
        await deleteConversation(session.id)
        conversations.value = conversations.value.filter(item => Number(item.id) !== Number(session.id))
        uni.showToast({ title: '历史对话已删除', icon: 'none' })
      } catch (error: any) {
        uni.showToast({ title: error?.message || '删除失败，请稍后重试', icon: 'none' })
      } finally {
        deletingConversationId.value = null
      }
    },
  })
}

function conversationTitle(session: ConversationSession) {
  return String(session.title || session.productType || '').trim() || `新对话 · ${session.id}`
}

function conversationStage(session: ConversationSession) {
  if (String(session.status || '') === 'completed') return '已完成'
  if (session.material) return `材质：${session.material}`
  if (session.mode === 'image') return '图片灵感'
  if (session.mode === 'text') return '文字灵感'
  return '创作进行中'
}

function formatConversationTime(value?: string) {
  if (!value) return ''
  const date = new Date(value)
  if (Number.isNaN(date.getTime())) return ''
  const diff = Math.max(0, Date.now() - date.getTime())
  if (diff < 60 * 1000) return '刚刚更新'
  if (diff < 24 * 60 * 60 * 1000) return `${Math.max(1, Math.floor(diff / (60 * 60 * 1000)))} 小时前`
  return `${date.getMonth() + 1}月${date.getDate()}日`
}

function openWorks() {
  go('/pages/works/index')
}

function openCommercial() {
  if (!requireSession()) return
  go('/pages/channel-upload/index')
}

function openProductMaking() {
  if (!requireSession()) return
  go('/pages/product-making/index')
}

function openProfessional() {
  if (!requireSession() || !isProfessional.value) return
  go('/pages/professional/index')
}

function openProfile() {
  go('/pages/profile/index')
}

function openQuiz() {
  if (!requireSession()) return
  go('/pages/activities/quiz/index')
}

function openActivities() {
  if (!requireSession()) return
  go('/pages/activities/index')
}

function openInviteCash() {
  if (!requireSession()) return
  go('/pages/invite-cash/index')
}

function absoluteMediaUrl(value: string | undefined, assetId: string, accessToken?: string) {
  if (!value && !accessToken) return ''
  if (value && /^https:\/\//.test(value)) {
    if (!accessToken || value.includes('access_token=')) return value
    return `${value}${value.includes('?') ? '&' : '?'}access_token=${encodeURIComponent(accessToken)}`
  }
  if (value?.startsWith('/')) return apiUrl(value)
  return accessToken ? apiUrl(`/api/creative/ai/assets/${encodeURIComponent(assetId)}/content?access_token=${encodeURIComponent(accessToken)}`) : ''
}

async function hydrateHeroVisual() {
  heroVisualUrl.value = ''
  const asset = latestVisualAsset.value
  if (!asset?.id) return
  try {
    const access = await getAssetPreviewAccess(asset.id)
    const raw = asset.assetType === 'model' ? access?.previewUrl : (access?.previewUrl || access?.url)
    heroVisualUrl.value = absoluteMediaUrl(raw, String(asset.id), access?.accessToken)
  } catch {
    heroVisualUrl.value = ''
  }
}

function inspirationSrc(asset: any) {
  return asset?.localUrl || inspirationPreviewUrls.value[String(asset?.id || '')] || ''
}

async function hydrateInspirationVisuals() {
  const pairs = await Promise.all(inspirationAssets.value.filter(asset => !asset.localUrl).map(async asset => {
    try {
      const access = await getAssetPreviewAccess(asset.id)
      const url = absoluteMediaUrl(access?.previewUrl || access?.url, String(asset.id), access?.accessToken)
      return url ? [String(asset.id), url] as const : null
    } catch {
      return null
    }
  }))
  inspirationPreviewUrls.value = Object.fromEntries(pairs.filter(Boolean) as Array<readonly [string, string]>)
}

function normalizeCommercialRequests(value: any) {
  return {
    quoteRequests: Array.isArray(value?.quoteRequests) ? value.quoteRequests : [],
    consignmentApplications: Array.isArray(value?.consignmentApplications) ? value.consignmentApplications : [],
    selectionDemands: Array.isArray(value?.selectionDemands) ? value.selectionDemands : [],
  }
}

async function refreshHome() {
  if (!getSession() || refreshing.value) return
  refreshing.value = true
  user.value = getSession()?.user
  const [creditResult, assetResult, requestResult, commercialResult, conversationResult] = await Promise.allSettled([
    getCredits(),
    getAssets(),
    getProductionRequests(),
    getCommercialRequests(),
    getConversations(),
  ])
  const bountyResult = await Promise.allSettled([getBountyTasks()])
  if (creditResult.status === 'fulfilled') credits.value = Number(creditResult.value?.balance) || 0
  if (assetResult.status === 'fulfilled') assets.value = Array.isArray(assetResult.value) ? assetResult.value : []
  if (requestResult.status === 'fulfilled') productionRequests.value = Array.isArray(requestResult.value) ? requestResult.value : []
  if (commercialResult.status === 'fulfilled') commercialRequests.value = normalizeCommercialRequests(commercialResult.value)
  if (conversationResult.status === 'fulfilled') conversations.value = Array.isArray(conversationResult.value) ? conversationResult.value : []
  if (bountyResult[0].status === 'fulfilled') bountyTasks.value = Array.isArray(bountyResult[0].value) ? bountyResult[0].value : []
  await Promise.all([hydrateHeroVisual(), hydrateInspirationVisuals()])
  refreshing.value = false
}

async function promptDailyQuiz() {
  if (quizPromptRequested || !getSession()) return
  const today = new Date().toLocaleDateString('en-CA', { timeZone: 'Asia/Shanghai' })
  const marker = `smart_pig_quiz_prompt_${today}`
  if (uni.getStorageSync(marker)) return
  quizPromptRequested = true
  try {
    const overview = await getActivityOverview()
    const quiz = overview?.quiz
    if (Number(quiz?.sessionsUsed || 0) === 0 && !quiz?.session) {
      uni.showModal({
        title: '今日答题赚积分',
        content: '完成 7 道选择题可获得 100 积分，现在开始吗？',
        confirmText: '开始答题',
        cancelText: '稍后再说',
        success: result => { if (result.confirm) uni.navigateTo({ url: '/pages/activities/quiz/index' }) },
      })
    }
  } catch { /* A missing activity endpoint should not block the home page. */ }
  finally { uni.setStorageSync(marker, 1) }
}

const ONBOARDING_KEY = 'smart_pig_onboarded_v1'
const showOnboarding = ref(false)
const showInvitePopup = ref(false)
const showSignupPopup = ref(false)
const showCollectPopup = ref(false)
const showExpiringPopup = ref(false)
const signupReward = ref<number | null>(null)
const checkedInToday = ref(true)
const expiringAmount = ref(0)
let popupQueue: string[] = []
const onboardingStep = ref(0)
const targetRect = ref({ top: 0, left: 0, width: 0, height: 0 })
const bubbleBelow = ref(true)
const windowWidth = uni.getSystemInfoSync().windowWidth
const windowHeight = uni.getSystemInfoSync().windowHeight

const onboardingSteps = [
  { selector: '.primary-entry', title: '创意工坊 · AI 创作', desc: '在这里输入想法，AI 生成文创设计图', below: true },
  { selector: '.secondary-entry-grid', title: '产品智造 · 渠道合作', desc: '左侧打样生产，右侧对接渠道上架', below: false },
  { selector: '.campaign-heading', title: '馆方征集 · 投稿', desc: '参与馆方征集，作品入选获积分和免费打样', below: true },
  { selector: '.hero-swiper', title: '答题赚积分', desc: '顶部轮播含答题入口，答对 7 题领 100 积分', below: true },
  { selector: '.credit-chip', title: '积分充值', desc: '点这里查看积分余额并充值', below: true },
  { selector: '.works-tab', title: '我的作品', desc: '底部「作品」查看文创作品和 3D 模型', below: false },
]

const holeStyle = computed(() => ({
  top: `${targetRect.value.top}px`,
  left: `${targetRect.value.left}px`,
  width: `${targetRect.value.width}px`,
  height: `${targetRect.value.height}px`,
}))

const rpx2px = (v: number) => (v * windowWidth) / 750

const bubbleStyle = computed(() => {
  const r = targetRect.value
  const gap = 18
  const bubbleW = Math.min(rpx2px(600), windowWidth - rpx2px(48))
  const cx = r.left + r.width / 2
  const left = Math.max(rpx2px(24), Math.min(cx - bubbleW / 2, windowWidth - bubbleW - rpx2px(24)))
  return bubbleBelow.value
    ? { top: `${r.top + r.height + gap}px`, left: `${left}px` }
    : { bottom: `${windowHeight - r.top + gap}px`, left: `${left}px` }
})

function locateStep() {
  const step = onboardingSteps[onboardingStep.value]
  if (!step) return
  uni.createSelectorQuery().select(step.selector).boundingClientRect(rect => {
    const info = Array.isArray(rect) ? rect[0] : rect
    if (!info || !info.width) { nextOnboarding(); return }
    const r = { top: info.top ?? 0, left: info.left ?? 0, width: info.width ?? 0, height: info.height ?? 0 }
    targetRect.value = r
    bubbleBelow.value = resolveBubbleBelow(r, step.below)
  }).exec()
}

// 优先按步骤指定的方向，放不下时自动翻转到另一侧，避免气泡被屏幕边缘裁切。
function resolveBubbleBelow(r: { top: number; height: number }, preferBelow: boolean) {
  const gap = 18
  const estimatedH = 240
  const canBelow = r.top + r.height + gap + estimatedH <= windowHeight
  const canAbove = r.top - gap - estimatedH >= 0
  if (preferBelow && canBelow) return true
  if (!preferBelow && canAbove) return false
  if (canBelow) return true
  if (canAbove) return false
  return preferBelow
}

function finishOnboarding() {
  showOnboarding.value = false
  uni.setStorageSync(ONBOARDING_KEY, 1)
  void buildPopupQueue()
}
function nextOnboarding() {
  if (onboardingStep.value >= onboardingSteps.length - 1) { finishOnboarding(); return }
  onboardingStep.value += 1
  locateStep()
}
function prevOnboarding() {
  if (onboardingStep.value > 0) { onboardingStep.value -= 1; locateStep() }
}
function skipOnboarding() { finishOnboarding() }

function openInvitePoster() {
  showInvitePopup.value = false
  uni.navigateTo({ url: '/pages/invite-cash/index' })
  showNextPopup()
}
function openInviteRules() {
  showInvitePopup.value = false
  uni.navigateTo({ url: '/pages/invite-cash/rules' })
  showNextPopup()
}

function closeSignupPopup() {
  showSignupPopup.value = false
  signupReward.value = null
  showNextPopup()
}
function closeCollectPopup() {
  showCollectPopup.value = false
  showNextPopup()
}
function closeExpiringPopup() {
  showExpiringPopup.value = false
  showNextPopup()
}
function closeInvitePopup() {
  showInvitePopup.value = false
  showNextPopup()
}
function openCollectTasks() {
  showCollectPopup.value = false
  uni.navigateTo({ url: '/pages/activities/bounty/index' })
  showNextPopup()
}

async function doSignup() {
  if (signupReward.value !== null) return
  try {
    const result = await checkinToday()
    signupReward.value = Number(result?.points) || 240
  } catch (e: any) {
    uni.showToast({ title: e?.message || '签到失败，请稍后再试', icon: 'none' })
  }
}

function showNextPopup() {
  const next = popupQueue.shift()
  if (next === 'signup') {
    showSignupPopup.value = true
  } else if (next === 'collect') {
    showCollectPopup.value = true
  } else if (next === 'invite') {
    showInvitePopup.value = true
  } else if (next === 'expiring') {
    showExpiringPopup.value = true
  }
}

async function buildPopupQueue() {
  popupQueue = []
  let checkedIn = true
  let expiring = 0
  try {
    const overview = await getActivityOverview()
    checkedIn = !!overview?.checkin?.checkedIn
    expiring = Number(overview?.pointsExpiring?.expiringAmount) || 0
  } catch {
    // 登录态失效时客户端会清空会话并跳转登录页；此时不弹签到、也不消耗「今天已弹」标记，
    // 等用户真正登录成功后进入首页再按「一天一次」正常弹出。
    if (!getSession()) return
  }
  // 确认登录态有效后再标记「今天已弹」，避免在未登录/过期会话下误消耗每日额度。
  markEntryPopupsShown()
  checkedInToday.value = checkedIn
  // 每天登录时弹一次签到弹窗；已签到时显示「已签到」状态。
  popupQueue.push('signup')
  // 征集（悬赏令）与邀请返现弹窗同样每天登录时弹一次。
  popupQueue.push('collect')
  popupQueue.push('invite')
  if (expiring > 0) {
    expiringAmount.value = expiring
    popupQueue.push('expiring')
  }
  showNextPopup()
}

onShareAppMessage(() => ({
  title: '来之间智造创作你的文创，注册双方都得积分',
  path: user.value?.inviteCode ? `/pages/register/index?inviteCode=${encodeURIComponent(user.value.inviteCode)}` : '/pages/home/index',
  imageUrl: '/static/ui-design/activity/share-link.jpg',
}))
onShareTimeline(() => ({
  title: '来之间智造创作你的文创，注册双方都得积分',
  query: user.value?.inviteCode ? `inviteCode=${encodeURIComponent(user.value.inviteCode)}` : '',
  imageUrl: '/static/ui-design/activity/share-link.jpg',
}))

// 每次页面被重新创建（冷启动、reLaunch、重新加载）都复位一次入口弹窗标记，
// 保证重新进入首页时签到/征集/邀请弹窗能再弹；页内 navigateBack 不会触发 onLoad，故不重复。
onLoad(() => resetEntryPopups())

onShow(() => {
  user.value = getSession()?.user
  creatorMode.value = readCreatorMode()
  // 只有「进入小程序」这一次才弹签到/征集/邀请弹窗，页内来回切换不重复弹。
  if (user.value && !uni.getStorageSync(ONBOARDING_KEY)) {
    onboardingStep.value = 0
    setTimeout(() => { showOnboarding.value = true; locateStep() }, 300)
  } else if (user.value && shouldShowEntryPopups()) {
    void buildPopupQueue()
  }
  if (user.value) { void refreshHome(); void promptDailyQuiz() }
  else {
    heroVisualUrl.value = ''
    inspirationPreviewUrls.value = {}
    credits.value = 0
    assets.value = []
    productionRequests.value = []
    commercialRequests.value = normalizeCommercialRequests(null)
    conversations.value = []
    void getBountyTasks().then(value => { bountyTasks.value = Array.isArray(value) ? value : [] }).catch(() => { bountyTasks.value = [] })
  }
})
</script>

<style scoped>
.spotlight-mask{position:fixed;inset:0;z-index:999}
.spotlight-hole{position:fixed;z-index:1000;border-radius:14rpx;box-shadow:0 0 0 9999px rgba(15,28,22,.74);transition:all .28s ease}
.spotlight-bubble{position:fixed;z-index:1001;display:flex;width:600rpx;max-width:calc(100vw - 48rpx);flex-direction:column;padding:34rpx 36rpx 30rpx;border-radius:24rpx;background:#fff;box-shadow:0 22rpx 64rpx rgba(0,0,0,.24);transition:all .28s ease;box-sizing:border-box}
.spotlight-arrow{position:absolute;top:-12rpx;left:50%;width:28rpx;height:28rpx;background:#fff;transform:translateX(-50%) rotate(45deg)}
.spotlight-bubble.above .spotlight-arrow{top:auto;bottom:-12rpx}
.spotlight-step{color:#8a958f;font-size:20rpx}
.spotlight-title{margin-top:10rpx;color:#263d33;font-size:34rpx;font-weight:800;white-space:normal;word-break:break-word}
.spotlight-desc{margin-top:14rpx;color:#5f7268;font-size:24rpx;line-height:1.65;white-space:normal;word-break:break-word}
.spotlight-actions{display:flex;align-items:center;justify-content:space-between;margin-top:28rpx}
.spotlight-skip{color:#9aa49e;font-size:24rpx}
.spotlight-nav{display:flex;align-items:center;gap:22rpx}
.spotlight-prev{color:#5f7268;font-size:24rpx}
.spotlight-next{display:flex;align-items:center;justify-content:center;min-width:160rpx;height:72rpx;padding:0 30rpx;border-radius:36rpx;background:#1b775e;color:#fff;font-size:26rpx;font-weight:700}
.invite-popup-mask{position:fixed;inset:0;z-index:1300;display:flex;align-items:center;justify-content:center;padding:0 56rpx;background:rgba(15,28,22,.94)}
.invite-popup{display:flex;width:100%;flex-direction:column;align-items:center;padding:44rpx 40rpx 38rpx;border-radius:28rpx;background:#fffdf8;box-shadow:0 24rpx 72rpx rgba(0,0,0,.28)}
.invite-popup-title{color:#263d33;font-size:34rpx;font-weight:800;text-align:center;line-height:1.4}
.invite-popup-line{margin-top:18rpx;color:#5f7268;font-size:23rpx;line-height:1.6;text-align:center}
.invite-popup-note{margin-top:14rpx;color:#b8842f;font-size:20rpx;text-align:center}
.invite-popup-primary{display:flex;align-items:center;justify-content:center;width:380rpx;height:88rpx;margin-top:30rpx;border-radius:44rpx;background:#087f6c;color:#fff;font-size:28rpx;font-weight:800}
.invite-popup-detail{margin-top:18rpx;color:#8a948e;font-size:22rpx;text-decoration:underline}
.signup-success{margin-top:26rpx;color:#b8842f;font-size:28rpx;font-weight:700;text-align:center}
.video-hero{display:flex;align-items:center;justify-content:center;background:linear-gradient(120deg,#1c2b3a,#31465a 60%,#465e74)}
.video-placeholder{display:flex;flex-direction:column;align-items:center}
.video-play{display:grid;place-items:center;width:88rpx;height:88rpx;border-radius:50%;background:rgba(255,255,255,.16);color:#fff;font-size:38rpx;line-height:1}
.video-title{margin-top:18rpx;color:#fffdf8;font-size:30rpx;font-weight:750}
.video-note{margin-top:8rpx;color:rgba(255,255,255,.55);font-size:20rpx}
</style>

<style scoped lang="scss">
.page{position:relative;min-height:100vh;overflow:hidden;background:#f7f7f3;color:#263d33}
.topbar{position:relative;z-index:3;display:flex;align-items:center;justify-content:flex-start;gap:24rpx;height:calc(168rpx + env(safe-area-inset-top));padding:calc(76rpx + env(safe-area-inset-top)) 32rpx 12rpx;background:#f7f7f3;box-sizing:border-box}.brand{display:flex;align-items:center;min-width:0;gap:16rpx}.brand-seal{display:grid;place-items:center;width:56rpx;height:56rpx;flex:none;border-radius:16rpx;background:#264d3e;color:#f8f4e9;font-family:"Songti SC","STSong",serif;font-size:34rpx;font-weight:700}.brand-copy{display:flex;align-items:baseline;min-width:0;gap:12rpx}.brand-name{color:#263d33;font-size:32rpx;font-weight:750}.brand-subtitle{display:flex;overflow:hidden;align-items:center;gap:3rpx;color:#577466;font-size:18rpx;font-weight:700;white-space:nowrap}.brand-subtitle text:first-child{overflow:hidden;text-overflow:ellipsis}.brand-subtitle text:last-child{flex:none;font-size:25rpx;line-height:1}.top-actions{display:flex;align-items:center;gap:16rpx}.credit-chip{display:flex;align-items:baseline;gap:8rpx;padding:10rpx 12rpx;border:1rpx solid #dce3dc;border-radius:16rpx;background:#fbfcf9;color:#718078;font-size:19rpx}.credit-chip text:last-child{color:#416b56;font-size:24rpx;font-weight:750}.profile-entry{display:grid;place-items:center;width:56rpx;height:56rpx;flex:none;border:1rpx solid #dce3dc;border-radius:50%;background:#edf2ed;color:#416b56;font-size:22rpx;font-weight:750}
.page-scroll{height:calc(100vh - 168rpx - env(safe-area-inset-top));box-sizing:border-box}.content{padding:8rpx 32rpx calc(180rpx + env(safe-area-inset-bottom));box-sizing:border-box}.section-head{display:flex;align-items:center;justify-content:space-between;gap:16rpx;margin:32rpx 0 16rpx}.section-head>view{display:flex;align-items:baseline;min-width:0;gap:12rpx}.section-head>view text:first-child{color:#293f35;font-size:28rpx;font-weight:750}.section-head>view text:last-child{overflow:hidden;color:#8a968f;font-size:18rpx;text-overflow:ellipsis;white-space:nowrap}
.hero{position:relative;display:flex;overflow:hidden;height:244rpx;border-radius:16rpx;background:#264d3e;color:#fffdf8}.hero-visual,.hero-fallback,.hero-visual-shade{position:absolute;top:0;right:0;bottom:0;width:40%;height:100%}.hero-visual{z-index:1}.hero-fallback{z-index:1;overflow:hidden;background:#315f4b}.hero-visual-shade{z-index:2;background:rgba(18,56,43,.32)}.hero-fallback::before{position:absolute;top:18rpx;right:14rpx;width:122rpx;height:190rpx;border:1rpx solid rgba(245,221,170,.48);border-radius:16rpx;content:"";transform:rotate(10deg)}.artifact-card{position:absolute;z-index:1;top:34rpx;right:30rpx;display:flex;width:104rpx;height:170rpx;align-items:center;justify-content:center;flex-direction:column;border:1rpx solid rgba(245,221,170,.72);border-radius:16rpx;background:#d3a65e;color:#244b3c;transform:rotate(9deg)}.artifact-card>text{font-family:"Songti SC","STSong",serif;font-size:58rpx;font-weight:700;line-height:1}.artifact-card>view{width:46rpx;height:3rpx;margin-top:12rpx;border-radius:3rpx;background:rgba(38,77,62,.58)}.artifact-card>view:last-child{width:28rpx;margin-top:7rpx}.hero-copy{position:relative;z-index:3;display:flex;width:65%;min-width:0;flex-direction:column;padding:30rpx 0 0 24rpx;box-sizing:border-box}.hero-kicker{color:#c9d8cd;font-size:18rpx;font-weight:650}.hero-title{margin-top:12rpx;color:#fffdf8;font-family:"Songti SC","STSong",serif;font-size:38rpx;font-weight:700;line-height:1.2;white-space:nowrap}.hero-description{margin-top:10rpx;color:#d7e2d9;font-size:19rpx;line-height:1.5;white-space:nowrap}.hero-link{display:flex;align-items:center;gap:6rpx;width:max-content;margin-top:15rpx;padding:7rpx 0;border-bottom:1rpx solid rgba(255,255,255,.45);color:#f6efdf;font-size:20rpx;font-weight:700}.hero-link text:last-child{font-size:28rpx;font-weight:400;line-height:1}.hero-caption{position:absolute;z-index:4;right:14rpx;bottom:12rpx;display:flex;align-items:center;gap:6rpx;color:#fffdf8;font-size:15rpx;font-weight:650;white-space:nowrap}.ai-dot{width:8rpx;height:8rpx;border-radius:50%;background:#d2a75d}
.hero-swiper{height:244rpx;border-radius:16rpx;overflow:hidden}.quiz-hero{background:linear-gradient(120deg,#163e31,#2f7a63 60%,#3d9b7a)}
.path-heading{margin-top:34rpx}.creation-entry{box-sizing:border-box;border:1rpx solid #dfe4df;border-radius:16rpx;background:#fff;box-shadow:0 5rpx 14rpx rgba(33,56,46,.03)}.primary-entry{display:flex;min-height:176rpx;align-items:center;gap:20rpx;padding:24rpx;background:#f2f7f2;border-color:#d0dfd3}.entry-icon{display:grid;place-items:center;flex:none;border-radius:16rpx;font-family:"Songti SC","STSong",serif}.entry-icon text{line-height:1}.conversation-icon{width:80rpx;height:80rpx;background:#315f4b;color:#f4f7f2;font-size:48rpx}.entry-copy{display:flex;min-width:0;flex:1;flex-direction:column}.entry-copy text:first-child{overflow:hidden;color:#293f35;font-size:30rpx;font-weight:750;text-overflow:ellipsis;white-space:nowrap}.entry-copy text:last-child{overflow:hidden;margin-top:8rpx;color:#7d8a82;font-size:20rpx;text-overflow:ellipsis;white-space:nowrap}.entry-arrow{display:grid;place-items:center;flex:none;border-radius:50%}.primary-arrow{width:60rpx;height:60rpx;background:#dfece1;color:#315f4b;font-size:38rpx;line-height:1}.secondary-entry-grid{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:16rpx;margin-top:16rpx}.secondary-entry{position:relative;display:flex;min-width:0;height:188rpx;flex-direction:column;justify-content:space-between;padding:20rpx}.secondary-entry .entry-icon{width:56rpx;height:56rpx;border-radius:14rpx;background:#edf3ee;color:#47745d;font-size:30rpx}.secondary-entry .entry-copy{margin-top:12rpx}.secondary-entry .entry-copy text:first-child{font-size:24rpx}.secondary-entry .entry-copy text:last-child{margin-top:6rpx;font-size:18rpx}.works-entry{background:#fffdf9}.works-entry .works-icon{background:#f3eee2;color:#806b46}.secondary-arrow{position:absolute;right:18rpx;bottom:15rpx;color:#75867c;font-size:32rpx;line-height:1}
.management-heading{margin-top:34rpx}.workspace-entry{display:flex;align-items:center;gap:16rpx;min-height:164rpx;padding:20rpx;border:1rpx solid #dfe4df;border-radius:16rpx;background:#fff;box-shadow:0 5rpx 14rpx rgba(33,56,46,.03)}.workspace-icon{display:grid;place-items:center;width:68rpx;height:68rpx;align-self:flex-start;flex:none;border-radius:16rpx;background:#edf1ec;color:#587263;font-size:32rpx}.workspace-copy{display:flex;min-width:0;flex:1;align-self:stretch;flex-direction:column}.workspace-copy>text:first-child{color:#31493d;font-size:25rpx;font-weight:750}.workspace-copy>text:nth-child(2){overflow:hidden;margin-top:7rpx;color:#89948d;font-size:18rpx;text-overflow:ellipsis;white-space:nowrap}.workspace-stats{display:flex;align-items:center;gap:8rpx;margin-top:auto}.workspace-stats text{padding:5rpx 8rpx;border-radius:8rpx;background:#f0f4f0;color:#61756a;font-size:16rpx}.workspace-arrow{align-self:center;color:#73827a;font-size:36rpx}
.bottom-nav{position:fixed;z-index:10;right:0;bottom:0;left:0;display:grid;grid-template-columns:repeat(4,1fr);height:116rpx;padding:12rpx 20rpx calc(12rpx + env(safe-area-inset-bottom));box-sizing:content-box;border-top:1rpx solid #dfe4df;background:rgba(250,251,248,.97)}.nav-item{display:flex;align-items:center;justify-content:center;min-width:0;flex-direction:column;gap:6rpx;color:#8b958f;font-size:17rpx}.nav-icon{font-size:30rpx;line-height:1}.nav-item.active{color:#315f4b;font-weight:750}.create-icon{display:grid;place-items:center;width:76rpx;height:76rpx;margin-top:-36rpx;border:4rpx solid #f7f7f3;border-radius:50%;background:#264d3e;color:#fffdf8;font-size:42rpx;font-weight:400;line-height:1;box-shadow:0 10rpx 20rpx rgba(33,68,52,.2)}.create-nav{color:#365849;font-weight:700}
.history-section{margin-top:28rpx}.history-heading{margin:0 0 14rpx}.new-conversation{display:flex;align-items:center;gap:4rpx;padding:8rpx 12rpx;border:1rpx solid #cbdccf;border-radius:10rpx;background:#f0f7f1;color:#47715a;font-size:17rpx;font-weight:700}.new-conversation text:first-child{font-size:24rpx;line-height:1}.conversation-history-list{display:flex;flex-direction:column;gap:9rpx}.conversation-history-item,.history-empty{display:flex;align-items:center;gap:13rpx;min-height:86rpx;padding:13rpx 14rpx;box-sizing:border-box;border:1rpx solid #e0e7e1;border-radius:14rpx;background:#fff;box-shadow:0 4rpx 12rpx rgba(33,56,46,.025)}.conversation-history-item:active,.history-empty:active{background:#f1f7f1}.history-mark,.history-empty-mark{display:grid;place-items:center;flex:none;width:48rpx;height:48rpx;border-radius:13rpx;background:#edf4ee;color:#527963;font-family:"Songti SC","STSong",serif;font-size:23rpx;font-weight:800}.history-copy{display:flex;min-width:0;flex:1;flex-direction:column;gap:7rpx}.history-title-row{display:flex;align-items:baseline;justify-content:space-between;gap:10rpx;min-width:0}.history-title-row text:first-child{overflow:hidden;color:#344b3f;font-size:20rpx;font-weight:750;text-overflow:ellipsis;white-space:nowrap}.history-title-row text:last-child{flex:none;color:#9aa59e;font-size:14rpx}.history-detail{overflow:hidden;color:#819088;font-size:15rpx;text-overflow:ellipsis;white-space:nowrap}.history-arrow{flex:none;color:#84948b;font-size:30rpx;line-height:1}.history-empty{border-style:dashed;background:#fbfcfa}.history-empty-mark{background:#f5f7f3;color:#769081;font-family:inherit;font-size:27rpx}.history-empty view{display:flex;min-width:0;flex:1;flex-direction:column;gap:5rpx}.history-empty view text:first-child{color:#52695b;font-size:18rpx;font-weight:750}.history-empty view text:last-child{overflow:hidden;color:#9aa59e;font-size:14rpx;text-overflow:ellipsis;white-space:nowrap}
.history-item-actions{display:flex;align-items:center;gap:9rpx;flex:none}.history-delete{display:flex;align-items:center;justify-content:center;min-width:64rpx;height:46rpx;padding:0 7rpx;border:1rpx solid #efd8d0;border-radius:9rpx;background:#fff8f5;color:#b45f4a;font-size:14rpx}.history-delete:active{background:#fbe9e3}.history-delete.loading{opacity:.6}
</style>

<style scoped lang="scss">
.page{background:#fff;color:#202d29}.topbar{height:calc(118rpx + env(safe-area-inset-top));padding:calc(57rpx + env(safe-area-inset-top)) 32rpx 12rpx;background:#fff}.brand-seal{width:56rpx;height:56rpx;border-radius:16rpx}.brand-copy{display:none}.top-actions{gap:17rpx}.credit-chip{padding:10rpx 16rpx;border:0;border-radius:30rpx;background:#101615;color:#fff;font-size:20rpx}.credit-chip text:last-child{color:#fff;font-size:23rpx}.notice-entry{position:relative;display:grid;place-items:center;width:58rpx;height:58rpx;border:2rpx solid #0bc6a5;border-radius:50%;color:#08b99a;font-size:27rpx}.notice-count{position:absolute;right:-7rpx;top:-9rpx;display:grid;place-items:center;width:30rpx;height:30rpx;border-radius:50%;background:#ff5861;color:#fff;font-size:17rpx}.profile-entry{width:58rpx;height:58rpx;border:1rpx solid #dedede;border-radius:50%;background:#fff;color:#333;font-size:24rpx}.page-scroll{height:calc(100vh - 118rpx - env(safe-area-inset-top))}.content{padding:10rpx 32rpx calc(160rpx + env(safe-area-inset-bottom))}.hero{height:300rpx;border-radius:23rpx;background:linear-gradient(110deg,#eef7ff,#f4f7fb 58%,#fff0e4)}.hero-swiper{height:300rpx;border-radius:23rpx}.hero-gift{position:absolute;z-index:1;right:0;top:0;width:53%;height:100%}.hero-copy{padding:52rpx 0 0 27rpx}.hero-kicker{order:2;margin-top:24rpx;color:#172c43;font-size:19rpx}.hero-title{order:1;font-size:49rpx;color:#143259}.hero-description{order:3;color:#506278;font-size:22rpx}.hero-link{order:4;margin-top:17rpx;border:0;color:#1e6bd6;font-size:20rpx}.path-heading{margin-top:39rpx}.section-head>view text:first-child{font-family:"PingFang SC",sans-serif;color:#1f2523;font-size:31rpx}.history-link{color:#888;font-size:19rpx}.primary-entry{min-height:250rpx;padding:28rpx 28rpx;border:0;border-radius:24rpx;background:#e0f9f8;box-shadow:0 9rpx 25rpx rgba(66,94,87,.08)}.primary-entry .entry-copy>text:first-child{color:#252525;font-size:30rpx;font-weight:800}.primary-entry .entry-copy>text:first-child span{color:#256ee3}.prompt-input{display:flex;align-items:center;gap:14rpx;margin-top:24rpx}.prompt-box{display:flex;align-items:center;flex:1;min-width:0;height:60rpx;padding:0 22rpx;border-radius:30rpx;background:#fff;box-shadow:inset 0 0 0 2rpx #d5f2ee}.prompt-placeholder{flex:1;overflow:hidden;color:#9aa6a2;font-size:23rpx;text-overflow:ellipsis;white-space:nowrap}.prompt-plus,.prompt-send{display:block;width:56rpx;height:56rpx;flex:none}.chips{width:calc(100% + 12rpx);margin-top:22rpx;white-space:nowrap}.chip{display:inline-flex;align-items:center;flex:none;margin-right:16rpx;padding:10rpx 20rpx;border:1rpx solid #e4e9e9;border-radius:30rpx;background:#fff;vertical-align:bottom}.chip-dot{width:14rpx;height:14rpx;border-radius:50%;background:#61d0af;flex:none}.chip-label{margin-left:10rpx;color:#333;font-size:20rpx;line-height:1.4}.secondary-entry-grid{gap:17rpx;margin-top:18rpx}.secondary-entry{position:relative;overflow:hidden;height:188rpx;border:0;border-radius:23rpx;padding:23rpx;background:#f7f7f7;box-shadow:none}.secondary-art{position:absolute;right:0;top:0;width:54%;height:48%;border-radius:0 23rpx 0 0}.product-entry{background:linear-gradient(180deg,#fff0dd,#f4f4f4)}.works-entry{background:linear-gradient(180deg,#dffaf4,#f4f4f4)}.secondary-entry .entry-copy{position:relative;z-index:2;margin-top:auto}.secondary-entry .entry-copy text:first-child{color:#efa441;font-size:27rpx}.works-entry .entry-copy text:first-child{color:#05aa96}.secondary-entry .entry-copy text:last-child{color:#555;font-size:18rpx}.secondary-entry .entry-copy text:nth-child(3){margin-top:5rpx;color:#888;font-size:17rpx}.secondary-arrow{display:none}.campaign-heading{margin-top:39rpx}.campaign-heading>text{color:#888;font-size:19rpx}.home-campaign{display:flex;align-items:center;gap:17rpx;margin-bottom:15rpx;padding:0;border-left:8rpx solid #07bfa0;border-radius:21rpx;background:#fff;box-shadow:0 8rpx 22rpx rgba(14,160,129,.1);overflow:hidden}.home-campaign-art{width:135rpx;height:135rpx;flex:none;border-radius:17rpx}.home-campaign-copy{display:flex;min-width:0;flex:1;flex-direction:column;gap:8rpx}.home-campaign-copy text:first-child{overflow:hidden;color:#2a332f;font-size:23rpx;font-weight:800;text-overflow:ellipsis;white-space:nowrap}.home-campaign-copy text:nth-child(2),.home-campaign-copy text:nth-child(3){color:#999;font-size:17rpx}.home-campaign-points{margin-right:12rpx;padding:8rpx 12rpx;border-radius:30rpx;background:#07bea0;color:#fff;font-size:19rpx;font-weight:800}.inspiration-head{display:flex;align-items:center;justify-content:space-between;margin:31rpx 0 16rpx;color:#222;font-size:29rpx;font-weight:800}.inspiration-head text:last-child{color:#888;font-size:19rpx;font-weight:400}.inspiration-scroll{width:calc(100% + 12rpx);margin-left:-6rpx;white-space:nowrap}.inspiration-card{display:inline-flex;overflow:hidden;width:185rpx;height:225rpx;margin:0 7rpx;border-radius:17rpx;background:#f6f6f6;vertical-align:top;flex-direction:column}.inspiration-card image,.inspiration-placeholder{display:block;width:100%;height:225rpx;background:#e9ecea}.inspiration-placeholder{display:grid;place-items:center;color:#9aac9f;font-size:25rpx}.inspiration-card>text{padding:9rpx 10rpx;color:#fff;font-size:18rpx;background:rgba(28,28,28,.55);transform:translateY(-38rpx)}.bottom-nav{right:28rpx;bottom:20rpx;left:28rpx;grid-template-columns:repeat(3,1fr);height:84rpx;padding:10rpx 12rpx;border:0;border-radius:40rpx;background:linear-gradient(90deg,#12d8bd,#00b9a6);box-shadow:0 12rpx 28rpx rgba(0,161,141,.24)}.nav-item{color:#dffff8;font-size:18rpx}.nav-icon{font-size:30rpx}.nav-item.active{color:#fff;background:none}.create-nav{display:none}
</style>

<style scoped lang="scss">
.brand-seal{display:block;border-radius:0;background:transparent}
</style>

<style scoped lang="scss">
.secondary-entry {
  display: block;
  height: auto;
  overflow: hidden;
  padding: 0;
  border: 0;
  border-radius: 23rpx;
  background: transparent;
}

.secondary-entry-art {
  display: block;
  width: 100%;
}

@media screen and (max-width: 360px) {
  .secondary-entry-grid {
    gap: 12rpx;
  }
}

.home-campaign {
  min-height: 150rpx;
  align-items: center;
  gap: 12rpx;
  padding: 10rpx;
  box-sizing: border-box;
  border-left: 0;
}

.home-campaign-art-frame {
  position: relative;
  display: flex;
  flex: 0 0 130rpx;
  width: 130rpx;
  height: 130rpx;
  overflow: hidden;
  border-radius: 15rpx;
  background: transparent;
}

.home-campaign-art {
  position: absolute;
  top: 0;
  right: 0;
  bottom: 0;
  left: 0;
  display: block;
  width: 100%;
  height: 100%;
  border-radius: 0;
  left: -16%;
  width: 116%;
}

.home-campaign-copy {
  flex: 1 1 0;
  min-width: 0;
  overflow: hidden;
}

.home-campaign-copy text {
  display: block;
  overflow: hidden;
  max-width: 100%;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.home-campaign-points {
  flex: 0 0 auto;
  margin: 0;
}

@media screen and (max-width: 360px) {
  .home-campaign-art-frame {
    flex-basis: 108rpx;
    width: 108rpx;
    height: 108rpx;
  }

  .home-campaign-copy text:first-child {
    font-size: 20rpx;
  }

  .home-campaign-points {
    padding: 6rpx 8rpx;
    font-size: 16rpx;
  }
}
</style>

<style scoped lang="scss">
.hero-gift {
  right: 0;
  width: 53%;
  height: 100%;
}

.creation-title {
  display: flex;
  min-width: 0;
  align-items: center;
  color: #252525;
  font-size: 29rpx;
  font-weight: 800;
  line-height: 1.4;
  white-space: nowrap;
}

.creation-title text:nth-child(2) {
  color: #61d0af;
}

.prompt-input .prompt-placeholder {
  min-width: 0;
  flex: 1;
  overflow: hidden;
  color: #9299a1;
  text-overflow: ellipsis;
  white-space: nowrap;
}

/* 入口卡片：左侧"产品智造"放大到与右侧"渠道合作"字号一致（右侧保持原图烘焙文字不动） */
.product-entry {
  position: relative;
}

.entry-title-cover {
  position: absolute;
  z-index: 2;
}

/* 盖住左侧原图烘焙的小标题（bbox x 5.4~32.6%, y 8.2~16.1%） */
.product-entry .entry-title-cover {
  top: 7.5%;
  left: 5%;
  width: 28.5%;
  height: 9%;
  background: #ff7d46;
}

.entry-title {
  position: absolute;
  z-index: 3;
  font-size: 43rpx;
  font-weight: 800;
  line-height: 1;
  white-space: nowrap;
}

/* 左侧新标题：对齐右侧「渠道合作」标题顶部（右卡标题在原图约19%处），黄色，字号与右侧一致 */
.product-entry .entry-title {
  top: 19%;
  left: 5.5%;
  color: #ffd358;
}
</style>

<style scoped lang="scss">
.banner-img {
  display: block;
  width: 100%;
  height: 380rpx;
  border-radius: 23rpx;
}
.banner-video {
  display: block;
  width: 100%;
  height: 380rpx;
  border-radius: 23rpx;
}
.video-overlay {
  position: fixed;
  top: 0;
  right: 0;
  bottom: 0;
  left: 0;
  z-index: 1500;
  display: flex;
  align-items: center;
  justify-content: center;
  background: rgba(0, 0, 0, 0.65);
}
.overlay-video {
  width: 100%;
  height: 70vh;
  background: #000;
}
.video-close {
  position: absolute;
  top: calc(30rpx + env(safe-area-inset-top));
  right: 34rpx;
  display: flex;
  align-items: center;
  justify-content: center;
  width: 64rpx;
  height: 64rpx;
  border-radius: 50%;
  background: rgba(0, 0, 0, 0.5);
  color: #fff;
  font-size: 34rpx;
}
.hero-swiper {
  height: 380rpx;
}
.hero.video-hero {
  height: 380rpx;
  border-radius: 23rpx;
}
.popup-image {
  display: block;
  width: 520rpx;
  max-width: 84vw;
}
.credit-icon{display:block;width:24rpx;height:24rpx;flex:none}
.notice-icon{display:block;width:38rpx;height:38rpx}
.nav-icon{display:block;width:36rpx;height:60rpx}
</style>
