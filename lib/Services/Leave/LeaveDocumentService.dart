import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../Models/LeaveModel.dart';
import '../../Models/TeachingLeaveModel.dart';
import '../../Utils/Format.dart';

/// Tạo đơn khổ A4 dạng PDF. Cách trình bày lấy theo Phụ lục I Nghị định 30/2020/NĐ-CP:
/// lề trái 30 mm, lề phải và trên dưới 20 mm, chữ có chân cỡ 13-14
class LeaveDocumentService {
  static const String blank = '..............................';

  Future<Uint8List> createStudentPdf(LeaveModel leave) {
    String lecturer = leave.lecturerName;
    return _createPdf(
      place: leave.place,
      date: leave.createdAt,
      title: 'ĐƠN XIN PHÉP NGHỈ HỌC',
      receivers: [
        'Ban Chủ nhiệm ${_facultyName(leave.department)}',
        'Giảng viên $lecturer, phụ trách học phần ${leave.courseName}',
      ],
      content: [
        _field('Em tên là', leave.studentName),
        _twoFields('Mã số sinh viên', leave.studentCode, 'Lớp', leave.className),
        _twoFields('Khoa', _shortFaculty(leave.department), 'Số điện thoại', leave.phone),
        _paragraph(
          'Em làm đơn này kính xin Quý Thầy/Cô cho phép em được nghỉ một buổi của học phần '
          '${leave.courseName} (mã học phần: ${leave.courseCode}) vào lúc '
          '${_time(leave.sessionStart)}, ${_day(leave.sessionStart)}.',
        ),
        _paragraph('Lý do xin nghỉ: ${_sentence(leave.reason)}'),
        if (leave.attachments.isNotEmpty)
          _paragraph('Minh chứng gửi kèm trên ứng dụng: ${leave.attachments.length} ảnh.'),
        _paragraph(
          'Em xin cam đoan lý do trên là đúng sự thật, đồng thời sẽ tự học bù kiến thức '
          'và hoàn thành đầy đủ bài tập của buổi nghỉ.',
        ),
        _paragraph('Kính mong Quý Thầy/Cô xem xét và chấp thuận.'),
        _paragraph('Em xin trân trọng cảm ơn!'),
      ],
      leftTitle: 'Ý KIẾN CỦA GIẢNG VIÊN',
      leftNote: _reviewText(leave),
      leftName: leave.isPending ? '' : lecturer,
      signName: leave.studentName,
    );
  }

  Future<Uint8List> createLecturerPdf(TeachingLeaveModel leave) {
    return _createPdf(
      place: leave.place,
      date: leave.createdAt,
      title: 'ĐƠN XIN NGHỈ DẠY VÀ DẠY BÙ',
      receivers: ['Ban Chủ nhiệm ${_facultyName(leave.department)}'],
      content: [
        _field('Tôi tên là', leave.lecturerName),
        _twoFields('Mã giảng viên', leave.lecturerCode, 'Số điện thoại', leave.phone),
        _field('Đơn vị công tác', _facultyName(leave.department)),
        _paragraph(
          'Tôi làm đơn này kính đề nghị Ban Chủ nhiệm Khoa cho phép tôi được nghỉ dạy '
          'và bố trí dạy bù học phần ${leave.courseName} (mã học phần: ${leave.courseCode}) như sau:',
        ),
        _scheduleTable(leave),
        _paragraph('Lý do xin nghỉ: ${_sentence(leave.reason)}'),
        _paragraph(
          'Tôi xin cam đoan nội dung trên là đúng sự thật, sẽ thông báo cho sinh viên '
          'và dạy bù đủ thời lượng theo kế hoạch đã đăng ký.',
        ),
        _paragraph('Kính mong Ban Chủ nhiệm Khoa xem xét và chấp thuận.'),
        _paragraph('Tôi xin trân trọng cảm ơn!'),
      ],
      leftTitle: 'Ý KIẾN CỦA KHOA',
      leftNote: '(Ký và ghi rõ họ tên)',
      leftName: '',
      signName: leave.lecturerName,
    );
  }

  Future<void> printPdf(Uint8List bytes, String name) {
    return Printing.layoutPdf(name: name, onLayout: (format) => bytes);
  }

