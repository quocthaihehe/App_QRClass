import 'package:flutter/material.dart';

import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../Common/AppButton.dart';
import '../../Models/LeaveModel.dart';

/// Trả lý do từ chối, đóng lại thì trả null
Future<String?> showRejectSheet(BuildContext context, LeaveModel leave) {
  return showModalBottomSheet<String>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (context) => _RejectSheet(leave: leave),
  );
}

class _RejectSheet extends StatefulWidget {
  _RejectSheet({required this.leave});

  final LeaveModel leave;

  @override
  State<_RejectSheet> createState() {
    return _RejectSheetState();
  }
}

class _RejectSheetState extends State<_RejectSheet> {
  TextEditingController _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void sendClick() {
    Navigator.of(context).pop(_note.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Từ chối đơn của ${widget.leave.studentName}', style: AppText.display(20, c.text)),
          SizedBox(height: 4),
          Text('Sinh viên sẽ đọc được lý do này.', style: AppText.body(14, c.muted)),
          SizedBox(height: 14),
          TextField(
            controller: _note,
            autofocus: true,
            minLines: 2,
            maxLines: 4,
            maxLength: 300,
            onChanged: (text) => setState(() {}),
            textCapitalization: TextCapitalization.sentences,
            style: AppText.body(15, c.text),
            decoration: InputDecoration(hintText: 'Lý do từ chối', fillColor: c.bg),
          ),
          SizedBox(height: 10),
          AppButton(
            label: 'Từ chối đơn',
            kind: AppButtonKind.danger,
            onTap: _note.text.trim() == '' ? null : sendClick,
          ),
        ],
      ),
    );
  }
}
