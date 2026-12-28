package vn.qrclass;

import com.fasterxml.jackson.databind.JsonNode;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;

/** Đăng ký khuôn mặt và đổi khuôn mặt (phải được giảng viên cho phép). */
final class FaceApi {
    private FaceApi() {}

    /** GET /api/faces/me: đã đăng ký chưa, có đang xin đổi không. */
    static Object state(String user) throws Exception {
        try (Connection db = Database.open()) {
            return Map.of(
                "registered", Database.exists(db, "SELECT 1 FROM faces WHERE student_id=?", user),
                "changeRequested", Database.exists(db, "SELECT 1 FROM face_change_requests WHERE student_id=?", user));
        }
    }

    /** PUT /api/faces/me: sinh viên đăng ký khuôn mặt. Chỉ được khi chưa có khuôn mặt nào. */
    static Object register(String user, JsonNode body) throws Exception {
        double[] vector = FaceData.read(body);
        try (Connection db = Database.open()) {
            Database.requireRole(db, user, "student", "Chỉ sinh viên đăng ký khuôn mặt");
            // DO NOTHING: đã có khuôn mặt thì không ghi đè, số dòng thay đổi sẽ là 0
            int added = Database.update(db,
                "INSERT INTO faces(student_id,embedding,model,updated_at) VALUES(?,?,?,?) ON CONFLICT(student_id) DO NOTHING",
                user, FaceData.encrypt(vector), "intel0095-v7", Instant.now().toString());
            if (added == 0) throw new ApiException(409, "Đã đăng ký khuôn mặt, muốn đổi cần giảng viên cho phép");
            return Map.of("registered", true);
        }
    }

    /** POST /api/faces/me/change-request: sinh viên xin đổi khuôn mặt. */
    static Object requestChange(String user) throws Exception {
        try (Connection db = Database.open()) {
            if (!Database.exists(db, "SELECT 1 FROM faces WHERE student_id=?", user)) {
                throw new ApiException(400, "Chưa đăng ký khuôn mặt");
            }
            // Bấm xin nhiều lần cũng chỉ có một yêu cầu
            Database.update(db, "INSERT OR IGNORE INTO face_change_requests VALUES(?,?)", user, Instant.now().toString());
            return Map.of("changeRequested", true);
        }
    }

    /** GET /api/faces/change-requests: giảng viên xem ai đang xin đổi, người xin trước đứng trước. */
    static Object listChanges(String user) throws Exception {
        List<Object> result = new ArrayList<>();
        try (Connection db = Database.open()) {
            Database.requireRole(db, user, "lecturer", "Chỉ giảng viên được xem");
            try (PreparedStatement p = db.prepareStatement("SELECT * FROM face_change_requests ORDER BY requested_at");
                 ResultSet row = p.executeQuery()) {
                while (row.next()) {   // đi qua từng dòng kết quả
                    result.add(Map.of("studentId", row.getString("student_id"), "requestedAt", row.getString("requested_at")));
                }
            }
        }
        return result;
    }

    /** POST /api/faces/change-requests/review: đồng ý thì xóa khuôn mặt cũ, từ chối thì giữ nguyên. */
    static Object reviewChange(String user, JsonNode body) throws Exception {
        String student = Http.text(body, "studentId");
        boolean approved = Http.flag(body, "approved");
        try (Connection db = Database.open()) {
            Database.requireRole(db, user, "lecturer", "Chỉ giảng viên được duyệt");
            db.setAutoCommit(false);   // gom hai lệnh xóa: hoặc cả hai thành công, hoặc không lệnh nào
            int found = Database.update(db, "DELETE FROM face_change_requests WHERE student_id=?", student);
            if (found == 0) throw new ApiException(404, "Yêu cầu không còn");
            if (approved) Database.update(db, "DELETE FROM faces WHERE student_id=?", student);
            db.commit();               // lưu thay đổi; nếu lỗi trước dòng này thì không có gì bị xóa
            return Map.of("ok", true);
        }
    }
}
