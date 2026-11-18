package com.example.shixun.service;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.security.KeyFactory;
import java.security.PrivateKey;
import java.security.PublicKey;
import java.security.Signature;
import java.security.cert.CertificateFactory;
import java.security.cert.X509Certificate;
import java.security.spec.PKCS8EncodedKeySpec;
import java.security.spec.X509EncodedKeySpec;
import java.time.Duration;
import java.time.Instant;
import java.util.Base64;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

/**
 * 微信「商家转账到零钱」——提现免审核，直接打款到用户微信零钱。
 *
 * <p>复用微信支付 API v3 的商户证书签名与平台公钥验签。商户号开通
 * 「商家转账」产品后，配置 transfer-scene-id 即可使用；未开通时提现
 * 会返回明确提示，不会假装成功。</p>
 */
@Service
public class WechatTransferService {
    @Value("${payment.wechat.transfer-enabled:false}") private boolean transferEnabled;
    @Value("${payment.wechat.transfer-scene-id:}") private String transferSceneId;
    @Value("${payment.wechat.app-id:}") private String appId;
    @Value("${payment.wechat.mch-id:}") private String mchId;
    @Value("${payment.wechat.serial-no:}") private String serialNo;
    @Value("${payment.wechat.private-key-path:}") private String privateKeyPath;
    @Value("${payment.wechat.platform-public-key-path:}") private String platformPublicKeyPath;
    @Value("${payment.wechat.platform-serial-no:}") private String platformSerialNo;

    private final JdbcTemplate jdbc;
    private final ObjectMapper mapper;
    private final HttpClient http = HttpClient.newBuilder()
            .connectTimeout(Duration.ofSeconds(10))
            .version(HttpClient.Version.HTTP_2)
            .followRedirects(HttpClient.Redirect.NEVER)
            .build();

    public WechatTransferService(JdbcTemplate jdbc, ObjectMapper mapper) {
        this.jdbc = jdbc;
        this.mapper = mapper;
    }

    public record TransferResult(boolean success, String state, String transferBillNo) {}

    public TransferResult transfer(long userId, long amountFen, String outBillNo, String remark) {
        if (!transferEnabled) {
            throw new IllegalStateException("微信零钱提现尚未开通，请联系平台完成微信「商家转账」配置后重试");
        }
        if (blank(transferSceneId)) {
            throw new IllegalStateException("微信转账场景未配置，请联系平台配置转账场景后重试");
        }
        if (amountFen <= 0) throw new IllegalStateException("提现金额无效");
        String openid = boundOpenId(userId);
        if (blank(openid)) throw new IllegalStateException("该账号尚未绑定微信，无法转账到零钱，请使用微信登录后重试");

        Map<String, Object> payload = Map.of(
                "appid", appId,
                "out_bill_no", outBillNo,
                "transfer_scene_id", transferSceneId.trim(),
                "openid", openid,
                "transfer_amount", amountFen,
                "transfer_remark", blank(remark) ? "邀请返现提现" : remark);

        try {
            Map<String, Object> response = postJson("/v3/fund-app/mch-transfer/transfer-bills", payload);
            String state = String.valueOf(response.getOrDefault("state", "")).trim();
            String billNo = String.valueOf(response.getOrDefault("transfer_bill_no", "")).trim();
            boolean success = Set.of("SUCCESS", "ACCEPTED", "PROCESSING").contains(state);
            if (!success && blank(state)) {
                throw new IllegalStateException("微信转账响应缺少状态，请稍后查询到账结果");
            }
            return new TransferResult(success, state, billNo);
        } catch (IllegalStateException e) {
            throw e;
        } catch (Exception e) {
            throw new IllegalStateException("微信零钱转账失败：" + safeMessage(e));
        }
    }

    private String boundOpenId(long userId) {
        if (blank(appId)) return "";
        List<String> rows = jdbc.query(
                "SELECT openid FROM wechat_user_binding WHERE user_id=? AND app_id=? LIMIT 1",
                (rs, rowNum) -> rs.getString(1), userId, appId);
        return rows.isEmpty() ? "" : nullToEmpty(rows.get(0));
    }

