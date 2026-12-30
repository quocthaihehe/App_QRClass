# QRClass – Kế hoạch dựng khung app (bản nháp chờ duyệt)

> Bản kế hoạch ban đầu, giữ để tham khảo. Cấu trúc thư mục hiện tại xem ở README.

Ngày: 07/12/2026 · Thư mục: `D:\AppQRClass` · Thiết kế gốc: `docs/QRClass_design_ban4.txt`

## 1. Phạm vi lần này

Dựng **toàn bộ app chạy được, tương tác được**, theo thiết kế bản 4, kiến trúc MVVM.

| Có trong lần này | Chỉ làm khung + nút "Mô phỏng" |
|---|---|
| Đăng nhập, phân vai, điều hướng 5 tab | Quét QR bằng camera |
| Trang chủ, lịch học theo tuần, chi tiết buổi | Đăng ký khuôn mặt |
| Màn quét với hiệu ứng QR rã thành tick | Xác thực khuôn mặt khi điểm danh |
| Sinh mã QR đổi mỗi 60 giây (phía giảng viên) | |
| Đơn xin nghỉ: tạo, xem trạng thái, giảng viên duyệt | |
| Lịch sử điểm danh | |
| Cài đặt: 3 bảng màu, sáng / tối / theo hệ thống | |

Dữ liệu: **dữ liệu giả lưu trên máy** (mock + `shared_preferences`), tắt app mở lại vẫn còn. Lớp repository viết dạng interface để sau này đổi sang Firebase / API mà không sửa giao diện.

## 2. Kiến trúc MVVM

- **Model**: lớp dữ liệu thuần (`data/models`)
- **Repository**: interface + bản mock (`data/repositories`, `data/mock`)
- **ViewModel**: `ChangeNotifier`, giữ trạng thái màn hình, gọi repository
- **View**: widget, chỉ đọc ViewModel và gửi sự kiện lên
- Quản lý trạng thái: `provider` · Điều hướng: `go_router` (`StatefulShellRoute` cho 5 tab)
- Luật: không widget nào viết cứng mã màu hay thời lượng animation; mọi thứ lấy từ `core/theme` và `core/motion`

## 3. Cấu trúc thư mục

```
lib/
├─ main.dart                      khởi tạo, nạp theme đã lưu, chạy App
├─ app/
│  ├─ app.dart                    MaterialApp.router + theme
│  ├─ router.dart                 toàn bộ route, chặn route theo vai
│  └─ providers.dart              khai báo repository + ViewModel dùng chung
├─ core/
│  ├─ theme/
│  │  ├─ app_palettes.dart        3 bảng màu (cam gốc, navy vàng, xanh Phổ) × sáng/tối
│  │  ├─ app_colors.dart          ThemeExtension: nền, card, chữ, nhấn, thanh menu...
│  │  ├─ app_typography.dart      Bricolage Grotesque + JetBrains Mono
│  │  ├─ app_theme.dart           dựng ThemeData từ bảng màu
│  │  └─ theme_controller.dart    ViewModel chọn bảng màu + chế độ, lưu lại
│  ├─ motion/
│  │  ├─ motion.dart              thời lượng, curve spring (Cubic .34,1.56,.64,1)
│  │  └─ pressable.dart           widget nhấn co lại + rung
│  ├─ widgets/
│  │  ├─ floating_nav_bar.dart    thanh menu nổi, blur, nút QR nhô lên, ẩn khi cuộn
│  │  ├─ nav_icons.dart           bộ icon tự vẽ (viền / đặc)
│  │  ├─ qr_logo.dart             logo 2x2 ô
│  │  ├─ countdown_ring.dart      vòng đếm ngược
│  │  ├─ qr_morph_grid.dart       lưới 7x7 rã thành dấu tick
│  │  ├─ app_card.dart, section_header.dart, status_chip.dart
│  │  └─ empty_state.dart, loading_view.dart
│  └─ utils/                      định dạng ngày giờ tiếng Việt, haptics, validators
├─ data/
│  ├─ models/                     user, course, class_session, attendance_record, leave_request, qr_token
│  ├─ repositories/               auth, schedule, attendance, leave, face (interface)
│  └─ mock/                       mock_seed.dart + các repository mock
└─ features/
   ├─ auth/        login
   ├─ shell/       khung 5 tab, đổi theo vai
   ├─ home/        trang chủ sinh viên / giảng viên
   ├─ schedule/    lịch tuần, chi tiết buổi học
   ├─ scan/        màn quét (mô phỏng) + kết quả "Đã có mặt"
   ├─ session_qr/  giảng viên: mã QR đổi mỗi 60s, số SV đã điểm danh trực tiếp
   ├─ leave/       danh sách đơn, tạo đơn, chi tiết; giảng viên duyệt / từ chối
   ├─ history/     lịch sử điểm danh
   ├─ face/        đăng ký + xác thực khuôn mặt (khung, mô phỏng)
   └─ profile/     hồ sơ, cài đặt giao diện, đăng xuất
      (mỗi feature: view/  viewmodel/  widgets/)
```

## 4. Giai đoạn triển khai

| # | Việc | Kết quả kiểm tra |
|---|---|---|
| P0 | `pubspec.yaml`, `applicationId = com.qrclass.app`, font, tạo cấu trúc | `flutter pub get` chạy |
| P1 | `core/`: theme, motion, widget dùng chung, thanh menu | Màn trống có thanh menu đổi tab mượt |
| P2 | `data/`: model, repository mock, dữ liệu mẫu 1 tuần | Dữ liệu hiện lên màn |
| P3 | Đăng nhập, router, shell theo vai | Đăng nhập SV / GV vào đúng giao diện |
| P4 | Màn sinh viên: trang chủ, lịch, quét, đơn nghỉ, lịch sử, hồ sơ | Điểm danh mô phỏng ghi vào lịch sử |
| P5 | Màn giảng viên: trang chủ, mã QR 60s, duyệt đơn, danh sách điểm danh | Đơn SV gửi hiện bên GV, duyệt xong đổi trạng thái |
| P6 | Khung khuôn mặt (đăng ký / xác thực mô phỏng) | Luồng đi trọn vẹn không lỗi |
| P7 | Hoàn thiện: rung, ẩn menu khi cuộn, trạng thái rỗng / lỗi, chế độ tối | Chạy trên máy ảo + máy thật Android 14 |

## 5. Package

`provider`, `go_router`, `shared_preferences`, `google_fonts`, `flutter_animate`, `animations`, `qr_flutter` (vẽ mã QR, không dùng camera), `intl`, `uuid`, `crypto` (ký mã QR theo thời gian).
Thêm sau: `mobile_scanner`, `google_mlkit_face_detection`, `dynamic_color`.

## 6. Câu hỏi còn mở

Xem phần trao đổi trong chat.
