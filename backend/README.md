# QRClass backend demo

Backend Java 17 dùng SQLite. Dữ liệu nằm trong `backend/data/qrclass.db`. Embedding khuôn mặt được mã hóa AES-GCM; khóa nằm tại `backend/data/face.key`. Thư mục `data` đã bị loại khỏi Git. Sao lưu cả DB lẫn khóa nếu muốn giữ dữ liệu.

## Chạy

Chạy một lệnh ở thư mục gốc dự án để mở máy chủ, máy ảo và app cùng lúc:

```powershell
.\run-emulator.bat
```

Hoặc chạy từng phần trong hai cửa sổ terminal:

```powershell
.\run-backend.bat
.\run-frontend.bat
```

Có thể chọn cổng backend và thiết bị cụ thể:

```powershell
.\run-backend.bat 8081
.\run-frontend.bat emulator-5554
```

`run-frontend.bat` tự tìm cổng backend đang hoạt động và chọn thiết bị Android đầu tiên nếu không truyền ID. Backend mặc định nghe cổng 8080. Kiểm tra bằng `http://localhost:8080/api/health`.

Backend chỉ nghe trên máy tính tại `127.0.0.1`, không mở cổng ra mạng LAN. Trên Android emulator, app dùng `http://10.0.2.2:8080`. Với điện thoại cắm USB, chạy `adb reverse tcp:8080 tcp:8080` rồi dùng `--dart-define=API_BASE_URL=http://127.0.0.1:8080`. Bản debug chỉ cho HTTP tới hai địa chỉ loopback này; bản phát hành cần HTTPS.

Tài khoản demo: sinh viên `sv@qrclass.app`, giảng viên `gv@qrclass.app`, `gv2@qrclass.app`, `gv3@qrclass.app`, mật khẩu chung `123456`. Máy chủ kiểm tra đăng nhập; tên người dùng và lịch học vẫn lấy từ dữ liệu mẫu của Flutter; backend lưu phiên mở, QR, điểm danh, vector khuôn mặt và đơn nghỉ. Điểm danh thủ công và nút giả lập sinh viên cũng ghi vào backend. Lịch sử điểm danh mẫu cũ của Flutter chưa đồng bộ sang backend.

## Đọc code

Mã nguồn nằm trong `src/main/java/vn/qrclass/`, nên đọc theo thứ tự này:

| File | Nhiệm vụ |
| --- | --- |
| `Server` | Mở máy chủ, chuyển mỗi địa chỉ API tới đúng chức năng |
| `Http`, `ApiException` | Đọc yêu cầu, trả lời JSON, báo lỗi |
| `Database` | Mở SQLite, tạo bảng, thêm tài khoản mẫu |
| `AuthApi` | Đăng nhập |
| `SessionApi`, `QrCode` | Mở điểm danh, tạo và kiểm tra mã QR, điểm danh tay |
| `CheckInApi`, `FaceData` | Sinh viên điểm danh: kiểm tra mã QR rồi so khuôn mặt |
| `FaceApi` | Đăng ký và đổi khuôn mặt |
| `LeaveApi` | Đơn xin nghỉ |

## Đơn nghỉ và ảnh minh chứng

Đơn phải được gửi trước giờ học. Khi duyệt, giảng viên gửi kèm lời nhắn; máy chủ lưu lời nhắn và giờ duyệt.

`POST /api/leaves` nhận thêm `images`: tối đa 3 ảnh JPEG hoặc PNG mã hóa base64, mỗi ảnh tối đa 3 MB. `GET /api/leaves` trả `attachments` là danh sách id ảnh; tải ảnh bằng `GET /api/leaves/attachments/{id}`. Chỉ sinh viên gửi đơn và giảng viên của buổi học được xem. Ảnh lưu trong SQLite, **không mã hóa**.

## Test

Chạy `mvn -q test` trong `backend/`. Test dùng thư mục dữ liệu tạm, không đụng `backend/data`. Có thể đổi thư mục dữ liệu bằng `-Dqrclass.dataDir=...` hoặc biến môi trường `QRCLASS_DATA_DIR` (mặc định `data`).

## Luồng demo

1. Trên máy giảng viên, đăng nhập và mở điểm danh cho buổi đang diễn ra. QR do backend ký và đổi mỗi phút.
2. Trên máy sinh viên, đăng nhập và quét mã bằng camera.
3. Lần đầu chụp khuôn mặt, app tải model TFLite của MediaPipe/Intel và lưu trong bộ nhớ riêng của app. Bắt buộc đăng ký khuôn mặt trước khi điểm danh. Ngay khi quét, app gửi mã tới `POST /api/attendance/scan` để backend kiểm tra và cấp lượt quét dùng trong 3 phút; sau đó app chụp ảnh, tạo vector 256 chiều trên máy và gửi kèm lượt quét tới `POST /api/attendance` để đối chiếu với bản đã mã hóa trong SQLite. Muốn đổi khuôn mặt, sinh viên gửi yêu cầu và giảng viên duyệt trong Hồ sơ. Ai không dùng được khuôn mặt thì giảng viên điểm danh tay.
4. Backend kiểm tra thời gian phiên, chữ ký QR và cặp sinh viên/buổi học chưa được điểm danh.

## Giới hạn bảo mật của bản demo

Mật khẩu demo cố định, token đăng nhập chỉ nằm trong bộ nhớ server, chưa có chống ảnh/video giả khuôn mặt và chưa có xác thực thiết bị. Lần đăng ký khuôn mặt đầu tiên chưa có ai xác nhận đúng người. Không dùng dữ liệu sinh trắc học thật hoặc triển khai ra Internet trước khi bổ sung quản lý tài khoản, TLS, chống giả mạo, chính sách lưu/xóa dữ liệu và kiểm thử ngưỡng so khớp trên thiết bị thực.
