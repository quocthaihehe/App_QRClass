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
| App | Flutter, MVVM với Provider, go_router, Dio, Connectivity Plus |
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

Máy ảo tự nối tới server trên cùng laptop. Điện thoại thật phải cùng WiFi, ở màn đăng nhập chọn "Đổi địa chỉ máy chủ" rồi nhập địa chỉ hiện ở cửa sổ server.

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
lib/app/        khởi tạo app, điều hướng
lib/core/       theme, widget dùng chung, mạng
lib/data/       model, repository, gọi API
lib/features/   mỗi màn hình một thư mục (view, viewmodel)
server/         API NestJS
test/           test của app
docs/           tài liệu
```

## Kiểm tra

```
flutter analyze
flutter test
cd server && npm test
```

## Giới hạn hiện tại

- Chưa đổi được mật khẩu trong app.
- Điểm danh bất ngờ chỉ tới được điện thoại đang mở app.
- Server chạy http trong mạng nội bộ.

## Tài liệu

- [Đặc tả API](docs/api/openapi.yaml) và [bảng mã lỗi](docs/api/error-codes.md)
- [Nhận diện khuôn mặt](docs/khuon-mat.md)
- [Vận hành: buổi mẫu, nhập lớp, mã QR, đóng gói](docs/van-hanh.md)
