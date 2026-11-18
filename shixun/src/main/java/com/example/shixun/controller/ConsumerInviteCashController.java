package com.example.shixun.controller;

import com.example.shixun.security.JwtAuthenticationFilter;
import com.example.shixun.security.JwtService;
import com.example.shixun.service.ConsumerInviteCashService;
import com.example.shixun.service.ConsumerPointsInviteService;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.context.request.RequestAttributes;
import org.springframework.web.context.request.RequestContextHolder;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;
import java.util.Map;

/**
 * 好友邀新现金奖励：C 端查询与提现。
 */
@RestController
@RequestMapping("/api/creative/ai/invite-cash")
public class ConsumerInviteCashController {
    private final ConsumerInviteCashService inviteCash;
    private final ConsumerPointsInviteService invites;

    public ConsumerInviteCashController(ConsumerInviteCashService inviteCash, ConsumerPointsInviteService invites) {
        this.inviteCash = inviteCash;
        this.invites = invites;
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

    private long requireConsumerUser() {
        RequestAttributes attrs = RequestContextHolder.getRequestAttributes();
        Object value = attrs == null ? null : attrs.getAttribute(JwtAuthenticationFilter.AUTHENTICATED_CLAIMS_ATTRIBUTE, RequestAttributes.SCOPE_REQUEST);
        if (!(value instanceof JwtService.Claims claims)) throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "请先登录");
        if (!"user".equals(claims.role())) throw new ResponseStatusException(HttpStatus.FORBIDDEN, "仅C端用户可使用邀请现金活动");
        return claims.userId();
    }
}
