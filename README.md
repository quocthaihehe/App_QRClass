# QRClass

App Android điểm danh bằng mã QR và khuôn mặt, đồ án môn Lập trình trên thiết bị di động. Giảng viên chiếu mã QR đổi mỗi 20 giây. Sinh viên quét mã, xác thực khuôn mặt rồi mới được ghi có mặt.

## Chức năng

**Sinh viên**

- Quét mã QR bằng camera, xác thực khuôn mặt trong 60 giây
- Xem lịch học và lịch sử điểm danh
- Gửi đơn xin nghỉ kèm ảnh minh chứng

**Giảng viên**

- Mở, đóng điểm danh và chiếu mã QR lên laptop
- Xem danh sách có mặt cập nhật trực tiếp, sửa tay khi cần
- Gửi điểm danh bất ngờ, sinh viên xác thực khuôn mặt trong 60 giây
- Duyệt đơn nghỉ, yêu cầu đổi điện thoại và đổi khuôn mặt

## Công nghệ

| Phần | Dùng |
| --- | --- |
| App | Flutter, mô hình 3 lớp, Provider, go_router, Dio, Connectivity Plus |
| Quét mã và khuôn mặt | mobile_scanner, camera, model LiteRT chạy trên điện thoại |
| Server | NestJS, SQLite, JWT, WebSocket |

## Chạy dự án

Cần Flutter (Dart 3.13.7 trở lên), Android Studio và Node.js 22.13 trở lên.

**1. Server** (Windows)

```
.\run-server.bat
```

Máy khác: `cd server && npm ci && npm run start:local`

**2. App**

```
flutter pub get
flutter run
```

Trên Windows có thể chạy một lệnh, file tự mở server rồi cài app:

| Chạy trên | Lệnh | Cần có |
| --- | --- | --- |
| Máy ảo | `.\run-emulator.bat` | Máy ảo đã tạo trong Android Studio |
| Điện thoại thật | `.\run-phone.bat` | Bật "Gỡ lỗi USB", cắm cáp vào laptop |

App tự tìm địa chỉ server lúc mở, không phải nhập IP. App thử lần lượt: cáp USB, địa chỉ dùng lần trước, máy ảo, rồi hỏi cả mạng WiFi. Rút cáp ra thì điện thoại và laptop phải chung WiFi. Lần đầu Windows hỏi về tường lửa thì cho phép Node.js.

WiFi chặn các máy thấy nhau (hay gặp ở trường) thì cắm cáp USB, hoặc cho laptop bắt WiFi do điện thoại phát. Vẫn không được thì bấm "Nhập địa chỉ bằng tay".

**3. Trang chiếu mã QR:** mở `http://localhost:3000/present` trên laptop.

## Tài khoản mẫu

| Vai trò | Email | Mật khẩu |
| --- | --- | --- |
| Sinh viên | sv@qrclass.app | 123456 |
| Giảng viên | gv@qrclass.app | 123456 |

Muốn có buổi học để thử bất cứ lúc nào, đặt `DEMO_LECTURER=GV0123` trong `server/.env` rồi chạy lại server.

Dùng danh sách lớp thật: điền theo `nhap-lop/mau-nhap-lop.xlsx`, rồi kéo file vào `nhap-lop.bat`.

## Cấu trúc

```
lib/
  main.dart     khởi tạo app
  App.dart      giao diện chung, khai báo Repository và Service
  Router.dart   đường dẫn của từng màn
  Views/        mỗi màn hình một file
  Components/   phần giao diện dùng lại
  Services/     xử lý của từng chức năng
  Repository/   gọi API, đổi JSON thành model
  Models/       dữ liệu
  Utils/        Parameter, định dạng, theme, mạng (Dio, Connectivity Plus), khuôn mặt
server/         API NestJS
test/           test của app
docs/           tài liệu
```

`Views`, `Components`, `Services` chia tiếp theo chức năng: `Auth`, `Home`, `Schedule`, `Leave`, `Attendance`, `Face`, `Profile`.

Đường đi của dữ liệu: View → Service → Repository → ApiClient (Dio) → server. Muốn đọc một chức năng từ đầu tới cuối thì xem đơn nghỉ: `LeaveView.dart`, `LeaveService.dart`, `LeaveRepository.dart`, `LeaveModel.dart`.

Hai loại đơn in ra giấy A4 (đơn xin phép nghỉ học, đơn xin nghỉ dạy và dạy bù) được trình bày trong `LeaveDocumentService.dart`, theo thể thức ở Phụ lục I Nghị định 30/2020/NĐ-CP. Đơn nghỉ dạy chỉ lưu để in nộp Khoa, không đổi lịch học.

## Kiểm tra

