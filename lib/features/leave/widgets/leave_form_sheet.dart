import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/motion/pressable.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_button.dart';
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
  late final TextEditingController _name;
  final _reason = TextEditingController();
  List<ClassSession> _sessions = const [];
  String? _selectedId;
  final List<String> _photos = [];
  bool _loading = true;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.user.name);
    _selectedId = widget.initial?.id;
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final list = await widget.schedule.upcoming(widget.user, DateTime.now(), days: 10);
    final init = widget.initial;
    if (init != null && !list.any((s) => s.id == init.id)) list.insert(0, init);
    if (!mounted) return;
    setState(() {
      _sessions = list;
      _loading = false;
    });
  }

  Future<void> _addPhoto() async {
    FocusScope.of(context).unfocus();
    final path = await pickEvidence(context);
    if (path != null && mounted) setState(() => _photos.add(path));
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
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'Hãy nhập họ và tên.');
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
        studentName: _name.text,
        reason: _reason.text,
        attachments: List<String>.of(_photos),
      );
    } on LeaveException catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = e.message;
        });
      }
      return;
    }
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    ClassSession? selectedSession;
    for (final session in _sessions) {
      if (session.id == _selectedId) selectedSession = session;
    }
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
            Text('Tạo đơn xin nghỉ học', style: AppText.display(22, c.text)),
            const SizedBox(height: 4),
            Text('Điền thông tin, sau đó xem lại đơn trước khi gửi.', style: AppText.body(14, c.muted)),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              onChanged: (_) => setState(() {}),
              textCapitalization: TextCapitalization.words,
              style: AppText.body(15, c.text),
              decoration: InputDecoration(
                labelText: 'Họ và tên',
                fillColor: c.bg,
              ),
            ),
            const SizedBox(height: 16),
            Text('Buổi học xin nghỉ', style: AppText.body(14, c.text, weight: FontWeight.w600)),
            const SizedBox(height: 8),
            if (_loading)
              const SizedBox(height: 80)
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 230),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _sessions.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final s = _sessions[i];
                    final selected = s.id == _selectedId;
                    return Pressable(
                      onTap: () => setState(() => _selectedId = s.id),
                      scale: 0.98,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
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
              onChanged: (_) => setState(() {}),
              minLines: 3,
              maxLines: 4,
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
            const SizedBox(height: 18),
            Text('Xem trước đơn', style: AppText.body(15, c.text, weight: FontWeight.w700)),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: c.muted.withValues(alpha: 0.2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(child: Text('CỘNG HÒA XÃ HỘI CHỦ NGHĨA VIỆT NAM', textAlign: TextAlign.center, style: AppText.body(12, c.text, weight: FontWeight.w700))),
                  const SizedBox(height: 4),
                  Center(child: Text('Độc lập - Tự do - Hạnh phúc', style: AppText.body(12, c.text, weight: FontWeight.w600))),
                  const SizedBox(height: 18),
                  Center(child: Text('ĐƠN XIN PHÉP NGHỈ HỌC', textAlign: TextAlign.center, style: AppText.display(18, c.text))),
                  const SizedBox(height: 16),
                  Text('Kính gửi: Giảng viên phụ trách học phần${selectedSession == null ? '' : ' ${selectedSession.courseName}'}', style: AppText.body(14, c.text)),
                  const SizedBox(height: 12),
                  Text('Em tên là: ${_name.text.trim().isEmpty ? '................................' : _name.text.trim()}', style: AppText.body(14, c.text)),
                  Text('Mã sinh viên: ${widget.user.code}', style: AppText.body(14, c.text)),
                  Text('Khoa: ${widget.user.department}', style: AppText.body(14, c.text)),
                  const SizedBox(height: 12),
                  Text(
                    selectedSession == null
                        ? 'Em làm đơn này xin phép được nghỉ một buổi học (chưa chọn buổi học).'
                        : 'Em làm đơn này xin phép được nghỉ buổi học ${selectedSession.courseName} vào ngày ${dm(selectedSession.start)}, lúc ${hm(selectedSession.start)}.',
                    style: AppText.body(14, c.text, height: 1.5),
                  ),
                  const SizedBox(height: 8),
                  Text('Lý do: ${_reason.text.trim().isEmpty ? '................................' : _reason.text.trim()}', style: AppText.body(14, c.text, height: 1.5)),
                  const SizedBox(height: 12),
                  Text('Em xin cam kết tự bổ sung kiến thức và hoàn thành các nội dung học tập của buổi vắng mặt. Kính mong Thầy/Cô xem xét, cho phép em được nghỉ học.', style: AppText.body(14, c.text, height: 1.5)),
                  const SizedBox(height: 12),
                  Text('Em xin chân thành cảm ơn!', style: AppText.body(14, c.text)),
                  const SizedBox(height: 18),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text('Ngày ${DateTime.now().day} tháng ${DateTime.now().month} năm ${DateTime.now().year}', style: AppText.body(12, c.muted)),
                        const SizedBox(height: 6),
                        Text('Người làm đơn', style: AppText.body(13, c.text, weight: FontWeight.w600)),
                        Text(_name.text.trim().isEmpty ? 'Họ và tên' : _name.text.trim(), style: AppText.body(13, c.text)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: AppText.body(13, c.danger)),
            ],
            const SizedBox(height: 16),
            AppButton(label: 'Gửi đơn', loading: _submitting, onTap: _submit),
          ],
        ),
      ),
    );
  }
}
