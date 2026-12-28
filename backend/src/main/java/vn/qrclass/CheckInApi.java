package vn.qrclass;

import com.fasterxml.jackson.databind.JsonNode;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

/**
 * Sinh viên điểm danh, gồm hai bước:
 *   Bước 1 (scan):    gửi mã QR. Mã đúng thì máy chủ cấp một "lượt quét" dùng trong 3 phút.
 *   Bước 2 (checkIn): gửi lượt quét kèm khuôn mặt. Khuôn mặt khớp thì ghi có mặt.
 * Tách hai bước để mã QR (chỉ sống 60 giây) không hết hạn trong lúc sinh viên chụp khuôn mặt.
 */
final class CheckInApi {
    /** Thông tin một lượt quét: của ai, buổi nào, hết hạn khi nào. */
    private record Scan(String user, String sessionId, Instant expires) {}

    /** Các lượt quét đang chờ chụp khuôn mặt: mã lượt quét -> thông tin. */
    private static final Map<String, Scan> SCANS = new ConcurrentHashMap<>();
    private static final int SCAN_SECONDS = 180;   // một lượt quét dùng được 3 phút

    private CheckInApi() {}

    /** Báo lỗi nếu lúc này buổi học không cho điểm danh. */
    private static void requireOpenNow(Connection db, String sessionId) throws SQLException {
        try (PreparedStatement p = db.prepareStatement("SELECT * FROM sessions WHERE id=? AND is_open=1")) {
            p.setString(1, sessionId);
            try (ResultSet row = p.executeQuery()) {
                if (!row.next()) throw new ApiException(400, "Phiên chưa mở");
                Instant now = Instant.now();
                boolean started = !now.isBefore(Instant.parse(row.getString("starts_at")));   // đã tới giờ học
                boolean notEnded = now.isBefore(Instant.parse(row.getString("ends_at")));     // chưa hết giờ
                if (!started || !notEnded) throw new ApiException(400, "Ngoài thời gian buổi học");
            }
        }
    }

    /** Bước 1 - POST /api/attendance/scan. */
    static Object scan(String user, JsonNode body) throws Exception {
        String qr = Http.text(body, "token");
        String sessionId = QrCode.sessionOf(qr);
        try (Connection db = Database.open()) {
            Database.requireRole(db, user, "student", "Chỉ sinh viên được điểm danh");
            requireOpenNow(db, sessionId);
            if (!QrCode.isValid(qr, Instant.now().getEpochSecond())) {
                throw new ApiException(400, "QR hết hạn hoặc không hợp lệ");
            }
            if (!Database.exists(db, "SELECT 1 FROM faces WHERE student_id=?", user)) {
                throw new ApiException(403, "Cần đăng ký khuôn mặt trước khi điểm danh");
            }
            if (Database.exists(db, "SELECT 1 FROM attendance WHERE session_id=? AND student_id=?", sessionId, user)) {
                throw new ApiException(409, "Đã điểm danh buổi này");
            }
        }
        Instant now = Instant.now();
        SCANS.values().removeIf(scan -> now.isAfter(scan.expires()));   // dọn các lượt đã hết hạn
        String ticket = AuthApi.randomCode();                           // mã của lượt quét mới
        SCANS.put(ticket, new Scan(user, sessionId, now.plusSeconds(SCAN_SECONDS)));
        return Map.of("ticket", ticket);
    }

    /** Bước 2 - POST /api/attendance. */
    static Object checkIn(String user, JsonNode body) throws Exception {
        String ticket = Http.text(body, "ticket");
        Scan scan = SCANS.get(ticket);
        // Lượt quét phải có thật, đúng người và còn hạn
        if (scan == null || !scan.user().equals(user) || Instant.now().isAfter(scan.expires())) {
            throw new ApiException(400, "Lượt quét đã hết hạn, hãy quét lại mã QR");
        }
        double[] captured = FaceData.read(body);   // khuôn mặt vừa chụp
        try (Connection db = Database.open()) {
            requireOpenNow(db, scan.sessionId());   // giảng viên có thể vừa đóng điểm danh
            if (!FaceData.isSamePerson(savedFace(db, user), captured)) {
                throw new ApiException(403, "Khuôn mặt không khớp");
            }
            // OR IGNORE: nếu đã có mặt từ trước thì không thêm dòng mới, added = 0
            int added = Database.update(db,
                "INSERT OR IGNORE INTO attendance(session_id,student_id,checked_at,method) VALUES(?,?,?,'qr_face')",
                scan.sessionId(), user, Instant.now().toString());
            if (added == 0) throw new ApiException(409, "Đã điểm danh buổi này");
        }
        SCANS.remove(ticket);   // mỗi lượt quét chỉ dùng một lần
        return Map.of("ok", true);
    }

    /** Lấy khuôn mặt sinh viên đã đăng ký. */
    private static double[] savedFace(Connection db, String user) throws Exception {
        try (PreparedStatement p = db.prepareStatement("SELECT embedding FROM faces WHERE student_id=?")) {
            p.setString(1, user);
            try (ResultSet row = p.executeQuery()) {
                if (!row.next()) throw new ApiException(403, "Cần đăng ký khuôn mặt trước khi điểm danh");
                return FaceData.decrypt(row.getBytes("embedding"));
            }
        }
    }

    /** GET /api/attendance: sinh viên xem lịch sử của mình, mới nhất đứng trước. */
    static Object history(String user) throws Exception {
        List<Object> result = new ArrayList<>();
        try (Connection db = Database.open();
             PreparedStatement p = db.prepareStatement("SELECT * FROM attendance WHERE student_id=? ORDER BY checked_at DESC")) {
            p.setString(1, user);
            try (ResultSet row = p.executeQuery()) {
                while (row.next()) result.add(toJson(row));
            }
        }
        return result;
    }

    /** Đổi một dòng của bảng attendance thành dữ liệu gửi cho app. */
    static Map<String, Object> toJson(ResultSet row) throws SQLException {
        return Map.of(
            "sessionId", row.getString("session_id"),
            "studentId", row.getString("student_id"),
            "checkedAt", row.getString("checked_at"),
            "method", row.getString("method"));
    }
}
