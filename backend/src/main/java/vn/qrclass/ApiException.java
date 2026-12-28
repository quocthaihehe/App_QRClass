package vn.qrclass;

/**
 * Lỗi có chủ đích để báo về cho app, ví dụ: 403 "Khuôn mặt không khớp".
 * Ở bất kỳ đâu chỉ cần "throw new ApiException(...)", Server sẽ bắt và trả lời app.
 */
class ApiException extends RuntimeException {
    /** Mã HTTP: 400 dữ liệu sai, 401 chưa đăng nhập, 403 không có quyền, 404 không tìm thấy, 409 bị trùng. */
    final int status;

    ApiException(int status, String message) {
        super(message);         // lưu câu thông báo lỗi
        this.status = status;   // lưu mã HTTP
    }
}
