import 'package:flutter/material.dart';

import '../../Models/SessionModel.dart';
import '../../Utils/Format.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../Common/EmptyState.dart';
import '../Common/LoadErrorView.dart';
import '../Common/Pressable.dart';

/// Danh sách buổi sắp tới để chọn một buổi xin nghỉ, dùng chung cho hai loại đơn
class SessionPicker extends StatelessWidget {
  SessionPicker({
    super.key,
    required this.sessions,
    required this.selected,
    required this.loading,
    required this.error,
    required this.onRetry,
    required this.onSelected,
  });

  final List<SessionModel> sessions;
  final SessionModel? selected;
  final bool loading;
  final String error;
  final void Function() onRetry;
  final void Function(SessionModel session) onSelected;

  Widget sessionItem(AppColors c, SessionModel session) {
    bool isSelected = selected != null && session.id == selected!.id;
    return Pressable(
      onTap: () => onSelected(session),
      scale: 0.98,
      child: Container(
        margin: EdgeInsets.only(bottom: 8),
        padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? c.soft : c.bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isSelected ? c.accent : Colors.transparent, width: 1.5),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    session.courseName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body(15, c.text, weight: FontWeight.w600),
                  ),
                  SizedBox(height: 2),
                  Text(
                    '${weekdayName(session.start)}, ${dm(session.start)} · ${hm(session.start)}',
                    style: AppText.body(13, c.muted),
                  ),
                ],
              ),
            ),
            if (isSelected) Icon(Icons.check_circle_rounded, color: c.accent, size: 22),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    if (loading) return LoadingView();
    if (error != '') return LoadErrorView(message: error, onRetry: onRetry);
    if (sessions.isEmpty) {
      return EmptyState(
        icon: Icons.event_available_outlined,
        title: 'Không có buổi học nào sắp tới',
        message: 'Trong 10 ngày tới bạn không có lớp.',
      );
    }
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: 230),
      child: ListView(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        children: [
          for (SessionModel session in sessions) sessionItem(c, session),
        ],
      ),
    );
  }
}