  Future<void> sharePdf(Uint8List bytes, String name) {
    return Printing.sharePdf(bytes: bytes, filename: '$name.pdf');
  }

  Future<Uint8List> _createPdf({
    required String place,
    required DateTime date,
    required String title,
    required List<String> receivers,
    required List<pw.Widget> content,
    required String leftTitle,
    required String leftNote,
    required String leftName,
    required String signName,
  }) async {
    pw.Document document = pw.Document(title: title, theme: await _loadTheme());
    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.fromLTRB(
          30 * PdfPageFormat.mm,
          20 * PdfPageFormat.mm,
          20 * PdfPageFormat.mm,
          20 * PdfPageFormat.mm,
        ),
        build: (context) => [
          _header(),
          _placeAndDate(place, date),
          _title(title),
          _receivers(receivers),
          ...content,
          _signatures(leftTitle, leftNote, leftName, signName),
        ],
      ),
    );
    return document.save();
  }

  /// Font mặc định của PDF không có tiếng Việt nên phải kèm font theo app
  Future<pw.ThemeData> _loadTheme() async {
    var (regular, bold, italic) = await (
      rootBundle.load('assets/fonts/don/LiberationSerif-Regular.ttf'),
      rootBundle.load('assets/fonts/don/LiberationSerif-Bold.ttf'),
      rootBundle.load('assets/fonts/don/LiberationSerif-Italic.ttf'),
    ).wait;
    return pw.ThemeData.withFont(
      base: pw.Font.ttf(regular),
      bold: pw.Font.ttf(bold),
      italic: pw.Font.ttf(italic),
    ).copyWith(defaultTextStyle: pw.TextStyle(font: pw.Font.ttf(regular), fontSize: 13, lineSpacing: 4));
  }

  pw.TextStyle _bold(double size) {
    return pw.TextStyle(fontSize: size, fontWeight: pw.FontWeight.bold);
  }

  /// Quốc hiệu và tiêu ngữ, gạch dưới dài bằng dòng tiêu ngữ
  pw.Widget _header() {
    return pw.Center(
      child: pw.Column(
        children: [
          pw.Text('CỘNG HÒA XÃ HỘI CHỦ NGHĨA VIỆT NAM', style: _bold(13)),
          pw.SizedBox(height: 2),
          pw.Container(
            padding: pw.EdgeInsets.only(bottom: 3),
            decoration: pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(width: 0.8))),
            child: pw.Text('Độc lập - Tự do - Hạnh phúc', style: _bold(14)),
          ),
        ],
      ),
    );
  }

  pw.Widget _placeAndDate(String place, DateTime date) {
    String placeText = place == '' ? '....................' : place;
    return pw.Container(
      alignment: pw.Alignment.centerRight,
      margin: pw.EdgeInsets.only(top: 16),
      child: pw.Text(
        '$placeText, ${_date(date)}',
        style: pw.TextStyle(fontSize: 13, fontStyle: pw.FontStyle.italic),
      ),
    );
  }

  pw.Widget _title(String title) {
    return pw.Container(
      alignment: pw.Alignment.center,
      margin: pw.EdgeInsets.symmetric(vertical: 22),
      child: pw.Text(title, style: _bold(14)),
    );
  }

  /// Một nơi nhận thì ghi cùng dòng, nhiều nơi nhận thì mỗi nơi một gạch đầu dòng
  pw.Widget _receivers(List<String> receivers) {
    String text = receivers.first;
    if (receivers.length > 1) {
      text = '- ${receivers.join(';\n- ')}.';
    }
    return pw.Container(
      margin: pw.EdgeInsets.only(left: 40, bottom: 14),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text('Kính gửi: '),
          pw.Expanded(child: pw.Text(text)),
        ],
      ),
    );
  }

  pw.Widget _field(String label, String value) {
    return pw.Container(
      margin: pw.EdgeInsets.only(bottom: 7),
      child: pw.Text('$label: ${value == '' ? blank : value}'),
    );
  }

  pw.Widget _twoFields(String label1, String value1, String label2, String value2) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(child: _field(label1, value1)),
        pw.SizedBox(width: 12),
        pw.Expanded(child: _field(label2, value2)),
      ],
    );
  }

  pw.Widget _paragraph(String text) {
    return pw.Container(
      margin: pw.EdgeInsets.only(bottom: 7),
      child: pw.RichText(
        textAlign: pw.TextAlign.justify,
        text: pw.TextSpan(
          style: pw.TextStyle(fontSize: 13, lineSpacing: 4),
          children: [
            // Dòng đầu mỗi đoạn lùi vào 1 cm
            pw.WidgetSpan(child: pw.SizedBox(width: 10 * PdfPageFormat.mm)),
            pw.TextSpan(text: text),
          ],
        ),
      ),
    );
  }

  pw.Widget _scheduleTable(TeachingLeaveModel leave) {
    return pw.Container(
      margin: pw.EdgeInsets.only(top: 3, bottom: 10),
      child: pw.TableHelper.fromTextArray(
        headers: ['', 'Ngày', 'Thời gian', 'Phòng'],
        headerStyle: _bold(13),
        cellAlignment: pw.Alignment.center,
        cellPadding: pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        border: pw.TableBorder.all(width: 0.6),
        data: [
          _tableRow('Buổi nghỉ', leave.sessionStart, leave.sessionEnd, leave.room),
          _tableRow('Buổi dạy bù', leave.makeupStart, leave.makeupEnd, leave.makeupRoom),
        ],
      ),
    );
  }

  List<String> _tableRow(String name, DateTime start, DateTime end, String room) {
    return [name, '${weekdayName(start)}, ${dmy(start)}', '${hm(start)} - ${hm(end)}', room];
  }

  pw.Widget _signatures(String leftTitle, String leftNote, String leftName, String signName) {
    return pw.Container(
      margin: pw.EdgeInsets.only(top: 18),
      child: pw.Column(
        children: [
          _twoColumns(
            _signature(leftTitle, leftNote),
            _signature('NGƯỜI LÀM ĐƠN', '(Ký và ghi rõ họ tên)'),
          ),
          pw.SizedBox(height: 62),
          // Hai tên nằm chung một hàng để ý kiến dài mấy dòng vẫn thẳng nhau
          _twoColumns(pw.Text(leftName, style: _bold(13)), pw.Text(signName, style: _bold(13))),
        ],
      ),
    );
  }

  pw.Widget _twoColumns(pw.Widget left, pw.Widget right) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(child: pw.Center(child: left)),
        pw.SizedBox(width: 16),
        pw.Expanded(child: pw.Center(child: right)),
      ],
    );
  }

  pw.Widget _signature(String title, String note) {
    return pw.Column(
      children: [
        pw.Text(title, style: _bold(13)),
        pw.SizedBox(height: 3),
        pw.Text(
          note,
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(fontSize: 13, fontStyle: pw.FontStyle.italic),
        ),
      ],
    );
  }

  /// Kết quả duyệt trong app, chưa duyệt thì chừa chỗ ký
  String _reviewText(LeaveModel leave) {
    if (leave.status == LeaveStatus.approved) {
      return 'Đồng ý cho nghỉ, duyệt trên ứng dụng ngày ${dmy(leave.reviewedAt!)}';
    }
    if (leave.status == LeaveStatus.rejected) {
      return 'Không đồng ý: ${leave.note}';
    }
    return '(Ký và ghi rõ họ tên)';
  }

  String _facultyName(String department) {
    if (department.startsWith('Khoa')) return department;
    return 'Khoa $department';
  }

  String _shortFaculty(String department) {
    return department.replaceFirst('Khoa ', '');
  }

  String _sentence(String text) {
    if (text.endsWith('.') || text.endsWith('!') || text.endsWith('?')) return text;
    return '$text.';
  }

  String _time(DateTime time) {
    return '${two(time.hour)} giờ ${two(time.minute)} phút';
  }

  String _day(DateTime time) {
    return '${weekdayName(time).toLowerCase()}, ${_date(time)}';
  }

  /// Ngày nhỏ hơn 10 và tháng 1, 2 phải thêm số 0 ở trước
  String _date(DateTime time) {
    String month = '${time.month}';
    if (time.month < 3) month = two(time.month);
    return 'ngày ${two(time.day)} tháng $month năm ${time.year}';
  }
}
