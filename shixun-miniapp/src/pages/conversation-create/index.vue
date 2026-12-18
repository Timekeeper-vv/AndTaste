<template>
  <view class="page chat-experience">
    <view class="workshop-nav">
      <view class="workshop-nav-button back-button" aria-label="返回" @tap="leaveWorkshop">‹</view>
      <text class="workshop-nav-title">创意工坊</text>
      <view class="workshop-nav-actions">
        <view class="history-button" aria-label="历史对话" @tap="openConversationHistory"><text>◷</text><text>历史对话</text></view>
        <view class="workshop-action-button" aria-label="更多操作" @tap="openWorkspaceMenu">操作</view>
      </view>
    </view>
    <view v-if="projectId" class="step-timeline-wrap">
      <view class="step-timeline">
        <view
          v-for="step in STEP_ORDER"
          :key="step"
          class="step-node"
          :class="{ current: currentStepForPhase() === step, done: stepDone(step), expanded: expandedStep === step }"
          @tap="jumpToStep(step)"
        >
          <text class="step-mark">{{ stepMark(step) }}</text>
          <view class="step-node-text">
            <text class="step-label">{{ STEP_LABELS[step] }}</text>
            <text v-if="stepVersionCount(step) > 1" class="step-count" @tap.stop="toggleStepVersions(step)">{{ stepVersionCount(step) }} 版 ›</text>
          </view>
          <text class="step-redo" aria-label="重新生成" @tap.stop="redoStep(step)">↻</text>
        </view>
      </view>
      <view v-if="expandedStep" class="step-version-panel">
        <view class="step-version-head">
          <text>{{ STEP_LABELS[expandedStep] }} · 历史版本（点击缩略图切回查看）</text>
          <text class="step-version-close" @tap="expandedStep = null">收起</text>
        </view>
        <scroll-view scroll-x class="step-version-list" :show-scrollbar="false">
          <view
            v-for="v in stepVersions(expandedStep)"
            :key="v.id"
            class="step-version-item"
            :class="{ current: isCurrentVersion(v) }"
            @tap="switchVersion(expandedStep, v)"
          >
            <image v-if="versionThumb(v)" :src="versionThumb(v)" mode="aspectFill" class="step-version-thumb" />
            <view v-else class="step-version-thumb step-version-thumb-empty"><text>{{ stepMark(expandedStep) }}</text></view>
            <text class="step-version-no">V{{ v.versionNumber }}</text>
            <text v-if="isCurrentVersion(v)" class="step-version-current">当前</text>
          </view>
        </scroll-view>
      </view>
    </view>
    <view v-if="multiViewRedoBase" class="multiview-retry-banner">
      <text class="multiview-retry-text">原图已重新生成，三视图尚未完成</text>
      <text class="multiview-retry-btn" @tap="retryMultiViewOnly">重试三视图（不重跑原图）</text>
    </view>
    <scroll-view class="chat" :class="{ 'chat-with-quick-replies': chatQuickReplies.length > 0 }" scroll-y :scroll-into-view="scrollIntoView" scroll-with-animation>
      <view class="workspace-intro">
        <view class="workspace-intro-top"><view class="online-mark"><view class="online-dot" /><text>AI 工作台</text></view><text class="workspace-ref">{{ projectId ? `项目 ${projectId}` : '新项目' }}</text></view>
        <text class="workspace-title">把灵感说出来，剩下的交给我</text>
        <text class="workspace-subtitle">我会帮你整理产品方向、生成视觉，并继续推进生产模拟图、3D 和打样。</text>
        <view v-if="selectedProduct || material" class="brief-strip">
          <view v-if="selectedProduct" class="brief-chip"><text>产品</text><text>{{ selectedProduct.name }}</text></view>
          <view v-if="material" class="brief-chip"><text>材质</text><text>{{ material }}</text></view>
          <view v-if="productSize" class="brief-chip"><text>尺寸</text><text>{{ productSize }}</text></view>
          <view v-if="mode" class="brief-chip muted"><text>{{ mode === 'image' ? '参考图' : '文字灵感' }}</text></view>
        </view>
        <view v-if="campaignContext" class="campaign-strip">
          <view><text>优先征集</text><text>{{ campaignContext.title }}</text><text>面向 {{ campaignContext.targetName }} · {{ campaignContext.collectionStyle }}</text></view>
          <text>通过 +{{ campaignContext.rewardAmount }} 积分</text>
        </view>
      </view>

      <AiGeneratedNotice class="ai-disclosure" compact description="对话建议、提示词和后续生成的图片、生产模拟图、3D 原型均可能由人工智能生成，仅供创作参考，商业使用前请人工复核。" />

      <view v-for="item in messages" :id="`message-${item.id}`" :key="item.id" class="message-row" :class="item.role">
        <image v-if="item.role === 'assistant'" class="message-avatar assistant-avatar" src="/static/ui-design/brand-logo.png" mode="scaleToFill" />
        <view class="message-content">
          <view class="message-meta"><text>{{ item.role === 'assistant' ? '之间智造' : userDisplayName }}</text><text v-if="item.role === 'assistant'">AI 助手</text></view>
          <view class="bubble" :class="{ 'image-bubble': item.imageUrl || item.imageAssetId }">
            <image
              v-if="item.imageUrl"
              class="message-image"
              :src="item.imageUrl"
              mode="aspectFit"
              @tap="previewMessageImage(item)"
            />
            <view v-else-if="item.imageAssetId" class="message-image-loading" @tap="previewMessageImage(item)">
              <text>图片加载中</text>
            </view>
            <!-- selectable uses WeChat's native text-selection menu, which
                 remains available even when the JS clipboard scope is not
                 declared in the mini-program privacy guide. -->
            <text v-if="item.text" class="message-text" selectable>{{ item.text }}</text>
            <view v-if="item.text && !item.imageUrl && !item.imageAssetId" class="message-actions">
              <text class="message-copy" aria-label="复制这段文字" @tap.stop="copyMessageText(item)">复制</text>
            </view>
            <view v-if="item.imageUrl || item.imageAssetId" class="message-image-footer">
              <text :class="{ failed: item.imageState === 'failed' }">{{ item.imageState === 'uploading' ? '正在上传灵感图片…' : item.imageState === 'failed' ? '上传失败，请重新选择' : '已上传灵感图片 · 点击查看大图' }}</text>
              <text v-if="item.role === 'user'" class="message-image-reselect" @tap.stop="pickInspirationImage">重新选择</text>
            </view>
          </view>
        </view>
        <image v-if="item.role === 'user'" class="message-avatar user-avatar" src="/static/ui-design/brand-logo.png" mode="scaleToFill" />
      </view>

      <view v-if="chatThinking" id="chat-thinking" class="thinking-row" aria-label="之间正在思考">
        <image class="message-avatar assistant-avatar thinking-avatar" src="/static/ui-design/brand-logo.png" mode="scaleToFill" />
        <view class="thinking-content">
          <view class="thinking-bubble">
            <view class="thinking-title-row"><text class="thinking-title">之间正在思考</text><view class="thinking-dots" aria-hidden="true"><view class="thinking-dot" /><view class="thinking-dot" /><view class="thinking-dot" /></view></view>
            <text class="thinking-detail">{{ thinkingLabel }}</text>
          </view>
        </view>
      </view>

      <view v-if="historyCards.length" class="result-history">
        <view class="result-history-head"><text>历史记录</text><text>每一版都保留在聊天里，可随时查看</text></view>
        <view v-for="item in historyCards" :key="item.key" class="history-card history-card-full">
          <view class="history-card-meta">
            <text class="history-step">{{ item.label }}</text>
            <text class="history-switch" @tap="revertToHistory(item)">{{ item.version ? '切回此版本' : '回到此效果图' }}</text>
          </view>
          <image v-if="item.url" class="history-image" :src="item.url" mode="widthFix" @tap="previewHistoryUrl(item.url)" />
          <view v-else class="history-image history-image-empty"><text>{{ stepMark(item.step) }}</text><text>预览加载中</text></view>
        </view>
      </view>

      <view v-if="generatedAssetId" id="result-output" class="output-surface">
        <view class="output-header"><view><text class="surface-kicker">生成结果</text><text class="surface-title">已为你创作完成一张产品图</text></view><view class="output-status"><view class="status-check">✓</view><text>已保存</text></view></view>
        <view class="visual-frame"><image v-if="previewUrl" class="result-image" :src="previewUrl" mode="aspectFit" @tap="previewImage" /><view v-else class="result-placeholder"><text>{{ selectedProduct?.mark || '作' }}</text><text>作品已保存到作品库</text></view><view class="visual-badge">AI 生成</view></view>
        <view class="output-info"><view><text>{{ selectedProduct?.name || '文创产品' }}</text><text>{{ material || '材质待定' }} · {{ productSize || '尺寸待定' }} · {{ mode === 'image' ? '参考图改造' : '文字生图' }}</text></view><text class="output-open" @tap="previewImage">查看大图 ›</text></view>
        <view v-if="replacementImagePending" class="refinement-panel replacement-panel"><view class="refinement-heading"><view><text class="surface-kicker">NEW REFERENCE IMAGE</text><text>补充这次生成要求</text></view><text class="refinement-close" @tap="cancelReplacementImage">×</text></view><text class="replacement-help">新参考图已上传，产品方向保持不变。请补充你希望这次生成重点保留、调整或避免的内容。</text><textarea v-model="replacementPrompt" maxlength="800" auto-height class="text-input refinement-input" placeholder="例如：保留新图主体和配色，转成当前产品的量产外观，背景简洁，不要文字。" /><view class="input-foot"><text>{{ replacementPrompt.length }}/800</text><button class="dark-button" :disabled="!replacementPrompt.trim() || busy" :loading="busy" @tap="generateReplacementImage">根据新参考图生成</button></view></view>
        <view v-else-if="refiningImage" class="refinement-panel"><view class="refinement-heading"><view><text class="surface-kicker">REFINE THIS IMAGE</text><text>告诉我哪里不满意</text></view><text class="refinement-close" @tap="cancelRefinement">×</text></view><textarea v-model="refinementNote" maxlength="500" auto-height class="text-input refinement-input" placeholder="例如：保留主体和构图，把边缘改得更简洁，去掉文字。" /><view class="input-foot"><text>{{ refinementNote.length }}/500</text><button class="dark-button" :disabled="!refinementNote.trim() || busy" :loading="busy" @tap="regenerateWithRefinement">基于当前图重新生成</button></view></view>
        <view v-else class="result-tool-row">
          <view class="result-tool" @tap="redoStep('image')"><view class="result-tool-icon">↻</view><text>重新生成</text></view>
          <view class="result-tool" @tap="startRefinement"><view class="result-tool-icon">□</view><text>重新编辑</text></view>
          <view class="result-tool primary" @tap="generateMultiView"><view class="result-tool-icon">▥</view><text>三视图</text></view>
          <view class="result-tool" @tap="generateModelGuarded"><view class="result-tool-icon tool-3d">3D</view><text>3D</text></view>
          <view class="result-tool" @tap="submitCurrentForReview"><view class="result-tool-icon">✓</view><text>提交审核</text></view>
        </view>
        <view v-if="previousImage" class="result-revert" @tap="revertToPreviousImage"><text>‹ 回到上一效果图</text></view>
      </view>

      <view v-if="multiviewBundleId || multiviewImages.length" id="multiview-output" class="output-surface">
        <view class="output-header"><view><text class="surface-kicker">PRODUCTION SIMULATION</text><text class="surface-title">生产模拟图已完成</text></view><view class="output-status"><view class="status-check">✓</view><text>已保存</text></view></view>
        <text class="surface-note">一张横向图包含正面、侧面和背面，三个面板保持同一产品比例和基线；系统同时保存三张视角切片用于 3D 建模和审核。</text>
        <view v-if="simulationImageUrl" class="simulation-frame" @tap="previewSimulationImage"><image :src="simulationImageUrl" mode="aspectFit" /><view class="visual-badge">生产模拟图</view></view>
        <view v-else class="simulation-placeholder"><text>生产模拟图已保存</text><text>完整预览加载中，可先查看下方视角切片</text></view>
        <view class="view-grid-heading"><text>视角切片</text><text>用于建模与审核</text></view>
        <view class="view-grid"><view v-for="item in multiviewImages" :key="item.assetId" class="view-card" @tap="previewMultiViewImage(item)"><image v-if="imageUrl(item)" :src="imageUrl(item)" mode="aspectFit" /><view v-else class="view-placeholder"><text>{{ item.label }}</text><text>已保存</text></view><view class="view-label"><text>{{ item.label }}</text><text>查看大图 ›</text></view></view></view>
        <view class="bundle-review-state" :class="`bundle-${multiviewBundleStatus || 'draft'}`">
          <view><text class="bundle-review-label">作品包状态</text><text class="bundle-review-title">{{ multiviewBundleStatusText }}</text></view>
          <text v-if="multiviewBundleNo" class="bundle-review-no">{{ multiviewBundleNo }}</text>
        </view>
        <text v-if="multiviewBundleStatus === 'rejected' && multiviewBundleComment" class="bundle-review-comment">未通过原因：{{ multiviewBundleComment }}</text>
        <button v-if="canSubmitMultiViewReview" class="dark-button full-button" :loading="multiviewBundleSubmitting" @tap="submitMultiViewReview">提交生产模拟图审核 <text>›</text></button>
        <button v-else-if="multiviewBundleStatus === 'review'" class="outline-button full-button" disabled>审核中，请等待平台反馈</button>
        <button v-if="multiviewBundleStatus === 'approved'" class="dark-button full-button" @tap="applyMultiViewProduction">申请打样 <text>›</text></button>
        <button class="outline-button full-button" :loading="busy" @tap="generateModelGuarded">继续生成 3D（用原图）</button>
        <view class="result-tool-row">
          <view class="result-tool" @tap="redoStep('multiview')"><view class="result-tool-icon">↻</view><text>重新生成三视图</text></view>
          <view class="result-tool" @tap="goPreviousStep"><view class="result-tool-icon">□</view><text>回到产品图</text></view>
        </view>
      </view>

      <view v-if="modelTask" id="model-output" class="output-surface">
        <view class="output-header"><view><text class="surface-kicker">3D PROTOTYPE</text><text class="surface-title">{{ modelTaskTitle }}</text></view><view class="model-state" :class="{ done: isModelTaskSucceeded, failed: isModelTaskFailed }">{{ isModelTaskSucceeded ? '完成' : isModelTaskFailed ? '失败' : '处理中' }}</view></view>
        <view class="model-summary"><view class="model-mark">3D</view><view><text>{{ modelTaskDescription }}</text><text>{{ modelTaskDetail }}</text></view></view>
        <view v-if="modelTask" class="model-progress"><view class="progress-row"><text>建模进度</text><text>{{ normalizedModelProgress }}%</text></view><view class="model-progress-track"><view class="model-progress-value" :style="{ width: `${normalizedModelProgress}%` }" /></view></view>
        <text v-if="modelTask?.errorMessage" class="model-error">{{ modelTask.errorMessage }}</text>
        <button v-if="modelTask && !isModelTaskTerminal" class="outline-button full-button" :loading="modelRefreshing" @tap="refreshModelTask">刷新进度</button>
        <button v-if="isModelTaskFailed" class="dark-button full-button" :loading="busy" @tap="generateModelGuarded">重新提交 3D 建模</button>
        <button class="dark-button full-button" @tap="goWorks">{{ isModelTaskSucceeded ? '查看已完成的 3D 作品' : '查看我的作品' }}</button>
        <button v-if="isModelTaskSucceeded" class="outline-button full-button" @tap="openCommercial">申请打样 / 商品化</button>
      </view>

      <view
        class="chat-bottom-spacer"
        :class="{
          'has-quick-replies': chatQuickReplies.length > 0,
          'has-replacement-panel': replacementImagePending,
        }"
        aria-hidden="true"
      />
      <view id="bottom-anchor" class="bottom-anchor" />
    </scroll-view>

    <view v-if="busy" class="loading-bar"><view class="loading-spinner" aria-hidden="true" /><view><text class="loading-title">之间正在处理</text><text>{{ busyMessage }}</text></view></view>

    <view class="composer-dock">
      <view class="composer-context"><view class="context-live" /><text>{{ chatStageLabel }}</text><text v-if="selectedProduct" class="context-product">· {{ selectedProduct.name }}</text><text v-if="chatSending" class="context-working">处理中</text></view>
      <scroll-view v-if="chatQuickReplies.length" scroll-x class="quick-reply-list" :show-scrollbar="false"><view class="quick-reply-track"><view v-for="item in chatQuickReplies" :key="`${item.type}-${item.value}-${item.label}`" class="quick-reply" :class="{ confirm: item.type === 'confirm_generate', secondary: item.type === 'add_detail' || item.type === 'replace_image', disabled: busy || chatSending || quickReplySubmitting }" :aria-label="item.label" @tap="handleQuickReply(item)"><text class="quick-reply-mark">{{ quickReplyMark(item.type) }}</text><text>{{ item.label }}</text></view></view></scroll-view>
      <scroll-view v-else scroll-x class="quick-reply-list category-suggestion-list" :show-scrollbar="false"><view class="quick-reply-track"><view v-for="item in workshopSuggestions" :key="item" class="quick-reply category-suggestion" :class="{ disabled: chatInputLocked || busy || chatSending }" @tap="sendWorkshopSuggestion(item)"><view class="suggestion-dot" /><text>{{ item }}</text></view></view></scroll-view>
      <view class="chat-input-row"><button class="chat-upload-button" :disabled="chatInputLocked || busy || chatSending || quickReplySubmitting" aria-label="上传灵感图片" @tap="pickInspirationImage">＋</button><textarea v-model="chatInput" class="chat-input" :class="{ 'input-locked': chatInputLocked }" :disabled="chatInputLocked" maxlength="1200" confirm-type="send" :auto-height="false" :show-confirm-bar="false" :placeholder="chatInputPlaceholder" @confirm="submitChatInput" /><button class="chat-send-button" :class="{ ready: chatInput.trim() && !chatInputLocked }" :disabled="chatInputLocked || !chatInput.trim() || busy || chatSending || quickReplySubmitting" aria-label="发送" @tap="submitChatInput">↑</button></view>
      <view class="composer-footer"><text>AI 生成内容 · 请在商业使用前人工复核</text><text>{{ chatInput.length }}/1200</text></view>
    </view>

    <view v-if="policyDialog" class="policy-mask" @tap="resolvePolicyDialog(false)">
      <view class="policy-dialog" @tap.stop>
        <text class="policy-dialog-title">{{ policyDialogTitle }}</text>
        <scroll-view class="policy-dialog-copy" scroll-y><text>{{ activePolicy.content }}</text></scroll-view>
        <view class="policy-dialog-actions"><button class="policy-cancel" @tap="resolvePolicyDialog(false)">{{ policyCancelText }}</button><button class="policy-confirm" @tap="resolvePolicyDialog(true)">{{ policyConfirmText }}</button></view>
      </view>
    </view>

    <view v-if="historyVisible" class="history-mask" @tap="closeConversationHistory">
      <view class="history-sheet" @tap.stop>
        <view class="history-sheet-head"><view><text>历史对话</text><text>共 {{ conversationHistory.length }} 段，按名称选择继续创作</text></view><view class="history-close" aria-label="关闭" @tap="closeConversationHistory">×</view></view>
        <button class="history-new" :disabled="conversationSwitchLocked" @tap="startNewFromHistory"><text>＋</text><text>开始新对话</text></button>
        <input v-model="historySearch" class="history-search" placeholder="搜索对话名称" confirm-type="search" />
        <view v-if="historyLoading" class="history-loading">正在加载历史对话…</view>
        <view v-else-if="historyError" class="history-empty"><text>{{ historyError }}</text><button class="history-retry" @tap="openConversationHistory">重新加载</button></view>
        <scroll-view v-else-if="filteredConversationHistory.length" scroll-y class="history-list">
          <view v-for="session in filteredConversationHistory" :key="session.id" class="history-item" :class="{ current: Number(session.id) === Number(sessionId) }" @tap="selectConversation(session)">
            <view class="history-mark">{{ conversationMark(session) }}</view>
            <view class="history-copy"><view><text>{{ conversationTitle(session) }}</text><text>{{ conversationTime(session.updatedAt || session.createdAt) }}</text></view><text>{{ conversationSummary(session) }}</text></view>
            <text v-if="Number(session.id) === Number(sessionId)" class="history-current">当前</text><text v-else class="history-arrow">›</text>
          </view>
        </scroll-view>
        <view v-else class="history-empty"><text>{{ historySearch.trim() ? '未找到匹配的对话' : '暂无历史对话' }}</text><text>{{ historySearch.trim() ? '试试其他名称关键词' : '开始交流后，每段对话会独立保存在这里。' }}</text></view>
      </view>
    </view>
  </view>
</template>

<script setup lang="ts">
import { computed, nextTick, onMounted, onUnmounted, ref, watch } from 'vue'
import { onHide, onLoad, onShow, onUnload } from '@dcloudio/uni-app'
import AiGeneratedNotice from '../../components/AiGeneratedNotice.vue'
import {
  getAssetPreviewAccess,
  getConversations,
  getCreditRules,
  getCredits,
  uploadReference,
  type ConversationSession,
  type ConversationQuickReply,
  type CreatorCampaign,
  type ProjectStepVersion,
  type SeedreamMultiViewImage,
  type SeedreamProductionSimulationImage,
} from '../../api/creative'
import { apiUrl, isAuthenticationError } from '../../api/client'
import {
  resolveCreativeProductProfile,
  type CreativeProductLike,
  type CreativeProductProfile,
} from '../../utils/creativeEngineRuntime'
import { getSession, requireSession } from '../../utils/session'
import { useImageGeneration } from '../../composables/useImageGeneration'
import { useMultiViewGeneration } from '../../composables/useMultiViewGeneration'
import { useModelGeneration, type ModelTask } from '../../composables/useModelGeneration'
import { useConversationSession } from '../../composables/useConversationSession'
import { useConversationRestoration } from '../../composables/useConversationRestoration'
import { useChatDraft } from '../../composables/useChatDraft'
import { useConversationChat } from '../../composables/useConversationChat'
import { useStepTimeline } from '../../composables/useStepTimeline'
import { useCreativePolicy } from '../../composables/useCreativePolicy'
import {
  catalogSpecificationHint,
  localRecommendedProductSize,
  type MaterialOption,
  type ProductOption,
  useProductCatalog,
} from '../../composables/useProductCatalog'

type Phase = 'mode' | 'product' | 'inspiration' | 'image' | 'material' | 'size' | 'result' | 'multiview' | 'model'
type Mode = 'template' | 'text' | 'image'
type EditableBriefField = 'product' | 'inspiration' | 'material' | 'size'
interface Message {
  id: number
  role: 'assistant' | 'user'
  text: string
  imageUrl?: string
  imageAssetId?: number
  imageState?: 'uploading' | 'ready' | 'failed'
}
type CampaignContext = CreatorCampaign & { sessionId?: number }

