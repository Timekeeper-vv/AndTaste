-- 好友邀新现金提现：改为微信「商家转账到零钱」免审核直接打款，记录商户/微信转账单号。

ALTER TABLE consumer_invite_withdrawal
    ADD COLUMN transfer_no VARCHAR(64) NULL COMMENT '商户转账单号' AFTER status,
    ADD COLUMN transfer_bill_no VARCHAR(64) NULL COMMENT '微信转账单号' AFTER transfer_no;
