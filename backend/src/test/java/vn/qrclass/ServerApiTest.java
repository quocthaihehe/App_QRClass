package vn.qrclass;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.sun.net.httpserver.HttpServer;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.file.Files;
import java.nio.file.Path;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.time.Instant;
import java.util.Arrays;
import java.util.Base64;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;

/**
 * Kiểm tra máy chủ bằng cách gọi API thật qua HTTP.
 * Máy chủ chạy ở một cổng trống và lưu vào thư mục tạm, không đụng tới backend/data.
 */
class ServerApiTest {
    private static final ObjectMapper JSON = new ObjectMapper();
    private static final HttpClient CLIENT = HttpClient.newHttpClient();

    private static Path dir;           // thư mục dữ liệu tạm
    private static HttpServer server;
    private static String base;        // địa chỉ máy chủ, ví dụ http://127.0.0.1:50000

    // Mã đăng nhập (token) của ba người dùng chung cho các bài test
    private static String student;     // sv1
    private static String lecturer;    // gv1
    private static String other;       // sv2, một sinh viên khác

    // ---------- Chuẩn bị và dọn dẹp ----------

    /** Chạy một lần trước mọi bài test: tạo dữ liệu bản cũ, mở máy chủ, đăng nhập. */
    @BeforeAll
    static void boot() throws Exception {
        dir = Files.createTempDirectory("qrclass-test-");
        System.setProperty("qrclass.dataDir", dir.toString());   // phải đặt trước khi mở máy chủ
        createOldDatabase();
        server = Server.start(0);   // 0: tự chọn cổng trống
        base = "http://127.0.0.1:" + server.getAddress().getPort();
        student = login("sv@qrclass.app");
        lecturer = login("gv@qrclass.app");
        other = login("sv2@qrclass.app");
    }

    /** Chạy một lần sau cùng: tắt máy chủ. */
    @AfterAll
    static void stop() {
        if (server != null) server.stop(0);
    }

    /** Tạo cơ sở dữ liệu giống bản cũ: chỉ có 3 bảng, chưa có bảng đơn nghỉ và bảng ảnh. */
    private static void createOldDatabase() throws SQLException {
        try (Connection db = openDatabase(); Statement s = db.createStatement()) {
            s.execute("""
                CREATE TABLE users(
                    id TEXT PRIMARY KEY,
                    name TEXT NOT NULL,
                    email TEXT UNIQUE NOT NULL,
                    role TEXT NOT NULL,
                    student_code TEXT)""");
            s.execute("""
                CREATE TABLE sessions(
                    id TEXT PRIMARY KEY,
                    lecturer_id TEXT NOT NULL,
                    course_name TEXT NOT NULL,
                    starts_at TEXT NOT NULL,
                    ends_at TEXT NOT NULL,
                    is_open INTEGER NOT NULL DEFAULT 0)""");
            s.execute("""
                CREATE TABLE attendance(
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    session_id TEXT NOT NULL,
                    student_id TEXT NOT NULL,
                    checked_at TEXT NOT NULL,
                    method TEXT NOT NULL,
                    UNIQUE(session_id,student_id))""");
            s.execute("""
                INSERT INTO users VALUES
                    ('sv1','Student','sv@qrclass.app','student','1'),
                    ('gv1','Lecturer','gv@qrclass.app','lecturer','2'),
                    ('sv2','Other','sv2@qrclass.app','student','3')""");
            s.execute("""
                INSERT INTO sessions VALUES
                    ('legacy','gv1','Legacy','2020-01-01T00:00:00Z','2030-01-01T00:00:00Z',0)""");
        }
    }

    // ---------- Các hàm dùng chung ----------

    /** Mở thẳng file cơ sở dữ liệu tạm, không qua máy chủ. */
    private static Connection openDatabase() throws SQLException {
        return DriverManager.getConnection("jdbc:sqlite:" + dir.resolve("qrclass.db"));
    }

