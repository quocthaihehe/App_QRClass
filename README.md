# QRClass

Ứng dụng điểm danh trên Android cho môn Lập trình trên thiết bị di động. Giảng viên mở phiên điểm danh và hiển thị mã QR đổi mỗi 60 giây. Sinh viên quét mã, xác thực khuôn mặt rồi được ghi nhận có mặt. Sinh viên cũng gửi đơn xin nghỉ có kèm ảnh minh chứng, giảng viên duyệt trong app.

Một app dùng chung cho hai vai trò, giao diện theo bản thiết kế "mềm nhưng chính xác" (phiên bản 4).

## Trạng thái hiện tại

Đây là bản khung: giao diện và luồng màn hình đã đầy đủ, dữ liệu là mock lưu trên máy.

| Phần | Trạng thái |
| --- | --- |
| Đăng nhập, phân quyền sinh viên / giảng viên | Chạy với tài khoản mock |
| Trang chủ, thông báo, lịch học, lịch sử điểm danh | Chạy với dữ liệu mock |
| Mã QR do server ký (HMAC-SHA256, đổi mỗi 20 giây), trang chiếu trên laptop | Chạy thật khi có server |
| Quét QR của sinh viên | Camera thật (mobile_scanner); nút mô phỏng chỉ còn ở chế độ dữ liệu mẫu |
| Đăng nhập JWT, gắn tài khoản với điện thoại, duyệt đổi máy | Chạy thật khi có server |
| Bảng điểm danh trực tiếp | WebSocket khi có server, Stream giả ở chế độ mẫu |
| Nhận diện khuôn mặt | Mô phỏng các bước, chưa dùng camera và mô hình ML |
| Vị trí GPS | Dùng tọa độ giả (10.8016, 106.7147) |
| Đơn xin nghỉ, ảnh minh chứng (tối đa 3 ảnh) | Chạy, ảnh lấy từ thư viện hoặc camera |
| Đổi bảng màu, chế độ sáng / tối | Chạy, lưu lại giữa các lần mở app |

## Tài khoản dùng thử

| Vai trò | Email | Mật khẩu |
| --- | --- | --- |
| Sinh viên | sv@qrclass.app | 123456 |
| Giảng viên | gv@qrclass.app | 123456 |

Màn hình Hồ sơ có nút đặt lại dữ liệu demo.

## Cách hoạt động của mã QR

Mã có dạng `QRC2|sessionId|slot|chữ ký`:

- `slot` bằng thời gian hiện tại (giây) chia cho 20, nên mã đổi mỗi 20 giây.
- Chữ ký là HMAC-SHA256 bằng khóa riêng của từng buổi. Khóa chỉ nằm trong cơ sở dữ liệu của server, app không giữ khóa.
- Mã của chu kỳ trước được nhận thêm 5 giây để bù độ trễ.
- Server kiểm tra theo thứ tự: đúng dạng, buổi tồn tại, có tên trong lớp, buổi đang mở, chưa kết thúc, chữ ký, còn hạn, đúng điện thoại, chưa điểm danh. Mỗi lỗi có một mã riêng (docs/api/error-codes.md).
- Ở chế độ dữ liệu mẫu, app tự ký bằng khóa sinh ngẫu nhiên mỗi lần mở app.

## Kiến trúc

MVVM với `provider`. Mỗi màn hình có một ViewModel kế thừa `ChangeNotifier`. Dữ liệu truy cập qua các interface repository, hiện được cài đặt bằng lớp `Mock*`, nên khi có Firebase hoặc API chỉ cần viết lớp cài đặt mới và thay trong `lib/app/app.dart`.

```
lib/
  main.dart              khởi tạo, khóa màn hình dọc, mở SharedPreferences
  app/                   MultiProvider, GoRouter (5 tab + các route phụ)
  core/
    theme/               3 bảng màu x sáng/tối, font, ThemeController
    motion/              hằng số chuyển động, Pressable
    widgets/             thanh điều hướng nổi, thẻ, nút, toast, vòng đếm ngược...
    utils/               định dạng, đồng hồ
  data/
    models/              người dùng, buổi học, điểm danh, đơn nghỉ, token QR
    repositories/        interface Auth, Schedule, Attendance, Leave, Face
    mock/                dữ liệu mẫu, MockDatabase, các lớp Mock*
  features/
    auth/  shell/  home/  schedule/  scan/  session_qr/
    leave/  history/  face/  profile/
test/
  widget_test.dart       kiểm thử tạo và xác thực token QR
```

Thư viện chính: `provider`, `go_router`, `shared_preferences`, `google_fonts` (Bricolage Grotesque, JetBrains Mono), `qr_flutter`, `crypto`, `image_picker`, `path_provider`.

## Chạy dự án

Yêu cầu: Flutter (Dart SDK ^3.13.7), Android Studio có emulator hoặc một máy Android.

### Chỉ chạy app với dữ liệu mẫu

```
flutter pub get
flutter run
```

### Chạy với server

Cần Docker Desktop trên laptop.

```
docker compose up -d --build
```

- API chạy ở cổng 3000, dữ liệu mẫu (cùng tài khoản như trên) được tạo ở lần chạy đầu.
- Trang chiếu: mở `http://localhost:3000/present` trên laptop cắm máy chiếu.
- Điện thoại cùng WiFi với laptop: `flutter run --dart-define=API_BASE_URL=http://<IP-laptop>:3000`
- Máy ảo Android: `flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000`

Đặc tả API: `docs/api/openapi.yaml`. Bảng mã lỗi: `docs/api/error-codes.md`.

### Kiểm tra

```
flutter analyze
flutter test
cd server && npm ci && npm test     # cần PostgreSQL, xem server/.env.example
```

GitHub Actions chạy cả hai phần cho mỗi lần push và Pull Request (`.github/workflows/ci.yml`).

Nếu gặp lỗi Kotlin "different roots" khi build với project và pub cache nằm khác ổ đĩa, `android/gradle.properties` đã đặt `kotlin.incremental=false` để tránh lỗi này.

## Việc chưa làm

- Nhận diện khuôn mặt thật.
- Lấy vị trí GPS thật và kiểm tra bán kính lớp học.
- Đưa điểm danh bất ngờ, đơn nghỉ và khuôn mặt lên server (hiện vẫn dùng Mock).