    private Map<String, Object> postJson(String path, Map<String, Object> payload) throws Exception {
        String body = mapper.writeValueAsString(payload);
        String nonce = UUID.randomUUID().toString().replace("-", "");
        String timestamp = String.valueOf(Instant.now().getEpochSecond());
        String message = "POST\n" + path + "\n" + timestamp + "\n" + nonce + "\n" + body + "\n";
        String authorization = "WECHATPAY2-SHA256-RSA2048 mchid=\"" + mchId + "\",nonce_str=\"" + nonce
                + "\",timestamp=\"" + timestamp + "\",serial_no=\"" + serialNo
                + "\",signature=\"" + sign(message, merchantPrivateKey()) + "\"";
        HttpRequest request = HttpRequest.newBuilder(URI.create("https://api.mch.weixin.qq.com" + path))
                .timeout(Duration.ofSeconds(15))
                .header("Accept", "application/json")
                .header("Authorization", authorization)
                .header("Content-Type", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(body, StandardCharsets.UTF_8))
                .build();
        HttpResponse<String> response = http.send(request, HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
        if (response.statusCode() < 200 || response.statusCode() >= 300) {
            String providerMessage = "";
            try {
                providerMessage = mapper.readTree(response.body()).path("message").asText("");
            } catch (Exception ignored) { }
            throw new IllegalStateException("微信转账返回 HTTP " + response.statusCode() + (blank(providerMessage) ? "" : "（" + providerMessage + "）"));
        }
        verifyWechatApiResponse(response);
        return response.body().isBlank() ? Map.of() : mapper.readValue(response.body(), new TypeReference<Map<String, Object>>() {});
    }

    private void verifyWechatApiResponse(HttpResponse<String> response) throws Exception {
        String timestamp = response.headers().firstValue("Wechatpay-Timestamp").orElse("");
        String nonce = response.headers().firstValue("Wechatpay-Nonce").orElse("");
        String signature = response.headers().firstValue("Wechatpay-Signature").orElse("");
        String serial = response.headers().firstValue("Wechatpay-Serial").orElse("");
        if (!verifySignature(timestamp, nonce, signature, serial, response.body())) {
            throw new IllegalStateException("微信转账响应验签失败");
        }
    }

    private boolean verifySignature(String timestamp, String nonce, String signature, String serial, String body) {
        if (blank(platformSerialNo) || !platformSerialNo.equals(serial) || blank(timestamp) || blank(nonce) || blank(signature)) return false;
        if (!freshTimestamp(timestamp)) return false;
        try {
            Signature verifier = Signature.getInstance("SHA256withRSA");
            verifier.initVerify(platformPublicKey());
            verifier.update((timestamp + "\n" + nonce + "\n" + (body == null ? "" : body) + "\n").getBytes(StandardCharsets.UTF_8));
            return verifier.verify(Base64.getDecoder().decode(signature));
        } catch (Exception e) {
            return false;
        }
    }

    private boolean freshTimestamp(String timestamp) {
        try {
            long seconds = Long.parseLong(timestamp);
            return Math.abs(Instant.now().getEpochSecond() - seconds) <= 300;
        } catch (NumberFormatException e) {
            return false;
        }
    }

    private String sign(String message, PrivateKey privateKey) throws Exception {
        Signature signer = Signature.getInstance("SHA256withRSA");
        signer.initSign(privateKey);
        signer.update(message.getBytes(StandardCharsets.UTF_8));
        return Base64.getEncoder().encodeToString(signer.sign());
    }

    private PrivateKey merchantPrivateKey() throws Exception {
        String pem = Files.readString(Path.of(privateKeyPath), StandardCharsets.UTF_8)
                .replaceAll("-----BEGIN [A-Z ]+-----|-----END [A-Z ]+-----|\\s", "");
        return KeyFactory.getInstance("RSA").generatePrivate(new PKCS8EncodedKeySpec(Base64.getDecoder().decode(pem)));
    }

    private PublicKey platformPublicKey() throws Exception {
        String pem = Files.readString(Path.of(platformPublicKeyPath), StandardCharsets.UTF_8);
        if (pem.contains("-----BEGIN PUBLIC KEY-----")) {
            String encoded = pem.replaceAll("-----BEGIN [A-Z ]+-----|-----END [A-Z ]+-----|\\s", "");
            return KeyFactory.getInstance("RSA").generatePublic(new X509EncodedKeySpec(Base64.getDecoder().decode(encoded)));
        }
        try (var input = Files.newInputStream(Path.of(platformPublicKeyPath))) {
            X509Certificate certificate = (X509Certificate) CertificateFactory.getInstance("X.509").generateCertificate(input);
            return certificate.getPublicKey();
        }
    }

    private String safeMessage(Exception e) {
        String value = e.getMessage() == null ? e.getClass().getSimpleName() : e.getMessage();
        return value.length() <= 120 ? value : value.substring(0, 120);
    }

    private boolean blank(String value) { return value == null || value.trim().isEmpty(); }

    private String nullToEmpty(String value) { return value == null ? "" : value.trim(); }
}