function sharedProductFormProfile(product: ProductOption | null): CreativeProductProfile {
  return resolveCreativeProductProfile({
    product: product as CreativeProductLike | null,
    productKey: product?.key,
    productCategory: product?.categoryName || product?.categoryKey,
    productType: product?.name,
    material: material.value,
    productSize: productSize.value,
  })
}

const modeOptions = [
  { key: 'template' as Mode, mark: '例', title: '没有灵感（看看示例）', desc: '浏览示例并了解创作方式' },
  { key: 'text' as Mode, mark: '字', title: '已有灵感（文字）', desc: '把你的想法、故事或需求告诉我' },
  { key: 'image' as Mode, mark: '图', title: '已有灵感（图片）', desc: '上传草图、照片或有权使用的参考图' },
]
const phase = ref<Phase>('mode')
const mode = ref<Mode | ''>('')
const selectedProduct = ref<ProductOption | null>(null)
const material = ref('')
const materialChoice = ref<'recommend' | string>('recommend')
const productSize = ref('')
const productSizeRecommended = ref(false)
const inspirationText = ref('')
const referencePath = ref('')
const referenceAssetId = ref<number | null>(null)
const sessionId = ref<number | null>(null)
const requestedSessionId = ref<number | null>(null)
const projectId = ref<number | null>(null)
const versionId = ref<number | null>(null)
const generatedAssetId = ref<number | null>(null)
const productNo = ref('')
const pendingImageJobId = ref<number | null>(null)
const pendingGenerationPrompt = ref('')
const pendingMultiViewJobId = ref<number | null>(null)
const pendingMultiViewInputAssetId = ref<number | null>(null)
const pendingMultiViewPrompt = ref('')
const previewUrl = ref('')
const referenceAnalysis = ref('')
const multiviewImages = ref<SeedreamMultiViewImage[]>([])
const simulationAssetId = ref<number | null>(null)
const simulationImage = ref<SeedreamProductionSimulationImage | null>(null)
const multiviewBundleId = ref<number | null>(null)
const multiviewBundleNo = ref('')
const multiviewBundleStatus = ref('')
const multiviewBundleComment = ref('')
const multiviewBundleSubmitting = ref(false)
const modelInputMode = ref<'single' | 'multiview'>('single')
const refiningImage = ref(false)
const refinementNote = ref('')
const replacementImagePending = ref(false)
const replacementPrompt = ref('')
const modelTask = ref<ModelTask | null>(null)
const messages = ref<Message[]>([])
const busy = ref(false)
const busyMessage = ref('正在保存创作过程并调用 AI，请稍候…')
const saving = ref(false)
const sessionReady = ref(false)
const scrollIntoView = ref('bottom-anchor')
let messageId = 0
const forceNewSession = ref(false)
const chatExperience = true
const chatInput = ref('')
const revisionPromptRequested = ref(false)
const historyRequested = ref(false)
const historyVisible = ref(false)
const historyLoading = ref(false)
const historyError = ref('')
const historySearch = ref('')
const conversationHistory = ref<ConversationSession[]>([])
const filteredConversationHistory = computed(() => {
  const keyword = historySearch.value.trim().toLocaleLowerCase()
  return conversationHistory.value.filter(session => !keyword || conversationTitle(session).toLocaleLowerCase().includes(keyword))
})
const workshopSuggestions = ['食品饮品', '文房器物', '生活日用', '潮流玩具']
const chatQuickReplies = ref<ConversationQuickReply[]>([])
const chatInputLocked = computed(() => replacementImagePending.value || (phase.value === 'result' && chatQuickReplies.value.length > 0))
const chatInputPlaceholder = computed(() => chatInputLocked.value
  ? '请先选择上方选项，切勿直接对话'
  : '描述你的灵感，或直接回答上面的问题')
const chatSending = ref(false)
const quickReplySubmitting = ref(false)
const conversationSwitchLocked = computed(() => busy.value || saving.value || chatSending.value || quickReplySubmitting.value)
const chatThinking = ref(false)
const imageGenerationStage = ref<'adapting_product' | ''>('')
const thinkingLabel = ref('正在理解你的想法')
const awaitingGenerationConfirmation = ref(false)
const chatStage = ref('need_product')
const autoGenerationInFlight = ref(false)
const modelRefreshing = ref(false)
const campaignContext = ref<CampaignContext | null>(null)
const campaignAttached = ref(false)

// 聊天框留痕：把每一次生成（原图/三视图/3D）都记成持久化记录，重新编辑/重新生成不顶掉旧结果。
// 记录按会话保存在本地，重进页面也能还原；服务端版本树（redo 分叉）同时保留全局历史。
interface ResultHistoryRecord {
  key: string
  step: string
  assetId: number
  url: string
  label: string
  createdAt: number
  data?: any
}
const resultHistory = ref<ResultHistoryRecord[]>([])

function resultHistoryStorageKey() {
  return `conversation_result_history_${sessionId.value || 0}`
}

function loadResultHistory() {
  try {
    const raw = uni.getStorageSync(resultHistoryStorageKey())
    const list = Array.isArray(raw) ? raw : []
    resultHistory.value = list
      .filter((item: any) => Number(item?.assetId) > 0)
      .map((item: any) => ({
        key: String(item.key || `${item.step}-${item.assetId}`),
        step: String(item.step || 'image'),
        assetId: Number(item.assetId),
        url: String(item.url || ''),
        label: String(item.label || ''),
        createdAt: Number(item.createdAt || 0),
        data: item.data,
      }))
  } catch {
    resultHistory.value = []
  }
}

function persistResultHistory() {
  try { uni.setStorageSync(resultHistoryStorageKey(), resultHistory.value) } catch {}
}

function rememberResult(step: string, assetId: number | null | undefined, url: string, label: string, data?: any) {
  const id = Number(assetId)
  if (!Number.isFinite(id) || id <= 0) return
  const key = `${step}-${id}`
  if (resultHistory.value.some(item => item.key === key)) return
  resultHistory.value.push({ key, step, assetId: id, url: url || '', label, createdAt: Date.now(), data })
  persistResultHistory()
}

// 每次替换/清空前，把当前已生成的原图与三视图先记入留痕，避免旧结果从聊天框消失。
// 三视图连同生产模拟图、视角切片与作品包状态一起快照，支持「回到三视图效果图」。
function rememberCurrentOutputs() {
  rememberResult('image', generatedAssetId.value, previewUrl.value, '原图')
  rememberResult('multiview', simulationAssetId.value, imageUrl(simulationImage.value), '三视图', {
    simulationAssetId: simulationAssetId.value,
    simulationImage: simulationImage.value,
    multiviewImages: multiviewImages.value,
    multiviewBundleId: multiviewBundleId.value,
    multiviewBundleNo: multiviewBundleNo.value,
    multiviewBundleStatus: multiviewBundleStatus.value,
    multiviewBundleComment: multiviewBundleComment.value,
  })
}

// 签名预览地址会过期，重进页面时按 assetId 重新换取可访问地址。
async function refreshResultHistoryUrls() {
  if (!resultHistory.value.length) return
  const refreshed = await Promise.all(resultHistory.value.map(async item => {
    try {
      const url = await freshAssetPreview(item.assetId)
      return url ? { ...item, url } : item
    } catch {
      return item
    }
  }))
  resultHistory.value = refreshed
  persistResultHistory()
}

// The professional upload page is opened from the management workspace, so
// it cannot receive the active conversation refs directly. Keep only the
// explicit, account-bound product context needed to attach a later ZIP upload;
// the backend still validates the asset owner and derives the canonical
// product number from the asset itself.
const PROFESSIONAL_SUBMISSION_CONTEXT_KEY = 'professional_submission_context'
function persistProfessionalSubmissionContext(assetId: number, productNo?: string) {
  const id = Number(assetId)
  if (!Number.isFinite(id) || id <= 0) return
  const session = getSession()
  const product = selectedProduct.value
  uni.setStorageSync(PROFESSIONAL_SUBMISSION_CONTEXT_KEY, {
    assetId: id,
    productNo: String(productNo || '').trim(),
    sessionId: Number(sessionId.value) || null,
    projectId: Number(projectId.value) || null,
    versionId: Number(versionId.value) || null,
    userName: String(session?.user?.username || ''),
    productKey: String(product?.key || ''),
    productName: String(product?.name || ''),
    material: String(material.value || ''),
    productSize: String(productSize.value || ''),
    updatedAt: new Date().toISOString(),
  })
}
const productCatalog = useProductCatalog({
  onError: (error: any) => uni.showToast({ title: error?.message || '选品目录暂不可用，请稍后重试', icon: 'none' }),
})
const {
  productOptions,
  productKeyword,
  productCategory,
  catalogLoading,
  productCatalogCategories,
  filteredProductOptions,
  loadProductCatalog,
  updateProductKeyword,
  setProductCategory,
  productCountForCategory,
  productByValue,
} = productCatalog
const chatDraft = useChatDraft({ sessionId, chatInput })
const {
  persist: persistChatDraft,
  schedule: scheduleChatDraftSave,
  restore: restoreChatDraft,
  clear: clearChatDraft,
} = chatDraft

const previousEditTarget = computed<EditableBriefField | null>(() => {
  if (phase.value === 'result') return selectedProduct.value ? 'size' : null
  if (phase.value === 'multiview' || phase.value === 'model') return null
  if (!selectedProduct.value || chatStage.value === 'need_product') return null
  if (chatStage.value === 'need_inspiration') return 'product'
  if (chatStage.value === 'need_material') return 'inspiration'
  if (chatStage.value === 'need_size') return 'material'
  if (['confirm_before_image', 'need_additional_detail', 'ready_for_image', 'image_ready'].includes(chatStage.value)) return 'size'
  if (productSize.value) return 'size'
  if (material.value) return 'material'
  if (inspirationText.value || referenceAssetId.value) return 'inspiration'
  return 'product'
})
const previousActionLabel = computed(() => {
  if (phase.value === 'model') return multiviewImages.value.length >= 3 ? '返回生产模拟图' : '返回产品图'
  if (phase.value === 'multiview') return '返回产品图'
  return ({ product: '修改产品', inspiration: '修改灵感', material: '修改材质', size: '修改尺寸' } as Record<EditableBriefField, string>)[previousEditTarget.value || 'product']
})
const canGoPrevious = computed(() => !busy.value && !saving.value && !chatSending.value
  && (phase.value === 'multiview' || phase.value === 'model' || Boolean(previousEditTarget.value)))
const userDisplayName = computed(() => String(getSession()?.user?.username || '我').trim() || '我')

const currentMaterials = computed(() => selectedProduct.value?.materials || [])
const isFoodProduct = computed(() => selectedProduct.value?.categoryKey === 'food'
  || /食品|食用|曲奇|饼干|糕点|月饼|咖啡|饮品|茶|巧克力|糖果/.test(`${selectedProduct.value?.name || ''} ${material.value}`))
const prompt = computed(() => {
  const product = selectedProduct.value?.name || '文创产品'
  const source = inspirationText.value.trim() || `为${product}设计一套具有文化辨识度、适合量产打样的产品视觉`
  const campaignDirection = campaignContext.value
    ? `本作品参加平台优先征集「${campaignContext.value.title}」，面向${campaignContext.value.targetName}候选渠道；请重点遵循：${campaignContext.value.promptHint}。`
    : ''
  const size = productSize.value || '待确认'
  const sizeSource = productSizeRecommended.value ? '（已按推荐规格确定）' : ''
  const catalogHint = productSizeRecommended.value
    ? catalogSpecificationHint(selectedProduct.value, productSize.value)
    : ''
  const catalogSpecification = catalogHint
    ? `目录推荐规格参考（仅保留容量/件数信息，不覆盖已选成品规格）：${catalogHint}。`
    : ''
  // This is the user's creative brief only. The shared creative engine adds
  // product-form, material, size and reference-image rules exactly once when
  // the request is submitted.
  return `${source}。产品：${product}；材质：${material.value}；成品尺寸：${size}${sizeSource}。${catalogSpecification}视觉气质与配色只依据用户灵感和产品形态协调，不强行套用固定风格或用途。${campaignDirection}`
})
const multiviewBundleStatusText = computed(() => ({
  draft: '待提交审核',
  review: '生产模拟图审核中',
  approved: '审核已通过',
  rejected: '审核未通过',
}[multiviewBundleStatus.value] || '待创建审核包'))
const simulationImageUrl = computed(() => imageUrl(simulationImage.value))
const canSubmitMultiViewReview = computed(() => ['draft', 'rejected'].includes(multiviewBundleStatus.value))
const chatStageLabel = computed(() => ({
  need_product: '先告诉我想做什么产品',
  need_inspiration: '再说说你的灵感，或上传参考图',
  need_material: '最后确认材质，不确定可以让我推荐',
  need_size: '再确认成品尺寸，不确定可以按推荐规格',
  understanding: '我正在整理你的创作方向',
  confirm_before_image: '生成前确认一下，还有需要补充的吗？',
  need_additional_detail: '请补充你想保留、加强或避免的内容',
  ready_for_image: '信息已足够，准备生成产品图',
  template_unavailable: '没有灵感示例功能正在开发中',
  image_ready: '产品图已完成，可以继续落地',
  multiview_ready: '生产模拟图已完成，请先整包提交审核',
  multiview_review: '生产模拟图正在人工审核',
  multiview_approved: '生产模拟图审核已通过，可以申请打样',
  multiview_rejected: '生产模拟图未通过，可根据原因修改后重提',
  model_running: '3D 原型正在生成',
  model_ready: '3D 原型已完成，可以申请打样',
}[chatStage.value] || '告诉我你的创作想法'))
function quickReplyMark(type: string) {
  return ({
    category: '类',
    product: '选',
    edit: '返',
    material: '材',
    size: '尺',
    upload: '图',
    text: '写',
    template: '例',
    confirm_generate: '出',
    adopt_direction: '入',
    add_detail: '改',
    replace_image: '换',
    multiview: '观',
    bundle_review: '审',
    bundle_production: '样',
    model: '3D',
    refine: '改',
    commercial: '样',
    works: '作',
  } as Record<string, string>)[type] || '→'
}

function addMessage(role: Message['role'], text: string) {
  const id = ++messageId
  messages.value.push({ id, role, text })
  void nextTick(() => { scrollIntoView.value = `message-${id}` })
  return id
}
function addImageMessage(imageUrl: string, text = '已上传灵感图片', imageState: Message['imageState'] = 'ready', imageAssetId?: number) {
  const id = ++messageId
  messages.value.push({ id, role: 'user', text, imageUrl, imageAssetId, imageState })
  void nextTick(() => { scrollIntoView.value = `message-${id}` })
  return id
}
function updateImageMessage(id: number, values: Partial<Pick<Message, 'text' | 'imageUrl' | 'imageAssetId' | 'imageState'>>) {
  const message = messages.value.find(item => item.id === id)
  if (message) Object.assign(message, values)
}
function addAssistantMessage(text: string) {
  const value = text.trim()
  if (!value) return null
  const recentAssistant = [...messages.value].reverse().find(item => item.role === 'assistant')
  // Keep a broken planner from filling the transcript with the same template
  // while the persisted brief still advances locally.
  if (recentAssistant?.text === value) return null
  return addMessage('assistant', value)
}
function addRestoredMessage(role: Message['role'], text: string) {
  const value = text.trim()
  if (!value) return null
  const isSizeQuestion = role === 'assistant' && /这件产品想做多大[？?]/.test(value)
  const isRecommendedSizeReply = role === 'user' && value === '按推荐规格'
  // Old sessions can contain several copies of the same size turn from the
  // previous client. Once a size is already in the brief, those questions are
  // stale and should not be shown again when the transcript is restored.
  if (isSizeQuestion && productSize.value) return null
  if (isRecommendedSizeReply && messages.value.some(item => item.role === 'user' && item.text === value)) return null
  if (messages.value.some(item => item.role === role && item.text === value)) return null
  return addMessage(role, value)
}
function addRestoredImageMessage(assetId: number, text = '已上传灵感图片') {
  if (!Number.isFinite(assetId) || assetId <= 0) return null
  if (messages.value.some(item => item.imageAssetId === assetId)) return null
  const id = ++messageId
  messages.value.push({ id, role: 'user', text, imageAssetId: assetId, imageState: 'ready' })
  return id
}
async function scrollToSection(id: 'result-output' | 'multiview-output' | 'model-output' | 'bottom-anchor') {
  scrollIntoView.value = ''
  await nextTick()
  scrollIntoView.value = id
}
function setChatThinking(active: boolean, label = '正在理解你的想法') {
  chatThinking.value = active
  if (active) {
    thinkingLabel.value = label
    void nextTick(() => { if (chatThinking.value) scrollIntoView.value = 'chat-thinking' })
  }
}
function setGenerationConfirmationReplies() {
  chatQuickReplies.value = [
    { label: '没有补充，开始生成', type: 'confirm_generate', value: 'confirm' },
    { label: '我还要补充', type: 'add_detail', value: '' },
  ]
}
function hasCompleteLocalGenerationBrief() {
  if (!selectedProduct.value || !material.value || !productSize.value) return false
  if (isReferenceImageMode()) return Boolean(referenceAssetId.value)
  if (!mode.value) return false
  return mode.value === 'text' && Boolean(inspirationText.value.trim())
}

function hasReferenceImage() {
  const assetId = Number(referenceAssetId.value)
  return Number.isFinite(assetId) && assetId > 0
}

/**
 * A saved reference image is the authoritative source for image generation.
 * Chat planning can return a stale text mode, so every generation decision
 * uses this derived state instead of trusting the planner's mode field alone.
 */
function isReferenceImageMode() {
  return mode.value === 'image' || hasReferenceImage()
}

function activateReferenceImageMode() {
  mode.value = 'image'
  // The uploaded image is the primary source, but text already entered remains
  // a useful supplement. Clearing it here made the same image produce a
  // different brief depending on when the upload happened.
}

function preserveReferenceImageMode() {
  if (!hasReferenceImage()) return false
  mode.value = 'image'
  return true
}
function setInitialChatReplies() {
  if (productOptions.value.length) {
    const seen = new Set<string>()
    const categories = productOptions.value
      .filter(item => seen.has(item.categoryKey) ? false : (seen.add(item.categoryKey), true))
      .slice(0, 7)
      .map(item => ({ label: item.categoryName, type: 'category', value: item.categoryKey }))
    chatQuickReplies.value = [
      ...categories,
      { label: '没有灵感（看看示例）', type: 'template', value: '' },
    ]
  } else {
    chatQuickReplies.value = [
      { label: '我有一个想法', type: 'text', value: '' },
      { label: '上传灵感图片', type: 'upload', value: '' },
      { label: '没有灵感（看看示例）', type: 'template', value: '' },
    ]
  }
}

function applyChatBrief(brief: Record<string, any> | undefined, preserveExisting = false, preserveRecommendedSize = false) {
  if (!brief) return
  const previousSize = productSize.value
  const previousSizeWasRecommended = productSizeRecommended.value
  const localReferenceAssetId = hasReferenceImage() ? Number(referenceAssetId.value) : null
  const resolvedReferenceAssetId = Number(brief.referenceAssetId) > 0 ? Number(brief.referenceAssetId) : null
  const product = productByValue(brief.productName, brief.productKey)
  const localProduct = selectedProduct.value
  const localMaterial = material.value
  const localProductSize = productSize.value
  const briefMatchesLocalProduct = !localProduct || !product || product.key === localProduct.key
  // Once an uploaded asset exists, the local brief is authoritative for
  // fields the planner did not return. This keeps product/material/size stable
  // across the early-upload and prompted-upload paths.
  if (product && (!localReferenceAssetId || !localProduct)) selectedProduct.value = product
  else if (!preserveExisting && !localReferenceAssetId) selectedProduct.value = null
  const resolvedMode = ['template', 'text', 'image'].includes(String(brief.mode || '')) ? String(brief.mode) as Mode : ''
  if (!localReferenceAssetId && (resolvedMode || !preserveExisting)) mode.value = resolvedMode
  if (brief.inspiration && brief.inspirationSource !== 'image') {
    const nextInspiration = String(brief.inspiration).trim()
    // Do not persist planner acknowledgements as user creative direction.
    // They otherwise become an order-dependent supplement after an upload.
    if (!/^(?:没有(?:具体)?灵感(?:（?看看示例）?)?|无(?:具体)?灵感|没有补充|无补充|不用补充|我已上传(?:一张)?(?:灵感)?图片|已上传(?:一张)?灵感图片|上传灵感图片)[。.!！?？\s]*$/i.test(nextInspiration)) {
      inspirationText.value = nextInspiration
    }
  }
  else if (!preserveExisting && !localReferenceAssetId && !resolvedReferenceAssetId) inspirationText.value = ''
  if (localReferenceAssetId) referenceAssetId.value = localReferenceAssetId
  else if (resolvedReferenceAssetId || !preserveExisting) referenceAssetId.value = resolvedReferenceAssetId
  // Never let a planner response downgrade an uploaded reference into text
  // generation or discard the asset ID that was just uploaded locally.
  preserveReferenceImageMode()
  if (!referenceAssetId.value) referencePath.value = ''
  if (brief.material && briefMatchesLocalProduct && (!localReferenceAssetId || !localMaterial)) {
    material.value = String(brief.material)
    materialChoice.value = brief.materialRecommended ? 'recommend' : material.value
  } else if (!preserveExisting && !localReferenceAssetId) {
    material.value = ''
    materialChoice.value = 'recommend'
  }
  if (brief.productSize && briefMatchesLocalProduct && (!localReferenceAssetId || !localProductSize)) {
    const resolvedSize = String(brief.productSize)
    productSize.value = resolvedSize
    productSizeRecommended.value = Boolean(brief.sizeRecommended)
      || (preserveRecommendedSize && previousSizeWasRecommended && resolvedSize === previousSize)
  } else if (!preserveExisting && !preserveRecommendedSize && !localReferenceAssetId) {
    productSize.value = ''
    productSizeRecommended.value = false
  }
}

async function chooseRecommendedSizeLocally(label = '按推荐规格') {
  if (!selectedProduct.value) {
    uni.showToast({ title: '请先选择产品，再推荐成品规格', icon: 'none' })
    return
  }
  const recommended = localRecommendedProductSize(selectedProduct.value)
  productSize.value = recommended
  productSizeRecommended.value = true
  addMessage('user', label)
  await saveCreativeEventBestEffort('size', 'size_selected', {
    productKey: selectedProduct.value.key,
    productType: selectedProduct.value.name,
    productSize: recommended,
    recommended: true,
    source: 'miniapp_catalog',
  })
  chatStage.value = 'confirm_before_image'
  awaitingGenerationConfirmation.value = true
  setGenerationConfirmationReplies()
  addAssistantMessage(`根据${selectedProduct.value.name}的常用打样规格，我推荐 ${recommended}，已为你设置并写入生成提示词。生成前还有需要补充的吗？`)
  phase.value = 'size'
}

