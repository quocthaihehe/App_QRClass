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
import '../../../data/remote/demo_api.dart';
import '../../../data/repositories/leave_repository.dart';
import '../../../data/repositories/schedule_repository.dart';
import '../../auth/viewmodel/auth_viewmodel.dart';
import 'evidence.dart';
import 'leave_preview.dart';

/// Mở form tạo đơn xin nghỉ. [initial] là buổi học chọn sẵn, nếu có.
Future<void> showLeaveFormSheet(BuildContext context, {ClassSession? initial}) async {
  final user = context.read<AuthViewModel>().user!;
  final sent = await showModalBottomSheet<bool>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true, // cho phép bảng cao hơn nửa màn hình
    builder: (_) => _LeaveForm(user: user, initial: initial),
  );
  if (sent == true && context.mounted) showToast(context, 'Đã gửi đơn nghỉ phép');
}

class _LeaveForm extends StatefulWidget {
  const _LeaveForm({required this.user, this.initial});

  final AppUser user;
  final ClassSession? initial;

  @override
  State<_LeaveForm> createState() => _LeaveFormState();
}

class _LeaveFormState extends State<_LeaveForm> {
  late final _name = TextEditingController(text: widget.user.name); // điền sẵn tên
  final _reason = TextEditingController();
  List<ClassSession> _sessions = []; // các buổi có thể xin nghỉ
  late String? _selectedId = widget.initial?.id; // mã buổi đang chọn
  final List<String> _photos = []; // đường dẫn các ảnh minh chứng
  bool _submitting = false; // đang gửi đơn
  String? _error;

  @override
  void initState() {
    super.initState();
    // Lấy các buổi chưa bắt đầu trong 10 ngày tới
    _sessions = context.read<ScheduleRepository>().upcoming(widget.user, days: 10);
    // Buổi chọn từ Lịch học có thể xa hơn 10 ngày, khi đó thêm vào đầu danh sách
    if (widget.initial != null && _selected == null) _sessions.insert(0, widget.initial!);
  }

  @override
  void dispose() {
    _name.dispose();
    _reason.dispose();
    super.dispose();
  }

  /// Buổi học đang chọn, null là chưa chọn.
  ClassSession? get _selected =>
      _sessions.where((session) => session.id == _selectedId).firstOrNull;

  /// Kiểm tra form. Trả về câu báo lỗi, hoặc null nếu đã điền đủ.
  String? _validate() {
    if (_selected == null) return 'Hãy chọn buổi học muốn xin nghỉ.';
    if (_name.text.trim().isEmpty) return 'Hãy nhập họ và tên.';
    if (_reason.text.trim().length < 5) return 'Lý do cần ít nhất 5 ký tự.';
    return null;
  }

  /// Chọn hoặc chụp thêm một ảnh.
  Future<void> _addPhoto() async {
    FocusScope.of(context).unfocus(); // ẩn bàn phím
    final path = await pickEvidence(context);
    if (path != null && mounted) setState(() => _photos.add(path));
  }

  /// Gửi đơn lên máy chủ.
  Future<void> _submit() async {
    final problem = _validate();
    setState(() {
      _error = problem;
      _submitting = problem == null; // không có lỗi thì bắt đầu gửi
    });
    if (problem != null) return;
    try {
      await context.read<LeaveRepository>().create(
            session: _selected!,
            studentName: _name.text.trim(),
            reason: _reason.text.trim(),
            imagePaths: _photos,
          );
      if (mounted) Navigator.pop(context, true); // gửi xong thì đóng form
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _submitting = false; // cho bấm gửi lại
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom; // chiều cao bàn phím
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + keyboard), // đẩy form lên trên bàn phím
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Tạo đơn xin nghỉ học', style: AppText.display(22, c.text)),
            const SizedBox(height: 4),
            Text('Điền thông tin, sau đó xem lại đơn trước khi gửi.',
                style: AppText.body(14, c.muted)),
            const SizedBox(height: 16),

            // Họ và tên. Gọi setState để bản xem trước cập nhật theo từng chữ
            TextField(
              controller: _name,
              onChanged: (_) => setState(() {}),
              textCapitalization: TextCapitalization.words,
              style: AppText.body(15, c.text),
              decoration: InputDecoration(labelText: 'Họ và tên', fillColor: c.bg),
            ),
            const SizedBox(height: 16),

            // Danh sách buổi học để chọn, cuộn riêng khi dài
            Text('Buổi học xin nghỉ', style: AppText.body(14, c.text, weight: FontWeight.w600)),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 230),
              child: ListView(
                shrinkWrap: true,
                children: [for (final session in _sessions) _sessionOption(c, session)],
              ),
            ),
            const SizedBox(height: 14),

            // Lý do
            TextField(
              controller: _reason,
              onChanged: (_) => setState(() {}),
              minLines: 3,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              style: AppText.body(15, c.text),
              decoration: InputDecoration(hintText: 'Lý do xin nghỉ', fillColor: c.bg),
            ),
            const SizedBox(height: 16),

            // Ảnh minh chứng
            EvidencePicker(
              paths: _photos,
              onAdd: _addPhoto,
              onRemove: (path) => setState(() => _photos.remove(path)),
            ),
            const SizedBox(height: 18),

            // Xem trước đơn
            Text('Xem trước đơn', style: AppText.body(15, c.text, weight: FontWeight.w700)),
            const SizedBox(height: 8),
            LeavePreview(
              user: widget.user,
              name: _name.text.trim(),
              reason: _reason.text.trim(),
              session: _selected,
            ),

            // Lỗi và nút gửi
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

  /// Một buổi học trong danh sách, buổi đang chọn có viền và dấu tick.
  Widget _sessionOption(AppColors c, ClassSession session) {
    final selected = session.id == _selectedId;
    final day = '${weekdayLong[session.start.weekday - 1]}, ${dm(session.start)}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Pressable(
        onTap: () => setState(() => _selectedId = session.id),
        scale: 0.98,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? c.soft : c.bg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: selected ? c.accent : Colors.transparent, width: 1.5),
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
                    const SizedBox(height: 2),
                    Text('$day · ${hm(session.start)}', style: AppText.body(13, c.muted)),
                  ],
                ),
              ),
              if (selected) Icon(Icons.check_circle_rounded, color: c.accent, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}
