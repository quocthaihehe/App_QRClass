# QRClass backend demo

Backend Java 17 dùng SQLite. Dữ liệu nằm trong `backend/data/qrclass.db`. Embedding khuôn mặt được mã hóa AES-GCM; khóa nằm tại `backend/data/face.key`. Thư mục `data` đã bị loại khỏi Git. Sao lưu cả DB lẫn khóa nếu muốn giữ dữ liệu.

## Chạy

Tại thư mục gốc dự án, mở hai cửa sổ terminal:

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

Tài khoản demo hiện có: `sv@qrclass.app`, `gv@qrclass.app`, mật khẩu chung `123456`. Tài khoản và lịch học vẫn lấy từ dữ liệu mẫu của Flutter; backend lưu phiên mở, QR, điểm danh, vector khuôn mặt và đơn nghỉ. Điểm danh thủ công và nút giả lập sinh viên cũng ghi vào backend. Ảnh minh chứng trong đơn và lịch sử điểm danh mẫu cũ của Flutter chưa đồng bộ sang backend.

## Luồng demo

1. Trên máy giảng viên, đăng nhập và mở điểm danh cho buổi đang diễn ra. QR do backend ký và đổi mỗi phút.
2. Trên máy sinh viên, đăng nhập và quét mã bằng camera.
3. Lần đầu chụp khuôn mặt, app tải model TFLite của MediaPipe/Intel và lưu trong bộ nhớ riêng của app. Nếu đã đăng ký khuôn mặt, app chụp ảnh, tạo vector 256 chiều trên máy, gửi vector để backend đối chiếu với bản đã mã hóa trong SQLite. Nếu chưa đăng ký, app cho chọn điểm danh chỉ bằng QR.
4. Backend kiểm tra thời gian phiên, chữ ký QR và cặp sinh viên/buổi học chưa được điểm danh.

## Giới hạn bảo mật của bản demo

Mật khẩu demo cố định, token đăng nhập chỉ nằm trong bộ nhớ server, chưa có chống ảnh/video giả khuôn mặt và chưa có xác thực thiết bị. Luồng QR-only cố ý yếu hơn luồng QR+khuôn mặt. Không dùng dữ liệu sinh trắc học thật hoặc triển khai ra Internet trước khi bổ sung quản lý tài khoản, TLS, chống giả mạo, chính sách lưu/xóa dữ liệu và kiểm thử ngưỡng so khớp trên thiết bị thực.
