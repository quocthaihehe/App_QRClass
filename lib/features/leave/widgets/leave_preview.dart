import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/format.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/class_session.dart';

/// Bản xem trước của đơn xin nghỉ, trình bày như đơn giấy.
class LeavePreview extends StatelessWidget {
  const LeavePreview({
    super.key,
    required this.user,
    required this.name,
    required this.reason,
    required this.session,
  });

  static const _blank = '................................'; // chỗ chưa điền

  final AppUser user;
  final String name; // tên đang nhập trong form
  final String reason; // lý do đang nhập
  final ClassSession? session; // buổi đang chọn, null là chưa chọn

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final now = DateTime.now();
    final s = session;
    final course = s == null ? '' : ' ${s.courseName}';
    final request = s == null
        ? 'Em làm đơn này xin phép được nghỉ một buổi học (chưa chọn buổi học).'
        : 'Em làm đơn này xin phép được nghỉ buổi học ${s.courseName} '
            'vào ngày ${dm(s.start)}, lúc ${hm(s.start)}.';

    // Hai kiểu chữ dùng nhiều lần trong đơn
    Widget center(String text, TextStyle style) =>
        Center(child: Text(text, textAlign: TextAlign.center, style: style));
    Widget line(String text) => Text(text, style: AppText.body(14, c.text, height: 1.5));

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.muted.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Quốc hiệu và tên đơn
          center('CỘNG HÒA XÃ HỘI CHỦ NGHĨA VIỆT NAM',
              AppText.body(12, c.text, weight: FontWeight.w700)),
          const SizedBox(height: 4),
          center('Độc lập - Tự do - Hạnh phúc', AppText.body(12, c.text, weight: FontWeight.w600)),
          const SizedBox(height: 18),
          center('ĐƠN XIN PHÉP NGHỈ HỌC', AppText.display(18, c.text)),
          const SizedBox(height: 16),

          // Thông tin sinh viên
          line('Kính gửi: Giảng viên phụ trách học phần$course'),
          const SizedBox(height: 12),
          line('Em tên là: ${name.isEmpty ? _blank : name}'),
          line('Mã sinh viên: ${user.code}'),
          line(user.department),
          const SizedBox(height: 12),

          // Nội dung xin nghỉ
          line(request),
          const SizedBox(height: 8),
          line('Lý do: ${reason.isEmpty ? _blank : reason}'),
          const SizedBox(height: 12),
          line('Em xin cam kết tự bổ sung kiến thức và hoàn thành các nội dung học tập của '
              'buổi vắng mặt. Kính mong Thầy/Cô xem xét, cho phép em được nghỉ học.'),
          const SizedBox(height: 12),
          line('Em xin chân thành cảm ơn!'),
          const SizedBox(height: 18),

          // Ngày làm đơn và chữ ký
          Align(
            alignment: Alignment.centerRight,
            child: Column(
              children: [
                Text('Ngày ${now.day} tháng ${now.month} năm ${now.year}',
                    style: AppText.body(12, c.muted)),
                const SizedBox(height: 6),
                Text('Người làm đơn', style: AppText.body(13, c.text, weight: FontWeight.w600)),
                Text(name.isEmpty ? 'Họ và tên' : name, style: AppText.body(13, c.text)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