async function goPreviousStep() {
  if (!canGoPrevious.value) return
  const from = phase.value
  if (from === 'multiview' || from === 'model') {
    const to = previousPhase(from)
    if (!to) return
    phase.value = to
    addMessage('assistant', '已返回上一步，现有作品和生成记录不会删除。')
    await saveEvent('navigation', 'previous_step', { from, to })
    await scrollToSection(to === 'multiview' ? 'multiview-output' : 'result-output')
    return
  }
  const target = previousEditTarget.value
  if (!target) return
  const label = ({ product: '修改产品', inspiration: '修改灵感', material: '修改材质', size: '修改尺寸' } as Record<EditableBriefField, string>)[target]
  const edited = await sendChatTurn('', { type: 'edit', value: target, label })
  if (!edited) return
  if (generatedAssetId.value) clearGeneratedOutputForNewDirection()
  phase.value = 'mode'
  await saveEvent('navigation', 'previous_step', { from, to: target })
}

function previousPhase(current: Phase): Phase | null {
  const transitions: Partial<Record<Phase, Phase>> = {
    product: 'mode',
    inspiration: 'product',
    image: 'product',
    material: mode.value === 'image' ? 'image' : 'inspiration',
    result: 'material',
    multiview: 'result',
    model: multiviewImages.value.length >= 3 ? 'multiview' : 'result',
  }
  return transitions[current] || null
}
function goWorks() { uni.navigateTo({ url: '/pages/works/index' }) }
function conversationTitle(session: ConversationSession) {
  return String(session.title || session.productType || '').trim() || `新对话 · ${session.id}`
}
function conversationSummary(session: ConversationSession) {
  const details = [session.productType, session.material, session.productSize].map(value => String(value || '').trim()).filter(Boolean)
  if (details.length) return details.join(' · ')
  if (session.mode === 'image') return '图片灵感创作'
  if (session.mode === 'text') return '文字灵感创作'
  if (session.mode === 'template') return '示例启发创作'
  return String(session.status || '') === 'completed' ? '创作已完成' : '创作进行中'
}
function conversationMark(session: ConversationSession) {
  return String(session.productType || '聊').trim().slice(0, 1)
}
function conversationTime(value?: string) {
  if (!value) return ''
  const date = new Date(value)
  if (Number.isNaN(date.getTime())) return ''
  const diff = Math.max(0, Date.now() - date.getTime())
  if (diff < 60 * 1000) return '刚刚'
  if (diff < 60 * 60 * 1000) return `${Math.floor(diff / (60 * 1000))}分钟前`
  if (diff < 24 * 60 * 60 * 1000) return `${Math.floor(diff / (60 * 60 * 1000))}小时前`
  return `${date.getFullYear()}/${date.getMonth() + 1}/${date.getDate()}`
}
async function openConversationHistory() {
  if (!requireSession()) return
  if (historyLoading.value) return
  if (!historyVisible.value) historySearch.value = ''
  historyVisible.value = true
  historyLoading.value = true
  historyError.value = ''
  try {
    const rows = await getConversations()
    conversationHistory.value = Array.isArray(rows) ? rows.filter(item => item?.id) : []
  } catch (error: any) {
    historyError.value = error?.message || '历史对话加载失败'
  } finally {
    historyLoading.value = false
  }
}
function closeConversationHistory() { historyVisible.value = false }
function canSwitchConversation() {
  if (!conversationSwitchLocked.value) return true
  uni.showToast({ title: '当前创作正在处理中，请完成后再切换对话', icon: 'none' })
  return false
}
function selectConversation(session: ConversationSession) {
  if (!session?.id) return
  if (Number(session.id) === Number(sessionId.value)) { closeConversationHistory(); return }
  if (!canSwitchConversation()) return
  persistChatDraft()
  uni.redirectTo({
    url: `/pages/conversation-create/index?sessionId=${encodeURIComponent(String(session.id))}`,
    success: closeConversationHistory,
    fail: () => uni.showToast({ title: '打开对话失败，请重试', icon: 'none' }),
  })
}
function startNewFromHistory() {
  if (!canSwitchConversation()) return
  persistChatDraft()
  uni.redirectTo({ url: '/pages/conversation-create/index?new=1', success: closeConversationHistory,
    fail: () => uni.showToast({ title: '打开新对话失败，请重试', icon: 'none' }) })
}
function leaveWorkshop() {
  if (getCurrentPages().length > 1) {
    uni.navigateBack()
    return
  }
  uni.reLaunch({ url: '/pages/home/index' })
}
function openWorkspaceMenu() {
  const actions = ['打开作品库', ...(canGoPrevious.value ? [previousActionLabel.value] : []), '重新开始创作']
  uni.showActionSheet({
    itemList: actions,
    success: result => {
      const action = actions[result.tapIndex]
      if (action === '打开作品库') goWorks()
      else if (action === '重新开始创作') restart()
      else if (action === previousActionLabel.value) void goPreviousStep()
    },
  })
}
function submitCurrentForReview() {
  if (phase.value === 'multiview' && canSubmitMultiViewReview.value) {
    void submitMultiViewReview()
    return
  }
  uni.showModal({
    title: '先生成三视图',
    content: '平台审核需要完整的正面、侧面和背面。生成三视图后即可整包提交审核，当前产品图会继续保留。',
    confirmText: '生成三视图',
    success: result => { if (result.confirm) void generateMultiView() },
  })
}
function sendWorkshopSuggestion(label: string) {
  if (chatInputLocked.value || busy.value || chatSending.value || quickReplySubmitting.value) return
  chatInput.value = label
  void submitChatInput()
}
function openCommercial() {
  if (phase.value === 'result') {
    uni.showToast({ title: '请先生成生产模拟图或 3D 原型', icon: 'none' })
    return
  }
  if (phase.value === 'model' && !isModelTaskSucceeded.value) {
    uni.showToast({ title: '请等待 3D 原型生成完成', icon: 'none' })
    return
  }
  const params: string[] = []
  const commercialAssetId = phase.value === 'model' && isModelTaskSucceeded.value ? modelTask.value?.assetId : generatedAssetId.value
  if (!commercialAssetId) {
    uni.showToast({ title: '3D 原型尚未保存完成，请稍后再试', icon: 'none' })
    return
  }
  if (commercialAssetId) params.push('assetId=' + encodeURIComponent(String(commercialAssetId)))
  if (selectedProduct.value?.key) params.push(`productKey=${encodeURIComponent(selectedProduct.value.key)}`)
  if (selectedProduct.value?.name) params.push(`productName=${encodeURIComponent(selectedProduct.value.name)}`)
  if (material.value) params.push(`material=${encodeURIComponent(material.value)}`)
  if (productSize.value) params.push(`productSize=${encodeURIComponent(productSize.value)}`)
  const query = params.join('&')
  uni.navigateTo({ url: `/pages/commercial/index${query ? `?${query}` : ''}` })
}
function selectedModeTitle() { return modeOptions.find(item => item.key === mode.value)?.title || '' }
function showTemplateDeveloping() {
  uni.showModal({
    title: '功能开发中',
    content: '没有灵感示例功能正在开发，敬请期待。你也可以先使用文字或图片灵感开始创作。',
    showCancel: false,
  })
}

function isNotFound(error: any) { return Number(error?.statusCode) === 404 || /not found|不存在|找不到/i.test(String(error?.message || '')) }

function campaignFromStorage(): CampaignContext | null {
  const context = uni.getStorageSync('creation_context') || {}
  const value = context?.campaign
  if (!value || typeof value !== 'object' || typeof value.key !== 'string' || typeof value.channelCode !== 'string') return null
  return value as CampaignContext
}

function bindCampaignSession() {
  if (!campaignContext.value || !sessionId.value || campaignContext.value.sessionId === sessionId.value) return
  const context = uni.getStorageSync('creation_context') || {}
  campaignContext.value = { ...campaignContext.value, sessionId: sessionId.value }
  uni.setStorageSync('creation_context', { ...context, campaign: campaignContext.value })
}

async function attachCampaignToConversation() {
  const campaign = campaignContext.value
  if (!campaign || campaignAttached.value) return
  campaignAttached.value = true
  bindCampaignSession()
  addMessage('assistant', `已带入「${campaign.title}」。我会把${campaign.collectionStyle}和${campaign.recommendedProducts.join('、')}方向带进后续生成；作品提交审核通过后，${campaign.rewardAmount} 积分会自动到账。`)
  await saveEvent('campaign', 'campaign_selected', {
    campaignKey: campaign.key,
    campaignTitle: campaign.title,
    channelCode: campaign.channelCode,
    targetName: campaign.targetName,
    rewardAmount: campaign.rewardAmount,
  })
}

function clearGeneratedOutputForNewDirection() {
  clearModelGeneration()
  generatedAssetId.value = null
  pendingImageJobId.value = null
  pendingGenerationPrompt.value = ''
  pendingMultiViewJobId.value = null
  pendingMultiViewInputAssetId.value = null
  pendingMultiViewPrompt.value = ''
  previewUrl.value = ''
  referenceAnalysis.value = ''
  multiviewImages.value = []
  simulationAssetId.value = null
  simulationImage.value = null
  multiviewBundleId.value = null
  multiviewBundleNo.value = ''
  multiviewBundleStatus.value = ''
  multiviewBundleComment.value = ''
  refiningImage.value = false
  refinementNote.value = ''
  replacementImagePending.value = false
  replacementPrompt.value = ''
}

// Assigned after the session composable exposes saveEvent. Keeping a no-op
// until then lets session restoration use resetViewState during initialization.
let resetCreativePolicy: () => void = () => {}

function editableTarget(value: unknown): EditableBriefField | null {
  const target = String(value || '')
  return ['product', 'inspiration', 'material', 'size'].includes(target) ? target as EditableBriefField : null
}

async function freshAssetPreview(assetId: number) {
  if (!Number.isFinite(assetId) || assetId <= 0) return ''
  try { return imageUrl(await getAssetPreviewAccess(assetId)) } catch { return '' }
}

async function refreshRestoredPreviews() {
  if (generatedAssetId.value) {
    const fresh = await freshAssetPreview(generatedAssetId.value)
    if (fresh) previewUrl.value = fresh
  }
  if (multiviewImages.value.length) {
    multiviewImages.value = await Promise.all(multiviewImages.value.map(async item => {
      const fresh = await freshAssetPreview(Number(item.assetId))
      return fresh ? { ...item, previewUrl: fresh } : item
    }))
  }
  if (simulationImage.value || simulationAssetId.value) {
    const current = simulationImage.value || { assetId: simulationAssetId.value as number, label: '生产模拟图' }
    const fresh = await freshAssetPreview(Number(current.assetId))
    if (fresh) simulationImage.value = { ...current, previewUrl: fresh }
  }
  const imageMessages = messages.value.filter(item => item.imageAssetId && !item.imageUrl)
  await Promise.all(imageMessages.map(async item => {
    const fresh = await freshAssetPreview(Number(item.imageAssetId))
    if (fresh) updateImageMessage(item.id, { imageUrl: fresh, imageState: 'ready' })
  }))
}

function resetViewState() {
  clearModelGeneration()
  phase.value = 'mode'
  mode.value = ''
  selectedProduct.value = null
  material.value = ''
  materialChoice.value = 'recommend'
  productSize.value = ''
  productSizeRecommended.value = false
  inspirationText.value = ''
  referencePath.value = ''
  referenceAssetId.value = null
  generatedAssetId.value = null
  pendingImageJobId.value = null
  pendingGenerationPrompt.value = ''
  pendingMultiViewJobId.value = null
  pendingMultiViewInputAssetId.value = null
  pendingMultiViewPrompt.value = ''
  previewUrl.value = ''
  referenceAnalysis.value = ''
  multiviewImages.value = []
  simulationAssetId.value = null
  simulationImage.value = null
  multiviewBundleId.value = null
  multiviewBundleNo.value = ''
  multiviewBundleStatus.value = ''
  multiviewBundleComment.value = ''
  refiningImage.value = false
  refinementNote.value = ''
  replacementImagePending.value = false
  replacementPrompt.value = ''
  resetCreativePolicy()
  messages.value = []
  messageId = 0
  chatQuickReplies.value = []
  chatStage.value = 'need_product'
  chatInput.value = ''
  awaitingGenerationConfirmation.value = false
  campaignAttached.value = false
  setChatThinking(false)
  autoGenerationInFlight.value = false
}

const conversationRestoration = useConversationRestoration({
  phase,
  mode,
  selectedProduct,
  material,
  materialChoice,
  productSize,
  productSizeRecommended,
  inspirationText,
  referenceAssetId,
  generatedAssetId,
  productNo,
  pendingImageJobId,
  pendingGenerationPrompt,
  pendingMultiViewJobId,
  pendingMultiViewInputAssetId,
  pendingMultiViewPrompt,
  previewUrl,
  referenceAnalysis,
  multiviewImages,
  simulationAssetId,
  simulationImage,
  multiviewBundleId,
  multiviewBundleNo,
  multiviewBundleStatus,
  multiviewBundleComment,
  campaignAttached,
  modelInputMode,
  refinementNote,
  replacementImagePending,
  replacementPrompt,
  chatQuickReplies,
  chatStage,
  awaitingGenerationConfirmation,
  modeOptions,
  productByValue,
  imageUrl: item => imageUrl(item),
  setModelTask: payload => setModelTask(payload),
  applyChatBrief,
  clearGeneratedOutputForNewDirection,
  editableTarget,
  resetTranscript: () => { messages.value = []; messageId = 0 },
  addInitialMessage: () => { addMessage('assistant', '你好，我会像一位产品设计师一样，一步一步把你的想法整理成可生成、可建模、可打样的文创产品。') },
  addRestoredMessage,
  addRestoredImageMessage,
  setGenerationConfirmationReplies,
})
const {
  restoreEvent,
  restoreMessages,
  restorePhase,
} = conversationRestoration

const conversationSession = useConversationSession({
  sessionId,
  sessionReady,
  saving,
  forceNewSession,
  preferredSessionId: () => Number(requestedSessionId.value) || 0,
  onSessionLoaded: session => {
    projectId.value = Number(session.projectId) > 0 ? Number(session.projectId) : null
    versionId.value = Number(session.versionId) > 0 ? Number(session.versionId) : null
  },
  campaignSessionId: () => Number(campaignContext.value?.sessionId) || 0,
  requireSession: () => Boolean(requireSession()),
  isNotFound,
  resetViewState,
  restoreEvent,
  restoreMessages,
  restorePhase,
  refreshRestoredPreviews,
  onCreateError: (error: any) => {
    uni.showToast({
      title: isNotFound(error) ? '创作服务暂时不可用，请稍后再试' : (error?.message || '无法建立创作会话'),
      icon: 'none',
    })
  },
})
const {
  ensureSession,
  saveEvent,
  restoreSession,
} = conversationSession

const STEP_ORDER = ['brief', 'image', 'multiview', 'model'] as const
const STEP_LABELS: Record<string, string> = { brief: '需求', image: '原图', multiview: '三视图', model: '3D' }
const stepTimeline = useStepTimeline({
  projectId: () => projectId.value,
  versionId: () => versionId.value,
  onBranchCreated: version => {
    const id = Number(version?.id)
    if (id > 0) versionId.value = id
  },
  onActivated: activatedId => { versionId.value = Number(activatedId) || versionId.value },
})
const { steps: stepNodes, load: loadStepTimeline } = stepTimeline

// 历史版本切换：展开某一步的版本列表，点缩略图切回查看（旧结果保留）。
const expandedStep = ref<string | null>(null)
const versionThumbnails = ref<Record<number, string>>({})

function stepVersions(step: string) {
  return stepNodes.value.find(node => node.step === step)?.versions || []
}

async function loadVersionThumbnails(step: string) {
  for (const version of stepVersions(step)) {
    const assetId = Number(version.assetId)
    if (!assetId || versionThumbnails.value[assetId]) continue
    const url = await freshAssetPreview(assetId)
    if (url) versionThumbnails.value[assetId] = url
  }
}

function toggleStepVersions(step: string) {
  if (expandedStep.value === step) {
    expandedStep.value = null
  } else {
    expandedStep.value = step
    void loadVersionThumbnails(step)
  }
}

function versionThumb(version: ProjectStepVersion) {
  const assetId = Number(version?.assetId)
  return assetId ? (versionThumbnails.value[assetId] || '') : ''
}

function isCurrentVersion(version: ProjectStepVersion) {
  return Number(version?.id) === Number(versionId.value)
}

async function switchVersion(step: string, version: ProjectStepVersion) {
  const targetId = Number(version?.id)
  if (!targetId || busy.value || isCurrentVersion(version)) return
  try {
    await stepTimeline.activate(targetId)
    await restoreSession(Number(sessionId.value))
    expandedStep.value = null
    uni.showToast({ title: `已切换到 ${STEP_LABELS[step]} V${version.versionNumber || ''}`, icon: 'none' })
  } catch (error: any) {
    uni.showToast({ title: error?.message || '切换版本失败', icon: 'none' })
  }
}

// 聊天框留痕：把每个步骤的历史（非当前）版本作为只读记录铺在聊天流里，生成新的不顶掉旧的。
const HISTORY_STEPS = ['image', 'multiview', 'model'] as const
const allHistoricalVersions = computed(() => {
  const result: { step: string; version: ProjectStepVersion }[] = []
  for (const step of HISTORY_STEPS) {
    for (const version of stepVersions(step)) {
      if (!isCurrentVersion(version)) result.push({ step, version })
    }
  }
  return result
})

// 合并服务端版本树（redo 分叉）与本地累积（重新编辑/重新生成）的留痕记录，去重后展示。
// 服务端版本保留 version 引用，支持「切回此版本」；本地记录只做只读展示。
const historyCards = computed(() => {
  const map = new Map<string, { key: string; step: string; assetId: number; url: string; label: string; version?: ProjectStepVersion; data?: any }>()
  for (const item of allHistoricalVersions.value) {
    const assetId = Number(item.version.assetId)
    if (assetId > 0) {
      const key = `${item.step}-${assetId}`
      map.set(key, { key, step: item.step, assetId, url: versionThumb(item.version), label: STEP_LABELS[item.step] || item.step, version: item.version })
    }
  }
  for (const item of resultHistory.value) {
    if (map.has(item.key)) continue
    map.set(item.key, { key: item.key, step: item.step, assetId: item.assetId, url: item.url, label: item.label || STEP_LABELS[item.step] || item.step, data: item.data })
  }
  return Array.from(map.values())
})

function previewHistoryUrl(url: string) {
  if (url) uni.previewImage({ urls: [url] })
}

// 最近一张历史原图，用于「回到上一效果图」快捷操作。
const previousImage = computed(() => {
  const list = historyCards.value.filter(item => item.step === 'image')
  return list.length ? list[list.length - 1] : null
})

async function revertToHistory(item: { key: string; step: string; assetId: number; url: string; label: string; version?: ProjectStepVersion; data?: any }) {
  if (item.version) {
    await switchVersion(item.step, item.version)
    return
  }
  if (item.step === 'image' && item.assetId) {
    // 本地留痕记录（重新编辑路径）没有服务端版本，直接把该资产切回为当前原图。
    rememberResult('image', generatedAssetId.value, previewUrl.value, '原图')
    generatedAssetId.value = item.assetId
    previewUrl.value = item.url || await freshAssetPreview(item.assetId)
    uni.showToast({ title: '已回到上一效果图', icon: 'none' })
    return
  }
  if (item.step === 'multiview' && item.data) {
    // 把当前三视图先记回留痕，再恢复旧三视图快照（生产模拟图 + 视角切片 + 作品包状态）。
    rememberCurrentOutputs()
    const d = item.data
    simulationAssetId.value = Number(d.simulationAssetId) > 0 ? Number(d.simulationAssetId) : null
    simulationImage.value = d.simulationImage ?? null
    multiviewImages.value = Array.isArray(d.multiviewImages) ? d.multiviewImages : []
    multiviewBundleId.value = d.multiviewBundleId ?? null
    multiviewBundleNo.value = d.multiviewBundleNo ?? ''
    multiviewBundleStatus.value = d.multiviewBundleStatus ?? ''
    multiviewBundleComment.value = d.multiviewBundleComment ?? ''
    await refreshRestoredPreviews()
    uni.showToast({ title: '已回到三视图效果图', icon: 'none' })
  }
}

async function revertToPreviousImage() {
  const prev = previousImage.value
  if (!prev) return
  await revertToHistory(prev)
}

async function loadAllVersionThumbnails() {
  for (const step of HISTORY_STEPS) {
    await loadVersionThumbnails(step)
  }
}

// 步骤树变化（初次加载 / 分叉 / 切回）后自动补全历史版本缩略图。
watch(stepNodes, () => { void loadAllVersionThumbnails() })

// 断点续传：三视图重做中，原图生成成功后记录分支状态；三视图失败可只重试三视图，不重跑原图。
const multiViewRedoBase = ref<{ imageVersionId: number; multiViewVersionId: number | null } | null>(null)

async function finishMultiViewRedo() {
  const base = multiViewRedoBase.value
  if (!base) return
  if (!base.multiViewVersionId) {
    const mvVersion = await stepTimeline.branch(base.imageVersionId, 'multiview', '重新生成三视图', generatedAssetId.value)
    base.multiViewVersionId = Number(mvVersion?.id) || null
  }
  for (let attempt = 0; ; attempt++) {
    try {
      await generateMultiView()
      multiViewRedoBase.value = null
      return
    } catch (error) {
      if (attempt >= 1) throw error // 自动重试 1 次后仍失败，交给用户手动重试
    }
  }
}

async function retryMultiViewOnly() {
  if (!multiViewRedoBase.value || busy.value) return
  try {
    await finishMultiViewRedo()
    uni.showToast({ title: '三视图已重新生成', icon: 'none' })
  } catch (error: any) {
    uni.showToast({ title: error?.message || '三视图生成失败，可再次重试', icon: 'none' })
  }
}

// 积分扣费提示：加载当前规则与余额，生成/重做前提示消耗并拦截余额不足。
const creditCosts = ref({ image2d: 120, multiView: 450, imageTo3d: 1680 })
const creditBalance = ref<number | null>(null)

function formatCredit(value: number) {
  return Number.isInteger(value) ? String(value) : String(Number(value.toFixed(2)))
}

function creditCostFor(step: string) {
  if (step === 'image') return creditCosts.value.image2d
  if (step === 'multiview') return creditCosts.value.multiView
  if (step === 'model') return creditCosts.value.imageTo3d
  return 0
}

