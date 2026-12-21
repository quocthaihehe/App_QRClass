# Bảng mã lỗi QRClass

Server trả mọi lỗi theo một dạng:

```json
{ "error": { "code": "QR_EXPIRED", "message": "Mã QR đã hết hạn, hãy quét mã mới." } }
```

App chọn tiêu đề và câu báo theo `code` (file `lib/core/errors/app_error.dart`). `message` chỉ dùng khi app chưa biết mã đó. Thêm mã mới thì sửa cả ba chỗ: `server/src/common/errors.ts`, file Dart trên và bảng này.

| Mã | HTTP | Khi nào | App báo gì |
| --- | --- | --- | --- |
| `VALIDATION_FAILED` | 400 | Thiếu trường, sai kiểu, khoảng ngày quá 62 ngày | Dữ liệu chưa hợp lệ |
| `NOT_FOUND` | 404 | Đường dẫn không tồn tại | Không tìm thấy |
| `SERVER_ERROR` | 500 | Lỗi không lường trước ở server | Máy chủ đang lỗi, thử lại sau |
| `AUTH_INVALID_CREDENTIALS` | 401 | Sai email hoặc mật khẩu | Email hoặc mật khẩu chưa đúng |
| `AUTH_REQUIRED` | 401 | Thiếu token, token hết hạn hoặc không hợp lệ | Đăng nhập lại |
| `AUTH_FORBIDDEN` | 403 | Sai vai trò, hoặc không phải giảng viên của buổi | Không có quyền |
| `DEVICE_REQUIRED` | 400 | Sinh viên đăng nhập hoặc điểm danh mà không gửi mã thiết bị | Lỗi app, cài lại |
| `DEVICE_MISMATCH` | 403 | Tài khoản đã gắn với máy khác | Màn "Tài khoản đã gắn với máy khác", nút gửi yêu cầu đổi máy |
| `DEVICE_CHANGE_PENDING` | 409 | Máy này đã gửi yêu cầu đổi máy, đang chờ duyệt | Chờ giảng viên duyệt |
| `DEVICE_CHANGE_NOT_FOUND` | 404 | Yêu cầu đổi máy không tồn tại hoặc không thuộc lớp của giảng viên | Không tìm thấy yêu cầu |
| `SESSION_NOT_FOUND` | 404 | Id buổi học sai hoặc không liên quan tới người dùng | Không tìm thấy buổi học |
| `SESSION_NOT_OPEN` | 409 | Buổi chưa mở hoặc đã đóng điểm danh | Giảng viên chưa mở điểm danh |
| `SESSION_ENDED` | 409 | Buổi đã kết thúc | Buổi học đã kết thúc |
| `NOT_ENROLLED` | 403 | Sinh viên không có tên trong lớp | Bạn không có tên trong lớp này |
| `QR_INVALID` | 400 | Không phải mã QRClass, sai chữ ký, mã của buổi không tồn tại | Mã QR không hợp lệ |
| `QR_EXPIRED` | 410 | Mã của chu kỳ cũ, quá thời gian ân hạn | Mã đã hết hạn, quét mã đang chiếu |
| `ALREADY_CHECKED_IN` | 409 | Đã có lượt có mặt hoặc trễ cho buổi này | Bạn đã điểm danh rồi |
| `LOCATION_REQUIRED` | 400 | Lượt điểm danh không kèm tọa độ hợp lệ | Cần quyền vị trí |
| `CHECKIN_REVOKED` | 409 | Giảng viên đã gỡ lượt điểm danh của sinh viên ở buổi này | Lượt điểm danh đã bị gỡ |
| `PAIRING_INVALID` | 404 | Mã ghép trang chiếu sai, đã dùng hoặc hết hạn | Mã ghép không đúng |

Các mã chỉ có ở phía app, không do server trả:

| Mã | Khi nào |
| --- | --- |
| `NETWORK_OFFLINE` | Connectivity Plus báo không có mạng, hoặc Dio không kết nối được server |
| `NETWORK_TIMEOUT` | Quá thời gian chờ (10 giây) sau khi đã thử lại |
| `LOCATION_OFF` | Điện thoại tắt vị trí (GPS) |
| `LOCATION_DENIED` | Người dùng từ chối quyền vị trí |
| `LOCATION_DENIED_FOREVER` | Quyền vị trí bị chặn, phải mở Cài đặt để cấp lại |
| `LOCATION_TIMEOUT` | GPS không trả vị trí trong 10 giây và không có vị trí nào trong 2 phút gần nhất |
