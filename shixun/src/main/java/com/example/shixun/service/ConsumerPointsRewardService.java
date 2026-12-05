package com.example.shixun.service;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.support.GeneratedKeyHolder;
import org.springframework.jdbc.support.KeyHolder;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import java.math.BigDecimal;
import java.sql.PreparedStatement;
import java.sql.Statement;
import java.sql.Timestamp;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/**
 * Single write path for consumer point income. Every reward (check-in,
 * activities, invite, usage duration) must go through this service so the
 * balance and its ledger transaction stay consistent and the lazily created
 * account always carries the documented first-time gift.
 */
@Service
public class ConsumerPointsRewardService {
    private static final Logger log = LoggerFactory.getLogger(ConsumerPointsRewardService.class);
    private final JdbcTemplate jdbc;
    private final TransactionTemplate transactions;

    @Value("${consumer.credit.initial-balance:240}")
    private BigDecimal initialBalance;

    public ConsumerPointsRewardService(JdbcTemplate jdbc, PlatformTransactionManager transactionManager) {
        this.jdbc = jdbc;
        this.transactions = new TransactionTemplate(transactionManager);
    }

    public void ensureAccount(long userId) {
        Integer count = jdbc.queryForObject("SELECT COUNT(*) FROM consumer_credit_account WHERE user_id=?", Integer.class, userId);
        if (count != null && count > 0) return;
        BigDecimal initial = initialBalance == null ? BigDecimal.ZERO : initialBalance.max(BigDecimal.ZERO);
        try {
            jdbc.update("INSERT INTO consumer_credit_account (user_id,balance,total_recharged) VALUES (?,?,?)", userId, initial, initial);
        } catch (DuplicateKeyException concurrentInitialization) {
            return;
        }
        if (initial.compareTo(BigDecimal.ZERO) > 0) {
            jdbc.update("INSERT INTO consumer_credit_transaction (transaction_no,user_id,biz_type,amount,direction,status,balance_before,balance_after,remark,operator,expires_at) VALUES (?,?,?,?,?,?,?,?,?,?,?)",
                    "ACT-" + UUID.randomUUID(), userId, "initial", initial, "recharge", "completed", BigDecimal.ZERO, initial, "系统初始化赠送额度", "system", expiresInDays(30));
        }
    }

    /**
     * Credits points and writes the matching ledger row. Participates in an
     * existing transaction when the caller already owns one.
     */
    public void grant(long userId, int points, String remark) {
        if (points <= 0) return;
        transactions.execute(status -> {
            ensureAccount(userId);
            Map<String, Object> row = jdbc.queryForMap("SELECT balance FROM consumer_credit_account WHERE user_id=? FOR UPDATE", userId);
            BigDecimal before = new BigDecimal(String.valueOf(row.get("balance")));
            BigDecimal amount = BigDecimal.valueOf(points);
            BigDecimal after = before.add(amount);
            jdbc.update("UPDATE consumer_credit_account SET balance=? WHERE user_id=?", after, userId);
            KeyHolder key = new GeneratedKeyHolder();
            jdbc.update(connection -> {
                PreparedStatement ps = connection.prepareStatement(
                        "INSERT INTO consumer_credit_transaction (transaction_no,user_id,biz_type,amount,direction,status,balance_before,balance_after,remark,operator,expires_at) VALUES (?,?,?,?,?,?,?,?,?,?,?)",
                        Statement.RETURN_GENERATED_KEYS);
                ps.setString(1, "ACT-" + UUID.randomUUID());
                ps.setLong(2, userId);
                ps.setString(3, "reward");
                ps.setBigDecimal(4, amount);
                ps.setString(5, "income");
                ps.setString(6, "completed");
                ps.setBigDecimal(7, before);
                ps.setBigDecimal(8, after);
                ps.setString(9, remark);
                ps.setString(10, "system");
                ps.setTimestamp(11, expiresInDays(30));
                return ps;
            }, key);
            return null;
        });
    }

    /**
     * 每日定时处理已到期的赠送积分：按用户累加到期流水金额，从余额中扣减，
     * 并记录一笔"到期失效"流水。仅处理赠送类（reward/initial）积分。
     */
    @Scheduled(cron = "0 0 1 * * *", zone = "Asia/Shanghai")
    public void expireDuePoints() {
        List<Map<String, Object>> due = jdbc.queryForList(
                "SELECT user_id userId, COALESCE(SUM(amount),0) total FROM consumer_credit_transaction " +
                        "WHERE expires_at IS NOT NULL AND expires_at <= NOW() AND expired=0 AND biz_type IN ('reward','initial') " +
                        "GROUP BY user_id");
        for (Map<String, Object> row : due) {
            long userId = ((Number) row.get("userId")).longValue();
            BigDecimal dueAmount = new BigDecimal(String.valueOf(row.get("total")));
            try {
                expireForUser(userId, dueAmount);
            } catch (RuntimeException error) {
                log.warn("积分到期处理失败 user {}: {}", userId, error.getMessage());
            }
        }
    }

    private void expireForUser(long userId, BigDecimal dueAmount) {
        transactions.execute(status -> {
            Map<String, Object> acct = jdbc.queryForMap("SELECT balance FROM consumer_credit_account WHERE user_id=? FOR UPDATE", userId);
            BigDecimal balance = new BigDecimal(String.valueOf(acct.get("balance")));
            BigDecimal deduct = dueAmount.min(balance);
            if (deduct.compareTo(BigDecimal.ZERO) > 0) {
                BigDecimal after = balance.subtract(deduct);
                jdbc.update("UPDATE consumer_credit_account SET balance=? WHERE user_id=?", after, userId);
                jdbc.update("INSERT INTO consumer_credit_transaction (transaction_no,user_id,biz_type,amount,direction,status,balance_before,balance_after,remark,operator) VALUES (?,?,?,?,?,?,?,?,?,?)",
                        "ACT-" + UUID.randomUUID(), userId, "expire", deduct, "expense", "completed", balance, after, "赠送积分到期失效", "system");
            }
            jdbc.update("UPDATE consumer_credit_transaction SET expired=1 WHERE user_id=? AND expires_at IS NOT NULL AND expires_at <= NOW() AND expired=0 AND biz_type IN ('reward','initial')", userId);
            return null;
        });
    }

    /**
     * 查询用户未来3天内将过期的赠送积分总额与最近过期时间，用于前端快过期提醒。
     */
    public Map<String, Object> expiringSoon(long userId) {
        return jdbc.queryForMap(
                "SELECT COALESCE(SUM(amount),0) expiringAmount, MAX(expires_at) nearestExpiry FROM consumer_credit_transaction " +
                        "WHERE user_id=? AND expires_at IS NOT NULL AND expires_at > NOW() AND expires_at <= ? " +
                        "AND expired=0 AND biz_type IN ('reward','initial')", userId, expiresInDays(3));
    }

    private Timestamp expiresInDays(int days) {
        return Timestamp.valueOf(LocalDateTime.now().plusDays(days));
    }
}
