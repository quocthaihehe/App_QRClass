# QRClass

Ứng dụng điểm danh lớp học bằng **mã QR động 60 giây**, gồm ứng dụng **Flutter** (Android / Web / Desktop) và **Backend Node.js + SQLite** thực tế. Một ứng dụng dùng chung cho hai vai trò **Giảng viên** và **Sinh viên**.

---

## Tính năng chính

### Giảng viên
- Xem danh sách buổi học theo lịch giảng dạy và chọn buổi cần điểm danh.
- Mở / đóng buổi điểm danh với các trạng thái: **Chưa mở**, **Đang điểm danh**, **Đã đóng**.
- Trình chiếu mã QR kích thước lớn, độ tương phản cao, tự động đổi mã mới sau mỗi **60 giây**.
- Đồng hồ đếm ngược 60 giây, thanh tiến trình và cảnh báo khi QR sắp hết hạn hoặc vừa được làm mới.
- Theo dõi số lượng và danh sách sinh viên đã điểm danh theo thời gian thực, hỗ trợ điểm danh thủ công và duyệt đơn xin nghỉ phép.

### Sinh viên
- Màn hình **Quét mã QR điểm danh** sử dụng camera thật (`mobile_scanner`), hỗ trợ đèn flash, đổi camera trước/sau và nhập mã thủ công khi thiết bị không có camera.
- Kiểm tra quyền camera và thông báo rõ ràng nếu trình duyệt/thiết bị không hỗ trợ.
- Thông báo kết quả trực quan cho từng trường hợp: thành công, QR hết hạn, QR không hợp lệ, buổi chưa mở, buổi đã đóng, sinh viên không thuộc lớp, đã điểm danh rồi, thiết bị không hợp lệ, mất kết nối server.
- Xem lịch học, lịch sử điểm danh và gửi đơn xin nghỉ phép kèm ảnh minh chứng.

---

## Bảo mật & Cơ chế QR động 60 giây

- **Token QR**: Định dạng `QRC1|<sessionId>|<slot>|<nonce>|<sig16>`, ký bằng `HMAC-SHA256` tại backend (`QR_SECRET` không bao giờ đưa xuống frontend).
- **Thu hồi tức thì**: Khi QR mới được phát hành hoặc giảng viên đóng buổi điểm danh, toàn bộ QR cũ của buổi đó bị đánh dấu `revoked = 1` trong SQLite và bị từ chối ngay lập tức (`410 QR_EXPIRED` / `409 SESSION_CLOSED`).
- **Định danh thiết bị**: Khi đăng nhập, server cấp JWT (`Authorization: Bearer ...`) và `deviceToken` có chữ ký `HMAC-SHA256` gắn với `userId` và `deviceId` (`X-Device-Token`). Một thiết bị không thể dùng để điểm danh hộ nhiều sinh viên trong cùng buổi học.
- **Chống điểm danh trùng**: Kiểm tra trong transaction `BEGIN IMMEDIATE` kết hợp ràng buộc `UNIQUE(session_id, student_id)` trong bảng `attendance_records`.

---

## Kiến trúc & Cấu trúc thư mục

```text
App_QRClass/
├── backend/
│   ├── migrations/001_init.sql   # Schema SQLite (users, courses, enrollments, class_sessions,
│   │                             # attendance_sessions, qr_tokens, devices, attendance_records...)
│   ├── src/
│   │   ├── security.js           # Password scrypt, JWT, Device HMAC, QR HMAC
│   │   ├── db.js                 # Khởi tạo SQLite, migration và dữ liệu mẫu
│   │   ├── app.js                # REST API + SSE stream
│   │   └── server.js             # HTTP server (mặc định cổng 8080)
│   └── test/api.test.js          # Bộ test API & bảo mật (node --test)
├── lib/
│   ├── main.dart                 # Khởi tạo ApiClient, ThemeController
│   ├── app/                      # MultiProvider, GoRouter
│   ├── core/                     # Theme (3 bảng màu x sáng/tối), motion, widgets, utils
│   ├── data/
│   │   ├── api/                  # ApiClient + Api*Repository kết nối backend
│   │   ├── models/               # AppUser, ClassSession, AttendanceRecord, QrPayload...
│   │   ├── repositories/         # Interface Auth, Schedule, Attendance, Leave, Face
│   │   └── mock/                 # Lớp Mock* (dự phòng/unit test)
│   └── features/
│       ├── auth/                 # Đăng nhập
│       ├── home/                 # Trang chủ
│       ├── schedule/             # Thời khóa biểu
│       ├── session_qr/           # Màn hình QR & danh sách điểm danh (Giảng viên)
│       ├── scan/                 # Màn hình quét QR camera (Sinh viên)
│       ├── leave/                # Đơn xin nghỉ phép
│       ├── history/              # Lịch sử điểm danh
│       ├── face/                 # Đăng ký / xác thực khuôn mặt
│       └── profile/              # Hồ sơ & cài đặt giao diện
└── test/widget_test.dart         # Unit test cho QrTokenService
```

