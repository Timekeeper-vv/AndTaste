-- 微信转账异步结果回调：失败时需把余额和任务次数回滚，记录提现前的任务次数。

ALTER TABLE consumer_invite_withdrawal
    ADD COLUMN prior_task_count INT NOT NULL DEFAULT 0 COMMENT '提现前累计任务次数(转账失败回滚用)' AFTER transfer_bill_no;
