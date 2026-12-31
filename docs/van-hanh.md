# Vận hành QRClass

Chi tiết bổ sung cho README.

## Buổi mẫu

Giảng viên có mã ghi ở `DEMO_LECTURER` trong `server/.env` mở app lúc không có lớp nào đang diễn ra thì có ngay một buổi mẫu 2 tiếng của môn mình dạy. Sinh viên trong lớp quét được như buổi thật. Sắp tới giờ lớp thật thì buổi mẫu kết thúc đúng giờ vào lớp.

Buổi mẫu có chữ "Buổi mẫu" trước tên môn, không tính vào số buổi hay lịch sử vắng, và bị xóa khi sang ngày khác. Để trống `DEMO_LECTURER` là tắt.

## Nhập lớp thật từ Excel

Làm trên máy chạy server, chỉ có trên Windows với `nhap-lop.bat` (máy khác: `cd server && npm run import -- <file>`).

1. Chép `nhap-lop/mau-nhap-lop.xlsx` thành file mới, điền ba trang GiangVien, MonHoc, SinhVien. Trang HuongDan trong file ghi rõ từng cột.
2. Đóng Excel, kéo file thả vào `nhap-lop.bat`. Công cụ hiện những gì sẽ thay đổi, lỗi ở dòng nào thì báo dòng đó, hỏi lại rồi mới ghi.
3. Mật khẩu của tài khoản mới nằm trong `nhap-lop/tai-khoan-moi-<ngày giờ>.xlsx`.

- Server đang chạy thì không phải tắt.
- Nhập lại nhiều lần được. Danh sách lớp của môn có trong file được thay bằng danh sách trong file. Lịch đổi giữa kỳ thì các buổi đã học vẫn giữ.
- Trước mỗi lần ghi, dữ liệu cũ được chép ra `server/data/truoc-khi-nhap-<ngày giờ>.db`. Muốn quay lại thì tắt server, xóa `qrclass.db`, `qrclass.db-wal`, `qrclass.db-shm` rồi đổi tên bản chép thành `qrclass.db`.
- Danh sách lớp và file mật khẩu trong `nhap-lop/` đã bị chặn khỏi Git.

## Xem lỗi của server

Lỗi 500 được ghi vào bảng `error_logs` trong `server/data/qrclass.db`: lúc nào, gọi địa chỉ nào, ai gọi, lỗi gì. Mở file bằng DB Browser for SQLite rồi chọn bảng `error_logs` là xem được. Nội dung gửi lên không được ghi vì có mật khẩu và khuôn mặt.

## App tự tìm server

1. Mở app, `ServerSearchView` gọi `ServerSettings.autoConnect()`.
2. App gọi thử `/health` ở `127.0.0.1:3000` (cáp USB), địa chỉ dùng lần trước, `10.0.2.2:3000` (máy ảo). Địa chỉ nào trả lời đúng thì dùng.
3. Không có thì `ServerFinder` gửi câu `QRCLASS_FIND` tới mọi máy trong WiFi bằng UDP, cổng 3001. Server (`server/src/discovery/discovery.ts`) trả `QRCLASS_SERVER:3000`, app lấy IP của máy vừa trả lời rồi gọi thử `/health` lần nữa.
4. Chưa thấy thì 2 giây sau dò lại. Đang dùng mà không gọi được server thì app cũng dò lại, thấy địa chỉ mới mới chuyển.

- Trong một WiFi chỉ nên mở một server. Có nhiều server thì app dùng máy trả lời trước.
- Đổi `PORT` trong `server/.env` thì cáp USB và máy ảo không tự tìm được nữa, vì hai địa chỉ đó ghi sẵn cổng 3000.
- Bản đóng gói có `API_BASE_URL` thì dùng đúng địa chỉ đó, không dò.

## Cách hoạt động của mã QR

Mã có dạng `QRC2|sessionId|slot|chữ ký`:

- `slot` bằng thời gian hiện tại (giây) chia cho 20, nên mã đổi mỗi 20 giây.
- Chữ ký là HMAC-SHA256 bằng khóa riêng của từng buổi. Khóa chỉ nằm trong cơ sở dữ liệu của server, app không giữ khóa.
- Mã của chu kỳ trước được nhận thêm 5 giây để bù độ trễ.
- Server kiểm tra theo thứ tự: đúng dạng, buổi tồn tại, có tên trong lớp, buổi đang mở, chưa kết thúc, chữ ký, còn hạn, đúng điện thoại, chưa điểm danh, đã đăng ký khuôn mặt. Mỗi lỗi có một mã riêng (docs/api/error-codes.md).
- Mã đúng thì sinh viên có 60 giây để xác thực khuôn mặt, mã đổi trong lúc đó cũng không ảnh hưởng.
- Hết giờ học thì phiên tự đóng, dù giảng viên quên bấm.
- Giảng viên đã ghi vắng thì sinh viên quét lại không đổi được.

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
