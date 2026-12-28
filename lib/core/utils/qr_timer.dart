/// Mỗi mã QR sống 60 giây. Con số này phải khớp với QrCode.java ở máy chủ.
const int qrSeconds = 60;

/// Số giây tính từ mốc 1/1/1970, dùng để chia thời gian thành từng phút.
int _seconds(DateTime time) => time.millisecondsSinceEpoch ~/ 1000;

/// Số thứ tự của phút hiện tại. Số này đổi nghĩa là phải lấy mã QR mới.
int qrSlot(DateTime time) => _seconds(time) ~/ qrSeconds;

/// Số giây còn lại của mã đang hiện (từ 60 giảm xuống 1).
int qrSecondsLeft(DateTime time) => qrSeconds - _seconds(time) % qrSeconds;
