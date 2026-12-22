import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../data/models/leave_request.dart';
import 'evidence.dart';

class LeaveCard extends StatelessWidget {
  const LeaveCard({
    super.key,
    required this.request,
    required this.showStudent,
    this.onApprove,
    this.onReject,
    this.onCancel,
    this.busy = false,
  });

  final LeaveRequest request;
  final bool showStudent;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;

  /// Sinh viên rút đơn.
  final VoidCallback? onCancel;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = request;
    final pending = r.status == LeaveStatus.pending;
    final (String label, ChipTone tone) = switch (r.status) {
      LeaveStatus.pending => ('Chờ duyệt', ChipTone.warning),
      LeaveStatus.approved => ('Đã duyệt', ChipTone.success),
      LeaveStatus.rejected => ('Từ chối', ChipTone.danger),
    };
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (showStudent) ...[
                      Text(r.studentName, style: AppText.display(16, c.text, weight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(r.courseName, style: AppText.body(14, c.muted)),
                    ] else
                      Text(
                        r.courseName,
                        style: AppText.display(16, c.text, weight: FontWeight.w600),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              StatusChip(label: label, tone: tone),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Buổi ${weekdayLong[r.sessionStart.weekday - 1].toLowerCase()}, ${dm(r.sessionStart)} · ${hm(r.sessionStart)}',
            style: AppText.mono(12, c.muted),
          ),
          const SizedBox(height: 10),
          Text(r.reason, style: AppText.body(14, c.text, height: 1.4)),
          if (r.attachments.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                for (var i = 0; i < r.attachments.length; i++) ...[
                  EvidenceThumb(
                    path: r.attachments[i],
                    size: 64,
                    onTap: () => showEvidenceViewer(context, r.attachments, i),
                  ),
                  const SizedBox(width: 10),
                ],
              ],
            ),
          ],
          if (r.note != null && r.status != LeaveStatus.pending) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: c.bg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text('GV: ${r.note}', style: AppText.body(13, c.muted, height: 1.4)),
            ),
          ],
          if (pending && onCancel != null) ...[
            const SizedBox(height: 14),
            AppButton(
              label: 'Rút đơn',
              height: 46,
              kind: AppButtonKind.danger,
              loading: busy,
              onTap: onCancel,
            ),
          ],
          if (pending && onApprove != null && onReject != null) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: 'Từ chối',
                    height: 46,
                    kind: AppButtonKind.danger,
                    onTap: busy ? null : onReject,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppButton(label: 'Duyệt', height: 46, loading: busy, onTap: onApprove),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
