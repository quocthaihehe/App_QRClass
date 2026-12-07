# QRClass

Ứng dụng điểm danh trên Android cho môn Lập trình trên thiết bị di động. Giảng viên mở phiên điểm danh và hiển thị mã QR đổi mỗi 60 giây. Sinh viên quét mã, xác thực khuôn mặt rồi được ghi nhận có mặt. Sinh viên cũng gửi đơn xin nghỉ có kèm ảnh minh chứng, giảng viên duyệt trong app.

Một app dùng chung cho hai vai trò, giao diện theo bản thiết kế "mềm nhưng chính xác" (phiên bản 4).

## Trạng thái hiện tại

Đây là bản khung: giao diện và luồng màn hình đã đầy đủ, dữ liệu là mock lưu trên máy.

| Phần | Trạng thái |
| --- | --- |
| Đăng nhập, phân quyền sinh viên / giảng viên | Chạy với tài khoản mock |
| Trang chủ, thông báo, lịch học, lịch sử điểm danh | Chạy với dữ liệu mock |
| Mã QR của giảng viên (HMAC-SHA256, đổi mỗi 60 giây) | Chạy thật |
| Quét QR của sinh viên | Mô phỏng bằng nút "Mô phỏng quét QR", chưa mở camera |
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

Mã có dạng `QRC1|sessionId|slot|sig12`:

- `slot` bằng thời gian hiện tại (giây) chia cho 60, nên mã đổi mỗi phút.
- `sig12` là 12 ký tự đầu của chữ ký HMAC-SHA256 tính trên `sessionId` và `slot`.
- Khi kiểm tra, app chấp nhận thêm 5 giây trễ sau khi mã hết hạn.
- Mã sai phiên, hết hạn hoặc sai chữ ký đều bị từ chối. Các trường hợp này có test trong `test/widget_test.dart`.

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

Yêu cầu: Flutter (Dart SDK ^3.13.7) và Android Studio có emulator hoặc một máy Android.

```
flutter pub get
flutter run
```

Chạy kiểm thử và phân tích mã:

```
flutter test
flutter analyze
```

Nếu gặp lỗi Kotlin "different roots" khi build với project và pub cache nằm khác ổ đĩa, `android/gradle.properties` đã đặt `kotlin.incremental=false` để tránh lỗi này.

## Việc chưa làm

- Quét QR thật bằng camera.
- Nhận diện khuôn mặt thật.
- Lấy vị trí GPS thật và kiểm tra bán kính lớp học.
- Thay các lớp `Mock*` bằng backend (Firebase hoặc API).
- Đổi `applicationId` khỏi `com.example.qrclass`.
