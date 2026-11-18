package com.example.shixun.controller;

import com.example.shixun.security.JwtAuthenticationFilter;
import com.example.shixun.security.JwtService;
import com.example.shixun.service.ConsumerInviteCashService;
import com.example.shixun.service.ConsumerPointsInviteService;
import com.example.shixun.service.WechatTransferService;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.context.request.RequestAttributes;
import org.springframework.web.context.request.RequestContextHolder;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;
import java.util.Map;

/**
 * 好友邀新现金奖励：C 端查询与提现，以及微信转账结果回调。
 */
@RestController
@RequestMapping("/api/creative/ai/invite-cash")
public class ConsumerInviteCashController {
    private final ConsumerInviteCashService inviteCash;
    private final ConsumerPointsInviteService invites;
    private final WechatTransferService wechatTransfer;

    public ConsumerInviteCashController(ConsumerInviteCashService inviteCash, ConsumerPointsInviteService invites,
                                        WechatTransferService wechatTransfer) {
        this.inviteCash = inviteCash;
        this.invites = invites;
        this.wechatTransfer = wechatTransfer;
    }

    /** 现金收益账户 + 提现资格 + 邀请码（供海报生成）。 */
    @GetMapping("/account")
    public Map<String, Object> account() {
        long userId = requireConsumerUser();
        Map<String, Object> out = inviteCash.account(userId);
        out.put("invite", invites.stats(userId));
        return out;
    }

    @GetMapping("/ledger")
    public List<Map<String, Object>> ledger() {
        return inviteCash.ledger(requireConsumerUser());
    }

    @GetMapping("/withdrawals")
    public List<Map<String, Object>> withdrawals() {
        return inviteCash.withdrawals(requireConsumerUser());
    }

    @PostMapping("/withdraw")
    public Map<String, Object> withdraw() {
        return inviteCash.withdraw(requireConsumerUser());
    }

    /** 微信「商家转账到零钱」结果回调，无 JWT，由微信签名鉴权。 */
    @PostMapping("/transfer-notify")
    public Map<String, String> transferNotify(
            @RequestHeader("Wechatpay-Timestamp") String timestamp,
            @RequestHeader("Wechatpay-Nonce") String nonce,
            @RequestHeader("Wechatpay-Signature") String signature,
            @RequestHeader("Wechatpay-Serial") String serial,
            @RequestBody String rawBody) {
        try {
            Map<String, String> result = wechatTransfer.decryptNotification(timestamp, nonce, signature, serial, rawBody);
            inviteCash.applyTransferResult(result.get("outBillNo"), result.get("state"), result.get("transferBillNo"));
            return Map.of("code", "SUCCESS", "message", "成功");
        } catch (IllegalArgumentException e) {
            // 验签/解密失败时返回非 2xx，微信会按策略重试。
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, e.getMessage());
        }
    }

    private long requireConsumerUser() {
        RequestAttributes attrs = RequestContextHolder.getRequestAttributes();
        Object value = attrs == null ? null : attrs.getAttribute(JwtAuthenticationFilter.AUTHENTICATED_CLAIMS_ATTRIBUTE, RequestAttributes.SCOPE_REQUEST);
        if (!(value instanceof JwtService.Claims claims)) throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "请先登录");
        if (!"user".equals(claims.role())) throw new ResponseStatusException(HttpStatus.FORBIDDEN, "仅C端用户可使用邀请现金活动");
        return claims.userId();
    }
}
