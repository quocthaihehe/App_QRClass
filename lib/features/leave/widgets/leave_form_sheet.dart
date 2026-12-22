import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/errors/app_error.dart';
import '../../../core/motion/pressable.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/load_error.dart';
import '../../../core/widgets/toast.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/class_session.dart';
import '../../../data/repositories/repositories.dart';
import '../../auth/viewmodel/auth_viewmodel.dart';
import 'evidence.dart';

/// Mở form tạo đơn nghỉ phép. [initial] là buổi chọn sẵn (nếu có).
Future<void> showLeaveFormSheet(BuildContext context, {ClassSession? initial}) async {
  final user = context.read<AuthViewModel>().user;
  if (user == null) return;
  final schedule = context.read<ScheduleRepository>();
  final leaves = context.read<LeaveRepository>();
  final ok = await showModalBottomSheet<bool>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (_) => _LeaveForm(user: user, schedule: schedule, leaves: leaves, initial: initial),
  );
  if (ok == true && context.mounted) {
    showToast(context, 'Đã gửi đơn nghỉ phép');
  }
}

class _LeaveForm extends StatefulWidget {
  const _LeaveForm({
    required this.user,
    required this.schedule,
    required this.leaves,
    this.initial,
  });

  final AppUser user;
  final ScheduleRepository schedule;
  final LeaveRepository leaves;
  final ClassSession? initial;

  @override
  State<_LeaveForm> createState() => _LeaveFormState();
}

class _LeaveFormState extends State<_LeaveForm> {
  final _reason = TextEditingController();
  List<ClassSession> _sessions = const [];
  String? _selectedId;
  final List<String> _photos = [];
  bool _loading = true;
  bool _submitting = false;
  String? _loadError;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selectedId = widget.initial?.id;
    _load();
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final init = widget.initial;
    try {
      final list = await widget.schedule.upcoming(widget.user, DateTime.now(), days: 10);
      if (init != null && !list.any((s) => s.id == init.id)) list.insert(0, init);
      _sessions = list;
      _loadError = null;
    } on RepositoryException catch (e) {
      // Đã chọn sẵn buổi thì vẫn viết đơn được, có mạng rồi gửi.
      if (init != null) {
        _sessions = [init];
      } else {
        _loadError = describeLoadError(e);
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _addPhoto() async {
    FocusScope.of(context).unfocus();
    try {
      final path = await pickEvidence(context);
      if (path != null && mounted) setState(() => _photos.add(path));
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Chưa lấy được ảnh. Kiểm tra quyền máy ảnh và thư viện ảnh của app.');
      }
    }
  }

  Future<void> _submit() async {
    ClassSession? picked;
    for (final s in _sessions) {
      if (s.id == _selectedId) picked = s;
    }
    if (picked == null) {
      setState(() => _error = 'Hãy chọn buổi học muốn xin nghỉ.');
      return;
    }
    if (_reason.text.trim().length < 5) {
      setState(() => _error = 'Lý do cần ít nhất 5 ký tự.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.leaves.create(
        student: widget.user,
        session: picked,
        reason: _reason.text,
        attachments: List<String>.of(_photos),
      );
      if (mounted) Navigator.of(context).pop(true);
    } on RepositoryException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = describeLoadError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Đơn xin nghỉ', style: AppText.display(22, c.text)),
            const SizedBox(height: 4),
            Text('Chọn buổi học và ghi lý do.', style: AppText.body(14, c.muted)),
            const SizedBox(height: 16),
            if (_loading)
              const LoadingView()
            else if (_loadError != null)
              LoadErrorView(
                message: _loadError!,
                onRetry: () {
                  setState(() => _loading = true);
                  _load();
                },
              )
            else if (_sessions.isEmpty)
              const EmptyState(
                icon: Icons.event_available_outlined,
                title: 'Không có buổi học nào sắp tới',
                message: 'Trong 10 ngày tới bạn không có lớp.',
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 230),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _sessions.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final s = _sessions[i];
                    final selected = s.id == _selectedId;
                    return Pressable(
                      onTap: () => setState(() => _selectedId = s.id),
                      scale: 0.98,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: selected ? c.soft : c.bg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: selected ? c.accent : Colors.transparent,
                            width: 1.5,
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s.courseName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppText.body(15, c.text, weight: FontWeight.w600),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${weekdayLong[s.start.weekday - 1]}, ${dm(s.start)} · ${hm(s.start)}',
                                    style: AppText.body(13, c.muted),
                                  ),
                                ],
                              ),
                            ),
                            if (selected)
                              Icon(Icons.check_circle_rounded, color: c.accent, size: 22),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            const SizedBox(height: 14),
            TextField(
              controller: _reason,
              minLines: 3,
              maxLines: 4,
              maxLength: 500,
              textCapitalization: TextCapitalization.sentences,
              style: AppText.body(15, c.text),
              decoration: InputDecoration(
                hintText: 'Lý do xin nghỉ',
                fillColor: c.bg,
              ),
            ),
            const SizedBox(height: 16),
            EvidencePicker(
              paths: _photos,
              onAdd: _addPhoto,
              onRemove: (i) => setState(() => _photos.removeAt(i)),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: AppText.body(13, c.danger)),
            ],
            const SizedBox(height: 16),
            AppButton(
              label: 'Gửi đơn',
              loading: _submitting,
              onTap: _loading || _sessions.isEmpty ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}
