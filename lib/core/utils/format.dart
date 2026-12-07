String two(int n) => n.toString().padLeft(2, '0');

String hm(DateTime t) => '${two(t.hour)}:${two(t.minute)}';

String hms(DateTime t) => '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';

String dmy(DateTime t) => '${two(t.day)}/${two(t.month)}/${t.year}';

String dm(DateTime t) => '${two(t.day)}/${two(t.month)}';

String dayKey(DateTime t) => '${t.year}${two(t.month)}${two(t.day)}';

const weekdayShort = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

const weekdayLong = [
  'Thứ hai',
  'Thứ ba',
  'Thứ tư',
  'Thứ năm',
  'Thứ sáu',
  'Thứ bảy',
  'Chủ nhật',
];

String mmss(Duration d) {
  final total = d.inSeconds < 0 ? 0 : d.inSeconds;
  return '${two(total ~/ 60)}:${two(total % 60)}';
}

DateTime dateOnly(DateTime t) => DateTime(t.year, t.month, t.day);

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

DateTime mondayOf(DateTime t) {
  final d = dateOnly(t);
  return DateTime(d.year, d.month, d.day - (d.weekday - 1));
}

DateTime addDays(DateTime t, int days) => DateTime(t.year, t.month, t.day + days);

int _idSeq = 0;
String newId(String prefix) =>
    '$prefix${DateTime.now().microsecondsSinceEpoch}${_idSeq++}';