    /** Gửi một yêu cầu. token = null: chưa đăng nhập; body = null: không gửi kèm dữ liệu. */
    private static HttpResponse<String> send(String method, String path, String token, Object body)
            throws Exception {
        HttpRequest.Builder request = HttpRequest.newBuilder(URI.create(base + path));
        if (token != null) request.header("Authorization", "Bearer " + token);
        if (body == null) {
            request.method(method, HttpRequest.BodyPublishers.noBody());
        } else {
            String text = JSON.writeValueAsString(body);   // đổi Map thành chuỗi JSON
            request.header("Content-Type", "application/json");
            request.method(method, HttpRequest.BodyPublishers.ofString(text));
        }
        return CLIENT.send(request.build(), HttpResponse.BodyHandlers.ofString());
    }

    /** Gửi yêu cầu và chỉ lấy mã HTTP: 200 là thành công, 4xx là bị từ chối. */
    private static int code(String method, String path, String token, Object body) throws Exception {
        return send(method, path, token, body).statusCode();
    }

    /** Gửi yêu cầu và đọc câu trả lời thành JSON. */
    private static JsonNode json(String method, String path, String token, Object body) throws Exception {
        return JSON.readTree(send(method, path, token, body).body());
    }

    /** Đăng nhập bằng mật khẩu mẫu và trả về token. */
    private static String login(String email) throws Exception {
        Map<String, Object> body = Map.of("email", email, "password", "123456");
        return json("POST", "/api/login", null, body).path("token").asText();
    }

    /** Khuôn mặt giả gồm 256 số: vị trí person là 1, còn lại là 0. Khác vị trí là khác người. */
    private static int[] face(int person) {
        int[] vector = new int[256];
        vector[person] = 1;
        return vector;
    }

    /** Một đơn xin nghỉ hợp lệ, buổi học dài 1 giờ. Trả về HashMap để bài test sửa thêm được. */
    private static Map<String, Object> leave(String sessionId, String lecturerId, Instant start) {
        Map<String, Object> body = new HashMap<>();
        body.put("sessionId", sessionId);
        body.put("lecturerId", lecturerId);
        body.put("courseName", "Test");
        body.put("startsAt", start.toString());
        body.put("endsAt", start.plusSeconds(3600).toString());
        body.put("studentName", "Student");
        body.put("reason", "Sick");
        return body;
    }

    /** Giảng viên gv1 mở điểm danh một buổi đang diễn ra, rồi lấy nội dung mã QR. */
    private static String openAndGetQr(String sessionId) throws Exception {
        Instant now = Instant.now();
        Map<String, Object> body = Map.of(
            "sessionId", sessionId,
            "courseName", "Test",
            "startsAt", now.minusSeconds(600).toString(),
            "endsAt", now.plusSeconds(3600).toString(),
            "open", true);
        assertEquals(200, code("POST", "/api/sessions/open", lecturer, body));
        return json("GET", "/api/sessions/" + sessionId + "/qr", lecturer, null).path("token").asText();
    }

    // ---------- Các bài test ----------

    /** Mở máy chủ với dữ liệu bản cũ: bảng mới được thêm vào, dữ liệu cũ còn nguyên. */
    @Test
    void migrationCreatesAttachmentTableWithoutChangingLegacyData() throws Exception {
        String oldSession = "SELECT course_name FROM sessions WHERE id='legacy'";
        String newTable = "SELECT name FROM sqlite_master WHERE type='table' AND name='leave_attachments'";
        try (Connection db = openDatabase(); Statement s = db.createStatement()) {
            // Buổi học cũ vẫn còn
            try (ResultSet row = s.executeQuery(oldSession)) {
                assertTrue(row.next());
                assertEquals("Legacy", row.getString(1));
            }
            // Bảng ảnh minh chứng đã được tạo
            try (ResultSet row = s.executeQuery(newTable)) {
                assertTrue(row.next());
            }
        }
        // API vẫn đọc được buổi học cũ
        assertEquals(200, code("GET", "/api/sessions/legacy/state", student, null));
    }

