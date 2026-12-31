import 'package:flutter/material.dart';

import '../../Models/ChangeRequestModel.dart';
import '../../Utils/Format.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../Common/AppButton.dart';
import '../Common/AppCard.dart';
import '../Common/StatusChip.dart';

class ChangeRequestCard extends StatelessWidget {
  ChangeRequestCard({
    super.key,
    required this.request,
    required this.busy,
    required this.onApprove,
    required this.onReject,
  });

  final ChangeRequestModel request;
  final bool busy;
  final void Function() onApprove;
  final void Function() onReject;

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    String time = '${hm(request.createdAt)} ${dm(request.createdAt)}';
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(request.studentName, style: AppText.display(18, c.text)),
          SizedBox(height: 2),
          Text('${request.studentCode} · gửi lúc $time', style: AppText.mono(12, c.muted)),
          SizedBox(height: 10),
          StatusChip(
            label: request.kind == ChangeKind.device ? 'Đổi điện thoại' : 'Đổi khuôn mặt',
            tone: ChipTone.accent,
          ),
          if (request.duplicateOf != '')
            Container(
              margin: EdgeInsets.only(top: 10),
              child: Text(
                'Giống khuôn mặt của ${request.duplicateOf}. Hãy kiểm tra trước khi duyệt, có thể là đăng ký hộ.',
                style: AppText.body(13, c.danger, height: 1.4, weight: FontWeight.w600),
              ),
            ),
          SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Từ chối',
                  kind: AppButtonKind.secondary,
                  height: 44,
                  onTap: busy ? null : onReject,
                ),
              ),
              SizedBox(width: 10),
              Expanded(
                child: AppButton(label: 'Duyệt', height: 44, loading: busy, onTap: onApprove),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
