// Các hàm nhỏ để đổi ngày giờ thành chữ và tính ngày.

/// Thêm số 0 phía trước cho đủ 2 chữ số: 7 -> "07".
String two(int n) => n.toString().padLeft(2, '0');

/// Giờ và phút: "07:30".
String hm(DateTime t) => '${two(t.hour)}:${two(t.minute)}';

/// Giờ, phút, giây: "07:30:05".
String hms(DateTime t) => '${hm(t)}:${two(t.second)}';

/// Ngày và tháng: "28/12".
String dm(DateTime t) => '${two(t.day)}/${two(t.month)}';

/// Ngày, tháng, năm: "28/12/2026".
String dmy(DateTime t) => '${dm(t)}/${t.year}';

/// Ngày viết liền, dùng trong mã buổi học: "20261228".
String dayKey(DateTime t) => '${t.year}${two(t.month)}${two(t.day)}';

/// Khoảng thời gian dạng phút:giây, ví dụ "05:09". Số âm thì coi là 0.
String mmss(Duration d) {
  final total = d.isNegative ? 0 : d.inSeconds;
  return '${two(total ~/ 60)}:${two(total % 60)}'; // ~/ là chia lấy phần nguyên, % là lấy phần dư
}

/// Tên thứ viết tắt. Vị trí 0 là thứ hai, nên dùng với weekday - 1.
const weekdayShort = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

/// Tên thứ viết đầy đủ.
const weekdayLong = [
  'Thứ hai',
  'Thứ ba',
  'Thứ tư',
  'Thứ năm',
  'Thứ sáu',
  'Thứ bảy',
  'Chủ nhật',
];

/// Bỏ phần giờ, chỉ giữ ngày.
DateTime dateOnly(DateTime t) => DateTime(t.year, t.month, t.day);

/// Hai thời điểm có cùng một ngày không.
bool sameDay(DateTime a, DateTime b) => dateOnly(a) == dateOnly(b);

/// Cộng thêm số ngày (số âm là lùi lại). DateTime tự xử lý khi qua tháng, qua năm.
DateTime addDays(DateTime t, int days) => DateTime(t.year, t.month, t.day + days);

/// Ngày thứ hai của tuần chứa [t].
DateTime mondayOf(DateTime t) => addDays(t, 1 - t.weekday);
