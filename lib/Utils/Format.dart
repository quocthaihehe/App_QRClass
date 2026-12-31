const List<String> weekdayShort = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

const List<String> weekdayLong = [
  'Thứ hai',
  'Thứ ba',
  'Thứ tư',
  'Thứ năm',
  'Thứ sáu',
  'Thứ bảy',
  'Chủ nhật',
];

String two(int number) {
  return number.toString().padLeft(2, '0');
}

String hm(DateTime time) {
  return '${two(time.hour)}:${two(time.minute)}';
}

String hms(DateTime time) {
  return '${hm(time)}:${two(time.second)}';
}

String dm(DateTime time) {
  return '${two(time.day)}/${two(time.month)}';
}

String dmy(DateTime time) {
  return '${dm(time)}/${time.year}';
}

String mmss(Duration duration) {
  int total = duration.inSeconds;
  if (total < 0) total = 0;
  return '${two(total ~/ 60)}:${two(total % 60)}';
}

String weekdayName(DateTime time) {
  return weekdayLong[time.weekday - 1];
}

/// 2026-12-30, dạng ngày gửi lên server
String dayParam(DateTime time) {
  return '${time.year}-${two(time.month)}-${two(time.day)}';
}

DateTime dateOnly(DateTime time) {
  return DateTime(time.year, time.month, time.day);
}

DateTime addDays(DateTime time, int days) {
  return DateTime(time.year, time.month, time.day + days);
}

DateTime mondayOf(DateTime time) {
  return addDays(time, 1 - time.weekday);
}

bool sameDay(DateTime a, DateTime b) {
  return dateOnly(a) == dateOnly(b);
}
