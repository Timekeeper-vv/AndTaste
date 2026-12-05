import { ref } from 'vue'
import {
  activateProjectVersion,
  createProjectBranch,
  getProjectSteps,
  type ProjectStep,
  type ProjectStepVersion,
} from '../api/creative'

export interface StepTimelineOptions {
  projectId: () => number | null
  versionId: () => number | null
  /** 分支创建成功后回调，页面据此把 versionId 切到新版本。 */
  onBranchCreated?: (version: ProjectStepVersion) => void
  /** 切换历史版本成功后回调。 */
  onActivated?: (versionId: number) => void
}

/**
 * 管理「可回溯步骤时间线」的读取与分支操作。重做任意步骤都通过
 * createProjectBranch 分叉出新版本（旧结果保留），再切到新版本继续生成。
 */
export function useStepTimeline(options: StepTimelineOptions) {
  const steps = ref<ProjectStep[]>([])
  const currentVersionId = ref<number | null>(null)
  const loading = ref(false)

  async function load() {
    const projectId = options.projectId()
    if (!projectId) {
      steps.value = []
      currentVersionId.value = null
      return
    }
    loading.value = true
    try {
      const result = await getProjectSteps(projectId)
      steps.value = Array.isArray(result?.steps) ? result.steps : []
      currentVersionId.value = Number(result?.currentVersionId) > 0 ? Number(result.currentVersionId) : null
    } catch {
      steps.value = []
    } finally {
      loading.value = false
    }
  }

  async function branch(versionId: number, step: string, label?: string, sourceAssetId?: number | null) {
    const projectId = options.projectId()
    if (!projectId) throw new Error('项目尚未建立')
    const version = await createProjectBranch(projectId, versionId, {
      step,
      label,
      ...(sourceAssetId ? { sourceAssetId } : {}),
    })
    currentVersionId.value = Number(version?.id) > 0 ? Number(version.id) : currentVersionId.value
    options.onBranchCreated?.(version)
    await load()
    return version
  }

  async function activate(versionId: number) {
    const projectId = options.projectId()
    if (!projectId) throw new Error('项目尚未建立')
    const version = await activateProjectVersion(projectId, versionId)
    currentVersionId.value = Number(version?.id) > 0 ? Number(version.id) : currentVersionId.value
    options.onActivated?.(versionId)
    await load()
    return version
  }

  return { steps, currentVersionId, loading, load, branch, activate }
}
