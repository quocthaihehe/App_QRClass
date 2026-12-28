package vn.qrclass;

import com.fasterxml.jackson.databind.JsonNode;
import com.sun.net.httpserver.HttpExchange;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Base64;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/** Đơn xin nghỉ học: sinh viên gửi, giảng viên của buổi học duyệt. */
final class LeaveApi {
    private static final int MAX_IMAGES = 3;                       // tối đa 3 ảnh mỗi đơn
    private static final int MAX_IMAGE_BYTES = 3 * 1024 * 1024;    // mỗi ảnh tối đa 3 MB

    private LeaveApi() {}

    /** POST /api/leaves: sinh viên gửi đơn. Phải gửi trước giờ học. */
    static Object create(String user, JsonNode body) throws Exception {
        List<byte[]> images = readImages(body.path("images"));
        String sessionId = Http.text(body, "sessionId");
        try (Connection db = Database.open()) {
            Database.requireRole(db, user, "student", "Chỉ sinh viên tạo đơn");
            db.setAutoCommit(false);   // lưu đơn và ảnh cùng lúc: lỗi giữa chừng thì không lưu gì
            SessionApi.saveIfMissing(db, sessionId, Http.text(body, "lecturerId"), body);
            requireNotStarted(db, sessionId);
            Database.update(db,
                "INSERT INTO leaves(student_id,session_id,submitted_name,reason,created_at) VALUES(?,?,?,?,?)",
                user, sessionId, Http.text(body, "studentName"), Http.text(body, "reason"), Instant.now().toString());
            long leaveId = lastInsertedId(db);
            for (byte[] image : images) {
                Database.update(db, "INSERT INTO leave_attachments(leave_id,content_type,bytes) VALUES(?,?,?)",
                    leaveId, imageType(image), image);
            }
            db.commit();   // hoàn tất
            return Map.of("id", leaveId);
        }
    }

    /** Báo lỗi nếu buổi học đã bắt đầu. */
    private static void requireNotStarted(Connection db, String sessionId) throws SQLException {
        try (PreparedStatement p = db.prepareStatement("SELECT starts_at FROM sessions WHERE id=?")) {
            p.setString(1, sessionId);
            try (ResultSet row = p.executeQuery()) {
                row.next();   // chắc chắn có, vì buổi học vừa được lưu ở trên
                Instant start = Instant.parse(row.getString("starts_at"));
                if (!Instant.now().isBefore(start)) {
                    throw new ApiException(400, "Buổi học đã bắt đầu, không thể gửi đơn xin nghỉ");
                }
            }
        }
    }

    /** Lấy id của dòng vừa thêm (hàm có sẵn của SQLite). */
    private static long lastInsertedId(Connection db) throws SQLException {
        try (PreparedStatement p = db.prepareStatement("SELECT last_insert_rowid()"); ResultSet row = p.executeQuery()) {
            row.next();
            return row.getLong(1);
        }
    }

    /** Đọc và kiểm tra danh sách ảnh (dạng chữ base64) trong đơn. Không có ảnh cũng được. */
    private static List<byte[]> readImages(JsonNode list) {
        if (!list.isMissingNode() && !list.isArray()) throw new ApiException(400, "Ảnh minh chứng không hợp lệ");
        if (list.size() > MAX_IMAGES) throw new ApiException(400, "Tối đa 3 ảnh minh chứng");
        List<byte[]> images = new ArrayList<>();
        for (JsonNode item : list) {
            byte[] image;
            try {
                image = Base64.getDecoder().decode(item.asText());   // đổi chữ base64 về lại file ảnh
            } catch (IllegalArgumentException e) {
                throw new ApiException(400, "Ảnh minh chứng không hợp lệ");
            }
            if (image.length > MAX_IMAGE_BYTES) throw new ApiException(400, "Mỗi ảnh tối đa 3 MB");
            if (imageType(image) == null) throw new ApiException(400, "Ảnh phải có định dạng JPEG hoặc PNG");
            images.add(image);
        }
        return images;
    }

    /** Nhận biết loại ảnh qua các byte đầu file. Trả về null nếu không phải JPEG hay PNG. */
    private static String imageType(byte[] image) {
        if (startsWith(image, 0xFF, 0xD8, 0xFF)) return "image/jpeg";
        if (startsWith(image, 0x89, 'P', 'N', 'G', '\r', '\n', 0x1A, '\n')) return "image/png";
        return null;
    }