async function loadCreditRules() {
  try {
    const rules = await getCreditRules()
    const next = (key: string, fallback: number) => {
      const value = Number(rules?.[key])
      return Number.isFinite(value) && value >= 0 ? value : fallback
    }
    creditCosts.value = {
      image2d: next('image2d', 120),
      multiView: next('multiView', 450),
      imageTo3d: next('imageTo3d', 1680),
    }
  } catch {
    // 规则接口不可用时保留默认价格，最终仍由提交接口校验并扣减。
  }
}

async function loadCreditBalance() {
  try {
    const result = await getCredits()
    const balance = Number(result?.creditAccount?.balance)
    if (Number.isFinite(balance)) creditBalance.value = balance
  } catch {
    // 余额不可用时交给后端拦截。
  }
}

async function ensureCredit(step: string): Promise<boolean> {
  const cost = creditCostFor(step)
  if (cost <= 0) return true
  if (creditBalance.value == null) return true // 未加载到余额时，交给后端拦截
  if (creditBalance.value < cost) {
    const goRecharge = await new Promise<boolean>(resolve => {
      uni.showModal({
        title: '积分不足',
        content: `本次需消耗 ${formatCredit(cost)} 积分，当前可用 ${formatCredit(creditBalance.value!)}。是否前往充值？`,
        confirmText: '去充值',
        cancelText: '取消',
        success: r => resolve(Boolean(r.confirm)),
        fail: () => resolve(false),
      })
    })
    if (goRecharge) uni.navigateTo({ url: '/pages/recharge/index' })
    return false
  }
  return true
}

async function redoStep(step: string) {
  if (busy.value) return
  const parentVersionId = versionId.value
  if (!parentVersionId || !projectId.value) {
    uni.showToast({ title: '项目尚未建立，请先完成创作', icon: 'none' })
    return
  }
  const label = STEP_LABELS[step] || step
  const cost = creditCostFor(step)
  const confirmed = await new Promise<boolean>(resolve => {
    uni.showModal({
      title: `重新生成${label}`,
      content: `旧结果会保留为历史版本，可随时在时间线上切回。本次将消耗 ${formatCredit(cost)} 积分。继续吗？`,
      confirmText: '重新生成',
      success: result => resolve(Boolean(result.confirm)),
      fail: () => resolve(false),
    })
  })
  if (!confirmed) return
  if (!(await ensureCredit(step))) return
  try {
    if (step === 'image') {
      await stepTimeline.branch(parentVersionId, 'image', `重新生成${label}`, undefined)
      rememberCurrentOutputs()
      clearGeneratedOutputForNewDirection()
      await generateProductImage()
    } else if (step === 'multiview') {
      // 修改三视图 = 先重新生成原图，再用新原图生成三视图
      const imageVersion = await stepTimeline.branch(parentVersionId, 'image', `重新生成${STEP_LABELS.image}`, undefined)
      rememberCurrentOutputs()
      clearGeneratedOutputForNewDirection()
      await generateProductImage()
      if (!generatedAssetId.value) throw new Error('原图重新生成失败，未生成新三视图')
      const imageVersionId = Number(imageVersion?.id)
      if (!imageVersionId) throw new Error('原图版本创建失败')
      multiViewRedoBase.value = { imageVersionId, multiViewVersionId: null }
      await finishMultiViewRedo()
    } else if (step === 'model') {
      await stepTimeline.branch(parentVersionId, 'model', `重新生成${label}`, generatedAssetId.value)
      await generateModel()
    }
  } catch (error: any) {
    uni.showToast({ title: error?.message || '重新生成失败', icon: 'none' })
  }
}

function stepMark(step: string) {
  return ({ brief: '需', image: '图', multiview: '观', model: '3D' } as Record<string, string>)[step] || '·'
}
function currentStepForPhase(): string {
  if (phase.value === 'result') return 'image'
  if (phase.value === 'multiview') return 'multiview'
  if (phase.value === 'model') return 'model'
  return 'brief'
}
function stepDone(step: string) {
  if (step === 'brief') return Boolean(selectedProduct.value || material.value)
  if (step === 'image') return Boolean(generatedAssetId.value)
  if (step === 'multiview') return Boolean(multiviewBundleId.value) || multiviewImages.value.length >= 3
  if (step === 'model') return Boolean(modelTask.value?.assetId)
  return false
}
function stepVersionCount(step: string) {
  return stepNodes.value.find(node => node.step === step)?.versions.length || 0
}
function jumpToStep(step: string) {
  const target = step === 'image' ? 'result' : step === 'multiview' ? 'multiview' : step === 'model' ? 'model' : null
  if (!target || phase.value !== target) return
  void scrollToSection(target === 'result' ? 'result-output' : target === 'multiview' ? 'multiview-output' : 'model-output')
}

const creativePolicy = useCreativePolicy({ saveEvent })
const {
  policyDialog,
  activePolicy,
  resolvePolicyDialog,
  ensureReferencePolicy,
  ensureAiPolicyForImage,
  ensureThreeDimensionalPolicy,
  reset: resetCreativePolicyState,
} = creativePolicy
const policyDialogTitle = computed(() => policyDialog.value?.key === 'three-dimensional' ? '3D生成提示' : policyDialog.value?.key === 'reference-materials' ? '素材使用提示' : 'AI生成提示')
const policyCancelText = computed(() => policyDialog.value?.key === 'reference-materials' ? '暂不上传' : '暂不生成')
const policyConfirmText = computed(() => policyDialog.value?.key === 'reference-materials' ? '继续上传' : '继续生成')
resetCreativePolicy = resetCreativePolicyState

async function chooseMode(value: Mode) {
  if (busy.value) return
  if (value === 'template') {
    showTemplateDeveloping()
    return
  }
  mode.value = value
  // Image mode keeps any text already entered as an optional supplement;
  // upload order must not change the final reference-image brief.
  if (value !== 'image') {
    // Choosing a new non-image source starts a new direction. Do not let an
    // earlier reference image silently force this turn back to image-to-image.
    referencePath.value = ''
    referenceAssetId.value = null
  }
  addMessage('user', selectedModeTitle())
  addMessage('assistant', '好，我们先确定产品方向。你想把它做成什么？')
  await saveEvent('mode', 'mode_selected', { mode: value, modeName: selectedModeTitle() })
  phase.value = 'product'
}
async function chooseProduct(value: ProductOption) {
  selectedProduct.value = value
  material.value = ''
  materialChoice.value = 'recommend'
  productSize.value = ''
  productSizeRecommended.value = false
  addMessage('user', value.name)
  await saveEvent('product', 'product_selected', { productKey: value.key, productType: value.name, process: value.process })
  if (mode.value === 'template') {
    addMessage('assistant', `${value.name}很适合先做一版。现在选材质，我会把工艺约束一起带进提示词。`)
    phase.value = 'material'
  } else if (mode.value === 'text') {
    addMessage('assistant', '收到。把你已有的文字灵感告诉我，不用写成复杂提示词。')
    phase.value = 'inspiration'
  } else if (hasReferenceImage()) {
    addMessage('assistant', '图片已收到。现在确认材质，我会继续保留图片主体并把产品规格写入生成提示词。')
    phase.value = 'material'
  } else {
    addMessage('assistant', '收到。请上传一张你有权使用的灵感图片，我会保留主体并优化成产品视觉。')
    phase.value = 'image'
  }
}
async function submitTextInspiration() {
  if (!inspirationText.value.trim()) return
  addMessage('user', inspirationText.value.trim())
  await saveEvent('inspiration', 'text_inspiration_submitted', { productType: selectedProduct.value?.name, inspirationText: inspirationText.value.trim() })
  addMessage('assistant', '灵感已记录。请再确认材质，随后我会询问成品尺寸。')
  phase.value = 'material'
}
async function pickInspirationImage() {
  return chooseInspirationImage(false)
}
async function pickReplacementImage() {
  return chooseInspirationImage(true)
}
async function chooseInspirationImage(replaceGenerated: boolean) {
  if (busy.value) {
    uni.showToast({ title: '图片正在上传或生成中，请稍候', icon: 'none' })
    return
  }
  if (!(await ensureReferencePolicy())) return
  // Establish the conversation before choosing the file. Otherwise a fast
  // upload can finish while session restoration is still resetting the page,
  // which makes the same image follow a different brief on the next step.
  if (!(await ensureSession())) return
  // chooseImage is the protected API itself. Calling it directly lets WeChat
  // invoke the app-level privacy resolver and then resume this exact action.
  // A separate requirePrivacyAuthorize call can consume the tap without
  // opening the album on some base-library versions.
  // Keep the original pixels; the server creates a bounded generation copy
  // after upload, so WeChat-side compression does not erase small markings.
  uni.chooseImage({ count: 1, sizeType: ['original'], sourceType: ['album'], success: (result) => {
    const path = result.tempFilePaths?.[0]
    if (!path) {
      uni.showToast({ title: '没有读取到图片，请重新选择', icon: 'none' })
      return
    }
    activateReferenceImageMode()
    referencePath.value = path
    // During replacement, keep the previous source asset until the new file
    // is confirmed by the server. A failed upload must not break the current
    // result or leave the session without a usable reference image.
    if (!replaceGenerated) referenceAssetId.value = null
    void uploadInspirationImage(path, replaceGenerated)
  }, fail: (error: any) => {
    const message = String(error?.errMsg || '')
    if (/cancel/i.test(message)) return
    const hint = /privacy/i.test(message)
      ? '请先同意小程序隐私保护指引后重试'
      : /auth|permission|deny/i.test(message)
        ? '微信没有读取相册的权限，请在系统设置中检查微信的照片权限'
        : '微信未能选取这张图片'
    uni.showModal({ title: '选择图片失败', content: `${hint}\n\n微信返回：${message || '未提供错误信息'}`, showCancel: false })
  } })
}
async function uploadInspirationImage(path: string, replaceGenerated = false) {
  const imageMessageId = addImageMessage(path, '正在上传灵感图片…', 'uploading')
  busy.value = true
  let uploadedAssetId: number | null = null
  const previousGeneratedAssetId = replaceGenerated ? generatedAssetId.value : null
  try {
    const result = await uploadReference(path, projectId.value, versionId.value)
    const id = Number(result?.assetId)
    if (!Number.isFinite(id) || id <= 0) throw new Error('图片上传成功但没有返回作品编号')
    uploadedAssetId = id
    activateReferenceImageMode()
    referenceAssetId.value = id
    // Show the local image immediately. Replace it with the server-controlled
    // preview in the background so a slow media-token request cannot stall the
    // conversation turn.
    updateImageMessage(imageMessageId, { text: '已上传灵感图片', imageUrl: path, imageAssetId: id, imageState: 'ready' })
    void freshAssetPreview(id).then(storedPreview => {
      if (storedPreview) updateImageMessage(imageMessageId, { imageUrl: storedPreview, imageState: 'ready' })
    })
    if (replaceGenerated) {
      // Keep the current result visible until the user supplies the new
      // instruction. The old generated asset remains in the works library,
      // and the selected product/material/size stay attached to this session.
      replacementImagePending.value = true
      replacementPrompt.value = ''
      phase.value = 'result'
      chatStage.value = 'need_additional_detail'
      chatQuickReplies.value = []
      await saveCreativeEventBestEffort('inspiration', 'image_reference_replaced', {
        productType: selectedProduct.value?.name,
        productKey: selectedProduct.value?.key,
        material: material.value,
        productSize: productSize.value,
        inputAssetId: id,
        previousGeneratedAssetId,
        fileType: 'image',
      })
      addMessage('assistant', '新参考图已上传，产品方向保持不变。请补充这次生成要求，我再调用图生图。')
      uni.showToast({ title: '图片已上传，请补充提示词', icon: 'success' })
      // Release the upload lock; the replacement panel now owns the next
      // explicit action and the shared chat composer stays locked.
      busy.value = false
      return
    }
    await saveCreativeEventBestEffort('inspiration', 'image_inspiration_uploaded', {
      productType: selectedProduct.value?.name,
      inputAssetId: id,
      fileType: 'image',
      // Persist the optional text supplement with the upload event so session
      // restoration has the same brief regardless of upload order.
      inspirationText: inspirationText.value.trim(),
    })
    uni.showToast({ title: '图片已留存', icon: 'success' })
    // Keep the interaction lock through the synthetic image chat turn. If we
    // release it here, a user can select the product/material while this turn
    // is still writing the server brief; the two requests then race and the
    // same uploaded image can receive different product context.
    await sendChatTurn('我已上传灵感图片', { type: 'image', value: String(id), label: '已上传灵感图片' }, { skipUserMessage: true })
  } catch (error: any) {
    // Once the asset id exists, the file is already safely stored. A later
    // chat continuation may fail independently and must not make a valid
    // uploaded image look broken or force the user to upload it again.
    if (!uploadedAssetId) updateImageMessage(imageMessageId, { imageState: 'failed', text: '这张灵感图片上传失败' })
    const message = error?.message || '图片上传失败'
    // Toast 文案长度有限，网络上传错误改用弹窗，避免关键的微信错误被截断。
    uni.showModal({
      title: uploadedAssetId
        ? (replaceGenerated ? '图片已上传，重新生成失败' : '图片已上传，对话暂时中断')
        : '图片上传失败',
      content: uploadedAssetId
        ? `${message}\n\n图片已保存，当前产品方向未改变，请稍后重试。`
        : message,
      showCancel: false,
    })
  }
  finally { busy.value = false }
}
async function submitImageInspiration() {
  if (!referenceAssetId.value) return
  addMessage('user', '已上传一张灵感图片')
  await saveEvent('inspiration', 'image_inspiration_confirmed', { productType: selectedProduct.value?.name, inputAssetId: referenceAssetId.value })
  addMessage('assistant', '图片已收到。你希望它用什么材质？')
  phase.value = 'material'
}
async function chooseMaterial(value: MaterialOption) {
  material.value = value.name
  materialChoice.value = value.name
  addMessage('user', value.name)
  await saveEvent('material', 'material_selected', { productType: selectedProduct.value?.name, material: value.name, materialNote: value.note })
  await generateImageAfterMaterialSelection()
}
function recommendedMaterial() {
  return currentMaterials.value[0] || null
}
async function chooseRecommendedMaterial() {
  const recommendation = recommendedMaterial()
  if (!recommendation) {
    uni.showToast({ title: '暂时无法推荐材质，请手动选择', icon: 'none' })
    return
  }
  material.value = recommendation.name
  materialChoice.value = 'recommend'
  addMessage('user', '你帮我推荐材质')
  await saveEvent('material', 'material_selected', { productType: selectedProduct.value?.name, material: recommendation.name, materialNote: recommendation.note, recommended: true })
  addMessage('assistant', `根据${selectedProduct.value?.name || '当前产品'}的结构和工艺，我推荐${recommendation.name}。${recommendation.note}`)
  await generateImageAfterMaterialSelection()
}

async function generateImageAfterMaterialSelection() {
  if (!productSize.value) {
    addMessage('assistant', '材质已确认。这件产品想做多大？例如 60×60×3mm、直径 80mm 或 A5；不确定时可以按推荐规格。')
    phase.value = 'size'
    return
  }
  addMessage('assistant', '材质和尺寸已确认，现在生成产品图。')
  await generateProductImage()
}

async function saveCreativeEventBestEffort(step: string, eventType: string, payload: Record<string, any> = {}) {
  if (!sessionId.value) return
  try {
    await saveEvent(step, eventType, payload)
  } catch (error) {
    console.warn('[conversation-create] event persistence skipped', { step, eventType, error })
  }
}

async function completeGeneratedProductImage(result: any, generationPrompt: string) {
  if (!selectedProduct.value) throw new Error('当前产品信息已失效，请重新选择产品')
  const assetId = Number(result?.assetId || result?.id)
  if (!Number.isFinite(assetId) || assetId <= 0) throw new Error('产品图没有保存成功，请重新生成')
  pendingImageJobId.value = null
  pendingGenerationPrompt.value = ''
  generatedAssetId.value = assetId
  persistProfessionalSubmissionContext(assetId, result?.productNo)
  previewUrl.value = imageUrl(result) || await freshAssetPreview(assetId)
  referenceAnalysis.value = String(result?.referenceAnalysis || '')
  let productForm = selectedProduct.value.key || 'general'
  try {
    productForm = sharedProductFormProfile(selectedProduct.value).key || productForm
  } catch (error) {
    // Event metadata must never turn a successfully saved image into a
    // misleading generation failure. Keep the catalog key as a safe fallback.
    console.warn('[conversation-create] product profile metadata fallback', error)
  }
  await saveCreativeEventBestEffort('image', 'image_generated', { jobId: result?.jobId, productType: selectedProduct.value.name, material: material.value, productSize: productSize.value, prompt: generationPrompt, sourcePrompt: prompt.value, generatedAssetId: generatedAssetId.value, previewUrl: previewUrl.value, mode: mode.value, referenceAssetId: referenceAssetId.value, inspirationText: inspirationText.value, referenceStrategy: isReferenceImageMode() ? 'direct_single_pass' : 'text_to_image', productForm, referenceAnalysis: result?.referenceAnalysis || '', referenceAnalysisSource: result?.referenceAnalysisSource || '' })
  addMessage('assistant', '产品视觉已经生成并保存。下一步请生成生产模拟图或 3D 原型，完成后才能提交审核和申请打样。')
  setImageResultQuickReplies()
  phase.value = 'result'
  await scrollToSection('result-output')
}

function setImageResultQuickReplies() {
  replacementImagePending.value = false
  replacementPrompt.value = ''
  chatStage.value = 'image_ready'
  chatQuickReplies.value = [
    { label: '满意，生成生产模拟图', type: 'multiview', value: '' },
    { label: '不满意，告诉我怎么改', type: 'refine', value: '' },
    { label: '重新上传图片生成', type: 'replace_image', value: '' },
    { label: '生成 3D 原型', type: 'model', value: '' },
  ]
}

async function generateReplacementImage() {
  const note = replacementPrompt.value.trim()
  if (!note || busy.value) return
  if (!referenceAssetId.value) {
    uni.showToast({ title: '请先上传新的参考图片', icon: 'none' })
    return
  }
  const previousAssetId = generatedAssetId.value
  inspirationText.value = note
  replacementImagePending.value = false
  replacementPrompt.value = ''

  // 先把当前已生成的原图/三视图记入留痕，再清空当前输出，旧结果不丢失。
  rememberCurrentOutputs()
  clearGeneratedOutputForNewDirection()
  phase.value = 'image'
  chatStage.value = 'ready_for_image'
  chatQuickReplies.value = []

  await saveCreativeEventBestEffort('inspiration', 'image_reference_replacement_prompt', {
    prompt: note,
    inputAssetId: referenceAssetId.value,
    previousGeneratedAssetId: previousAssetId,
    productType: selectedProduct.value?.name,
    productKey: selectedProduct.value?.key,
    material: material.value,
    productSize: productSize.value,
  })

  addMessage('user', `新参考图生成要求：${note}`)
  addMessage('assistant', '好的，我会保持当前产品方向，根据新参考图重新生成。')
  await generateProductImage()
}

function cancelReplacementImage() {
  replacementImagePending.value = false
  replacementPrompt.value = ''
  setImageResultQuickReplies()
}

async function completeRefinedProductImage(result: any, generationPrompt: string, note: string) {
  const sourceAssetId = generatedAssetId.value
  if (!selectedProduct.value || !sourceAssetId) throw new Error('当前产品图已失效，请重新生成')
  const newAssetId = Number(result?.assetId || result?.id)
  if (!Number.isFinite(newAssetId) || newAssetId <= 0) throw new Error('修改后的产品图没有保存成功，请重试')
  rememberCurrentOutputs()
  generatedAssetId.value = newAssetId
  persistProfessionalSubmissionContext(newAssetId, result?.productNo)
  previewUrl.value = imageUrl(result) || await freshAssetPreview(newAssetId)
  referenceAnalysis.value = String(result?.referenceAnalysis || referenceAnalysis.value || '')
  multiviewImages.value = []
  simulationAssetId.value = null
  simulationImage.value = null
  multiviewBundleId.value = null
  multiviewBundleNo.value = ''
  multiviewBundleStatus.value = ''
  multiviewBundleComment.value = ''
  clearModelGeneration()
  await saveCreativeEventBestEffort('image', 'image_refined', {
    previousAssetId: sourceAssetId,
    generatedAssetId: newAssetId,
    previewUrl: previewUrl.value,
    refinementNote: note,
    optimizedPrompt: generationPrompt,
    productType: selectedProduct.value.name,
    material: material.value,
    productSize: productSize.value,
    referenceAnalysis: result?.referenceAnalysis || '',
    referenceAnalysisSource: result?.referenceAnalysisSource || '',
  })
  addMessage('user', `补充修改：${note}`)
  addMessage('assistant', '新的产品视觉已经生成，旧版本仍保留在作品库。你可以继续修改，或生成生产模拟图和 3D。')
  cancelRefinement()
  setImageResultQuickReplies()
  await scrollToSection('result-output')
}

const imageGeneration = useImageGeneration({
  selectedProduct,
  productKey: computed(() => selectedProduct.value?.key),
  productCategory: computed(() => selectedProduct.value?.categoryName || selectedProduct.value?.categoryKey),
  productType: computed(() => selectedProduct.value?.name),
  material,
  productSize,
  prompt,
  inspirationText,
  mode,
  referenceAssetId,
  projectId,
  versionId,
  generatedAssetId,
  productNo,
  previewUrl,
  referenceAnalysis,
  busy,
  busyMessage,
  imageGenerationStage,
  pendingImageJobId,
  pendingGenerationPrompt,
  ensureAiPolicy: ensureAiPolicyForImage,
  requireSession: () => Boolean(requireSession()),
  saveEvent,
  saveEventBestEffort: saveCreativeEventBestEffort,
  freshAssetPreview,
  onGenerated: completeGeneratedProductImage,
  onRefined: completeRefinedProductImage,
})

async function generateProductImage() {
  if (!(await ensureCredit('image'))) return
  try {
    await imageGeneration.generateProductImage()
  } catch (error: any) {
    if (isAuthenticationError(error)) return
    uni.showModal({ title: '产品图未生成', content: imageGeneration.generationFailureMessage(error), showCancel: false })
  }
}

async function resumePendingImageGeneration() {
  try {
    await imageGeneration.resumePendingImageGeneration()
  } catch (error: any) {
    if (isAuthenticationError(error)) return
    uni.showModal({ title: '生成进度暂时无法读取', content: imageGeneration.generationFailureMessage(error), showCancel: false })
  }
}

function updateMultiViewChatState() {
  if (multiviewBundleStatus.value === 'approved') {
    chatStage.value = 'multiview_approved'
    chatQuickReplies.value = [
      { label: '申请打样', type: 'bundle_production', value: '' },
      { label: '继续生成 3D', type: 'model', value: '' },
    ]
  } else if (multiviewBundleStatus.value === 'review') {
    chatStage.value = 'multiview_review'
    chatQuickReplies.value = [
      { label: '继续生成 3D', type: 'model', value: '' },
      { label: '查看我的作品', type: 'works', value: '' },
    ]
  } else if (multiviewBundleStatus.value === 'rejected') {
    chatStage.value = 'multiview_rejected'
    chatQuickReplies.value = [
      { label: '重新提交审核', type: 'bundle_review', value: '' },
      { label: '继续生成 3D', type: 'model', value: '' },
    ]
  } else {
    chatStage.value = 'multiview_ready'
    chatQuickReplies.value = [
      { label: '提交生产模拟图审核', type: 'bundle_review', value: '' },
      { label: '继续生成 3D', type: 'model', value: '' },
    ]
  }
}

