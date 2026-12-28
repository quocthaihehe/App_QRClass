package vn.qrclass;

import com.fasterxml.jackson.databind.JsonNode;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;

/** Phần của giảng viên: mở/đóng điểm danh, lấy mã QR, xem và sửa danh sách có mặt. */
final class SessionApi {
    private SessionApi() {}

    /** Lưu buổi học vào bảng nếu chưa có (ở trạng thái đóng). Lịch học nằm trong app nên app gửi kèm thông tin. */
    static void saveIfMissing(Connection db, String sessionId, String lecturerId, JsonNode body) throws Exception {
        Instant start = Http.time(body, "startsAt");
        Instant end = Http.time(body, "endsAt");
        if (!end.isAfter(start)) throw new ApiException(400, "Thời gian buổi học không hợp lệ");
        Database.update(db,
            "INSERT OR IGNORE INTO sessions(id,lecturer_id,course_name,starts_at,ends_at,is_open) VALUES(?,?,?,?,?,0)",
            sessionId, lecturerId, Http.text(body, "courseName"), start.toString(), end.toString());
    }

    /** Báo lỗi nếu buổi học không phải do giảng viên này dạy. */
    private static void requireOwner(Connection db, String sessionId, String user) throws Exception {
        if (!Database.exists(db, "SELECT 1 FROM sessions WHERE id=? AND lecturer_id=?", sessionId, user)) {
            throw new ApiException(403, "Buổi học thuộc giảng viên khác");
        }
    }

    /** POST /api/sessions/open: giảng viên mở hoặc đóng điểm danh. */
    static Object setOpen(String user, JsonNode body) throws Exception {
        String sessionId = Http.text(body, "sessionId");
        boolean open = Http.flag(body, "open");
        try (Connection db = Database.open()) {
            Database.requireRole(db, user, "lecturer", "Chỉ giảng viên được mở điểm danh");
            saveIfMissing(db, sessionId, user, body);
            requireOwner(db, sessionId, user);
            Database.update(db, "UPDATE sessions SET is_open=? WHERE id=?", open ? 1 : 0, sessionId);
            return Map.of("ok", true);
        }
    }

    /** GET /api/sessions/{id}/state: buổi học có đang mở điểm danh không. */
    static Object state(String sessionId) throws Exception {
        try (Connection db = Database.open()) {
            return Map.of("open", Database.exists(db, "SELECT 1 FROM sessions WHERE id=? AND is_open=1", sessionId));
        }
    }

    /** GET /api/sessions/{id}/qr: lấy mã QR của phút hiện tại. */
    static Object qr(String user, String sessionId) throws Exception {
        try (Connection db = Database.open()) {
            // Chỉ giảng viên của buổi học, và chỉ khi đang mở điểm danh
            if (!Database.exists(db, "SELECT 1 FROM sessions WHERE id=? AND lecturer_id=? AND is_open=1", sessionId, user)) {
                throw new ApiException(403, "Phiên chưa mở");
            }
            return Map.of("token", QrCode.create(sessionId, Instant.now().getEpochSecond()));
        }
    }

    /** GET /api/sessions/{id}/attendance: danh sách sinh viên đã có mặt. */
    static Object listAttendance(String user, String sessionId) throws Exception {
        List<Object> result = new ArrayList<>();
        try (Connection db = Database.open()) {
            // Buổi chưa từng mở thì chưa có trong bảng: trả về danh sách rỗng
            if (!Database.exists(db, "SELECT 1 FROM sessions WHERE id=?", sessionId)) return result;
            requireOwner(db, sessionId, user);
            try (PreparedStatement p = db.prepareStatement("SELECT * FROM attendance WHERE session_id=?")) {
                p.setString(1, sessionId);
                try (ResultSet row = p.executeQuery()) {
                    while (row.next()) result.add(CheckInApi.toJson(row));
                }
            }
        }
        return result;
    }

    /** POST /api/sessions/{id}/attendance: giảng viên điểm danh tay, thêm hoặc bỏ một sinh viên. */
    static Object markByHand(String user, String sessionId, JsonNode body) throws Exception {
        String student = Http.text(body, "studentId");
        boolean present = Http.flag(body, "present");
        try (Connection db = Database.open()) {
            Database.requireRole(db, user, "lecturer", "Chỉ giảng viên được sửa điểm danh");
            if (!Database.exists(db, "SELECT 1 FROM users WHERE id=? AND role='student'", student)) {
                throw new ApiException(404, "Không tìm thấy sinh viên");
            }
            saveIfMissing(db, sessionId, user, body);   // có thể điểm danh tay khi chưa từng mở QR
            requireOwner(db, sessionId, user);
            if (present) {
                // "simulated" là nút giả lập để chạy thử, "manual" là giảng viên bấm thật
                String method = body.path("simulated").asBoolean() ? "simulated" : "manual";
                // OR IGNORE: sinh viên đã có mặt rồi thì giữ nguyên giờ cũ
                Database.update(db,
                    "INSERT OR IGNORE INTO attendance(session_id,student_id,checked_at,method) VALUES(?,?,?,?)",
                    sessionId, student, Instant.now().toString(), method);
            } else {
                Database.update(db, "DELETE FROM attendance WHERE session_id=? AND student_id=?", sessionId, student);
            }
            return Map.of("ok", true);
        }
    }
}