    /** Đơn nghỉ kèm ảnh: ảnh sai bị từ chối, và chỉ người liên quan xem được ảnh. */
    @Test
    void leaveImagesValidationPermissionsAndListing() throws Exception {
        // 8 byte đầu là dấu hiệu nhận biết file PNG
        byte[] pngBytes = {(byte) 137, 80, 78, 71, 13, 10, 26, 10, 1};
        byte[] tooBigBytes = Arrays.copyOf(pngBytes, 3 * 1024 * 1024 + 1);   // hơn 3 MB đúng 1 byte
        String png = Base64.getEncoder().encodeToString(pngBytes);
        String tooBig = Base64.getEncoder().encodeToString(tooBigBytes);
        String notImage = Base64.getEncoder().encodeToString(new byte[] {1, 2, 3});
        Map<String, Object> request = leave("leave-session", "gv1", Instant.now().plusSeconds(3600));

        // Ảnh không hợp lệ: sai định dạng, quá 3 ảnh, quá 3 MB
        request.put("images", List.of(notImage));
        assertEquals(400, code("POST", "/api/leaves", student, request));
        request.put("images", List.of(png, png, png, png));
        assertEquals(400, code("POST", "/api/leaves", student, request));
        request.put("images", List.of(tooBig));
        assertEquals(400, code("POST", "/api/leaves", student, request));

        // Các đơn bị từ chối không được lưu lại
        assertEquals(0, json("GET", "/api/leaves", lecturer, null).size());

        // Đơn đúng thì được lưu, giảng viên của buổi học thấy đơn và ảnh
        request.put("images", List.of(png));
        JsonNode created = json("POST", "/api/leaves", student, request);
        assertTrue(created.has("id"));
        JsonNode row = json("GET", "/api/leaves", lecturer, null).get(0);
        String image = "/api/leaves/attachments/" + row.path("attachments").get(0).asText();

        // Người gửi và giảng viên của buổi học xem được ảnh
        assertEquals(200, code("GET", image, student, null));
        assertEquals(200, code("GET", image, lecturer, null));

        // Sinh viên khác và giảng viên khác không xem được; ảnh không có thật thì báo 404
        assertEquals(403, code("GET", image, other, null));
        assertEquals(403, code("GET", image, login("gv2@qrclass.app"), null));
        assertEquals(404, code("GET", "/api/leaves/attachments/99999", other, null));
    }

    /** Phải có khuôn mặt mới điểm danh được, và muốn đổi khuôn mặt thì giảng viên phải đồng ý. */
    @Test
    void faceIsRequiredAndCannotBeSwappedWithoutLecturer() throws Exception {
        Map<String, Object> mine = Map.of("embedding", face(0));
        Map<String, Object> friend = Map.of("embedding", face(1));
        Map<String, Object> qr = Map.of("token", openAndGetQr("face-1"));

        // Chưa đăng ký khuôn mặt thì không quét được
        assertEquals(403, code("POST", "/api/attendance/scan", student, qr));

        // Đăng ký được một lần, không tự ghi đè hay tự xóa được
        assertEquals(200, code("PUT", "/api/faces/me", student, mine));
        assertEquals(409, code("PUT", "/api/faces/me", student, friend));
        assertEquals(404, code("DELETE", "/api/faces/me", student, null));

        // Không được bỏ qua bước quét để điểm danh thẳng bằng mã QR
        assertEquals(400, code("POST", "/api/attendance", student, qr));

        // Quét mã để lấy "lượt quét"
        String ticket = json("POST", "/api/attendance/scan", student, qr).path("ticket").asText();
        Map<String, Object> noFace = Map.of("ticket", ticket);
        Map<String, Object> withMine = Map.of("ticket", ticket, "embedding", face(0));
        Map<String, Object> withFriend = Map.of("ticket", ticket, "embedding", face(1));

        // Thiếu khuôn mặt, dùng lượt quét của người khác, hoặc sai khuôn mặt: đều bị từ chối
        assertEquals(400, code("POST", "/api/attendance", student, noFace));
        assertEquals(400, code("POST", "/api/attendance", other, withMine));
        assertEquals(403, code("POST", "/api/attendance", student, withFriend));

        // Đúng khuôn mặt thì có mặt; lượt quét chỉ dùng một lần và không điểm danh lại được
        assertEquals(200, code("POST", "/api/attendance", student, withMine));
        assertEquals(400, code("POST", "/api/attendance", student, withMine));
        assertEquals(409, code("POST", "/api/attendance/scan", student, qr));

        String change = "/api/faces/me/change-request";         // sinh viên xin đổi
        String changes = "/api/faces/change-requests";          // giảng viên xem danh sách
        String review = "/api/faces/change-requests/review";    // giảng viên trả lời
        Map<String, Object> agree = Map.of("studentId", "sv1", "approved", true);
        Map<String, Object> refuse = Map.of("studentId", "sv1", "approved", false);

        // Chưa có khuôn mặt thì không xin đổi được; chưa ai xin thì không có gì để duyệt
        assertEquals(400, code("POST", change, other, null));
        assertEquals(404, code("POST", review, lecturer, agree));

        // Xin đổi xong vẫn chưa đổi được, sinh viên cũng không tự xem hay tự duyệt được
        assertEquals(200, code("POST", change, student, null));
        assertEquals(409, code("PUT", "/api/faces/me", student, friend));
        assertEquals(403, code("GET", changes, student, null));
        assertEquals(403, code("POST", review, student, agree));

        // Giảng viên thấy yêu cầu và từ chối: khuôn mặt cũ được giữ nguyên
        assertEquals("sv1", json("GET", changes, lecturer, null).get(0).path("studentId").asText());
        assertEquals(200, code("POST", review, lecturer, refuse));
        assertEquals(409, code("PUT", "/api/faces/me", student, friend));

        // Xin lại và được đồng ý: đăng ký được khuôn mặt mới
        assertEquals(200, code("POST", change, student, null));
        assertEquals(200, code("POST", review, lecturer, agree));
        assertEquals(200, code("PUT", "/api/faces/me", student, friend));
    }