const multiViewGeneration = useMultiViewGeneration({
  selectedProduct,
  productKey: computed(() => selectedProduct.value?.key),
  productCategory: computed(() => selectedProduct.value?.categoryName || selectedProduct.value?.categoryKey),
  productType: computed(() => selectedProduct.value?.name),
  material,
  productSize,
  prompt,
  generatedAssetId,
  projectId,
  versionId,
  busy,
  busyMessage,
  multiviewImages,
  simulationAssetId,
  simulationImage,
  multiviewBundleId,
  multiviewBundleNo,
  multiviewBundleStatus,
  multiviewBundleComment,
  multiviewBundleSubmitting,
  pendingMultiViewJobId,
  pendingMultiViewInputAssetId,
  pendingMultiViewPrompt,
  ensureAiPolicy: ensureAiPolicyForImage,
  saveEvent,
  saveEventBestEffort: saveCreativeEventBestEffort,
  freshAssetPreview,
  updateMultiViewChatState,
  onGenerated: async () => {
    addMessage('assistant', '生产模拟图已保存为一个作品包：完整横向图用于查看，正面、侧面和背面切片用于建模。先提交整包审核，审核通过后就可以申请打样；如果审核未通过，我会把原因保留在这里。')
    phase.value = 'multiview'
    await scrollToSection('multiview-output')
  },
})

const { hasCompleteThreeViews } = multiViewGeneration

async function generateMultiView() {
  if (!(await ensureCredit('multiview'))) return
  try {
    await multiViewGeneration.generateMultiView()
  } catch (error: any) {
    uni.showToast({ title: error?.message || '生产模拟图生成失败', icon: 'none' })
  }
}

async function resumePendingMultiViewGeneration() {
  try {
    await multiViewGeneration.resumePendingMultiViewGeneration()
  } catch (error: any) {
    uni.showToast({ title: error?.message || '生产模拟图生成进度暂时无法读取', icon: 'none' })
  }
}

async function restoreCurrentMultiViewBundle() {
  try {
    await multiViewGeneration.restoreCurrentMultiViewBundle()
  } catch (error: any) {
    uni.showToast({ title: error?.message || '生产模拟图审核状态暂时无法读取', icon: 'none' })
  }
}

async function submitMultiViewReview() {
  try {
    await multiViewGeneration.submitMultiViewReview()
  } catch (error: any) {
    uni.showToast({ title: error?.message || '提交生产模拟图审核失败', icon: 'none' })
  }
}

function applyMultiViewProduction() {
  multiViewGeneration.applyMultiViewProduction()
}

const modelGeneration = useModelGeneration({
  selectedProduct,
  productKey: computed(() => selectedProduct.value?.key),
  productType: computed(() => selectedProduct.value?.name),
  material,
  productSize,
  prompt,
  generatedAssetId,
  projectId,
  versionId,
  multiviewImages,
  hasCompleteThreeViews,
  multiviewBundleStatus,
  // 3D 建模默认走单图（原图）模式，不再依赖三视图或人工审核通过。
  // 三视图建模降级为「可选增强」，此处保持关闭即可用原图直接生成 3D。
  useMultiViewInput: computed(() => false),
  busy,
  busyMessage,
  modelInputMode,
  modelTask,
  modelRefreshing,
  ensureThreeDimensionalPolicy,
  saveEvent,
  onSubmitted: async (_task, context) => {
    const inputLabel = context.inputMode === 'multiview' ? '生产模拟图建模' : '单图建模'
    addMessage('assistant', `${inputLabel}任务已提交，完成后会出现在作品库。你可以在那里预览、评审并申请打样。`)
    chatStage.value = 'model_running'
    chatQuickReplies.value = [{ label: '查看我的作品', type: 'works', value: '' }]
    phase.value = 'model'
    await scrollToSection('model-output')
  },
  onSucceeded: async () => {
    addMessage('assistant', '3D 模型已经生成并保存到作品库，可以继续评审、申请打样或提交商品化报价。')
    chatStage.value = 'model_ready'
    chatQuickReplies.value = [
      { label: '申请打样 / 商品化', type: 'commercial', value: '' },
      { label: '查看我的作品', type: 'works', value: '' },
    ]
    if (phase.value === 'model') await scrollToSection('model-output')
  },
  onFailed: () => {
    addMessage('assistant', '3D 建模没有完成，失败原因已保存。可以检查产品图后重新提交。')
  },
})

const {
  normalizedModelProgress,
  isModelTaskSucceeded,
  isModelTaskFailed,
  isModelTaskTerminal,
  modelTaskTitle,
  modelInputLabel,
  modelTaskDescription,
  modelTaskDetail,
  setModelTask,
  stopModelPolling,
  refreshModelTask,
  scheduleModelPolling,
  generateModel,
  clearModelGeneration,
} = modelGeneration

async function generateModelGuarded() {
  if (!(await ensureCredit('model'))) return
  await generateModel()
}

const conversationChat = useConversationChat({
  sessionId,
  busy,
  chatSending,
  quickReplySubmitting,
  chatInput,
  chatQuickReplies,
  awaitingGenerationConfirmation,
  chatStage,
  autoGenerationInFlight,
  productSize,
  productSizeRecommended,
  generatedAssetId,
  phase,
  selectedProduct,
  inspirationText,
  referencePath,
  referenceAssetId,
  ensureSession,
  applyChatBrief,
  addMessage,
  addAssistantMessage,
  setChatThinking,
  setGenerationConfirmationReplies,
  hasReferenceImage,
  activateReferenceImageMode,
  preserveReferenceImageMode,
  hasCompleteLocalGenerationBrief,
  chooseRecommendedSizeLocally,
  recommendedProductSize: () => localRecommendedProductSize(selectedProduct.value),
  saveCreativeEventBestEffort,
  generateProductImage,
  pickInspirationImage,
  pickReplacementImage,
  generateMultiView,
  submitMultiViewReview,
  applyMultiViewProduction,
  generateModel: async () => { await generateModel() },
  openCommercial,
  goWorks,
  startRefinement,
  showTemplateDeveloping,
  removeOptimisticMessage: id => { messages.value = messages.value.filter(item => item.id !== id) },
  clearChatDraft,
  onMissingText: () => { uni.showToast({ title: '请在下方输入框告诉我你的想法', icon: 'none' }) },
  onChatError: (message, error) => {
    if (isAuthenticationError(error)) return
    uni.showModal({ title: '对话暂时中断', content: message, showCancel: false })
  },
})
const {
  sendChatTurn,
  handleQuickReply,
  submitChatInput,
} = conversationChat

async function regenerateWithRefinement() {
  try {
    await imageGeneration.regenerateWithRefinement(refinementNote.value)
  } catch (error: any) {
    if (isAuthenticationError(error)) return
    uni.showToast({ title: error?.message || '重新生成失败，请稍后重试', icon: 'none' })
  }
}

