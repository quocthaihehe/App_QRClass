# QRClass

Ứng dụng điểm danh trên Android cho môn Lập trình trên thiết bị di động. Giảng viên mở phiên điểm danh và hiển thị mã QR đổi mỗi 20 giây. Sinh viên quét mã, xác thực khuôn mặt rồi được ghi nhận có mặt. Sinh viên cũng gửi đơn xin nghỉ có kèm ảnh minh chứng, giảng viên duyệt trong app.

Một app dùng chung cho hai vai trò, giao diện theo bản thiết kế "mềm nhưng chính xác" (phiên bản 4).

## Trạng thái hiện tại

Mọi dữ liệu nằm trên server và các máy cập nhật cho nhau ngay, nên phải chạy server trước khi mở app.

| Phần | Trạng thái |
| --- | --- |
| Đăng nhập, phân quyền sinh viên / giảng viên | Chạy thật |
| Trang chủ, thông báo, lịch học, lịch sử điểm danh | Lấy từ server |
| Mã QR do server ký (HMAC-SHA256, đổi mỗi 20 giây), trang chiếu trên laptop | Chạy thật |
| Quét QR của sinh viên | Camera thật (mobile_scanner), cả trên máy ảo |
| Đăng nhập JWT, gắn tài khoản với điện thoại, duyệt đổi máy | Chạy thật |
| Bảng điểm danh trực tiếp | WebSocket |
| Đăng ký và xác thực khuôn mặt | Camera trước và model trên máy, server so khớp (docs/khuon-mat.md) |
| Đơn xin nghỉ, ảnh minh chứng (tối đa 3 ảnh) | Lưu trên server, duyệt xong thì buổi đó ghi "có phép". Sinh viên rút được đơn còn chờ |
| Điểm danh bất ngờ 60 giây | Qua server, chỉ báo được cho điện thoại đang mở app |
| Chế độ sáng / tối | Chạy, lưu lại giữa các lần mở app |

## Tài khoản dùng thử

Khi chưa nhập lớp thật, server tự tạo các tài khoản mẫu này. Hai nút đăng nhập nhanh trong app dành cho lớp thật nên không dùng được với chúng.

| Vai trò | Email | Mật khẩu |
| --- | --- | --- |
| Sinh viên | sv@qrclass.app | 123456 |
| Giảng viên | gv@qrclass.app | 123456 |

Server có thêm `sv2@qrclass.app` đến `sv12@qrclass.app`, `gv2@qrclass.app`, `gv3@qrclass.app`, cùng mật khẩu.

### Buổi mẫu

Giảng viên có mã ghi ở `DEMO_LECTURER` trong `server/.env` mở app lúc không có lớp nào đang diễn ra thì có ngay một buổi mẫu 2 tiếng của môn mình dạy. Sinh viên trong lớp quét được như buổi thật. Sắp tới giờ lớp thật thì buổi mẫu kết thúc đúng giờ vào lớp.

Buổi mẫu có chữ "Buổi mẫu" trước tên môn, không tính vào số buổi hay lịch sử vắng, và bị xóa khi sang ngày khác. Để trống `DEMO_LECTURER` là tắt.

## Cách hoạt động của mã QR

Mã có dạng `QRC2|sessionId|slot|chữ ký`:

- `slot` bằng thời gian hiện tại (giây) chia cho 20, nên mã đổi mỗi 20 giây.
- Chữ ký là HMAC-SHA256 bằng khóa riêng của từng buổi. Khóa chỉ nằm trong cơ sở dữ liệu của server, app không giữ khóa.
- Mã của chu kỳ trước được nhận thêm 5 giây để bù độ trễ.
- Server kiểm tra theo thứ tự: đúng dạng, buổi tồn tại, có tên trong lớp, buổi đang mở, chưa kết thúc, chữ ký, còn hạn, đúng điện thoại, chưa điểm danh, đã đăng ký khuôn mặt. Mỗi lỗi có một mã riêng (docs/api/error-codes.md).
- Mã đúng thì sinh viên có 60 giây để xác thực khuôn mặt, mã đổi trong lúc đó cũng không ảnh hưởng.
- Hết giờ học thì phiên tự đóng, dù giảng viên quên bấm.
- Giảng viên đã ghi vắng thì sinh viên quét lại không đổi được.

## Kiến trúc

MVVM với `provider`. Mỗi màn hình có một ViewModel kế thừa `ChangeNotifier`. Dữ liệu truy cập qua các interface repository. Bản dùng trong app nằm ở `lib/data/api/` và gọi server, bản giả để test giao diện nằm ở `test/support/`.

Màn có danh sách tải từ repository thì ViewModel kế thừa `LoadViewModel`: tải lỗi thì hiện lý do và nút thử lại, không hiện danh sách trống. Server báo dữ liệu đổi qua WebSocket, `api_backend.dart` chuyển lời báo đó tới đúng repository.

```
lib/
  main.dart              khởi tạo, khóa màn hình dọc, mở SharedPreferences
  app/                   MultiProvider, GoRouter (5 tab + các route phụ)
  core/
    theme/               màu cam sáng/tối, font, ThemeController
    motion/              hằng số chuyển động, Pressable
    widgets/             thanh điều hướng nổi, thẻ, nút, toast, vòng đếm ngược...
    utils/               định dạng, đồng hồ, trạng thái app đang mở hay nằm nền
    viewmodel/           LoadViewModel
  data/
    models/              người dùng, buổi học, điểm danh, đơn nghỉ, token QR
    repositories/        interface Auth, Schedule, Attendance, SurpriseCheck, Leave, Face
    api/                 gọi server, WebSocket
  features/
    auth/  shell/  home/  schedule/  scan/  session_qr/
    leave/  history/  face/  profile/  surprise/
test/
  api_layer_test.dart    gọi API, mã lỗi, địa chỉ máy chủ
  scan_flow_test.dart    luồng quét mã và khuôn mặt
  face_guide_test.dart   các bước chụp khuôn mặt
  sync_test.dart         tải dữ liệu khi mất mạng, nối lại WebSocket
  lecturer_monitoring*   bảng trực tiếp, điểm danh bất ngờ, thao tác trên màn hình
  widget_test.dart       kiểm thử tạo và xác thực token QR
```

