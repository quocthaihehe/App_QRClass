# Bảng mã lỗi QRClass

Mọi API trả cùng một khung. Thành công thì `status` là `true` và kết quả nằm trong `data`. Lỗi thì `status` là `false`:

```json
{ "status": false, "message": "Mã QR đã hết hạn, hãy quét mã mới.", "code": "QR_EXPIRED", "data": null }
```

Các màn hiện thẳng `message` của server. Riêng màn quét mã cần thêm tiêu đề và biểu tượng nên chọn câu báo theo `code` (file `lib/Utils/ErrorInfo.dart`). Thêm mã mới thì sửa `server/src/common/errors.ts`, `lib/Utils/ErrorCodes.dart` và bảng này.

| Mã | HTTP | Khi nào | App báo gì |
| --- | --- | --- | --- |
| `VALIDATION_FAILED` | 400, 413 | Thiếu trường, sai kiểu, khoảng ngày quá 62 ngày, nội dung quá lớn | Dữ liệu chưa hợp lệ |
| `NOT_FOUND` | 404 | Đường dẫn không tồn tại | Không tìm thấy |
| `SERVER_ERROR` | 500 | Lỗi không lường trước ở server | Máy chủ đang lỗi, thử lại sau |
| `AUTH_INVALID_CREDENTIALS` | 401 | Sai email hoặc mật khẩu | Email hoặc mật khẩu chưa đúng |
| `AUTH_REQUIRED` | 401 | Thiếu token, token hết hạn hoặc không hợp lệ | Đăng nhập lại |
| `AUTH_FORBIDDEN` | 403 | Sai vai trò, hoặc không phải giảng viên của buổi | Không có quyền |
| `AUTH_TOO_MANY_TRIES` | 429 | Sai mật khẩu 8 lần liên tiếp từ cùng một địa chỉ mạng | Thử lại sau 1 phút |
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
| `CHECKIN_EXPIRED` | 410 | Quá 60 giây từ lúc quét mà chưa xác thực khuôn mặt xong | Quá thời gian xác thực, quét lại mã |
| `MARKED_ABSENT` | 409 | Giảng viên đã ghi vắng buổi này, quét lại cũng không đổi được | Bạn đã bị ghi vắng, gặp giảng viên |
| `FACE_NOT_REGISTERED` | 409 | Quét mã khi chưa đăng ký khuôn mặt | Chưa đăng ký khuôn mặt, nút đăng ký ngay |
| `FACE_MISMATCH` | 403 | Khuôn mặt không khớp với tài khoản | Khuôn mặt không khớp, nút chụp lại |
| `FACE_TOO_MANY_TRIES` | 429 | Sai khuôn mặt quá 5 lần trong một lượt quét | Quét lại mã hoặc nhờ giảng viên điểm danh tay |
| `FACE_CHANGE_NOT_FOUND` | 404 | Yêu cầu đổi khuôn mặt không tồn tại, đã xử lý hoặc không thuộc lớp của giảng viên | Không tìm thấy yêu cầu |
| `PAIRING_INVALID` | 404 | Mã ghép trang chiếu sai, đã dùng hoặc hết hạn | Mã ghép không đúng |
| `LEAVE_EXISTS` | 409 | Buổi này đã có đơn đang chờ hoặc đã duyệt | Bạn đã có đơn nghỉ cho buổi này |
| `LEAVE_NOT_FOUND` | 404 | Đơn không tồn tại, không thuộc quyền xem, hoặc đã xử lý | Không tìm thấy đơn, tải lại danh sách |
| `SURPRISE_NOT_FOUND` | 404 | Lượt điểm danh bất ngờ không tồn tại hoặc của lớp khác | Không tìm thấy lượt điểm danh bất ngờ |
| `SURPRISE_EXPIRED` | 410 | Quá 60 giây của lượt điểm danh bất ngờ | Đã hết giờ xác thực |

Ba mã chỉ có ở phía app, không do server trả:

| Mã | Khi nào |
| --- | --- |
| `NETWORK_OFFLINE` | Connectivity Plus báo không có mạng, hoặc Dio không kết nối được server |
| `NETWORK_TIMEOUT` | Quá thời gian chờ: 5 giây để kết nối, 10 giây để nhận dữ liệu |
| `FACE_CANCELLED` | Sinh viên đóng màn chụp khuôn mặt khi chưa xong |