---

## Yêu cầu hệ thống

- **Node.js** >= 22 (sử dụng `node:sqlite`, `node:http`, `node:crypto` tích hợp sẵn, không cần cài thêm `node_modules`)
- **Flutter SDK** (Dart SDK `^3.13.7`)

---

## Hướng dẫn chạy dự án

### 1. Khởi động Backend

```bash
cd backend
npm start
```

Backend chạy mặc định tại `http://0.0.0.0:8080` và tự động tạo database SQLite tại `backend/data/qrclass.db`.

Biến môi trường tùy chọn cho production:
- `PORT`: Cổng HTTP (mặc định `8080`)
- `QRCLASS_ALLOW_RESET`: Đặt `1` để bật nút "Đặt lại dữ liệu mẫu" (mặc định tắt)
- `QRCLASS_DB_PATH`: Đường dẫn file SQLite
- `QRCLASS_AUTH_SECRET`, `QRCLASS_QR_SECRET`, `QRCLASS_DEVICE_SECRET`: Khóa bí mật ký token

### 2. Chạy ứng dụng Flutter

```bash
flutter pub get
flutter run
```

- **Chrome (Web)**: `flutter run -d chrome --web-port 8090` (tự kết nối `http://localhost:8080`)
- **Android Emulator**: tự kết nối `http://10.0.2.2:8080`
- **Thiết bị thật / Server riêng**: truyền URL qua `--dart-define`:
  ```bash
  flutter run --dart-define=QRCLASS_API_URL=https://api.example.com
  ```

---

## Tài khoản dùng thử

Mật khẩu chung cho tất cả tài khoản mẫu: `123456`

| Vai trò | Email | Ghi chú |
| --- | --- | --- |
| Giảng viên | `gv@qrclass.app` | Phụ trách các lớp MOB301, SEC305, NET302 |
| Sinh viên | `sv@qrclass.app` | Đã ghi danh đầy đủ các lớp |
| Sinh viên ngoài lớp | `sv_other@qrclass.app` | Dùng để kiểm thử lỗi không thuộc lớp học |

---

## API chính

| Method | Endpoint | Mô tả |
| --- | --- | --- |
| `GET` | `/api/health` | Kiểm tra server và đồng bộ thời gian |
| `POST` | `/api/auth/login` | Đăng nhập, cấp JWT & `deviceToken` |
| `GET` | `/api/sessions` | Lấy lịch học theo ngày hoặc sắp tới |
| `GET` | `/api/attendance/sessions/:id/status` | Lấy trạng thái phiên điểm danh |
| `POST` | `/api/attendance/sessions/:id/open` | Giảng viên mở buổi điểm danh |
| `POST` | `/api/attendance/sessions/:id/close` | Giảng viên đóng buổi điểm danh |
| `GET` | `/api/attendance/sessions/:id/qr` | Lấy mã QR hiện tại (tự xoay vòng mỗi 60s) |
| `POST` | `/api/attendance/sessions/:id/qr/refresh` | Làm mới mã QR ngay lập tức |
| `POST` | `/api/attendance/scan` | Sinh viên gửi mã QR để xác thực điểm danh |
| `GET` | `/api/attendance/sessions/:id/attendees` | Danh sách sinh viên đã điểm danh |
| `GET` | `/api/attendance/my` | Lịch sử điểm danh của sinh viên |

---

## Kiểm thử

- **Kiểm thử Backend API & bảo mật**:
  ```bash
  node --test backend/test/api.test.js
  ```
- **Kiểm thử & phân tích mã Flutter**:
  ```bash
  flutter analyze
  flutter test
  ```
