# QRClass

Ứng dụng điểm danh trên Android cho môn Lập trình trên thiết bị di động. Giảng viên mở điểm danh và chiếu mã QR đổi mỗi 60 giây. Sinh viên quét mã, chụp khuôn mặt để xác minh rồi được ghi nhận có mặt. Sinh viên cũng gửi đơn xin nghỉ kèm ảnh minh chứng, giảng viên duyệt trong app.

Dự án có hai phần: app Flutter (`lib/`) và máy chủ Java dùng SQLite (`backend/`, xem [backend/README.md](backend/README.md)).

## Chạy dự án

Cần có: Flutter (Dart SDK ^3.13.7), Java 17, Maven, Android Studio có một máy ảo.

```
run-emulator.bat          mở máy chủ, máy ảo và app cùng lúc
```

Hoặc chạy từng phần:

```
run-backend.bat           mở máy chủ
run-frontend.bat          cài app lên máy ảo hoặc điện thoại đang kết nối
```

`run-frontend.bat` tự tìm cổng của máy chủ và truyền địa chỉ API vào app.

## Tài khoản dùng thử

Mật khẩu chung là `123456`.

| Vai trò | Email | Môn dạy |
| --- | --- | --- |
| Sinh viên Nguyễn Quốc Thái | sv@qrclass.app | |
| Giảng viên Nguyễn Văn An | gv@qrclass.app | Thiết bị di động, An toàn web, Mạng máy tính |
| Giảng viên Trần Minh Khoa | gv2@qrclass.app | Cơ sở dữ liệu nâng cao |
| Giảng viên Lê Thu Hà | gv3@qrclass.app | Tiếng Anh chuyên ngành |

## Hệ thống đang làm gì

**Điểm danh bằng QR và khuôn mặt**

1. Sinh viên đăng ký khuôn mặt một lần trong app.
2. Giảng viên đăng nhập, chọn buổi học và mở điểm danh. App hiện mã QR do máy chủ tạo và ký, đổi mỗi 60 giây.
3. Sinh viên quét mã trong giờ học. Máy chủ kiểm tra mã rồi cấp một lượt quét dùng trong 3 phút.
4. Sinh viên chụp khuôn mặt. Máy chủ so với khuôn mặt đã đăng ký, khớp thì mới ghi có mặt.

Khuôn mặt là bắt buộc. Ai không dùng được thì giảng viên điểm danh tay. Muốn đổi khuôn mặt đã đăng ký, sinh viên gửi yêu cầu và giảng viên duyệt.

**Đơn xin nghỉ**

Sinh viên gửi đơn trước giờ học, kèm tối đa 3 ảnh minh chứng. Giảng viên của buổi học duyệt hoặc từ chối, có thể kèm lời nhắn.

## Tình trạng 5 chức năng (28/12/2026)

| Chức năng | Đã có | Chưa có hoặc chưa thử |
| --- | --- | --- |
| Mã QR đổi theo buổi | Chạy được trên máy ảo: đổi mỗi 60 giây, máy chủ ký và kiểm tra | |
| Quét QR | Đã viết xong, camera mở được trên máy ảo | Chưa thử quét mã thật trên điện thoại. Chưa kiểm tra vị trí |
| Đăng ký khuôn mặt | Đã viết xong, dữ liệu khuôn mặt được mã hóa | Chưa thử với khuôn mặt thật. Chưa có ai xác nhận lần đăng ký đầu |
| Nhận diện khuôn mặt | Đã viết xong: so khớp một ảnh chụp khi điểm danh, lưu giờ vào | Chưa thử với khuôn mặt thật. Chưa có nhận diện liên tục, giờ ra, chống ảnh giả |
| Đơn xin nghỉ | Chạy được trên máy ảo: gửi đơn, kèm ảnh, duyệt | |

Lịch học và danh sách lớp còn là dữ liệu mẫu trong app. Tài khoản cũng là tài khoản mẫu, do máy chủ kiểm tra khi đăng nhập. Dự án chưa được thử trên điện thoại thật.

## Dữ liệu lưu ở đâu

Máy chủ dùng SQLite (không phải SQL Server), nên không cần cài thêm phần mềm cơ sở dữ liệu. Hai file sau được tự tạo khi chạy máy chủ lần đầu:

- `backend/data/qrclass.db`: tài khoản, buổi học, điểm danh, khuôn mặt, đơn nghỉ và ảnh minh chứng.
- `backend/data/face.key`: khóa để đọc dữ liệu khuôn mặt. Mất file này thì không dùng lại được khuôn mặt đã đăng ký.

Thư mục `backend/data` không đưa lên Git, nên mỗi máy có dữ liệu riêng. Muốn giữ dữ liệu thì tắt máy chủ rồi sao lưu cả hai file.

## Cấu trúc code

App chia theo mô hình MVVM. Dữ liệu đi theo một chiều:

```
Màn hình (view)  ->  ViewModel  ->  Repository  ->  DemoApi  ->  máy chủ
```

- View chỉ vẽ giao diện và gọi ViewModel khi người dùng bấm.
- ViewModel giữ dữ liệu của một màn hình, dữ liệu đổi thì gọi `notifyListeners()` để vẽ lại.
- Repository lấy và gửi dữ liệu qua máy chủ, sửa xong thì gọi `DataNotifier.changed()` để các màn hình khác tải lại.

```
lib/
  main.dart            điểm bắt đầu
  app/                 app.dart (đối tượng dùng chung), router.dart (danh sách màn hình)
  core/                phần dùng chung: màu, chữ, nút, thẻ, định dạng ngày giờ
  data/
    models/            người dùng, buổi học, điểm danh, đơn nghỉ
    mock/mock_seed.dart  tài khoản và thời khóa biểu mẫu
    remote/demo_api.dart nơi duy nhất gọi máy chủ
    repositories/      đăng nhập, lịch, điểm danh, đơn nghỉ, khuôn mặt
  features/            mỗi chức năng một thư mục: auth, home, schedule, scan,
                       session_qr, leave, history, face, profile, shell
```

Muốn hiểu một chức năng, đọc từ màn hình đi vào. Ví dụ với điểm danh: `features/scan/view/scan_screen.dart`, `scan_viewmodel.dart`, `attendance_repository.dart`, rồi `CheckInApi.java` ở máy chủ.

## Kiểm thử

```
flutter analyze
flutter test
cd backend && mvn test
```

Nếu gặp lỗi Kotlin "different roots" khi dự án và pub cache nằm khác ổ đĩa, `android/gradle.properties` đã đặt `kotlin.incremental=false` để tránh lỗi này.
