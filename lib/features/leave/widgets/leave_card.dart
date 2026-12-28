import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../data/models/leave_request.dart';
import 'evidence.dart';

/// Thẻ hiện một đơn xin nghỉ.
class LeaveCard extends StatelessWidget {
  const LeaveCard({
    super.key,
    required this.request,
    required this.forLecturer,
    required this.onReview,
  });

  final LeaveRequest request;
  final bool forLecturer; // giảng viên thì hiện tên sinh viên và nút duyệt
  final ValueChanged<bool> onReview; // true là duyệt, false là từ chối

  /// Nhãn trạng thái của đơn.
  StatusChip _statusChip() {
    switch (request.status) {
      case LeaveStatus.pending:
        return const StatusChip(label: 'Chờ duyệt', tone: ChipTone.warning);
      case LeaveStatus.approved:
        return const StatusChip(label: 'Đã duyệt', tone: ChipTone.success);
      case LeaveStatus.rejected:
        return const StatusChip(label: 'Từ chối', tone: ChipTone.danger);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final start = request.sessionStart;
    final weekday = weekdayLong[start.weekday - 1].toLowerCase();
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Tên sinh viên hoặc tên môn, bên phải là trạng thái
          Row(
            children: [
              Expanded(
                child: Text(
                  forLecturer ? request.studentName : request.courseName,
                  style: AppText.display(16, c.text, weight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 10),
              _statusChip(),
            ],
          ),
          if (forLecturer) Text(request.courseName, style: AppText.body(14, c.muted)),
          const SizedBox(height: 10),

          // Buổi học xin nghỉ và lý do
          Text('Buổi $weekday, ${dm(start)} · ${hm(start)}', style: AppText.mono(12, c.muted)),
          const SizedBox(height: 10),
          Text(request.reason, style: AppText.body(14, c.text, height: 1.4)),

          // Ảnh minh chứng, chạm vào để xem lớn
          if (request.attachments.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              spacing: 10,
              children: [
                for (final path in request.attachments) EvidenceThumb(path: path, size: 64),
              ],
            ),
          ],

          // Lời nhắn của giảng viên
          if (request.note != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: c.bg, borderRadius: BorderRadius.circular(14)),
              child: Text('GV: ${request.note}', style: AppText.body(13, c.muted, height: 1.4)),
            ),
          ],

          // Nút của giảng viên, chỉ hiện khi đơn đang chờ
          if (forLecturer && request.isPending) ...[
            const SizedBox(height: 14),
            Row(
              spacing: 10,
              children: [
                Expanded(
                  child: AppButton(
                    label: 'Từ chối',
                    height: 46,
                    kind: AppButtonKind.danger,
                    onTap: () => onReview(false),
                  ),
                ),
                Expanded(
                  child: AppButton(label: 'Duyệt', height: 46, onTap: () => onReview(true)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
