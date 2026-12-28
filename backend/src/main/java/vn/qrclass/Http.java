package vn.qrclass;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.sun.net.httpserver.HttpExchange;
import java.io.IOException;
import java.time.Instant;
import java.time.format.DateTimeParseException;

/** Các hàm dùng chung để đọc yêu cầu của app và gửi câu trả lời dạng JSON. */
final class Http {
    /** Công cụ của thư viện Jackson: đổi qua lại giữa JSON và đối tượng Java. */
    private static final ObjectMapper JSON = new ObjectMapper();

    private Http() {}   // lớp chỉ có hàm static nên không cho tạo đối tượng

    /** Đọc phần thân của yêu cầu thành JSON. maxBytes chặn dữ liệu quá lớn. */
    static JsonNode readBody(HttpExchange request, int maxBytes) throws IOException {
        // Đọc dư 1 byte để biết dữ liệu có vượt giới hạn hay không
        byte[] bytes = request.getRequestBody().readNBytes(maxBytes + 1);
        if (bytes.length > maxBytes) throw new ApiException(400, "Dữ liệu quá lớn");
        return JSON.readTree(bytes);   // đổi chuỗi JSON thành cây dữ liệu
    }

    /** Lấy một ô chữ bắt buộc phải có. */
    static String text(JsonNode body, String field) {
        String value = body.path(field).asText("").trim();   // không có thì coi là chuỗi rỗng
        if (value.isEmpty()) throw new ApiException(400, "Thiếu " + field);
        return value;
    }

    /** Lấy một ô đúng/sai bắt buộc phải có. */
    static boolean flag(JsonNode body, String field) {
        if (!body.path(field).isBoolean()) throw new ApiException(400, "Thiếu " + field);
        return body.path(field).asBoolean();
    }

    /** Lấy một ô thời gian, ví dụ "2026-12-28T07:00:00Z". */
    static Instant time(JsonNode body, String field) {
        try {
            return Instant.parse(text(body, field));
        } catch (DateTimeParseException e) {
            throw new ApiException(400, "Thời gian không hợp lệ: " + field);
        }
    }

    /** Trả lời app bằng JSON. */
    static void sendJson(HttpExchange request, int status, Object data) throws IOException {
        sendBytes(request, status, "application/json; charset=utf-8", JSON.writeValueAsBytes(data));
    }

    /** Trả lời app bằng dữ liệu thô, dùng cho ảnh. */
    static void sendBytes(HttpExchange request, int status, String contentType, byte[] bytes) throws IOException {
        request.getResponseHeaders().set("Content-Type", contentType);    // cho app biết kiểu dữ liệu
        request.getResponseHeaders().set("Cache-Control", "no-store");    // không lưu lại trên đường truyền
        request.sendResponseHeaders(status, bytes.length);                // gửi mã HTTP và độ dài
        request.getResponseBody().write(bytes);                           // gửi nội dung
    }
}
