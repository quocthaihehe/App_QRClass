import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../data/models/leave_request.dart';

/// Hỏi lý do từ chối đơn. Trả null nếu giảng viên đổi ý.
Future<String?> showRejectSheet(BuildContext context, LeaveRequest request) {
  return showModalBottomSheet<String>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (_) => _RejectSheet(request: request),
  );
}

class _RejectSheet extends StatefulWidget {
  const _RejectSheet({required this.request});

  final LeaveRequest request;

  @override
  State<_RejectSheet> createState() => _RejectSheetState();
}

class _RejectSheetState extends State<_RejectSheet> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Từ chối đơn của ${widget.request.studentName}', style: AppText.display(20, c.text)),
          const SizedBox(height: 4),
          Text('Sinh viên sẽ đọc được lý do này.', style: AppText.body(14, c.muted)),
          const SizedBox(height: 14),
          TextField(
            controller: _note,
            autofocus: true,
            minLines: 2,
            maxLines: 4,
            maxLength: 300,
            textCapitalization: TextCapitalization.sentences,
            style: AppText.body(15, c.text),
            decoration: InputDecoration(hintText: 'Lý do từ chối', fillColor: c.bg),
          ),
          const SizedBox(height: 10),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _note,
            builder: (context, value, _) {
              final text = value.text.trim();
              return AppButton(
                label: 'Từ chối đơn',
                kind: AppButtonKind.danger,
                onTap: text.isEmpty ? null : () => Navigator.of(context).pop(text),
              );
            },
          ),
        ],
      ),
    );
  }
}
