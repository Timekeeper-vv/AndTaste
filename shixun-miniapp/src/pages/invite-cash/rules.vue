<template>
  <view class="page">
    <view class="head"><text class="title">好友邀新现金奖励活动规则</text></view>
    <view class="card">
      <view class="rule">
        <text class="rule-title">1、活动介绍</text>
        <text class="rule-body">本活动为一级直邀奖励活动，小程序会员可生成专属邀请码，邀请从未注册过本小程序的新用户注册。被邀请新用户在小程序内产生充值或消费，邀请人可获得对应现金奖励。本活动无多级奖励。</text>
      </view>
      <view class="rule">
        <text class="rule-title">2、参与资格</text>
        <text class="rule-body">小程序已注册会员均可自动参与活动；被邀请对象必须为本小程序全新未注册用户。老用户换号注册、重复注册账号，不计为有效邀请，不产生奖励。老用户注销账户后，须间隔一周重新注册，才可被计为有效被邀请。</text>
      </view>
      <view class="rule">
        <text class="rule-title">3、邀请关系与奖励说明</text>
        <text class="rule-body">会员分享专属邀请海报，新用户通过邀请海报完成注册，自动绑定邀请关系，邀请关系绑定后不可变更、解绑。</text>
        <text class="rule-body">奖励标准：被邀请用户发生充值/消费时，即时计算返佣，奖励金额为该笔订单实付金额的1%，奖励自动发放至邀请人的「邀请现金收益余额」。</text>
        <text class="rule-body">奖励计算口径：优惠券抵扣金额、积分抵扣金额、平台赠送余额部分不计入返佣计算基数。</text>
        <text class="rule-body">层级说明：仅一级直推奖励。A邀请B，B消费，奖励发放给A；B邀请C，C消费，奖励发放给B，A不再获得C对应的任何奖励，不存在二级、多级奖励。</text>
        <text class="rule-body">邀请人数上限：单个账号最多成功绑定200名被邀请好友，达到200人上限后，再邀请新用户不再建立邀请关系，不再产生任何返现奖励。</text>
        <text class="rule-body">本活动场景下订单无退款，奖励入账后不做扣减回滚。</text>
      </view>
      <view class="rule">
        <text class="rule-title">4、积分任务说明（用于提现资格校验）</text>
        <text class="rule-body">积分任务包含：每日问答游戏（每日最多3次）、每日红包雨（每日最多3次）。</text>
        <text class="rule-body">完成1次问答游戏或者1次红包雨，均记作完成1次积分任务。</text>
        <text class="rule-body">积分、累计任务次数仅作为提现资格核验条件，发起提现仅扣除累计任务次数，不会消耗积分，积分依旧可以正常使用小程序内原有兑换功能。</text>
      </view>
      <view class="rule">
        <text class="rule-title">5、提现规则</text>
        <text class="rule-body">发起提现必须同时满足以下两项条件：① 邀请现金收益余额≥20元 ② 账号累计完成积分任务次数≥12次</text>
        <text class="rule-body">提现额度限制：每次提现，仅可提取当前邀请现金收益余额的30%，剩余70%收益保留在账户中，满足条件后可再次申请提现。</text>
        <text class="rule-body">其他提现限制：</text>
        <text class="rule-body">同一个账号，每日最多提交1次提现申请；每次发起提现，都需要重新校验上述两项提现条件；提交提现后免审核，款项直接转入微信零钱；如核查存在异常刷单行为，平台有权驳回提现、冻结账户全部邀请收益。</text>
      </view>
      <view class="rule">
        <text class="rule-title">6、禁止行为</text>
        <text class="rule-body">参与本活动，禁止以下违规行为：自行注册小号邀请自己、批量注册虚假账号、虚假消费刷单、恶意批量引流注册、倒卖邀请码。一经核实违规，平台有权冻结全部邀请收益、直接取消本活动参与资格。</text>
      </view>
      <view class="rule">
        <text class="rule-title">7、其他约定</text>
        <text class="rule-body">专属邀请码长期有效，直至该账号邀请人数达到200人上限。</text>
        <text class="rule-body">平台在符合法律法规的前提下，有权对活动规则进行调整，调整后的规则将在小程序公告公示。</text>
      </view>
      <view class="rule">
        <text class="rule-title">8、活动时间</text>
        <text class="rule-body">2026年12月1日——2027年5月31日</text>
      </view>
    </view>
    <text class="disclaimer">*本活动最终解释权归之间智造所有。</text>
  </view>
</template>

<script setup lang="ts">
</script>

<style scoped lang="scss">
.page{min-height:100vh;padding:32rpx 28rpx calc(54rpx + env(safe-area-inset-bottom));box-sizing:border-box;background:#f5f7f4;color:#242a27}
.head{padding:12rpx 6rpx 24rpx}.title{font-size:40rpx;font-weight:800}
.card{padding:10rpx 26rpx 30rpx;border-radius:20rpx;background:#fff;box-shadow:0 8rpx 24rpx rgba(32,56,46,.05)}
.rule{padding:26rpx 0;border-bottom:1rpx solid #edf0ed}.rule:last-child{border-bottom:0}
.rule-title{display:block;font-size:27rpx;font-weight:800;color:#1b775e}
.rule-body{display:block;margin-top:12rpx;color:#5b6b62;font-size:22rpx;line-height:1.7}
.disclaimer{display:block;margin-top:26rpx;color:#8b958f;font-size:19rpx;text-align:center}
</style>