    /** Đơn nghỉ phải gửi trước giờ học, và lời nhắn của giảng viên được lưu lại. */
    @Test
    void leaveMustBeSentBeforeClassAndKeepsLecturerNote() throws Exception {
        Instant now = Instant.now();

        // Buổi học bắt đầu 1 phút trước: từ chối. Còn 10 phút nữa mới học: nhận đơn
        Map<String, Object> late = leave("started", "gv3", now.minusSeconds(60));
        Map<String, Object> early = leave("upcoming", "gv3", now.plusSeconds(600));
        assertEquals(400, code("POST", "/api/leaves", other, late));
        assertEquals(200, code("POST", "/api/leaves", other, early));

        // Chỉ giảng viên của buổi học (gv3) duyệt được đơn, gv1 thì không
        String gv3 = login("gv3@qrclass.app");
        String id = json("GET", "/api/leaves", gv3, null).get(0).path("id").asText();
        Map<String, Object> review = Map.of("id", id, "approved", false, "note", "Gap giang vien");
        assertEquals(403, code("POST", "/api/leaves/review", lecturer, review));
        assertEquals(200, code("POST", "/api/leaves/review", gv3, review));

        // Sinh viên thấy kết quả, lời nhắn và thời điểm duyệt
        JsonNode row = json("GET", "/api/leaves", other, null).get(0);
        assertEquals("rejected", row.path("status").asText());
        assertEquals("Gap giang vien", row.path("note").asText());
        assertFalse(row.path("reviewedAt").isNull());
    }

    /** Mã QR giả hoặc hết hạn bị từ chối. */
    @Test
    void fakeOrExpiredQrIsRejected() throws Exception {
        long now = 1_700_000_030L;   // một thời điểm cố định, tính bằng giây
        String qr = QrCode.create("s1", now);
        String badSignature = "QRC2|s1|" + now / 60 + "|deadbeefdead";

        assertTrue(QrCode.isValid(qr, now));                              // mã thật, còn hạn
        assertFalse(QrCode.isValid(qr, now + 180));                       // quá 3 phút
        assertFalse(QrCode.isValid(qr.replace("s1", "s2"), now));         // sửa sang buổi khác
        assertFalse(QrCode.isValid(badSignature, now));                   // chữ ký giả
        assertFalse(QrCode.isValid("abc", now));                          // không đúng dạng
    }
}