```
flutter analyze
flutter test
cd server && npm test
```

## Yêu cầu của thầy và tình trạng

Ghi lại từ buổi 6 (26/12/2026). Ai viết thêm code thì theo bảng này.

| Thầy yêu cầu | Trong dự án | Tình trạng |
| --- | --- | --- |
| Code tường minh, ở mức kiến thức đã học, không lạm dụng AI, giải thích được từng phần | Viết lại theo khuôn bài mẫu của thầy. Mỗi người phải đọc hiểu phần mình | Từng người tự đọc |
| Mô hình 3 lớp, giao diện không gọi thẳng API | View → Service → Repository → ApiClient | Xong |
| Mọi API trả cùng khung `status`, `message`, `data` | Server bọc ở `server/src/common/response.ts`, có thêm `code` để biết loại lỗi. App đọc bằng `ApiResponse` | Xong |
| Không try catch ở cả 3 lớp | Bắt lỗi mạng một chỗ ở `lib/Utils/Network/ApiClient.dart`, luôn trả `ApiResponse` | Xong |
| Lỗi ở API phải ghi vào bảng log trong database | Bảng `error_logs`, ghi ở `server/src/common/errors.ts` | Xong |
| Các API không phụ thuộc nhau thì gọi cùng lúc | Dùng `await (a(), b()).wait` | Xong |
| Màn hình tự cập nhật khi dữ liệu về sau | `StatefulWidget` có `loadData()` và `setState`. Màn cập nhật liên tục thì Service là `ChangeNotifier` | Xong |
| Xử lý mất mạng, chưa đăng nhập, không có quyền, không tìm thấy, lỗi server | Hiện câu báo của server, không có thì dùng câu mặc định ở `ApiClient` | Xong |
| Không rải `??` khắp nơi | Model có giá trị mặc định. Từ 87 chỗ còn 25 dòng, nằm ở theme, camera, WebSocket và vài widget dùng chung | Xong phần lớn |

Khác thầy: server dùng NestJS và SQLite, thầy dùng ASP.NET. Lỗi vẫn giữ mã HTTP 401, 403, 409, nội dung trả về thì theo khung chung.

## Thay đổi ngày 30/12/2026

**App và server phải lấy bản mới cùng lúc**, vì khung trả về của API đã đổi.

- Dời `lib/app`, `lib/core`, `lib/data`, `lib/features` sang 6 thư mục ở mục Cấu trúc. Tên file viết như bài mẫu của thầy (`HomeView.dart`).
- ViewModel cũ thành Service. Dữ liệu giả chuyển hết sang `test/support`, trong `lib` chỉ còn đường gọi server thật.
- Lịch học, lịch sử, đơn nghỉ, hồ sơ, đăng ký khuôn mặt, duyệt đổi máy dùng `setState`. Trang chủ, quét mã, màn QR, danh sách trực tiếp dùng `ChangeNotifier` vì cập nhật liên tục.
- Mọi API trả `{ status, message, code, data }`.
- Thêm `run-emulator.bat`, làm theo file của Phúc ở nhánh dev5.

Màu, chữ, bố cục, nhận diện khuôn mặt và cách hoạt động của WebSocket giữ nguyên.

Nhánh còn dùng thư mục cũ sẽ bị xung đột khi gộp. Lấy bản này làm gốc rồi chép phần của mình sang.

**Sau khi lấy code mới:** tắt server rồi chạy lại `.\run-server.bat`, sau đó `flutter pub get` và `flutter run`.

**Khi viết code mới**

- View chỉ gọi Service, không gọi thẳng Repository hay Dio.
- `const`, `static`, `final` chỉ dùng ở chỗ bắt buộc: hằng số có tên, giá trị dùng chung cả app, biến của Widget. Biến trong hàm thì ghi rõ kiểu, ví dụ `String? note = ...`.
- API không phụ thuộc nhau thì dùng `.wait`, API sau cần kết quả của API trước thì `await` lần lượt.
- Chú thích ít, chỉ ghi chỗ cần giải thích, không kết thúc bằng dấu chấm.

## Giới hạn hiện tại

- Chưa đổi được mật khẩu trong app.
- Điểm danh bất ngờ chỉ tới được điện thoại đang mở app.
- Server chạy http trong mạng nội bộ.

## Tài liệu

- [Quy tắc code của nhóm](docs/QUY_TAC_CODE.md), đọc trước khi viết code
- [Đặc tả API](docs/api/openapi.yaml) và [bảng mã lỗi](docs/api/error-codes.md)
- [Nhận diện khuôn mặt](docs/khuon-mat.md)
- [Vận hành: buổi mẫu, nhập lớp, mã QR, đóng gói](docs/van-hanh.md)