Thư viện chính: `provider`, `go_router`, `shared_preferences`, `dio`, `mobile_scanner`, `camera`, `flutter_litert`, `qr_flutter`, `crypto`, `image_picker`, `path_provider`.

## Chạy dự án

Yêu cầu: Flutter (Dart SDK ^3.13.7), Android Studio có emulator hoặc một máy Android.

### 1. Chạy server

Cần Node.js 22.13 trở lên. Trên Windows, chạy trong thư mục dự án:

```
.\run-server.bat
```

Máy khác: `cd server && npm ci && npm run start:local`.

- API chạy ở cổng 3000, dữ liệu mẫu (cùng tài khoản như trên) được tạo ở lần chạy đầu.
- Dữ liệu nằm trong file SQLite `server/data/qrclass.db`. Tắt server rồi xóa thư mục `server/data` để làm lại từ đầu.
- Trang chiếu: mở `http://localhost:3000/present` trên laptop cắm máy chiếu.

### 2. Chạy app

```
flutter pub get
flutter run
```

- Máy ảo Android tự nối tới server trên cùng laptop (`10.0.2.2:3000`).
- Điện thoại thật: cùng WiFi với laptop, ở màn đăng nhập chọn "Đổi địa chỉ máy chủ" rồi nhập địa chỉ hiện ở cửa sổ server. Hoặc đặt sẵn lúc build: `flutter run --dart-define=API_BASE_URL=http://<IP-laptop>:3000`.
- Quét mã trên máy ảo bằng webcam: Android Studio, Device Manager, sửa máy ảo, phần Camera chọn `Webcam0` cho cả Front và Back, rồi tắt hẳn máy ảo và mở lại (Cold Boot). Sau đó đưa mã QR trên điện thoại hoặc màn hình khác trước webcam.

Đặc tả API: `docs/api/openapi.yaml`. Bảng mã lỗi: `docs/api/error-codes.md`.

### Kiểm tra

```
flutter analyze
flutter test
cd server && npm ci && npm test
```

GitHub Actions chạy cả hai phần cho mỗi lần push và Pull Request (`.github/workflows/ci.yml`).

Nếu gặp lỗi Kotlin "different roots" khi build với project và pub cache nằm khác ổ đĩa, `android/gradle.properties` đã đặt `kotlin.incremental=false` để tránh lỗi này.

## Nhập lớp thật từ Excel

Làm trên máy chạy server, chỉ có trên Windows với `nhap-lop.bat` (máy khác: `cd server && npm run import -- <file>`).

1. Chép `nhap-lop/mau-nhap-lop.xlsx` thành file mới, điền ba trang GiangVien, MonHoc, SinhVien. Trang HuongDan trong file ghi rõ từng cột.
2. Đóng Excel, kéo file thả vào `nhap-lop.bat`. Công cụ hiện những gì sẽ thay đổi, lỗi ở dòng nào thì báo dòng đó, hỏi lại rồi mới ghi.
3. Mật khẩu của tài khoản mới nằm trong `nhap-lop/tai-khoan-moi-<ngày giờ>.xlsx`.

- Server đang chạy thì không phải tắt.
- Nhập lại nhiều lần được. Danh sách lớp của môn có trong file được thay bằng danh sách trong file. Lịch đổi giữa kỳ thì các buổi đã học vẫn giữ.
- Trước mỗi lần ghi, dữ liệu cũ được chép ra `server/data/truoc-khi-nhap-<ngày giờ>.db`. Muốn quay lại thì tắt server, xóa `qrclass.db`, `qrclass.db-wal`, `qrclass.db-shm` rồi đổi tên bản chép thành `qrclass.db`.
- Danh sách lớp và file mật khẩu trong `nhap-lop/` đã bị chặn khỏi Git.

## Đóng gói bản phát hành

Tạo khóa ký một lần, trong thư mục `android`, rồi cất file `.jks` ở nơi an toàn (mất khóa thì không cập nhật được app đã đưa lên Google Play):

```
keytool -genkey -v -keystore qrclass.jks -keyalg RSA -keysize 2048 -validity 10000 -alias qrclass
```

Tạo `android/key.properties` (đã nằm trong `.gitignore`):

```
storeFile=qrclass.jks
storePassword=...
keyAlias=qrclass
keyPassword=...
```

Build, mỗi loại chip một file cho nhẹ:

```
flutter build apk --release --split-per-abi --dart-define=API_BASE_URL=https://<địa chỉ server>
```

Không có `key.properties` thì bản release ký bằng khóa debug, cài thử được nhưng không đưa lên Google Play được.

Trước khi chạy server cho lớp thật, sửa `server/.env`: `DEMO_LECTURER` để trống, `SEED_ON_START=false`, và chạy sau https.

## Việc chưa làm

- Đổi mật khẩu trong app.
- Báo khi app đang tắt. Điểm danh bất ngờ hiện chỉ tới được điện thoại đang mở app (nhóm không dùng Firebase).
- https. Server đang chạy http trong mạng nội bộ.
