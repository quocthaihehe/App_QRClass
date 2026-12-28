package vn.qrclass;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.node.MissingNode;
import com.sun.net.httpserver.HttpExchange;
import com.sun.net.httpserver.HttpServer;
import java.io.IOException;
import java.net.InetSocketAddress;
import java.nio.file.Files;
import java.util.Map;
import java.util.concurrent.Executors;

/**
 * Điểm bắt đầu của máy chủ QRClass.
 * App gửi yêu cầu tới địa chỉ /api/..., hàm route() bên dưới chuyển yêu cầu tới đúng chức năng:
 *   AuthApi    đăng nhập
 *   SessionApi giảng viên mở điểm danh, lấy QR, điểm danh tay
 *   CheckInApi sinh viên quét QR và xác minh khuôn mặt
 *   FaceApi    đăng ký và đổi khuôn mặt
 *   LeaveApi   đơn xin nghỉ
 */
public final class Server {
    private static final int SMALL_BODY = 64 * 1024;           // yêu cầu thường: tối đa 64 KB
    private static final int LEAVE_BODY = 13 * 1024 * 1024;    // đơn nghỉ có kèm ảnh: tối đa 13 MB

    private Server() {}

    public static void main(String[] args) throws Exception {
        // Lấy cổng từ biến môi trường PORT, không có thì dùng 8080
        start(Integer.parseInt(System.getenv().getOrDefault("PORT", "8080")));
    }

    /** Chuẩn bị dữ liệu rồi mở máy chủ. port = 0 nghĩa là tự chọn cổng trống (dùng khi chạy test). */
    static HttpServer start(int port) throws Exception {
        Database.prepare();    // tạo bảng và tài khoản mẫu
        FaceData.loadKey();    // nạp khóa mã hóa khuôn mặt
        // Chỉ nghe trên 127.0.0.1, nên máy khác trong mạng không gọi vào được
        HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", port), 0);
        server.createContext("/api/", Server::handle);            // mọi địa chỉ /api/... đều vào hàm handle
        server.setExecutor(Executors.newCachedThreadPool());      // phục vụ nhiều người cùng lúc
        server.start();
        int realPort = server.getAddress().getPort();
        // Ghi số cổng ra file để run-frontend.bat tự tìm thấy máy chủ
        Files.writeString(Database.FOLDER.resolve("server.port"), Integer.toString(realPort));
        System.out.println("QRClass demo backend: http://127.0.0.1:" + realPort);
        return server;
    }

    /** Nhận một yêu cầu, xử lý và trả lời. Mọi lỗi đều được đổi thành câu trả lời JSON. */
    private static void handle(HttpExchange request) throws IOException {
        try {
            Object answer = route(request);
            if (answer != null) Http.sendJson(request, 200, answer);   // null: chức năng đã tự trả lời (gửi ảnh)
        } catch (ApiException e) {
            Http.sendJson(request, e.status, Map.of("error", e.getMessage()));   // lỗi có chủ đích
        } catch (Exception e) {
            e.printStackTrace();   // lỗi ngoài dự kiến: in ra màn hình để lập trình viên xem
            Http.sendJson(request, 500, Map.of("error", "Lỗi máy chủ"));
        } finally {
            request.close();       // luôn đóng kết nối
        }
    }

    /** Dựa vào phương thức và địa chỉ để gọi đúng chức năng. */
    private static Object route(HttpExchange request) throws Exception {
        String method = request.getRequestMethod();
        String path = request.getRequestURI().getPath();
        String action = method + " " + path;   // ví dụ "POST /api/login"

        // Đọc dữ liệu gửi kèm (chỉ POST và PUT mới có)
        int limit = action.equals("POST /api/leaves") ? LEAVE_BODY : SMALL_BODY;
        boolean hasBody = method.equals("POST") || method.equals("PUT");
        JsonNode body = hasBody ? Http.readBody(request, limit) : MissingNode.getInstance();

        // Hai chức năng không cần đăng nhập
        if (action.equals("GET /api/health")) return Map.of("ok", true);
        if (action.equals("POST /api/login")) return AuthApi.login(body);

        // Từ đây trở đi bắt buộc đã đăng nhập
        String user = AuthApi.currentUser(request.getRequestHeaders().getFirst("Authorization"));

        // Các địa chỉ cố định
        switch (action) {
            case "POST /api/sessions/open": return SessionApi.setOpen(user, body);
            case "POST /api/attendance/scan": return CheckInApi.scan(user, body);
            case "POST /api/attendance": return CheckInApi.checkIn(user, body);
            case "GET /api/attendance": return CheckInApi.history(user);
            case "GET /api/faces/me": return FaceApi.state(user);
            case "PUT /api/faces/me": return FaceApi.register(user, body);
            case "POST /api/faces/me/change-request": return FaceApi.requestChange(user);
            case "GET /api/faces/change-requests": return FaceApi.listChanges(user);
            case "POST /api/faces/change-requests/review": return FaceApi.reviewChange(user, body);
            case "POST /api/leaves": return LeaveApi.create(user, body);
            case "GET /api/leaves": return LeaveApi.list(user);
            case "POST /api/leaves/review": return LeaveApi.review(user, body);
            default: break;   // không khớp thì xét tiếp các địa chỉ có chứa id
        }

        // Các địa chỉ có id ở giữa. "/api/sessions/ABC/qr" tách ra được ["", "api", "sessions", "ABC", "qr"]
        String[] parts = path.split("/");
        if (parts.length == 5 && parts[2].equals("sessions")) {
            String sessionId = parts[3];
            switch (method + " " + parts[4]) {
                case "GET state": return SessionApi.state(sessionId);
                case "GET qr": return SessionApi.qr(user, sessionId);
                case "GET attendance": return SessionApi.listAttendance(user, sessionId);
                case "POST attendance": return SessionApi.markByHand(user, sessionId, body);
                default: break;
            }
        }
        if (method.equals("GET") && parts.length == 5 && path.startsWith("/api/leaves/attachments/")) {
            LeaveApi.sendImage(request, user, parts[4]);
            return null;   // ảnh đã được gửi thẳng
        }
        throw new ApiException(404, "Không tìm thấy API");
    }
}