    private static boolean startsWith(byte[] data, int... expected) {
        if (data.length < expected.length) return false;
        for (int i = 0; i < expected.length; i++) {
            if ((data[i] & 0xFF) != expected[i]) return false;   // & 0xFF: đổi byte có dấu thành số 0..255
        }
        return true;
    }

    /** GET /api/leaves: sinh viên thấy đơn của mình, giảng viên thấy đơn của các buổi mình dạy. */
    static Object list(String user) throws Exception {
        String sql = """
            SELECT leaves.*, sessions.lecturer_id, sessions.course_name, sessions.starts_at
            FROM leaves JOIN sessions ON sessions.id = leaves.session_id
            WHERE leaves.student_id = ? OR sessions.lecturer_id = ?
            ORDER BY leaves.created_at DESC""";
        List<Object> result = new ArrayList<>();
        try (Connection db = Database.open(); PreparedStatement p = db.prepareStatement(sql)) {
            p.setString(1, user);
            p.setString(2, user);
            try (ResultSet row = p.executeQuery()) {
                while (row.next()) {
                    // Dùng LinkedHashMap vì note và reviewedAt có thể là null (Map.of không cho null)
                    Map<String, Object> leave = new LinkedHashMap<>();
                    leave.put("id", row.getString("id"));
                    leave.put("studentId", row.getString("student_id"));
                    leave.put("studentName", row.getString("submitted_name"));
                    leave.put("lecturerId", row.getString("lecturer_id"));
                    leave.put("sessionId", row.getString("session_id"));
                    leave.put("courseName", row.getString("course_name"));
                    leave.put("sessionStart", row.getString("starts_at"));
                    leave.put("reason", row.getString("reason"));
                    leave.put("status", row.getString("status"));
                    leave.put("createdAt", row.getString("created_at"));
                    leave.put("note", row.getString("note"));
                    leave.put("reviewedAt", row.getString("reviewed_at"));
                    leave.put("attachments", imageIds(db, row.getLong("id")));
                    result.add(leave);
                }
            }
        }
        return result;
    }

    /** Lấy id các ảnh của một đơn. App dùng id này để tải ảnh. */
    private static List<String> imageIds(Connection db, long leaveId) throws SQLException {
        List<String> ids = new ArrayList<>();
        try (PreparedStatement p = db.prepareStatement("SELECT id FROM leave_attachments WHERE leave_id=? ORDER BY id")) {
            p.setLong(1, leaveId);
            try (ResultSet row = p.executeQuery()) {
                while (row.next()) ids.add(row.getString("id"));
            }
        }
        return ids;
    }

    /** GET /api/leaves/attachments/{id}: tải một ảnh. Chỉ người gửi đơn và giảng viên buổi đó được xem. */
    static void sendImage(HttpExchange request, String user, String imageId) throws Exception {
        String sql = """
            SELECT leave_attachments.*, leaves.student_id, sessions.lecturer_id
            FROM leave_attachments
            JOIN leaves ON leaves.id = leave_attachments.leave_id
            JOIN sessions ON sessions.id = leaves.session_id
            WHERE leave_attachments.id = ?""";
        try (Connection db = Database.open(); PreparedStatement p = db.prepareStatement(sql)) {
            p.setString(1, imageId);
            try (ResultSet row = p.executeQuery()) {
                if (!row.next()) throw new ApiException(404, "Không tìm thấy ảnh");
                boolean isSender = user.equals(row.getString("student_id"));
                boolean isLecturer = user.equals(row.getString("lecturer_id"));
                if (!isSender && !isLecturer) throw new ApiException(403, "Không có quyền xem");
                Http.sendBytes(request, 200, row.getString("content_type"), row.getBytes("bytes"));
            }
        }
    }

    /** POST /api/leaves/review: giảng viên duyệt hoặc từ chối, kèm lời nhắn (không bắt buộc). */
    static Object review(String user, JsonNode body) throws Exception {
        String status = Http.flag(body, "approved") ? "approved" : "rejected";
        String note = body.path("note").asText("").trim();
        try (Connection db = Database.open()) {
            // Điều kiện cuối bảo đảm chỉ giảng viên của buổi học mới sửa được đơn
            int changed = Database.update(db, """
                UPDATE leaves SET status=?, note=?, reviewed_at=?
                WHERE id=? AND session_id IN (SELECT id FROM sessions WHERE lecturer_id=?)""",
                status, note.isEmpty() ? null : note, Instant.now().toString(), Http.text(body, "id"), user);
            if (changed == 0) throw new ApiException(403, "Không có quyền duyệt");
            return Map.of("ok", true);
        }
    }
}
