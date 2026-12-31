# Nhận diện khuôn mặt trong QRClass

Phần này phát triển từ nhánh dev5 của Phúc: chụp bằng camera trước, đổi khuôn mặt thành 256 số trên điện thoại, server lưu bản mã hóa và so khớp.

## Luồng điểm danh

1. Sinh viên quét mã QR. App gửi mã lên server ngay, server kiểm tra lúc mã còn hạn rồi giữ chỗ 60 giây.
2. App mở camera trước, tự lấy 3 khung hình nhìn thẳng, rồi yêu cầu quay đầu sang một bên.
3. App gửi 256 số lên server. Server so với khuôn mặt đã đăng ký, khớp thì ghi nhận theo giờ quét mã.
4. Sai thì được chụp lại, tối đa 5 lần cho mỗi lượt quét.

Đăng ký lần đầu có hiệu lực ngay (5 khung nhìn thẳng, quay đầu cả hai bên). Muốn đổi khuôn mặt thì giảng viên phải duyệt. Lần đầu mà giống khuôn mặt của tài khoản khác (cùng ngưỡng với lúc điểm danh) thì cũng phải duyệt, giảng viên thấy tên người bị trùng. Nhờ vậy không ai đăng ký mặt mình lên máy của bạn để điểm danh hộ được.

## Khác với bản gốc ở dev5

| Phần | dev5 | Bản này |
| --- | --- | --- |
| Lấy ảnh | Bấm nút, chụp 1 ảnh, ghi file tạm rồi xóa | Tự lấy nhiều khung, chỉ nằm trong bộ nhớ |
| Chống dùng ảnh | Không có | Phải quay đầu, và phải vẫn là một người |
| Model | Tải qua mạng ở lần chạy đầu | Nằm sẵn trong app (4,7 MB) |
| Thư viện | face_detection_tflite, kèm OpenCV | flutter_litert, phần xử lý ảnh viết bằng Dart |
| Ngưỡng giống nhau | 0,34 | 0,45 |
| Thứ tự | Quét, chụp mặt, rồi mới gửi mã | Gửi mã trước, chụp mặt sau |
| Bỏ qua khuôn mặt | Được | Không |
| Một mặt cho hai tài khoản | Được | Phải giảng viên duyệt |

## Kết quả đo

Đo ngày 22/12/2026 bằng chính mã xử lý trong app và hai file model này, trên bộ ảnh AT&T Database of Faces (40 người, 400 ảnh xám). Mỗi lần thử lấy 3 ảnh để đăng ký và 2 ảnh khác để xác thực. 35 người có đủ ảnh nhìn thẳng.

| Ngưỡng | Nhận nhầm người khác | Từ chối nhầm đúng người |
| --- | --- | --- |
| 0,34 | 1,237% | 0% |
| 0,40 | 0,155% | 0% |
| 0,45 | 0,006% | 0% |
| 0,50 | 0% | 0% |

Bước quay đầu, dùng ảnh thật của 22 người có ảnh nghiêng: 22/22 người qua, 0/30 lần dùng ảnh tĩnh qua, 1/462 lần đổi sang người khác giữa chừng lọt qua.

Bộ ảnh này chụp trong phòng, nền tối, từ năm 1992 đến 1994. Ngoài lớp học ánh sáng và camera khác nhau nên tỉ lệ từ chối nhầm sẽ cao hơn. Nếu nhóm thử mà đúng người hay bị từ chối, giảm `FACE_THRESHOLD` trong `server/.env` xuống 0,40.

## Giới hạn

- Video quay sẵn cảnh quay đầu, phát trên màn hình khác, vẫn có thể qua được.
- Điện thoại tính vector rồi gửi lên, nên server tin vào app. App bị sửa đổi có thể gửi vector giả của chính tài khoản đó.
- Xác thực khuôn mặt chỉ chứng minh đúng người đang cầm máy, không chứng minh người đó ngồi trong lớp.

## Dữ liệu

Không lưu ảnh. Vector được mã hóa AES-256-GCM bằng `FACE_KEY` trong `server/.env`, gắn với mã người dùng. Mất khóa này thì mọi người phải đăng ký lại.

## Giấy phép model

Hai model dùng giấy phép Apache 2.0, ghi trong `assets/models/NOTICE.txt`.