function imageUrl(item: any) {
  const raw = String(item?.previewUrl || item?.imageUrl || item?.fileUrl || item?.url || item?.accessUrl || '')
  if (/^https?:\/\//i.test(raw)) return raw
  return raw.startsWith('/') ? apiUrl(raw) : ''
}
async function previewMessageImage(item: Message) {
  let url = item.imageUrl || ''
  if (!url && item.imageAssetId) url = await freshAssetPreview(item.imageAssetId)
  if (!url) {
    uni.showToast({ title: item.imageState === 'failed' ? '图片上传失败，请重新选择' : '图片还在加载，请稍候', icon: 'none' })
    return
  }
  if (!item.imageUrl) updateImageMessage(item.id, { imageUrl: url, imageState: 'ready' })
  uni.previewImage({ current: url, urls: [url] })
}
let copyingMessageText = false

function clipboardText(value: unknown) {
  // Keep line breaks/tabs, but remove control characters that can make the
  // native clipboard reject an otherwise valid string.
  return String(value ?? '').replace(/[\u0000-\u0008\u000b\u000c\u000e-\u001f\u007f]/g, '').trim()
}

function invokeClipboardApi(api: { setClipboardData: (options: WechatClipboardOptions) => void }, data: string) {
  return new Promise<void>((resolve, reject) => {
    try {
      const options: WechatClipboardOptions = {
        data,
        success: () => resolve(),
        fail: (error) => reject(error),
      }
      api.setClipboardData(options)
    } catch (error) {
      reject(error)
    }
  })
}

async function writeClipboardText(data: string) {
  let firstError: unknown
  try {
    const nativeWx = typeof wx !== 'undefined' ? wx : undefined
    if (nativeWx && typeof nativeWx.setClipboardData === 'function') {
      await invokeClipboardApi({ setClipboardData: nativeWx.setClipboardData.bind(nativeWx) }, data)
      return true
    }
  } catch (error) {
    firstError = error
    if (isClipboardPrivacyError(error)) throw error
  }

  try {
    await new Promise<void>((resolve, reject) => {
      try {
        uni.setClipboardData({
          data,
          showToast: false,
          success: () => resolve(),
          fail: (error) => reject(error),
        })
      } catch (error) {
        reject(error)
      }
    })
    return false
  } catch (error) {
    throw firstError || error
  }
}

function isClipboardPrivacyError(error: unknown) {
  const raw = String((error as any)?.errMsg || (error as any)?.message || '')
  return /privacy agreement|privacy policy|scope is not declared|隐私协议|隐私指引/i.test(raw)
}

function clipboardFailureMessage(error: any) {
  const raw = String(error?.errMsg || error?.message || '').trim()
  console.warn('[clipboard] setClipboardData failed', { errMsg: raw, errCode: error?.errCode })
  if (isClipboardPrivacyError(error)) return '小程序隐私指引尚未声明剪贴板，请联系管理员配置；也可长按文字复制'
  if (/not support|not available|undefined|not a function|navigator\.clipboard/i.test(raw)) return '当前环境不支持复制，请在微信小程序中操作'
  if (/auth|permission|denied|forbidden|拒绝/i.test(raw)) return '剪贴板权限被系统拒绝，请允许后重试'
  return '复制失败，可长按文字复制'
}

async function copyMessageText(item: Message) {
  const value = clipboardText(item.text)
  if (!value || copyingMessageText) return
  copyingMessageText = true
  try {
    const nativeToastShown = await writeClipboardText(value)
    if (!nativeToastShown) uni.showToast({ title: '已复制', icon: 'success' })
  } catch (error) {
    uni.showToast({ title: clipboardFailureMessage(error), icon: 'none' })
  } finally {
    copyingMessageText = false
  }
}

async function previewMultiViewImage(item: SeedreamMultiViewImage) {
  let current = imageUrl(item)
  if (!current && Number(item.assetId) > 0) current = await freshAssetPreview(Number(item.assetId))
  if (!current) {
    uni.showToast({ title: '视图还在加载，请稍候', icon: 'none' })
    return
  }
  const urls = multiviewImages.value.map(imageUrl).filter(Boolean)
  uni.previewImage({ current, urls: urls.length ? urls : [current] })
}

async function previewSimulationImage() {
  let current = simulationImageUrl.value
  if (!current && simulationAssetId.value) current = await freshAssetPreview(simulationAssetId.value)
  if (!current) {
    uni.showToast({ title: '生产模拟图还在加载，请稍候', icon: 'none' })
    return
  }
  if (simulationImage.value && !simulationImage.value.previewUrl) simulationImage.value = { ...simulationImage.value, previewUrl: current }
  uni.previewImage({ current, urls: [current] })
}

function previewImage() { if (previewUrl.value) uni.previewImage({ current: previewUrl.value, urls: [previewUrl.value] }) }
function startRefinement() {
  if (!generatedAssetId.value) {
    uni.showToast({ title: '当前产品图未保存成功，请先重新生成', icon: 'none' })
    return
  }
  refinementNote.value = ''
  refiningImage.value = true
}
function cancelRefinement() {
  refiningImage.value = false
  refinementNote.value = ''
}

function restart() {
  if (busy.value || saving.value) {
    uni.showToast({ title: '当前正在保存或生成，请稍候', icon: 'none' })
    return
  }
  uni.showModal({
    title: '重新开始创作',
    content: '当前进度会保留在创作记录中，并为你新建一份空白创作。',
    confirmText: '重新开始',
    success: result => {
      if (!result.confirm) return
      persistChatDraft()
      uni.redirectTo({ url: '/pages/conversation-create/index?new=1' })
    },
  })
}

watch(chatInput, scheduleChatDraftSave)
watch(generatedAssetId, assetId => {
  if (assetId) persistProfessionalSubmissionContext(assetId)
  else uni.removeStorageSync(PROFESSIONAL_SUBMISSION_CONTEXT_KEY)
})
onLoad(options => {
  campaignContext.value = campaignFromStorage()
  const parsedSessionId = Number(options?.sessionId || 0)
  requestedSessionId.value = Number.isFinite(parsedSessionId) && parsedSessionId > 0 ? parsedSessionId : null
  const campaignNeedsSession = Boolean(campaignContext.value && !Number(campaignContext.value.sessionId))
  const campaignHasSession = Boolean(Number(campaignContext.value?.sessionId || 0))
  historyRequested.value = String(options?.history || '') === '1'
  forceNewSession.value = String(options?.new || '') === '1'
    || campaignNeedsSession
    || (!requestedSessionId.value && !historyRequested.value && !campaignHasSession)
  revisionPromptRequested.value = String(options?.revision || '') === '1'
})
onMounted(async () => {
  if (!requireSession()) return
  if (!messages.value.length) addMessage('assistant', '你好，我会像一位产品设计师一样，一步一步把你的想法整理成可生成、可建模、可打样的文创产品。')
  await loadProductCatalog()
  if (!(await ensureSession())) return
  restoreChatDraft()
  loadResultHistory()
  void refreshResultHistoryUrls()
  void loadStepTimeline()
  void loadCreditRules()
  void loadCreditBalance()
  if (revisionPromptRequested.value) {
    const revision = uni.getStorageSync('product_revision_prompt')
    const createdAt = Number(revision?.createdAt || 0)
    if (revision?.text && Date.now() - createdAt < 30 * 60 * 1000) chatInput.value = String(revision.text)
    uni.removeStorageSync('product_revision_prompt')
  }
  if (historyRequested.value) void openConversationHistory()
  if (!messages.value.length) addMessage('assistant', '你好，我会像一位产品设计师一样，一步一步把你的想法整理成可生成、可建模、可打样的文创产品。')
  await attachCampaignToConversation()
  if (awaitingGenerationConfirmation.value && !chatQuickReplies.value.length) setGenerationConfirmationReplies()
  if (!chatQuickReplies.value.length && chatStage.value !== 'need_additional_detail') setInitialChatReplies()
  if (pendingImageJobId.value && !generatedAssetId.value) void resumePendingImageGeneration()
  else if (pendingMultiViewJobId.value && !hasCompleteThreeViews.value) void resumePendingMultiViewGeneration()
  if (phase.value === 'multiview' && hasCompleteThreeViews.value) await restoreCurrentMultiViewBundle()
  if (phase.value === 'model' && modelTask.value && !isModelTaskTerminal.value) void scheduleModelPolling(true)
  if (phase.value === 'result') {
    // A restored replacement flow intentionally has no quick replies while
    // the user is entering the new prompt.
    if (!replacementImagePending.value) setImageResultQuickReplies()
    await scrollToSection('result-output')
  }
  else if (phase.value === 'multiview') await scrollToSection('multiview-output')
  else if (phase.value === 'model') await scrollToSection('model-output')
})
onHide(persistChatDraft)
onUnload(persistChatDraft)
onUnmounted(() => { persistChatDraft(); resolvePolicyDialog(false); stopModelPolling() })

// 从审核/打样/生产等子页面返回时，刷新作品包审核状态与 3D 进度，保证「提交审核 → 打样」串联状态及时更新。
onShow(() => {
  if (!projectId.value || !sessionId.value) return
  if (phase.value === 'multiview' && hasCompleteThreeViews.value) void restoreCurrentMultiViewBundle()
  if (phase.value === 'model' && modelTask.value && !isModelTaskTerminal.value) void scheduleModelPolling(true)
})
</script>

<style scoped lang="scss">
.page{min-height:100vh;padding-bottom:116rpx;background:linear-gradient(180deg,#f7f3ed 0%,#f1ece4 100%);color:#332d28}.topbar{position:fixed;z-index:5;top:0;left:0;right:0;display:flex;align-items:center;gap:12rpx;padding:18rpx 26rpx calc(16rpx + env(safe-area-inset-top));border-bottom:1rpx solid rgba(116,96,75,.12);background:rgba(247,243,237,.96);backdrop-filter:blur(14rpx)}.back{width:48rpx;height:48rpx;color:#6d5f52;font-size:58rpx;line-height:38rpx;text-align:center}.topbar>view:nth-child(2){display:flex;flex:1;flex-direction:column;gap:4rpx}.eyebrow{color:#668071;font-size:14rpx;font-weight:900;letter-spacing:2rpx}.top-title{font-family:"Songti SC","STSong",serif;font-size:29rpx;font-weight:800}.save-state{color:#88988b;font-size:15rpx}.chat{height:calc(100vh - 132rpx);box-sizing:border-box;padding:126rpx 24rpx 26rpx}.intro-line{margin:0 2rpx 20rpx;padding:12rpx 14rpx;border-left:3rpx solid #b58b69;background:#f3eee6;color:#84786c;font-size:15rpx;line-height:1.5}.message-row{display:flex;align-items:flex-start;gap:9rpx;margin:17rpx 0}.message-row.user{justify-content:flex-end}.avatar{display:grid;place-items:center;flex:0 0 48rpx;width:48rpx;height:48rpx;border-radius:15rpx;background:#5e7c6d;color:#fff;font-family:"Songti SC","STSong",serif;font-size:25rpx}.bubble{max-width:78%;padding:14rpx 16rpx;border:1rpx solid #e2d8cb;border-radius:17rpx;background:#fffdfa;box-shadow:0 6rpx 15rpx rgba(80,61,42,.045)}.bubble text{color:#534940;font-size:20rpx;line-height:1.55}.user .bubble{border-color:#a9bdae;background:#e5efe7}.user .bubble text{color:#4f685b}.choice-panel,.input-panel,.summary-panel,.result-panel{margin:22rpx 0 26rpx;padding:19rpx;border:1rpx solid #e2d9ce;border-radius:22rpx;background:rgba(255,253,249,.9);box-shadow:0 10rpx 25rpx rgba(79,60,41,.06)}.choice-title{display:block;color:#403831;font-family:"Songti SC","STSong",serif;font-size:29rpx;font-weight:800}.choice-note{display:block;margin-top:7rpx;color:#8c8075;font-size:16rpx;line-height:1.5}.choice-grid,.product-grid,.material-grid{display:grid;gap:10rpx;margin-top:15rpx}.choice-card{display:grid;grid-template-columns:50rpx minmax(0,1fr) 20rpx;align-items:center;gap:10rpx;padding:13rpx;border:1rpx solid #e4dbd0;border-radius:16rpx;background:#fffefa}.choice-mark,.product-mark{display:grid;place-items:center;width:47rpx;height:47rpx;border-radius:14rpx;background:#e8f0e8;color:#5e806e;font-family:"Songti SC","STSong",serif;font-size:26rpx;font-weight:800}.choice-card view{display:flex;min-width:0;flex-direction:column;gap:4rpx}.choice-card view text:first-child{color:#463d35;font-size:21rpx;font-weight:800}.choice-card view text:last-child{color:#92867a;font-size:15rpx;line-height:1.4}.choice-arrow{color:#a16f59;font-size:33rpx}.product-grid{grid-template-columns:1fr 1fr}.product-card{display:flex;min-height:177rpx;flex-direction:column;padding:14rpx;border:1rpx solid #e5dbce;border-radius:17rpx;background:#fffefa}.product-card:active,.choice-card:active,.next-card:active{background:#f4efe7}.product-card:nth-child(2n) .product-mark{background:#f7e8df;color:#a96750}.product-card:nth-child(3n) .product-mark{background:#f5edd9;color:#947144}.product-name{margin-top:10rpx;color:#443a32;font-size:20rpx;font-weight:850}.product-desc{margin-top:5rpx;color:#8b7f73;font-size:14rpx;line-height:1.4}.product-process{margin-top:auto;color:#8c6e59;font-size:14rpx;font-weight:800}.text-input{width:100%;min-height:190rpx;box-sizing:border-box;margin-top:16rpx;padding:14rpx;border:1rpx solid #ddd2c5;border-radius:15rpx;background:#fbf9f5;color:#443b33;font-size:20rpx;line-height:1.6}.input-foot{display:flex;align-items:center;justify-content:space-between;margin-top:12rpx;color:#a09387;font-size:14rpx}.dark-button,.outline-button{height:76rpx;margin-top:15rpx;border-radius:14rpx;font-size:21rpx;font-weight:800}.dark-button{background:#3f3933;color:#fff}.dark-button::after,.outline-button::after,.link-button::after{border:0}.dark-button[disabled]{opacity:.48}.full-button{width:100%}.image-picker{display:flex;align-items:center;justify-content:center;height:300rpx;margin-top:16rpx;overflow:hidden;border:1rpx dashed #b5a796;border-radius:17rpx;background:#faf7f1}.image-picker>view{display:flex;align-items:center;flex-direction:column;gap:8rpx;color:#96897b}.image-picker>view text:first-child{font-size:62rpx;line-height:1}.image-picker image{width:100%;height:100%}.material-grid{grid-template-columns:1fr 1fr}.material-card{display:grid;grid-template-columns:36rpx minmax(0,1fr) 22rpx;align-items:center;gap:9rpx;min-height:74rpx;padding:11rpx;border:1rpx solid #e2d8cc;border-radius:15rpx;background:#fffefa}.material-card.active{border-color:#80a28f;background:#eef5ee}.swatch{width:32rpx;height:32rpx;border:1rpx solid rgba(100,80,58,.16);border-radius:10rpx}.material-card view:nth-child(2){display:flex;min-width:0;flex-direction:column;gap:4rpx}.material-card view text:first-child{color:#493f36;font-size:18rpx;font-weight:800}.material-card view text:last-child{color:#94877b;font-size:13rpx;line-height:1.3}.check{color:#56816c;font-size:21rpx;font-weight:900}.style-section{margin-top:17rpx}.style-section>text{color:#72675c;font-size:16rpx;font-weight:800}.pill-row{display:flex;flex-wrap:wrap;gap:8rpx;margin-top:9rpx}.pill{padding:9rpx 12rpx;border:1rpx solid #e1d7cb;border-radius:999rpx;background:#fffefa;color:#897d71;font-size:15rpx}.pill.active{border-color:#6e907e;background:#e7f0e8;color:#4d715f;font-weight:800}.summary-card{display:grid;gap:0;margin-top:15rpx;border-top:1rpx solid #e6ddd2}.summary-card>view{display:grid;grid-template-columns:110rpx 1fr;gap:10rpx;padding:12rpx 0;border-bottom:1rpx solid #eee7df}.summary-card text:first-child{color:#9c8b7d;font-size:15rpx}.summary-card text:last-child{color:#4c4239;font-size:17rpx;line-height:1.45}.summary-note,.result-tip{display:block;margin-top:14rpx;color:#82766a;font-size:16rpx;line-height:1.55}.link-button{display:block;margin:13rpx auto 0;padding:0;background:transparent;color:#93705d;font-size:16rpx}.result-kicker{display:block;color:#9d7a5e;font-size:14rpx;font-weight:900;letter-spacing:2rpx}.result-image{width:100%;height:430rpx;margin-top:15rpx;border-radius:17rpx;background:#eee7dc}.result-placeholder{display:flex;align-items:center;justify-content:center;height:260rpx;margin-top:15rpx;flex-direction:column;gap:9rpx;border-radius:17rpx;background:linear-gradient(145deg,#d9e7dc,#ead9cc);color:#557365}.result-placeholder text:first-child{font-family:"Songti SC","STSong",serif;font-size:62rpx}.result-placeholder text:last-child{font-size:16rpx}.next-grid{display:grid;gap:10rpx;margin-top:17rpx}.next-card{display:grid;grid-template-columns:48rpx minmax(0,1fr) 18rpx;align-items:center;gap:10rpx;padding:13rpx;border:1rpx solid #e2d8cd;border-radius:15rpx;background:#fffefa}.next-card>text:first-child{display:grid;place-items:center;width:44rpx;height:44rpx;border-radius:13rpx;background:#edf3eb;color:#5e806e;font-family:"Songti SC","STSong",serif;font-size:24rpx;font-weight:800}.next-card view{display:flex;min-width:0;flex-direction:column;gap:4rpx}.next-card view text:first-child{color:#473d35;font-size:19rpx;font-weight:800}.next-card view text:last-child{color:#92867a;font-size:14rpx}.next-card>text:last-child{color:#a16f59;font-size:31rpx}.view-grid{display:grid;grid-template-columns:1fr 1fr;gap:10rpx;margin-top:15rpx}.view-card{overflow:hidden;border:1rpx solid #e2d8cd;border-radius:14rpx;background:#fffefa}.view-card image,.view-placeholder{display:block;width:100%;height:190rpx;background:#eee8df}.view-placeholder{display:flex;align-items:center;justify-content:center;flex-direction:column;gap:5rpx;color:#817367;font-size:15rpx}.view-card>text:last-child{display:block;padding:8rpx 10rpx;color:#6f6257;font-size:15rpx;font-weight:800}.model-success{display:flex;align-items:center;gap:14rpx;margin-top:18rpx;padding:16rpx;border-radius:16rpx;background:#e8f0e9}.model-success>text{display:grid;place-items:center;width:74rpx;height:74rpx;border-radius:22rpx;background:#5f7d6e;color:#fff;font-family:"Songti SC","STSong",serif;font-size:29rpx;font-weight:800}.model-success view{display:flex;flex:1;flex-direction:column;gap:6rpx}.model-success view text:first-child{color:#4c6e5c;font-size:20rpx;font-weight:800}.model-success view text:last-child{color:#789082;font-size:14rpx;line-height:1.4}.model-progress{margin-top:15rpx;padding:13rpx;border:1rpx solid #dbe7dc;border-radius:14rpx;background:#f7fbf6}.model-progress>view:first-child{display:flex;justify-content:space-between;color:#54715f;font-size:15rpx;font-weight:800}.model-progress-track{height:12rpx;margin-top:10rpx;overflow:hidden;border-radius:999rpx;background:#dbe8dd}.model-progress-value{height:100%;border-radius:inherit;background:#648875;transition:width .35s ease}.model-error{display:block;margin-top:12rpx;padding:11rpx;border-radius:12rpx;background:#fff0ec;color:#a05543;font-size:14rpx;line-height:1.45}.outline-button{border:1rpx solid #9ab4a2;background:#f7fbf6;color:#557564}.loading-bar{position:fixed;z-index:7;right:20rpx;bottom:115rpx;left:20rpx;padding:12rpx 14rpx;border:1rpx solid #d9c8b5;border-radius:13rpx;background:#fff7eb;color:#96704f;font-size:15rpx;text-align:center;box-shadow:0 8rpx 20rpx rgba(81,58,35,.12)}.bottom-actions{position:fixed;z-index:6;right:0;bottom:0;left:0;display:flex;justify-content:space-around;padding:13rpx 20rpx calc(13rpx + env(safe-area-inset-bottom));border-top:1rpx solid rgba(110,91,70,.14);background:rgba(247,243,237,.96);backdrop-filter:blur(13rpx)}.bottom-actions button{margin:0;background:transparent;color:#6f6256;font-size:16rpx}.bottom-actions button::after{border:0}
.catalog-tools{margin-top:15rpx;padding:12rpx;border:1rpx solid #e6ddd2;border-radius:15rpx;background:#f8f4ed}.catalog-search{box-sizing:border-box;width:100%;height:66rpx;padding:0 13rpx;border:1rpx solid #ded4c7;border-radius:11rpx;background:#fffefa;color:#4c433a;font-size:18rpx}.catalog-categories{margin-top:10rpx;white-space:nowrap}.catalog-categories>view{display:flex;gap:7rpx}.catalog-category{display:inline-block;padding:7rpx 10rpx;border:1rpx solid #ded5c9;border-radius:9rpx;background:#fffefa;color:#897d72;font-size:14rpx}.catalog-category.active{border-color:#72917f;background:#e7f0e7;color:#4e705e;font-weight:800}.catalog-count{display:block;margin-top:9rpx;color:#907d6f;font-size:13rpx}.catalog-empty{margin-top:15rpx;padding:34rpx 16rpx;border:1rpx dashed #d8cbbd;border-radius:15rpx;background:#faf7f1;color:#8f8276;font-size:17rpx;text-align:center}.product-card{min-height:187rpx}.product-category-name{margin-top:9rpx;color:#9c8879;font-size:12rpx}.product-name{margin-top:4rpx;line-height:1.35}.product-desc,.product-process{display:-webkit-box;overflow:hidden;-webkit-box-orient:vertical}.product-desc{-webkit-line-clamp:2}.product-process{font-size:13rpx;line-height:1.35;-webkit-line-clamp:2}
.category-entry-grid{display:grid;grid-template-columns:1fr 1fr;gap:10rpx;margin-top:15rpx}.category-entry{display:grid;grid-template-columns:44rpx minmax(0,1fr) 15rpx;align-items:center;gap:8rpx;min-height:112rpx;padding:12rpx;border:1rpx solid #dfd6ca;border-radius:15rpx;background:#fffefa}.category-entry:active{background:#f1f5ef}.category-entry-mark{display:grid;place-items:center;width:42rpx;height:42rpx;border-radius:12rpx;background:#e7f0e8;color:#567665;font-family:"Songti SC","STSong",serif;font-size:23rpx;font-weight:800}.category-entry view{display:flex;min-width:0;flex-direction:column;gap:5rpx}.category-entry view text:first-child{overflow:hidden;color:#4d433b;font-size:17rpx;font-weight:850;text-overflow:ellipsis;white-space:nowrap}.category-entry view text:last-child{color:#97887b;font-size:12rpx}.category-entry>text:last-child{color:#aa7a61;font-size:27rpx}.catalog-result-title{display:block;margin:16rpx 2rpx 0;color:#6a5c4e;font-size:18rpx;font-weight:850}
.recommendation-card{border-color:#a8beab;background:#f0f7ef}.recommendation-mark{display:grid;place-items:center;width:32rpx;height:32rpx;border-radius:10rpx;background:#5d806b;color:#fff;font-size:18rpx;font-weight:850}.recommendation-pill{border-color:#8cad98;background:#edf5ed;color:#4f715d;font-weight:850}
.refinement-panel{margin-top:16rpx;padding:15rpx;border:1rpx solid #d8c9b7;border-radius:15rpx;background:#f8f3eb}.refinement-panel>text:first-child{display:block;color:#5c5044;font-size:19rpx;font-weight:850}.refinement-input{min-height:130rpx;margin-top:10rpx;font-size:18rpx}.refinement-panel .dark-button{height:64rpx;margin:0;font-size:17rpx}
.food-direction-note{display:block;margin-top:14rpx;padding:12rpx;border-left:4rpx solid #b37b4d;border-radius:0 10rpx 10rpx 0;background:#fbf2e5;color:#795b42;font-size:16rpx;line-height:1.55}
.policy-mask{position:fixed;z-index:20;inset:0;display:flex;align-items:center;justify-content:center;padding:38rpx;background:rgba(24,29,26,.58);box-sizing:border-box}.policy-dialog{width:100%;max-height:80vh;overflow:hidden;border-radius:18rpx;background:#fffdfa;box-shadow:0 20rpx 50rpx rgba(25,31,27,.3)}.policy-dialog-head{display:flex;align-items:center;justify-content:space-between;padding:22rpx 22rpx 13rpx;border-bottom:1rpx solid #ece4d9}.policy-dialog-head text:first-child{color:#3d3831;font-size:24rpx;font-weight:850}.policy-dialog-head text:last-child{color:#a36e57;font-size:14rpx}.policy-dialog-title{display:block;padding:18rpx 22rpx 7rpx;color:#332e29;font-family:"Songti SC","STSong",serif;font-size:29rpx;font-weight:850}.policy-dialog-copy{box-sizing:border-box;width:100%;height:270rpx;padding:0 22rpx 18rpx}.policy-dialog-copy text{color:#6f665c;font-size:17rpx;line-height:1.7}.policy-dialog-actions{display:flex;gap:10rpx;padding:14rpx 22rpx calc(18rpx + env(safe-area-inset-bottom));border-top:1rpx solid #eee7de;background:#fffdfa}.policy-dialog-actions button{flex:1;height:78rpx;margin:0;border-radius:10rpx;font-size:18rpx;font-weight:850}.policy-dialog-actions button::after{border:0}.policy-cancel{border:1rpx solid #ded5c9;background:#f7f3ed;color:#827568}.policy-confirm{background:#3f3933;color:#fff}
.topbar-actions{display:flex;align-items:center;gap:10rpx}.previous-button{height:46rpx;margin:0;padding:0 12rpx;border:1rpx solid #bfd0c1;border-radius:9rpx;background:#f3f8f3;color:#527463;font-size:14rpx;line-height:46rpx}.previous-button::after{border:0}.previous-button[disabled],.bottom-actions button[disabled]{opacity:.55}
.chat-experience .choice-panel,.chat-experience .input-panel{display:none}.chat-command-panel{margin:18rpx 0 24rpx;padding:15rpx;border:1rpx solid #dfd5c9;border-radius:18rpx;background:rgba(255,253,249,.94);box-shadow:0 8rpx 20rpx rgba(79,60,41,.05)}.chat-stage-label{display:block;color:#837568;font-size:15rpx;line-height:1.4}.quick-reply-list{display:flex;flex-wrap:wrap;gap:8rpx;margin-top:12rpx}.quick-reply{height:62rpx;margin:0;padding:0 14rpx;border:1rpx solid #a9c1ad;border-radius:13rpx;background:#eff6ef;color:#4f705e;font-size:16rpx;line-height:62rpx}.quick-reply::after{border:0}.quick-reply[disabled]{opacity:.5}.chat-input-row{display:flex;align-items:center;gap:8rpx;margin-top:12rpx}.chat-upload-button,.chat-send-button{flex:0 0 auto;height:66rpx;margin:0;border-radius:12rpx;font-size:17rpx;line-height:66rpx}.chat-upload-button{width:66rpx;padding:0;border:1rpx solid #d5c9bc;background:#faf6ef;color:#806f61;font-size:30rpx}.chat-send-button{padding:0 15rpx;background:#3f3933;color:#fff}.chat-input{flex:1;box-sizing:border-box;height:66rpx;padding:0 13rpx;border:1rpx solid #d9cec1;border-radius:12rpx;background:#fbf9f5;color:#443b33;font-size:18rpx}.chat-send-button::after,.chat-upload-button::after{border:0}.chat-send-button[disabled]{opacity:.45}
.thinking-row{display:flex;align-items:flex-start;gap:9rpx;margin:17rpx 0 18rpx;animation:thinking-enter .24s ease-out}.thinking-avatar{animation:thinking-breathe 1.8s ease-in-out infinite;box-shadow:0 0 0 6rpx rgba(94,124,109,.08)}.thinking-bubble{max-width:78%;padding:13rpx 16rpx;border:1rpx solid #d4e0d5;border-radius:17rpx 17rpx 17rpx 7rpx;background:#f8fcf8;box-shadow:0 7rpx 17rpx rgba(73,102,81,.07)}.thinking-title-row{display:flex;align-items:center;gap:9rpx}.thinking-title{color:#4d705c;font-size:19rpx;font-weight:850}.thinking-detail{display:block;margin-top:5rpx;color:#8a9b8d;font-size:15rpx;line-height:1.4}.thinking-dots{display:flex;align-items:center;gap:4rpx;height:22rpx}.thinking-dot{width:7rpx;height:7rpx;border-radius:50%;background:#6e967c;animation:thinking-dot-bounce 1.25s ease-in-out infinite}.thinking-dot:nth-child(2){animation-delay:.16s}.thinking-dot:nth-child(3){animation-delay:.32s}.quick-reply[disabled],.chat-upload-button[disabled],.chat-send-button[disabled]{opacity:.72;filter:none}.quick-reply[disabled]{border-color:#c4d5c6;background:#f1f7f1;color:#779180}.chat-upload-button[disabled]{border-color:#d9d5cc;background:#f6f4ef;color:#998f83}.chat-send-button[disabled]{background:#7b877f;color:#fff}.dark-button[disabled]{opacity:.72;background:#68746d;color:#fff}.loading-bar{display:flex;align-items:center;justify-content:center;gap:9rpx}.loading-spinner{width:22rpx;height:22rpx;border:3rpx solid #e8d8c7;border-top-color:#ad7e5d;border-radius:50%;animation:loading-spin .8s linear infinite}@keyframes thinking-enter{from{opacity:0;transform:translateY(8rpx)}to{opacity:1;transform:translateY(0)}}@keyframes thinking-breathe{0%,100%{transform:translateY(0);box-shadow:0 0 0 6rpx rgba(94,124,109,.08)}50%{transform:translateY(-2rpx);box-shadow:0 0 0 10rpx rgba(94,124,109,.03)}}@keyframes thinking-dot-bounce{0%,60%,100%{opacity:.35;transform:translateY(0) scale(.85)}30%{opacity:1;transform:translateY(-4rpx) scale(1)}}@keyframes loading-spin{to{transform:rotate(360deg)}}
</style>

<style scoped lang="scss">
/* Mobile workshop skin based on the supplied WeChat design. */
.page.chat-experience {
  --workshop-green: #35bda5;
  --workshop-green-deep: #299f8c;
  --workshop-mint: #eefaf8;
  min-height: 100vh;
  padding: 0;
  background: linear-gradient(155deg, #fff 0%, #f7fcfb 42%, #eaf8f5 100%);
  color: #202522;
}

.workshop-nav {
  position: fixed;
  z-index: 40;
  top: 0;
  right: 0;
  left: 0;
  display: grid;
  grid-template-columns: 100rpx minmax(0, 1fr) 260rpx;
  align-items: end;
  height: calc(118rpx + env(safe-area-inset-top));
  box-sizing: border-box;
  padding: calc(34rpx + env(safe-area-inset-top)) 24rpx 17rpx;
  border-bottom: 1rpx solid rgba(25, 126, 108, .08);
  background: rgba(255, 255, 255, .96);
  box-shadow: 0 7rpx 24rpx rgba(35, 113, 98, .045);
  backdrop-filter: blur(18rpx);
}
.workshop-nav-title {
  overflow: hidden;
  color: #151918;
  font-size: 34rpx;
  font-weight: 800;
  text-align: center;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.workshop-nav-actions { display: flex; align-items: center; justify-content: flex-end; gap: 13rpx; }
.workshop-nav-button { display: grid; place-items: center; width: 58rpx; height: 58rpx; color: #222927; line-height: 1; }
.back-button { justify-self: start; font-size: 58rpx; font-weight: 300; }
.history-button { display: flex; flex: 0 0 auto; align-items: center; gap: 6rpx; height: 58rpx; color: #56736a; font-size: 21rpx; }
.history-button text:first-child { font-size: 32rpx; }
.workshop-action-button { padding: 10rpx 0 10rpx 12rpx; color: #56736a; font-size: 21rpx; }

.history-mask { position: fixed; z-index: 90; inset: 0; display: flex; align-items: flex-end; background: rgba(13,28,24,.4); }
.history-sheet { display: flex; flex-direction: column; width: 100%; height: 78vh; box-sizing: border-box; padding: 30rpx 28rpx calc(34rpx + env(safe-area-inset-bottom)); border-radius: 28rpx 28rpx 0 0; background: #f8fbfa; box-shadow: 0 -12rpx 40rpx rgba(17,55,46,.14); }
.history-sheet-head { display: flex; flex-shrink: 0; align-items: center; justify-content: space-between; gap: 20rpx; }
.history-sheet-head>view:first-child { display: flex; min-width: 0; flex-direction: column; }
.history-sheet-head>view:first-child text:first-child { color: #17231f; font-size: 34rpx; font-weight: 800; }
.history-sheet-head>view:first-child text:last-child { margin-top: 8rpx; color: #84928d; font-size: 20rpx; }
.history-close { display: flex; align-items: center; justify-content: center; width: 58rpx; height: 58rpx; flex: 0 0 auto; color: #60706a; font-size: 45rpx; line-height: 1; }
.history-new { display: flex; flex-shrink: 0; align-items: center; justify-content: center; gap: 10rpx; width: 100%; height: 82rpx; margin: 26rpx 0 22rpx; border: 0; border-radius: 16rpx; background: #176f61; color: #fff; font-size: 25rpx; font-weight: 700; line-height: 82rpx; }
.history-new::after { border: 0; }.history-new text:first-child { font-size: 34rpx; font-weight: 400; }
.history-search { flex-shrink: 0; box-sizing: border-box; width: 100%; height: 72rpx; margin-bottom: 20rpx; padding: 0 22rpx; border: 1rpx solid #dce9e3; border-radius: 14rpx; background: #fff; color: #24312d; font-size: 25rpx; }
.history-retry { margin-top: 16rpx; background: #e0f1ec; color: #287666; font-size: 24rpx; }
.history-list { flex: 1; min-height: 0; height: 0; }
.history-item { display: flex; align-items: center; gap: 18rpx; min-height: 116rpx; box-sizing: border-box; margin-bottom: 14rpx; padding: 18rpx 20rpx; border: 2rpx solid #e1ebe7; border-radius: 18rpx; background: #fff; }
.history-item.current { border-color: #78c9b9; background: #eef9f6; }
.history-mark { display: flex; flex: 0 0 68rpx; align-items: center; justify-content: center; width: 68rpx; height: 68rpx; border-radius: 18rpx; background: #e0f1ec; color: #287666; font-size: 29rpx; font-weight: 800; }
.history-copy { display: flex; flex: 1; min-width: 0; flex-direction: column; gap: 10rpx; }
.history-copy>view { display: flex; align-items: center; justify-content: space-between; gap: 14rpx; min-width: 0; }
.history-copy>view text:first-child { display: -webkit-box; flex: 1; min-width: 0; overflow: hidden; color: #24312d; font-size: 25rpx; font-weight: 750; line-height: 36rpx; -webkit-line-clamp: 2; -webkit-box-orient: vertical; }
.history-copy>view text:last-child { flex: 0 0 auto; color: #9aa5a1; font-size: 18rpx; }
.history-copy>text { overflow: hidden; color: #7d8985; font-size: 20rpx; text-overflow: ellipsis; white-space: nowrap; }
.history-current { flex: 0 0 auto; padding: 7rpx 10rpx; border-radius: 9rpx; background: #d7eee8; color: #337c6d; font-size: 17rpx; }.history-arrow { flex: 0 0 auto; color: #8a9893; font-size: 39rpx; }
.history-loading,.history-empty { display: flex; height: 300rpx; align-items: center; justify-content: center; color: #82908b; font-size: 22rpx; }
.history-empty { flex-direction: column; gap: 12rpx; }.history-empty text:first-child { color: #52615c; font-size: 27rpx; font-weight: 700; }.history-empty text:last-child { color: #929d99; font-size: 20rpx; }

.chat {
  height: 100vh;
  box-sizing: border-box;
  padding: calc(142rpx + env(safe-area-inset-top)) 38rpx 20rpx;
  background: transparent;
}
.workspace-intro, .ai-disclosure { display: none; }
.message-row { gap: 16rpx; margin: 29rpx 0; }
.message-row.user { justify-content: flex-end; }
.message-avatar {
  display: block;
  flex: 0 0 54rpx;
  width: 54rpx;
  height: 54rpx;
  border: 0;
  border-radius: 16rpx;
  background: transparent;
  box-shadow: none;
}
.message-content { max-width: 82%; }
.message-meta {
  gap: 9rpx;
  min-height: 42rpx;
  margin: 2rpx 4rpx 8rpx;
  color: #171c1a;
  font-size: 28rpx;
  font-weight: 700;
}
.message-meta text:last-child { color: #9aa39f; font-size: 19rpx; font-weight: 400; }
.user .message-meta { justify-content: flex-end; font-size: 27rpx; }
.bubble {
  padding: 22rpx 28rpx;
  border: 1rpx solid #d8f1ed;
  border-radius: 32rpx;
  background: #fff;
  box-shadow: 0 0 14rpx rgba(30, 211, 186, .1);
}
.bubble text { color: rgba(22, 27, 25, .82); font-size: 24rpx; line-height: 1.6; }
.user .bubble { border-color: #d8f1ed; border-radius: 32rpx; background: #fff; }
.user .bubble text { color: rgba(22, 27, 25, .82); }
.message-actions { display: none; }
.image-bubble { width: 100%; max-width: 560rpx; padding: 10rpx; }
.message-image, .message-image-loading { height: 360rpx; border-radius: 24rpx; background: #edf7f5; }
.thinking-row { gap: 16rpx; margin: 29rpx 0; }
.thinking-content { max-width: 82%; }
.thinking-bubble {
  padding: 21rpx 27rpx;
  border: 1rpx solid #d8f1ed;
  border-radius: 32rpx;
  background: #fff;
  box-shadow: 0 0 14rpx rgba(30, 211, 186, .1);
}
.thinking-title { color: #397a6d; font-size: 23rpx; }
.thinking-detail { color: #788782; font-size: 20rpx; }

.output-surface {
  margin: 30rpx 36rpx 30rpx 70rpx;
  padding: 0;
  border: 0;
  border-radius: 0;
  background: transparent;
  box-shadow: none;
}
.output-header { align-items: flex-start; margin-bottom: 13rpx; }
.surface-kicker { color: #8a9692; font-size: 18rpx; letter-spacing: 0; }
.surface-title { margin-top: 6rpx; color: #303936; font-size: 24rpx; font-weight: 600; }
.output-status { padding-top: 4rpx; color: #5e8e81; font-size: 17rpx; }
.status-check { width: 29rpx; height: 29rpx; background: #dff5ef; color: var(--workshop-green-deep); font-size: 18rpx; }
.visual-frame {
  margin-top: 15rpx;
  overflow: hidden;
  border: 1rpx solid #dcf0ec;
  border-radius: 32rpx;
  background: #fff;
  box-shadow: 0 0 15rpx rgba(22, 203, 178, .08);
}
.result-image { height: 420rpx; background: #fff; }
.result-placeholder { height: 310rpx; background: #fff; }
.visual-badge { top: 17rpx; left: 17rpx; border: 0; border-radius: 18rpx; background: rgba(37, 168, 145, .88); font-size: 17rpx; }
.output-info { padding: 15rpx 4rpx 4rpx; }
.output-info view text:first-child { font-size: 23rpx; }
.output-info view text:last-child { margin-top: 5rpx; color: #66736e; font-size: 19rpx; }
.output-open { color: var(--workshop-green-deep); font-size: 18rpx; }
.result-tool-row { display: grid; grid-template-columns: repeat(5, minmax(0, 1fr)); gap: 6rpx; margin-top: 24rpx; }
.result-tool { display: flex; align-items: center; min-width: 0; flex-direction: column; gap: 9rpx; color: #596762; font-size: 17rpx; }
.result-tool-icon {
  display: grid;
  place-items: center;
  width: 49rpx;
  height: 49rpx;
  border: 2rpx solid #7eb7a9;
  border-radius: 12rpx;
  background: #f8fffd;
  color: #4d9e8b;
  font-size: 28rpx;
  font-weight: 700;
}
.result-tool.primary .result-tool-icon { background: #e5f8f3; color: #268d78; }
.result-tool .tool-3d { font-size: 17rpx; }
.result-tool text { overflow: hidden; width: 100%; text-align: center; text-overflow: ellipsis; white-space: nowrap; }

.simulation-frame, .view-card, .model-summary, .bundle-review-state { border-color: #d8eeea; background: #fff; }
.simulation-frame { border-radius: 28rpx; }
.view-card { border-radius: 20rpx; }
.dark-button { background: linear-gradient(135deg, #45cdb4, #2aa991); }
.outline-button { border-color: #8fcbbc; background: #f6fffc; color: #328d7b; }

.composer-dock {
  right: 0;
  bottom: 0;
  left: 0;
  padding: 9rpx 38rpx calc(22rpx + env(safe-area-inset-bottom));
  border-top: 0;
  background: linear-gradient(180deg, rgba(244, 252, 250, 0), rgba(244, 252, 250, .96) 17%, #f4fcfa 42%);
  box-shadow: none;
  backdrop-filter: blur(15rpx);
}
.composer-context { min-height: 30rpx; color: #75847f; font-size: 18rpx; }
.context-live { background: #54cdb5; }
.quick-reply-list { height: 69rpx; min-height: 69rpx; margin-top: 8rpx; }
.quick-reply-track { height: 69rpx; gap: 12rpx; padding: 0 2rpx; }
.quick-reply {
  min-height: 55rpx;
  padding: 0 20rpx;
  border: 1rpx solid #e8f0ee;
  border-radius: 28rpx;
  background: rgba(255, 255, 255, .92);
  color: #596662;
  font-size: 20rpx;
  box-shadow: 0 4rpx 12rpx rgba(42, 113, 98, .035);
}
.quick-reply-mark { border-radius: 50%; background: #dff5ef; color: #299c88; }
.quick-reply.confirm { border-color: #9edbcd; background: #ecfbf7; color: #257f6d; }
.quick-reply.secondary { border-color: #d5e7e2; background: #fff; color: #55736b; }
.category-suggestion { gap: 11rpx; padding: 0 18rpx; }
.suggestion-dot { width: 14rpx; height: 14rpx; flex: none; border-radius: 50%; background: #56d3ba; }
.chat-input-row { gap: 13rpx; margin-top: 6rpx; }
.chat-upload-button, .chat-send-button { width: 72rpx; height: 72rpx; border-radius: 20rpx; line-height: 72rpx; }
.chat-upload-button { border: 0; background: linear-gradient(145deg, #54d9c0, #35b69f); color: #fff; font-size: 49rpx; }
.chat-input {
  height: 78rpx;
  min-height: 78rpx;
  max-height: 78rpx;
  padding: 13rpx 83rpx 9rpx 26rpx;
  border: 2rpx solid #70d8c3;
  border-radius: 40rpx;
  background: #fff;
  color: #25302d;
  font-size: 23rpx;
  line-height: 34rpx;
  box-shadow: 0 4rpx 17rpx rgba(25, 178, 151, .12);
}
.chat-send-button { margin-left: -85rpx; border: 0; background: transparent; color: #69cbb7; font-size: 35rpx; }
.chat-send-button.ready { background: transparent; color: #24ad91; }
.composer-footer { display: none; }
.loading-bar { right: 38rpx; bottom: calc(194rpx + env(safe-area-inset-bottom)); left: 38rpx; border-color: #c9e9e1; border-radius: 25rpx; background: #f8fffd; color: #4d756b; }
.chat-bottom-spacer { height: calc(275rpx + env(safe-area-inset-bottom)); }
.chat-bottom-spacer.has-quick-replies { height: calc(320rpx + env(safe-area-inset-bottom)); }
.chat-bottom-spacer.has-replacement-panel { height: calc(320rpx + env(safe-area-inset-bottom)); }

@media (max-width: 360px) {
  .workshop-nav { grid-template-columns: 105rpx minmax(0, 1fr) 180rpx; padding-right: 15rpx; padding-left: 15rpx; }
  .workshop-action-button { padding-left: 8rpx; }
  .chat { padding-right: 25rpx; padding-left: 25rpx; }
  .output-surface { margin-left: 58rpx; }
  .composer-dock { padding-right: 25rpx; padding-left: 25rpx; }
}
</style>

<style scoped lang="scss">
/* The conversation page is a focused workspace: the transcript stays clear,
 * while the composer and project state remain available at the edges. */
.page.chat-experience {
  --ink: #26332d;
  --ink-soft: #738079;
  --line: #e2e8e3;
  --paper: #f5f7f5;
  --surface: #ffffff;
  --green: #3f6958;
  --green-soft: #e9f2ec;
  --orange: #c76f53;
  --orange-soft: #fff0e9;
  min-height: 100vh;
  box-sizing: border-box;
  padding-bottom: calc(108rpx + env(safe-area-inset-bottom));
  background: var(--paper);
  color: var(--ink);
}

.workspace-intro-top,
.output-header,
.output-info,
.composer-context,
.composer-footer,
.refinement-heading,
.progress-row {
  display: flex;
  align-items: center;
}

.surface-kicker {
  display: block;
  color: #84938b;
  font-size: 11rpx;
  font-weight: 900;
  letter-spacing: 1.8rpx;
}

.chat {
  height: 100vh;
  box-sizing: border-box;
  padding: 24rpx 28rpx 24rpx;
}
.chat-bottom-spacer {
  display: block;
  width: 100%;
  height: calc(300rpx + env(safe-area-inset-bottom));
  flex: 0 0 auto;
}
.chat-bottom-spacer.has-quick-replies {
  height: calc(430rpx + env(safe-area-inset-bottom));
}
.chat-bottom-spacer.has-replacement-panel {
  height: calc(360rpx + env(safe-area-inset-bottom));
}
.workspace-intro { margin: 6rpx 0 18rpx; }
.workspace-intro-top { justify-content: space-between; gap: 10rpx; }
.online-mark { display: flex; align-items: center; gap: 7rpx; color: var(--green); font-size: 13rpx; font-weight: 850; }
.online-dot { width: 10rpx; height: 10rpx; border-radius: 50%; background: #6faa82; box-shadow: 0 0 0 5rpx rgba(111, 170, 130, .12); }
.workspace-ref { overflow: hidden; color: #a0aaa4; font-size: 12rpx; text-overflow: ellipsis; white-space: nowrap; }
.workspace-title { display: block; margin-top: 13rpx; color: var(--ink); font-family: "Songti SC", "STSong", serif; font-size: 35rpx; font-weight: 800; line-height: 1.25; }
.workspace-subtitle { display: block; max-width: 630rpx; margin-top: 7rpx; color: var(--ink-soft); font-size: 15rpx; line-height: 1.5; }
.brief-strip { display: flex; flex-wrap: wrap; gap: 7rpx; margin-top: 13rpx; }
.brief-chip { display: inline-flex; align-items: center; gap: 6rpx; padding: 6rpx 9rpx; border: 1rpx solid #cdded2; border-radius: 8rpx; background: #edf5ef; color: var(--green); font-size: 12rpx; }
.brief-chip text:first-child { color: #8ca296; }
.brief-chip.muted { border-color: #e2e7e3; background: #fff; color: #84918a; }
.campaign-strip { display: flex; align-items: flex-start; justify-content: space-between; gap: 10rpx; margin-top: 13rpx; padding: 10rpx 11rpx; border: 1rpx solid #c7dccb; border-radius: 11rpx; background: #f2f8f2; }
.campaign-strip>view { display: flex; min-width: 0; flex: 1; flex-direction: column; gap: 3rpx; }
.campaign-strip>view text:first-child { color: #66806e; font-size: 11rpx; font-weight: 900; letter-spacing: 1.2rpx; }
.campaign-strip>view text:nth-child(2) { overflow: hidden; color: #3e5949; font-size: 15rpx; font-weight: 850; text-overflow: ellipsis; white-space: nowrap; }
.campaign-strip>view text:last-child { overflow: hidden; color: #789081; font-size: 11rpx; text-overflow: ellipsis; white-space: nowrap; }
.campaign-strip>text { flex: 0 0 auto; padding: 5rpx 6rpx; border-radius: 7rpx; background: #dcecdf; color: #4e745c; font-size: 11rpx; font-weight: 850; white-space: nowrap; }
.ai-disclosure { margin: 0 0 22rpx; }

.message-row { display: flex; align-items: flex-start; gap: 10rpx; margin: 20rpx 0; }
.message-row.user { justify-content: flex-end; }
.message-avatar { display: grid; place-items: center; flex: 0 0 46rpx; width: 46rpx; height: 46rpx; border-radius: 14rpx; font-family: "Songti SC", "STSong", serif; font-size: 22rpx; font-weight: 850; }
.assistant-avatar { background: var(--green); color: #fff; box-shadow: 0 5rpx 12rpx rgba(54, 93, 74, .18); }
.user-avatar { background: #f7e5dc; color: #a45d48; font-family: -apple-system, BlinkMacSystemFont, "PingFang SC", sans-serif; font-size: 16rpx; }
.message-content { display: flex; min-width: 0; max-width: 82%; flex-direction: column; align-items: flex-start; }
.user .message-content { align-items: flex-end; }
.message-meta { display: flex; align-items: center; gap: 8rpx; margin: 0 4rpx 8rpx; color: #849089; font-size: 19rpx; }
.message-meta text:last-child { color: #a5afa9; }
.bubble { max-width: 100%; box-sizing: border-box; padding: 18rpx 20rpx; border: 1rpx solid #e1e8e2; border-radius: 7rpx 16rpx 16rpx 16rpx; background: var(--surface); box-shadow: 0 6rpx 17rpx rgba(51, 72, 60, .045); }
.bubble text { color: #3f4d45; font-size: 28rpx; line-height: 1.65; }
.user .bubble { border-color: #c3d5c8; border-radius: 16rpx 7rpx 16rpx 16rpx; background: #e8f2eb; }
.user .bubble text { color: #436052; }
.image-bubble { width: 100%; max-width: 540rpx; padding: 10rpx; }
.message-image, .message-image-loading { display: block; width: 100%; height: 360rpx; overflow: hidden; border-radius: 10rpx; background: #dfe9e1; }
.message-image-loading { display: flex; align-items: center; justify-content: center; color: #759080; font-size: 20rpx; }
.message-image-footer { display: flex; align-items: center; justify-content: space-between; gap: 10rpx; padding: 9rpx 3rpx 1rpx; }
.message-image-footer text:first-child { overflow: hidden; color: #6f8176; font-size: 18rpx; line-height: 1.35; text-overflow: ellipsis; white-space: nowrap; }
.message-image-footer text:first-child.failed { color: #b46350; }
.message-image-reselect { flex: 0 0 auto; color: #a16f59 !important; font-size: 18rpx !important; font-weight: 800; }
.message-actions { display: flex; justify-content: flex-end; margin-top: 8rpx; }
.message-copy { padding: 3rpx 2rpx; color: #789184 !important; font-size: 18rpx !important; line-height: 1.3 !important; }
.message-copy:active { color: #4f7561 !important; opacity: .72; }

.thinking-row { display: flex; align-items: flex-start; gap: 10rpx; margin: 20rpx 0; animation: thinking-enter .24s ease-out; }
.thinking-content { display: flex; min-width: 0; max-width: 82%; flex-direction: column; }
.thinking-bubble { padding: 13rpx 16rpx; border: 1rpx solid #d7e5da; border-radius: 7rpx 16rpx 16rpx 16rpx; background: #f9fcf9; box-shadow: 0 7rpx 17rpx rgba(62, 103, 76, .07); }
.thinking-title-row { display: flex; align-items: center; gap: 10rpx; }
.thinking-title { color: var(--green); font-size: 25rpx; font-weight: 850; }
.thinking-detail { display: block; margin-top: 7rpx; color: #84958b; font-size: 22rpx; line-height: 1.5; }
.thinking-dots { display: flex; align-items: center; gap: 4rpx; height: 22rpx; }
.thinking-dot { width: 7rpx; height: 7rpx; border-radius: 50%; background: #78a58a; animation: thinking-dot-bounce 1.25s ease-in-out infinite; }
.thinking-dot:nth-child(2) { animation-delay: .16s; }
.thinking-dot:nth-child(3) { animation-delay: .32s; }

.output-surface { margin: 24rpx 0 20rpx; padding: 18rpx; border: 1rpx solid #dce6df; border-radius: 18rpx; background: #fff; box-shadow: 0 12rpx 28rpx rgba(42, 67, 53, .07); }
.output-header { justify-content: space-between; gap: 12rpx; }
.surface-title { display: block; margin-top: 5rpx; color: var(--ink); font-size: 25rpx; font-weight: 850; }
.output-status { display: flex; align-items: center; gap: 5rpx; color: #6f8d7b; font-size: 12rpx; }
.status-check { display: grid; place-items: center; width: 25rpx; height: 25rpx; border-radius: 50%; background: #e6f1e9; color: var(--green); font-size: 15rpx; font-weight: 900; }
.visual-frame { position: relative; overflow: hidden; margin-top: 16rpx; border-radius: 13rpx; background: #edf0ed; }
.simulation-frame { position: relative; overflow: hidden; margin-top: 15rpx; border: 1rpx solid #d3e1d6; border-radius: 13rpx; background: #edf3ee; }
.simulation-frame image { display: block; width: 100%; height: 310rpx; background: #edf3ee; }
.simulation-placeholder { display: flex; align-items: center; justify-content: center; min-height: 150rpx; margin-top: 15rpx; padding: 18rpx; flex-direction: column; gap: 6rpx; border: 1rpx dashed #b9cfbe; border-radius: 13rpx; background: #f4f8f4; color: #62806d; text-align: center; }
.simulation-placeholder text:first-child { font-size: 17rpx; font-weight: 850; }
.simulation-placeholder text:last-child { color: #8c9c91; font-size: 13rpx; }
.result-image { display: block; width: 100%; height: 420rpx; background: #edf0ed; }
.visual-badge { position: absolute; top: 12rpx; left: 12rpx; padding: 5rpx 8rpx; border: 1rpx solid rgba(255, 255, 255, .7); border-radius: 6rpx; background: rgba(35, 53, 43, .7); color: #fff; font-size: 11rpx; font-weight: 800; }
.result-placeholder { display: flex; align-items: center; justify-content: center; height: 420rpx; flex-direction: column; gap: 8rpx; background: #e9f0eb; color: #5c7a68; }
.result-placeholder text:first-child { font-family: "Songti SC", "STSong", serif; font-size: 58rpx; }
.result-placeholder text:last-child { font-size: 14rpx; }
.output-info { justify-content: space-between; gap: 10rpx; padding: 13rpx 2rpx 3rpx; }
.output-info view { display: flex; min-width: 0; flex-direction: column; gap: 4rpx; }
.output-info view text:first-child { overflow: hidden; color: var(--ink); font-size: 18rpx; font-weight: 850; text-overflow: ellipsis; white-space: nowrap; }
.output-info view text:last-child { color: #8b9890; font-size: 13rpx; }
.output-open { flex: 0 0 auto; color: var(--orange); font-size: 13rpx; font-weight: 800; }
.output-actions { display: grid; gap: 8rpx; margin-top: 13rpx; }
.output-action { display: grid; grid-template-columns: 44rpx minmax(0, 1fr) 18rpx; align-items: center; gap: 10rpx; min-height: 66rpx; padding: 10rpx 11rpx; border: 1rpx solid #e2e9e3; border-radius: 12rpx; background: #fbfcfb; }
.output-action.primary { border-color: #b7d0be; background: #f0f7f1; }
.output-action:active { background: #edf3ee; }
.action-icon { display: grid; place-items: center; width: 42rpx; height: 42rpx; border-radius: 12rpx; background: #dcebe0; color: var(--green); font-family: "Songti SC", "STSong", serif; font-size: 21rpx; font-weight: 850; }
.action-icon.warm { background: var(--orange-soft); color: var(--orange); }
.action-icon.dark { background: #e9ecea; color: #44534b; font-family: -apple-system, BlinkMacSystemFont, "PingFang SC", sans-serif; font-size: 14rpx; }
.action-icon.gold { background: #f9f0dd; color: #a17a3e; }
.output-action view:nth-child(2) { display: flex; min-width: 0; flex-direction: column; gap: 3rpx; }
.output-action view:nth-child(2) text:first-child { color: #3d4c43; font-size: 17rpx; font-weight: 850; }
.output-action view:nth-child(2) text:last-child { color: #8b9890; font-size: 13rpx; }
.action-arrow { color: #a8b3ac; font-size: 28rpx; }
.surface-note { display: block; margin-top: 10rpx; color: #7f8d84; font-size: 14rpx; line-height: 1.5; }
.view-grid-heading { display: flex; align-items: baseline; justify-content: space-between; gap: 8rpx; margin-top: 15rpx; }
.view-grid-heading text:first-child { color: #4c6152; font-size: 16rpx; font-weight: 850; }
.view-grid-heading text:last-child { color: #93a097; font-size: 12rpx; }

.view-grid { display: grid; grid-template-columns: 1fr 1fr; gap: 9rpx; margin-top: 15rpx; }
.view-card { overflow: hidden; border: 1rpx solid #e0e8e1; border-radius: 12rpx; background: #fbfcfb; }
.view-card image, .view-placeholder { display: block; width: 100%; height: 184rpx; background: #edf1ed; }
.view-placeholder { display: flex; align-items: center; justify-content: center; flex-direction: column; gap: 5rpx; color: #829189; font-size: 13rpx; }
.view-label { display: flex; align-items: center; justify-content: space-between; gap: 5rpx; padding: 8rpx 9rpx; }
.view-label text:first-child { color: #4d5e53; font-size: 14rpx; font-weight: 850; }
.view-label text:last-child { color: #8aa493; font-size: 11rpx; }
.full-button { width: 100%; }
.dark-button, .outline-button { height: 68rpx; margin-top: 12rpx; border-radius: 11rpx; font-size: 17rpx; font-weight: 850; line-height: 68rpx; }
.dark-button { background: #354b40; color: #fff; }
.outline-button { border: 1rpx solid #b9cec0; background: #f8fbf8; color: #557464; }
.dark-button::after, .outline-button::after, .link-button::after { border: 0; }
.dark-button[disabled] { opacity: .55; }
.dark-button text { margin-left: 5rpx; font-size: 25rpx; line-height: 1; }

.model-summary { display: flex; align-items: center; gap: 13rpx; margin-top: 17rpx; padding: 14rpx; border-radius: 13rpx; background: #edf5ef; }
.model-mark { display: grid; place-items: center; flex: 0 0 62rpx; width: 62rpx; height: 62rpx; border-radius: 17rpx; background: var(--green); color: #fff; font-family: -apple-system, BlinkMacSystemFont, "PingFang SC", sans-serif; font-size: 18rpx; font-weight: 900; }
.model-summary view:last-child { display: flex; min-width: 0; flex-direction: column; gap: 5rpx; }
.model-summary view:last-child text:first-child { color: #4d6b59; font-size: 16rpx; font-weight: 850; }
.model-summary view:last-child text:last-child { color: #83958a; font-size: 13rpx; line-height: 1.4; }
.model-state { padding: 5rpx 8rpx; border-radius: 7rpx; background: #edf2ed; color: #6a8273; font-size: 12rpx; font-weight: 850; }
.model-state.done { background: #e5f2e8; color: #4f8463; }
.model-state.failed { background: #fff0ec; color: #ad5d4a; }
.model-progress { margin-top: 13rpx; padding: 13rpx; border: 1rpx solid #e0e9e1; border-radius: 12rpx; background: #fbfdfb; }
.progress-row { justify-content: space-between; color: #587161; font-size: 13rpx; font-weight: 850; }
.model-progress-track { height: 9rpx; margin-top: 10rpx; overflow: hidden; border-radius: 99rpx; background: #e1ebe3; }
.model-progress-value { height: 100%; border-radius: inherit; background: #67947a; transition: width .35s ease; }
.model-error { display: block; margin-top: 11rpx; padding: 10rpx; border-radius: 10rpx; background: #fff0ec; color: #a75948; font-size: 13rpx; line-height: 1.45; }

.bundle-review-state { display: flex; align-items: center; justify-content: space-between; gap: 10rpx; margin-top: 14rpx; padding: 12rpx 13rpx; border: 1rpx solid #dfe7e1; border-radius: 11rpx; background: #f8faf8; }
.bundle-review-state>view { display: flex; min-width: 0; flex-direction: column; gap: 4rpx; }
.bundle-review-label { color: #929e97; font-size: 11rpx; }
.bundle-review-title { color: #55665c; font-size: 16rpx; font-weight: 850; }
.bundle-review-no { overflow: hidden; max-width: 190rpx; color: #9ba59f; font-size: 10rpx; text-overflow: ellipsis; white-space: nowrap; }
.bundle-review-state.bundle-review { border-color: #ead9ad; background: #fffaf0; }
.bundle-review-state.bundle-approved { border-color: #bbd8c3; background: #eef7f0; }
.bundle-review-state.bundle-approved .bundle-review-title { color: #47745a; }
.bundle-review-state.bundle-rejected { border-color: #edc8bd; background: #fff3ef; }
.bundle-review-state.bundle-rejected .bundle-review-title { color: #a65d49; }
.bundle-review-comment { display: block; margin-top: 9rpx; padding: 10rpx 11rpx; border-left: 4rpx solid #bd6d55; border-radius: 0 9rpx 9rpx 0; background: #fff4f0; color: #965542; font-size: 13rpx; line-height: 1.55; }

.refinement-panel { margin-top: 14rpx; padding: 14rpx; border: 1rpx solid #ead7ce; border-radius: 13rpx; background: #fff9f6; }
.refinement-heading { justify-content: space-between; gap: 10rpx; }
.refinement-heading view { display: flex; flex-direction: column; gap: 5rpx; }
.refinement-heading view text:last-child { color: #684e45; font-size: 17rpx; font-weight: 850; }
.refinement-close { color: #aa806e; font-size: 28rpx; }
.replacement-help { display: block; margin-top: 9rpx; color: #8b796f; font-size: 14rpx; line-height: 1.5; }
.text-input { width: 100%; min-height: 132rpx; box-sizing: border-box; margin-top: 12rpx; padding: 12rpx; border: 1rpx solid #e5d4cc; border-radius: 10rpx; background: #fff; color: #493f3b; font-size: 17rpx; line-height: 1.55; }
.input-foot { display: flex; align-items: center; justify-content: space-between; margin-top: 9rpx; color: #a08f86; font-size: 12rpx; }
.refinement-panel .dark-button { height: 58rpx; margin: 0; padding: 0 13rpx; font-size: 15rpx; line-height: 58rpx; }

.composer-dock { position: fixed; z-index: 25; right: 0; bottom: calc(88rpx + env(safe-area-inset-bottom)); left: 0; box-sizing: border-box; padding: 13rpx 22rpx 9rpx; border-top: 1rpx solid #dfe7e1; background: rgba(255, 255, 255, .94); box-shadow: 0 -5rpx 14rpx rgba(44, 62, 51, .045); backdrop-filter: blur(12rpx); }
.composer-context { min-width: 0; gap: 7rpx; color: #64776c; font-size: 20rpx; }
.context-live { width: 9rpx; height: 9rpx; border-radius: 50%; background: #70a481; }
.context-product { overflow: hidden; max-width: 260rpx; color: #96a29b; text-overflow: ellipsis; white-space: nowrap; }
.context-working { margin-left: auto; color: var(--orange); font-size: 19rpx; }
.quick-reply-list { display: block; width: 100%; height: 64rpx; min-height: 64rpx; margin-top: 10rpx; overflow: hidden; white-space: nowrap; }
.quick-reply-track { display: flex; align-items: center; height: 64rpx; gap: 8rpx; white-space: nowrap; }
.quick-reply { display: inline-flex; align-items: center; gap: 7rpx; flex: 0 0 auto; min-height: 64rpx; padding: 0 15rpx; border: 1rpx solid #d8e5db; border-radius: 10rpx; background: #f6faf7; color: #456655; font-size: 24rpx; line-height: 1.35; }
.quick-reply.confirm { border-color: #9fc3a9; background: #eaf5ed; color: #3f7052; font-weight: 850; }
.quick-reply.secondary { border-color: #e6d5ca; background: #fff9f5; color: #9b6b57; }
.quick-reply.disabled { opacity: .55; }
.quick-reply:active { opacity: .75; }
.quick-reply-mark { display: inline-grid; place-items: center; flex: 0 0 32rpx; width: 32rpx; height: 32rpx; border-radius: 7rpx; background: #dcebe0; color: #4e7860; font-size: 18rpx; font-weight: 900; line-height: 32rpx; }
.quick-reply.confirm .quick-reply-mark { background: #4f8563; color: #fff; }
.quick-reply.secondary .quick-reply-mark { background: #f3dfd3; color: #a66751; }
.chat-input-row { display: flex; align-items: center; gap: 8rpx; margin-top: 10rpx; }
.chat-upload-button, .chat-send-button { flex: 0 0 auto; height: 76rpx; margin: 0; border-radius: 12rpx; line-height: 76rpx; }
.chat-upload-button { width: 76rpx; padding: 0; border: 1rpx solid #d9e2db; background: #f8faf8; color: #658073; font-size: 34rpx; }
.chat-send-button { width: 76rpx; padding: 0; background: #dfe7e1; color: #91a099; font-size: 32rpx; font-weight: 900; }
.chat-send-button.ready { background: var(--green); color: #fff; }
.chat-input { display: block; flex: 1; min-width: 0; height: 76rpx; min-height: 76rpx; max-height: 76rpx; box-sizing: border-box; overflow-y: auto; padding: 8rpx 17rpx; border: 1rpx solid #d9e2db; border-radius: 12rpx; background: #f8faf8; color: #33463b; font-size: 26rpx; line-height: 30rpx; }
.chat-input.input-locked { border-color: #e2e8e3; background: #f0f3f1; color: #8b9890; }
.chat-input.input-locked::placeholder { color: #9aa59e; }
.chat-input:focus { border-color: #9cbea7; background: #fff; }
.chat-send-button::after, .chat-upload-button::after { border: 0; }
.chat-send-button[disabled], .chat-upload-button[disabled] { opacity: .65; }
.composer-footer { justify-content: space-between; gap: 8rpx; margin-top: 7rpx; color: #a2ada6; font-size: 10rpx; }
.composer-footer text:first-child { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }

.loading-bar { position: fixed; z-index: 27; right: 22rpx; bottom: calc(238rpx + env(safe-area-inset-bottom)); left: 22rpx; display: flex; align-items: center; justify-content: center; gap: 9rpx; box-sizing: border-box; min-height: 52rpx; padding: 8rpx 13rpx; border: 1rpx solid #efd6c8; border-radius: 11rpx; background: #fff8f4; color: #9e6b58; font-size: 12rpx; box-shadow: 0 8rpx 19rpx rgba(111, 71, 54, .1); }
.loading-bar view:last-child { display: flex; min-width: 0; flex-direction: column; gap: 2rpx; }
.loading-title { color: #875541; font-size: 13rpx; font-weight: 850; }
.loading-spinner { width: 19rpx; height: 19rpx; border: 3rpx solid #f1dcd2; border-top-color: var(--orange); border-radius: 50%; animation: loading-spin .8s linear infinite; }

.bottom-actions { position: fixed; z-index: 28; right: 0; bottom: 0; left: 0; display: flex; align-items: center; justify-content: space-around; box-sizing: border-box; min-height: 88rpx; padding: 9rpx 24rpx calc(9rpx + env(safe-area-inset-bottom)); border-top: 1rpx solid #dfe7e1; background: rgba(248, 250, 248, .98); backdrop-filter: blur(18rpx); }
.bottom-actions button { display: flex; align-items: center; justify-content: center; gap: 5rpx; min-width: 132rpx; height: 52rpx; margin: 0; padding: 0 11rpx; border: 1rpx solid transparent; border-radius: 10rpx; background: transparent; color: #74827a; font-size: 14rpx; line-height: 52rpx; }
.bottom-actions button text { font-size: 21rpx; line-height: 1; }
.bottom-actions button::after { border: 0; }
.bottom-actions button:active { background: #edf3ee; }
.bottom-actions button[disabled] { opacity: .45; }
.bottom-actions .restart-action { border-color: #ead8ce; color: #a16b56; background: #fffaf7; }

.policy-mask { position: fixed; z-index: 50; inset: 0; display: flex; align-items: center; justify-content: center; padding: 32rpx; box-sizing: border-box; background: rgba(31, 44, 36, .62); }
.policy-dialog { width: 100%; max-height: 80vh; overflow: hidden; border: 1rpx solid #dce6df; border-radius: 17rpx; background: #fff; box-shadow: 0 22rpx 55rpx rgba(22, 38, 29, .3); }
.policy-dialog-head { display: flex; align-items: flex-start; justify-content: space-between; gap: 10rpx; padding: 18rpx 20rpx 14rpx; border-bottom: 1rpx solid #e8eee9; }
.policy-dialog-head view { display: flex; flex-direction: column; gap: 5rpx; }
.policy-dialog-head view text:last-child { color: var(--ink); font-size: 22rpx; font-weight: 850; }
.policy-dialog-head>text { color: var(--orange); font-size: 12rpx; }
.policy-dialog-title { display: block; padding: 16rpx 20rpx 7rpx; color: var(--ink); font-size: 25rpx; font-weight: 850; }
.policy-dialog-copy { width: 100%; height: 270rpx; box-sizing: border-box; padding: 0 20rpx 16rpx; }
.policy-dialog-copy text { color: #69776f; font-size: 15rpx; line-height: 1.7; }
.policy-dialog-actions { display: flex; gap: 9rpx; padding: 13rpx 20rpx calc(16rpx + env(safe-area-inset-bottom)); border-top: 1rpx solid #e8eee9; background: #fbfcfb; }
.policy-dialog-actions button { flex: 1; height: 66rpx; margin: 0; border-radius: 10rpx; font-size: 16rpx; font-weight: 850; line-height: 66rpx; }
.policy-dialog-actions button::after { border: 0; }
.policy-cancel { border: 1rpx solid #dce5de; background: #fff; color: #7c8982; }
.policy-confirm { background: #354b40; color: #fff; }

@keyframes thinking-enter { from { opacity: 0; transform: translateY(8rpx); } to { opacity: 1; transform: translateY(0); } }
@keyframes thinking-dot-bounce { 0%, 60%, 100% { opacity: .35; transform: translateY(0) scale(.85); } 30% { opacity: 1; transform: translateY(-4rpx) scale(1); } }
@keyframes loading-spin { to { transform: rotate(360deg); } }
</style>

<style scoped lang="scss">
/* Final cascade: keep the supplied workshop visual over the legacy skin. */
.page.chat-experience{min-height:100vh;padding:0;background:linear-gradient(155deg,#fff 0%,#f7fcfb 42%,#eaf8f5 100%);color:#202522}
.chat{height:100vh;box-sizing:border-box;padding:calc(210rpx + env(safe-area-inset-top)) 38rpx 20rpx;background:transparent}
.step-timeline-wrap{position:fixed;z-index:39;top:calc(118rpx + env(safe-area-inset-top));right:0;left:0;background:rgba(255,255,255,.97)}
.step-timeline{display:flex;align-items:center;gap:10rpx;box-sizing:border-box;padding:12rpx 20rpx;overflow-x:auto;border-bottom:1rpx solid rgba(25,126,108,.08);white-space:nowrap}
.step-node{display:inline-flex;flex:0 0 auto;align-items:center;gap:8rpx;padding:9rpx 16rpx;border:1rpx solid #d5ece7;border-radius:999rpx;background:#f3fbf9;color:#5b7c72}
.step-node.current{border-color:#35bda5;background:#e2f6f1;color:#1d8f7e}
.step-mark{font-size:15rpx;font-weight:900}
.step-node-text{display:flex;flex-direction:column;line-height:1.15}
.step-label{font-size:15rpx;font-weight:800}
.step-count{font-size:11rpx;color:#93a8a0;padding:2rpx 0}
.step-redo{margin-left:2rpx;padding:0 4rpx;font-size:21rpx;color:#299f8c}
.step-version-panel{padding:12rpx 20rpx 16rpx;border-bottom:1rpx solid rgba(25,126,108,.08)}
.step-version-head{display:flex;justify-content:space-between;align-items:center;margin-bottom:12rpx;font-size:22rpx;color:#5b7c72;font-weight:700}
.step-version-close{font-size:20rpx;color:#93a8a0;font-weight:400}
.step-version-list{display:flex;gap:14rpx}
.step-version-item{position:relative;flex:0 0 auto;width:132rpx;display:flex;flex-direction:column;align-items:center;gap:6rpx}
.step-version-thumb{width:120rpx;height:120rpx;border-radius:14rpx;background:#f0f5f3;border:2rpx solid transparent}
.step-version-thumb-empty{display:flex;align-items:center;justify-content:center;color:#9fb5ad;font-weight:900;font-size:32rpx}
.step-version-item.current .step-version-thumb{border-color:#35bda5}
.step-version-no{font-size:20rpx;color:#5b7c72;font-weight:700}
.step-version-current{position:absolute;top:-8rpx;right:-4rpx;padding:2rpx 10rpx;font-size:16rpx;color:#fff;background:#35bda5;border-radius:999rpx}
.multiview-retry-banner{position:fixed;z-index:39;top:calc(190rpx + env(safe-area-inset-top));right:0;left:0;display:flex;justify-content:space-between;align-items:center;gap:16rpx;box-sizing:border-box;padding:14rpx 20rpx;background:#fff7e6;border-bottom:1rpx solid #f0e0c0}
.multiview-retry-text{font-size:22rpx;color:#8a6d3b}
.multiview-retry-btn{flex:0 0 auto;padding:8rpx 20rpx;font-size:22rpx;color:#fff;background:#e6a23c;border-radius:999rpx;font-weight:700}
.result-history{margin:8rpx 36rpx 24rpx 70rpx}
.result-history-head{display:flex;flex-direction:column;gap:4rpx;margin:0 0 12rpx}
.result-history-head text:first-child{font-size:24rpx;font-weight:700;color:#243d33}
.result-history-head text:last-child{font-size:20rpx;color:#8aa098}
.history-card{display:flex;align-items:center;gap:16rpx;box-sizing:border-box;padding:14rpx;margin-bottom:12rpx;border:1rpx solid #e6efe9;border-radius:18rpx;background:#fbfdfc}
.history-thumb{width:88rpx;height:88rpx;border-radius:12rpx;background:#eef3ef;flex:0 0 auto}
.history-thumb-empty{display:flex;align-items:center;justify-content:center;font-size:28rpx;color:#9fb5ac}
.history-copy{display:flex;flex-direction:column;gap:4rpx;flex:1;min-width:0}
.history-step{font-size:22rpx;color:#35bda5}
.history-version{font-size:24rpx;font-weight:700;color:#243d33}
.history-switch{flex:0 0 auto;padding:8rpx 20rpx;font-size:22rpx;color:#35bda5;border:1rpx solid #35bda5;border-radius:999rpx}
.history-card-full{flex-direction:column;align-items:stretch;padding:16rpx}
.history-card-meta{display:flex;align-items:center;justify-content:space-between;gap:14rpx;margin-bottom:12rpx}
.history-image{width:100%;border-radius:14rpx;background:#eef3ef}
.history-image-empty{display:flex;flex-direction:column;align-items:center;justify-content:center;height:180rpx;font-size:26rpx;color:#9fb5ac;gap:8rpx}
.result-revert{margin-top:14rpx;display:flex;align-items:center;justify-content:center;padding:16rpx;border:1rpx dashed #d5e2dc;border-radius:14rpx;color:#35bda5;font-size:24rpx;font-weight:600}
.workspace-intro,.ai-disclosure{display:none}
.message-row{gap:16rpx;margin:29rpx 0}.message-row.user{justify-content:flex-end}
.message-avatar{display:block;flex:0 0 54rpx;width:54rpx;height:54rpx;border:0;border-radius:16rpx;background:transparent;box-shadow:none}
.message-content,.thinking-content{max-width:82%}
.message-meta{gap:9rpx;min-height:42rpx;margin:2rpx 4rpx 8rpx;color:#171c1a;font-size:28rpx;font-weight:700}.message-meta text:last-child{color:#9aa39f;font-size:19rpx;font-weight:400}.user .message-meta{justify-content:flex-end;font-size:27rpx}
.bubble{padding:22rpx 28rpx;border:1rpx solid #d8f1ed;border-radius:32rpx;background:#fff;box-shadow:0 0 14rpx rgba(30,211,186,.1)}.bubble text,.user .bubble text{color:rgba(22,27,25,.82);font-size:24rpx;line-height:1.6}.user .bubble{border-color:#d8f1ed;border-radius:32rpx;background:#fff}.message-actions{display:none}
.image-bubble{width:100%;max-width:560rpx;padding:10rpx}.message-image,.message-image-loading{height:360rpx;border-radius:24rpx;background:#edf7f5}
.thinking-row{gap:16rpx;margin:29rpx 0}.thinking-bubble{padding:21rpx 27rpx;border:1rpx solid #d8f1ed;border-radius:32rpx;background:#fff;box-shadow:0 0 14rpx rgba(30,211,186,.1)}.thinking-title{color:#397a6d;font-size:23rpx}.thinking-detail{color:#788782;font-size:20rpx}
.output-surface{margin:30rpx 36rpx 30rpx 70rpx;padding:22rpx 28rpx;border:1rpx solid #d8f1ed;border-radius:32rpx;background:#fff;box-shadow:0 0 14rpx rgba(30,211,186,.1)}.output-header{align-items:flex-start;margin-bottom:13rpx}.surface-kicker{color:#8a9692;font-size:18rpx;letter-spacing:0}.surface-title{margin-top:6rpx;color:#303936;font-size:24rpx;font-weight:600}.output-status{padding-top:4rpx;color:#5e8e81;font-size:17rpx}.status-check{width:29rpx;height:29rpx;background:#dff5ef;color:#299f8c;font-size:18rpx}
.visual-frame{margin-top:15rpx;overflow:hidden;border:1rpx solid #dcf0ec;border-radius:32rpx;background:#fff;box-shadow:0 0 15rpx rgba(22,203,178,.08)}.result-image{height:420rpx;background:#fff}.result-placeholder{height:310rpx;background:#fff}.visual-badge{top:17rpx;left:17rpx;border:0;border-radius:18rpx;background:rgba(37,168,145,.88);font-size:17rpx}.output-info{padding:15rpx 4rpx 4rpx}.output-info view text:first-child{font-size:23rpx}.output-info view text:last-child{margin-top:5rpx;color:#66736e;font-size:19rpx}.output-open{color:#299f8c;font-size:18rpx}
.simulation-frame,.view-card,.model-summary,.bundle-review-state{border-color:#d8eeea;background:#fff}.simulation-frame{border-radius:28rpx}.view-card{border-radius:20rpx}.dark-button{background:linear-gradient(135deg,#45cdb4,#2aa991)}.outline-button{border-color:#8fcbbc;background:#f6fffc;color:#328d7b}
.composer-dock{right:0;bottom:0;left:0;padding:9rpx 38rpx calc(22rpx + env(safe-area-inset-bottom));border-top:0;background:linear-gradient(180deg,rgba(244,252,250,0),rgba(244,252,250,.96) 17%,#f4fcfa 42%);box-shadow:none;backdrop-filter:blur(15rpx)}
.composer-context{min-height:30rpx;color:#75847f;font-size:18rpx}.context-live{background:#54cdb5}.quick-reply-list{height:69rpx;min-height:69rpx;margin-top:8rpx}.quick-reply-track{height:69rpx;gap:12rpx;padding:0 2rpx}.quick-reply{min-height:55rpx;padding:0 20rpx;border:1rpx solid #e8f0ee;border-radius:28rpx;background:rgba(255,255,255,.92);color:#596662;font-size:20rpx;box-shadow:0 4rpx 12rpx rgba(42,113,98,.035)}.quick-reply-mark{border-radius:50%;background:#dff5ef;color:#299c88}.quick-reply.confirm{border-color:#9edbcd;background:#ecfbf7;color:#257f6d}.quick-reply.secondary{border-color:#d5e7e2;background:#fff;color:#55736b}
.chat-input-row{gap:13rpx;margin-top:6rpx}.chat-upload-button,.chat-send-button{width:72rpx;height:72rpx;border-radius:20rpx;line-height:72rpx}.chat-upload-button{border:0;background:linear-gradient(145deg,#54d9c0,#35b69f);color:#fff;font-size:49rpx}.chat-input{height:78rpx;min-height:78rpx;max-height:78rpx;padding:13rpx 83rpx 9rpx 26rpx;border:2rpx solid #70d8c3;border-radius:40rpx;background:#fff;color:#25302d;font-size:23rpx;line-height:34rpx;box-shadow:0 4rpx 17rpx rgba(25,178,151,.12)}.chat-send-button{margin-left:-85rpx;border:0;background:transparent;color:#69cbb7;font-size:35rpx}.chat-send-button.ready{background:transparent;color:#24ad91}.composer-footer{display:none}
.loading-bar{right:38rpx;bottom:calc(194rpx + env(safe-area-inset-bottom));left:38rpx;border-color:#c9e9e1;border-radius:25rpx;background:#f8fffd;color:#4d756b}.chat-bottom-spacer{height:calc(275rpx + env(safe-area-inset-bottom))}.chat-bottom-spacer.has-quick-replies,.chat-bottom-spacer.has-replacement-panel{height:calc(320rpx + env(safe-area-inset-bottom))}
@media(max-width:360px){.chat{padding-right:25rpx;padding-left:25rpx}.output-surface{margin-left:58rpx}.composer-dock{padding-right:25rpx;padding-left:25rpx}}
</style>

<style scoped lang="scss">
.category-suggestion-list { width: calc(100% - 108rpx); margin-left: 108rpx; }
@media (max-width: 360px) { .category-suggestion-list { width: calc(100% - 95rpx); margin-left: 95rpx; } }
.policy-mask { padding: 48rpx; background: rgba(245, 247, 247, .9); }
.policy-dialog { width: 100%; max-height: 72vh; border: 3rpx solid #17caaa; border-radius: 42rpx; background: #fff; box-shadow: 0 16rpx 42rpx rgba(19, 80, 70, .12); }
.policy-dialog-title { display: block; padding: 52rpx 42rpx 28rpx; color: #111; font-size: 40rpx; font-weight: 700; line-height: 1.2; text-align: center; }
.policy-dialog-copy { width: 100%; height: auto; max-height: 380rpx; box-sizing: border-box; padding: 0 40rpx 42rpx; }
.policy-dialog-copy text { color: #3a3a3a; font-size: 28rpx; line-height: 1.8; }
.policy-dialog-actions { display: grid; grid-template-columns: 1fr 1fr; gap: 0; padding: 0 20rpx 24rpx; border-top: 1rpx solid #e8efed; background: #fff; }
.policy-dialog-actions button { width: 100%; height: 92rpx; margin: 0; padding: 0; border: 0; border-radius: 0; background: #fff; font-size: 31rpx; font-weight: 500; line-height: 92rpx; }
.policy-cancel { color: #171717; }
.policy-confirm { color: #13b99d; }
</style>
