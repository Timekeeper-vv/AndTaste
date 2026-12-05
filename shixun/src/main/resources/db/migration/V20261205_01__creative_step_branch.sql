-- 第三阶段：可回溯步骤时间线 + 分支保留。
--
-- 让「对话式创作」在生成三视图/3D 之后仍能继续，并且每一步都可以
-- 随时回退重做；重做保留旧结果为分支，不覆盖、不物理删除。
--
-- creative_project_version 增加：
--   step              该版本所属步骤（brief/image/multiview/model…）
--   parent_version_id 分支来源版本（重做时指向被重做的旧版本）
--   branch_id         所属分支（同一次重做链共享一个分支）
--   source_asset_id   该步骤的输入/来源资产（如三视图的原图 asset_id）
-- 并新增 creative_project_branch 表作为分支元数据锚点。
-- 所有字段均可空且通过 information_schema 判断，保证重复部署可恢复。

-- creative_project_version 补列（metadata guarded，可重入）。
SET @sql := IF(
    EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema=DATABASE() AND table_name='creative_project_version')
    AND NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema=DATABASE() AND table_name='creative_project_version' AND column_name='step'),
    'ALTER TABLE creative_project_version ADD COLUMN step VARCHAR(40) NULL COMMENT ''brief/image/multiview/model…'' AFTER version_label',
    'SELECT 1'
);
PREPARE stmt FROM @sql; EXECUTE stmt; DEALLOCATE PREPARE stmt;

SET @sql := IF(
    EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema=DATABASE() AND table_name='creative_project_version')
    AND NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema=DATABASE() AND table_name='creative_project_version' AND column_name='parent_version_id'),
    'ALTER TABLE creative_project_version ADD COLUMN parent_version_id BIGINT NULL COMMENT ''分支来源版本'' AFTER step',
    'SELECT 1'
);
PREPARE stmt FROM @sql; EXECUTE stmt; DEALLOCATE PREPARE stmt;

SET @sql := IF(
    EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema=DATABASE() AND table_name='creative_project_version')
    AND NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema=DATABASE() AND table_name='creative_project_version' AND column_name='branch_id'),
    'ALTER TABLE creative_project_version ADD COLUMN branch_id BIGINT NULL COMMENT ''所属分支'' AFTER parent_version_id',
    'SELECT 1'
);
PREPARE stmt FROM @sql; EXECUTE stmt; DEALLOCATE PREPARE stmt;

SET @sql := IF(
    EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema=DATABASE() AND table_name='creative_project_version')
    AND NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema=DATABASE() AND table_name='creative_project_version' AND column_name='source_asset_id'),
    'ALTER TABLE creative_project_version ADD COLUMN source_asset_id BIGINT NULL COMMENT ''该步骤的输入/来源资产'' AFTER branch_id',
    'SELECT 1'
);
PREPARE stmt FROM @sql; EXECUTE stmt; DEALLOCATE PREPARE stmt;

SET @sql := IF(
    EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema=DATABASE() AND table_name='creative_project_version')
    AND NOT EXISTS (SELECT 1 FROM information_schema.statistics WHERE table_schema=DATABASE() AND table_name='creative_project_version' AND index_name='idx_cppv_step'),
    'CREATE INDEX idx_cppv_step ON creative_project_version (project_id, step, id)',
    'SELECT 1'
);
PREPARE stmt FROM @sql; EXECUTE stmt; DEALLOCATE PREPARE stmt;

SET @sql := IF(
    EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema=DATABASE() AND table_name='creative_project_version')
    AND NOT EXISTS (SELECT 1 FROM information_schema.statistics WHERE table_schema=DATABASE() AND table_name='creative_project_version' AND index_name='idx_cppv_branch'),
    'CREATE INDEX idx_cppv_branch ON creative_project_version (branch_id)',
    'SELECT 1'
);
PREPARE stmt FROM @sql; EXECUTE stmt; DEALLOCATE PREPARE stmt;

-- 分支元数据表。
CREATE TABLE IF NOT EXISTS creative_project_branch (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    project_id BIGINT NOT NULL,
    user_id BIGINT NOT NULL,
    name VARCHAR(160) NULL COMMENT '分支名称，如「第二次重做」',
    source_step VARCHAR(40) NULL COMMENT '从哪个步骤分叉：image/multiview/model',
    parent_version_id BIGINT NULL COMMENT '分叉时的旧版本',
    status VARCHAR(24) NOT NULL DEFAULT 'active' COMMENT 'active/archived',
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    INDEX idx_cpb_project (project_id, id),
    INDEX idx_cpb_user (user_id, id)
) COMMENT='创作项目分支';
