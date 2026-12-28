package vn.qrclass;

import com.fasterxml.jackson.databind.JsonNode;
import java.security.SecureRandom;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.util.Base64;
import java.util.Locale;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

/** Đăng nhập và nhận biết người đang gọi API. */
final class AuthApi {
    /** Mật khẩu chung của các tài khoản mẫu. Bản thật phải lưu mật khẩu riêng đã băm. */
    private static final String DEMO_PASSWORD = "123456";

    /** Những người đang đăng nhập: mã đăng nhập (token) -> id người dùng. Tắt máy chủ là mất. */
    private static final Map<String, String> TOKENS = new ConcurrentHashMap<>();

    private AuthApi() {}

    /** POST /api/login: kiểm tra email, mật khẩu rồi cấp token. */
    static Object login(JsonNode body) throws Exception {
        String email = Http.text(body, "email").toLowerCase(Locale.ROOT);   // không phân biệt hoa thường
        String password = Http.text(body, "password");
        try (Connection db = Database.open();
             PreparedStatement p = db.prepareStatement("SELECT id FROM users WHERE email=?")) {
            p.setString(1, email);
            try (ResultSet row = p.executeQuery()) {
                // Sai email hay sai mật khẩu đều báo giống nhau để không lộ email nào có thật
                if (!row.next() || !password.equals(DEMO_PASSWORD)) {
                    throw new ApiException(401, "Email hoặc mật khẩu chưa đúng.");
                }
                String userId = row.getString("id");
                String token = randomCode();   // tạo mã đăng nhập mới
                TOKENS.put(token, userId);     // ghi nhớ mã này là của ai
                return Map.of("token", token, "userId", userId);
            }
        }
    }

    /** Tìm người dùng từ header "Authorization: Bearer <token>". */
    static String currentUser(String header) {
        String prefix = "Bearer ";
        if (header == null || !header.startsWith(prefix)) throw new ApiException(401, "Chưa đăng nhập");
        String userId = TOKENS.get(header.substring(prefix.length()));   // bỏ chữ "Bearer " để lấy token
        if (userId == null) throw new ApiException(401, "Chưa đăng nhập");
        return userId;
    }

    /** Tạo một chuỗi ngẫu nhiên khó đoán (32 byte). */
    static String randomCode() {
        byte[] bytes = new byte[32];
        new SecureRandom().nextBytes(bytes);
        return Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
    }
}
