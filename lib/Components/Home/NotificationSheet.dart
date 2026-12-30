import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../Models/NoteModel.dart';
import '../../Services/Home/NotificationService.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../Common/AppCard.dart';
import '../Common/EmptyState.dart';
import '../Common/LoadErrorView.dart';

Future<void> showNotificationSheet(BuildContext context, NotificationService service) async {
  service.load();
  NoteModel? note = await showModalBottomSheet<NoteModel>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (context) => NotificationSheet(service: service),
  );
  if (note == null || !context.mounted) return;
  if (note.isTab) {
    context.go(note.route);
  } else {
    context.push(note.route);
  }
}

class NotificationSheet extends StatelessWidget {
  NotificationSheet({super.key, required this.service});

  final NotificationService service;

  Widget noteItem(BuildContext context, NoteModel note) {
    AppColors c = context.colors;
    return Container(
      margin: EdgeInsets.only(bottom: 10),
      child: AppCard(
        color: c.bg,
        onTap: () => Navigator.of(context).pop(note),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(note.title, style: AppText.body(14, c.text, height: 1.4)),
            SizedBox(height: 6),
            Text(
              note.time,
              style: AppText.mono(
                12,
                note.needsAction ? c.accent : c.muted,
                weight: note.needsAction ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget noteList(BuildContext context) {
    return ListView(
      shrinkWrap: true,
      padding: EdgeInsets.fromLTRB(20, 4, 20, 28),
      children: [
        Text('Thông báo', style: AppText.display(22, context.colors.text)),
        SizedBox(height: 14),
        if (service.loading) LoadingView(),
        if (!service.loading && !service.hasData)
          LoadErrorView(message: service.loadError, onRetry: service.load),
        if (service.hasData && service.notes.isEmpty)
          EmptyState(
            icon: Icons.notifications_none_rounded,
            title: 'Chưa có thông báo mới',
            message: 'Kết quả duyệt đơn nghỉ và điểm danh bất ngờ sẽ hiện ở đây.',
          ),
        for (int i = 0; i < service.notes.length; i++) noteItem(context, service.notes[i]),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
      child: ListenableBuilder(
        listenable: service,
        builder: (context, child) => noteList(context),
      ),
    );
  }
}
