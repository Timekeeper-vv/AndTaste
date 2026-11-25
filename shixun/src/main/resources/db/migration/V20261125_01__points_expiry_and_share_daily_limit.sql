-- 赠送积分30天有效期 + 分享朋友圈每日上限调整
-- 1. 赠送类积分流水记录过期时间，用于到期失效与快过期提醒
ALTER TABLE consumer_credit_transaction
    ADD COLUMN expires_at DATETIME NULL COMMENT '赠送积分过期时间(仅赠送类流水)',
    ADD COLUMN expired TINYINT(1) NOT NULL DEFAULT 0 COMMENT '是否已按过期处理';

-- 2. 分享朋友圈由每日1次调整为每日5次，去掉每日唯一约束
ALTER TABLE consumer_points_share_claim
    DROP INDEX uq_points_share_day;
