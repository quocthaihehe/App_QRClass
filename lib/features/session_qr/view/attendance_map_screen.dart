import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../../core/location/geo.dart';
import '../../../core/location/location_service.dart';
import '../../../core/motion/pressable.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../core/widgets/toast.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/models/geofence.dart';
import '../../../data/repositories/repositories.dart';
import '../viewmodel/attendance_map_viewmodel.dart';

class AttendanceMapScreen extends StatelessWidget {
  const AttendanceMapScreen({super.key, required this.sessionId, required this.lecturer});

  final String sessionId;
  final AppUser lecturer;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) => AttendanceMapViewModel(
        sessionId: sessionId,
        lecturer: lecturer,
        schedule: ctx.read<ScheduleRepository>(),
        attendance: ctx.read<AttendanceRepository>(),
        location: ctx.read<LocationService>(),
      ),
      child: const _MapView(),
    );
  }
}

class _MapView extends StatefulWidget {
  const _MapView();

  @override
  State<_MapView> createState() => _MapViewState();
}

class _MapViewState extends State<_MapView> {
  final _map = MapController();
  bool _mapReady = false;
  Geofence? _framed;

  /// Đưa khung nhìn về vòng tròn mỗi khi tâm đổi.
  void _frame(Geofence f) {
    if (!_mapReady || identical(_framed, f)) return;
    _framed = f;
    final center = LatLng(f.lat, f.lng);
    // Khung bao vòng tròn: lệch theo vĩ độ và kinh độ đúng bằng bán kính.
    final dLat = f.radiusM / 111195;
    final dLng = dLat / _cosDeg(f.lat);
    _map.fitCamera(
      CameraFit.coordinates(
        coordinates: [
          LatLng(center.latitude + dLat, center.longitude + dLng),
          LatLng(center.latitude - dLat, center.longitude - dLng),
        ],
        padding: const EdgeInsets.fromLTRB(40, 140, 40, 300),
        maxZoom: 19,
      ),
    );
  }

  static double _cosDeg(double deg) => math.cos(deg * math.pi / 180);

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AttendanceMapViewModel>();
    final c = context.colors;
    final f = vm.fence;
    if (f != null) WidgetsBinding.instance.addPostFrameCallback((_) => _frame(f));

    return Scaffold(
      body: Stack(
        children: [
          if (f != null)
            FlutterMap(
              mapController: _map,
              options: MapOptions(
                initialCenter: LatLng(f.lat, f.lng),
                initialZoom: 18,
                minZoom: 13,
                maxZoom: 20,
                onMapReady: () {
                  _mapReady = true;
                  _frame(f);
                },
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.qrclass.app',
                  maxNativeZoom: 19,
                ),
                CircleLayer(
                  circles: [
                    CircleMarker(
                      point: LatLng(f.lat, f.lng),
                      radius: vm.radiusM.toDouble(),
                      useRadiusInMeter: true,
                      color: c.success.withValues(alpha: 0.12),
                      borderColor: c.success,
                      borderStrokeWidth: 2,
                    ),
                  ],
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: LatLng(f.lat, f.lng),
                      width: 40,
                      height: 40,
                      child: _AnchorPin(source: f.source),
                    ),
                    for (final p in vm.points.reversed)
                      Marker(
                        point: LatLng(p.record.lat!, p.record.lng!),
                        width: 76,
                        height: 56,
                        child: _StudentPin(point: p, onTap: () => _showPoint(context, vm, p)),
                      ),
                  ],
                ),
                // Ghi nguồn bản đồ theo điều khoản của OpenStreetMap.
                Align(
                  // Góc phải phía trên, dưới thanh tiêu đề; phần dưới bị bảng danh sách che.
                  alignment: Alignment.topRight,
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(6, 110, 10, 6),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    color: const Color(0xCCFFFFFF),
                    child: const Text(
                      '© OpenStreetMap contributors',
                      style: TextStyle(fontSize: 10, color: Color(0xFF333333)),
                    ),
                  ),
                ),
              ],
            )
          else
            _NoFence(loading: vm.loading),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: _Header(vm: vm),
            ),
          ),
          if (f != null) _Panel(vm: vm, onPoint: (p) => _showPoint(context, vm, p)),
        ],
      ),
    );
  }
}

Future<void> _showPoint(BuildContext context, AttendanceMapViewModel vm, MapPoint p) async {
  final c = context.colors;
  final r = p.record;
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: c.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(r.studentName, style: AppText.display(22, c.text))),
                _ZoneChip(point: p),
              ],
            ),
            const SizedBox(height: 4),
            Text(vm.studentCode(r.studentId), style: AppText.mono(13, c.muted)),
            const SizedBox(height: 16),
            _InfoLine(label: 'Cách tâm', value: p.distanceM == null ? 'Không rõ' : '${p.distanceM} m'),
            _InfoLine(
              label: 'Sai số GPS',
              value: r.accuracyM == null ? 'Không rõ' : '±${r.accuracyM!.round()} m',
            ),
            _InfoLine(label: 'Giờ quét', value: hms(r.checkedAt)),
            _InfoLine(label: 'Trạng thái', value: p.revoked ? 'Đã gỡ, tính vắng' : r.status.label),
            if (r.isMock)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Điện thoại báo vị trí đến từ ứng dụng giả lập.',
                  style: AppText.body(13, c.danger, height: 1.4),
                ),
              ),
            const SizedBox(height: 18),
            if (p.flagged)
              AppButton(
                label: 'Gỡ điểm danh',
                icon: Icons.person_remove_outlined,
                kind: AppButtonKind.danger,
                onTap: () async {
                  final ok = await _confirmRevoke(ctx, r.studentName, p.distanceM);
                  if (ok != true || !ctx.mounted) return;
                  final error = await vm.revoke(p);
                  if (ctx.mounted) Navigator.of(ctx).pop();
                  if (context.mounted) {
                    showToast(context, error ?? 'Đã gỡ điểm danh của ${r.studentName}.');
                  }
                },
              )
            else if (p.revoked)
              AppButton(
                label: 'Hoàn tác, tính có mặt',
                kind: AppButtonKind.secondary,
                onTap: () async {
                  final error = await vm.restore(p);
                  if (ctx.mounted) Navigator.of(ctx).pop();
                  if (context.mounted) showToast(context, error ?? 'Đã khôi phục ${r.studentName}.');
                },
              )
            else
              AppButton(
                label: 'Đóng',
                kind: AppButtonKind.secondary,
                onTap: () => Navigator.of(ctx).pop(),
              ),
          ],
        ),
      ),
    ),
  );
}

Future<bool?> _confirmRevoke(BuildContext context, String name, int? distanceM) {
  final c = context.colors;
  return showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: c.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text('Gỡ điểm danh?', style: AppText.display(20, c.text)),
      content: Text(
        '$name sẽ bị tính vắng${distanceM == null ? '' : ' (cách tâm $distanceM m)'} và không tự quét lại được. '
        'Bạn vẫn hoàn tác được trên bản đồ.',
        style: AppText.body(14, c.muted, height: 1.4),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text('Huỷ', style: AppText.body(14, c.muted)),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text('Gỡ', style: AppText.body(14, c.danger, weight: FontWeight.w700)),
        ),
      ],
    ),
  );
}

class _Header extends StatelessWidget {
  const _Header({required this.vm});

  final AttendanceMapViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = vm.session;
    final f = vm.fence;
    return Row(
      children: [
        Pressable(
          onTap: () => context.pop(),
          scale: 0.9,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: c.card,
              shape: BoxShape.circle,
              boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 10)],
            ),
            child: Icon(Icons.arrow_back_rounded, color: c.text, size: 22),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(18),
              boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 10)],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s == null ? 'Bản đồ điểm danh' : '${s.courseName} · ${s.room}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(14, c.text, weight: FontWeight.w700),
                ),
                if (f != null)
                  Text(
                    'Tâm: ${f.sourceLabel}${f.accuracyM == null ? '' : ' (±${f.accuracyM!.round()} m)'}',
                    style: AppText.body(12, c.muted),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.vm, required this.onPoint});

  final AttendanceMapViewModel vm;
  final ValueChanged<MapPoint> onPoint;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final points = vm.points;
    return DraggableScrollableSheet(
      initialChildSize: 0.36,
      minChildSize: 0.2,
      maxChildSize: 0.8,
      builder: (context, scroll) => Container(
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 18)],
        ),
        child: ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: c.line, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _Count(value: vm.insideCount, label: 'Trong vòng', color: c.success),
                _Count(value: vm.flaggedCount, label: 'Ngoài vòng', color: c.danger),
                _Count(value: vm.revokedCount, label: 'Đã gỡ', color: c.muted),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Text('Bán kính', style: AppText.body(14, c.muted)),
                const Spacer(),
                Text('${vm.radiusM} m', style: AppText.mono(15, c.text, weight: FontWeight.w600)),
              ],
            ),
            Slider(
              value: vm.radiusM.toDouble(),
              min: Geo.radiusMinM.toDouble(),
              max: Geo.radiusMaxM.toDouble(),
              divisions: (Geo.radiusMaxM - Geo.radiusMinM) ~/ 5,
              activeColor: c.success,
              onChanged: vm.busy ? null : vm.previewRadius,
              onChangeEnd: (_) async {
                final error = await vm.commitRadius();
                if (error != null && context.mounted) showToast(context, error);
              },
            ),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: 'Tâm tại chỗ tôi',
                    icon: Icons.my_location_rounded,
                    height: 46,
                    loading: vm.busy,
                    onTap: () async {
                      final error = await vm.recenterHere();
                      if (context.mounted) {
                        showToast(context, error ?? 'Đã dời tâm về vị trí của bạn.');
                      }
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppButton(
                    label: 'Về phòng học',
                    icon: Icons.meeting_room_outlined,
                    kind: AppButtonKind.secondary,
                    height: 46,
                    onTap: vm.busy
                        ? null
                        : () async {
                            final error = await vm.useRoomCenter();
                            if (context.mounted) {
                              showToast(context, error ?? 'Tâm là tọa độ phòng học.');
                            }
                          },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (points.isEmpty)
              Text(
                'Chưa có lượt quét nào có vị trí.',
                style: AppText.body(14, c.muted),
              ),
            for (final p in points)
              _PointTile(point: p, onTap: () => onPoint(p)),
            if (vm.withoutLocationCount > 0)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  '${vm.withoutLocationCount} lượt có mặt do sửa tay, không có vị trí nên không hiện trên bản đồ.',
                  style: AppText.body(12, c.muted, height: 1.4),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({required this.value, required this.label, required this.color});

  final int value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$value', style: AppText.display(26, color, weight: FontWeight.w800)),
          Text(label, style: AppText.body(12, c.muted)),
        ],
      ),
    );
  }
}

class _PointTile extends StatelessWidget {
  const _PointTile({required this.point, required this.onTap});

  final MapPoint point;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = point.record;
    return Pressable(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(color: _pinColor(c, point), shape: BoxShape.circle),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                r.studentName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.body(15, point.revoked ? c.muted : c.text, weight: FontWeight.w600),
              ),
            ),
            Text(
              point.distanceM == null ? '?' : '${point.distanceM} m',
              style: AppText.mono(13, point.flagged ? c.danger : c.muted, weight: FontWeight.w600),
            ),
            const SizedBox(width: 6),
            Icon(Icons.chevron_right_rounded, color: c.muted, size: 20),
          ],
        ),
      ),
    );
  }
}

class _ZoneChip extends StatelessWidget {
  const _ZoneChip({required this.point});

  final MapPoint point;

  @override
  Widget build(BuildContext context) {
    if (point.revoked) return const StatusChip(label: 'Đã gỡ');
    return StatusChip(
      label: point.zone.label,
      tone: point.flagged ? ChipTone.danger : ChipTone.success,
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text(label, style: AppText.body(14, c.muted)),
          const Spacer(),
          Text(value, style: AppText.body(14, c.text, weight: FontWeight.w600)),
        ],
      ),
    );
  }
}

Color _pinColor(AppColors c, MapPoint p) {
  if (p.revoked || !p.record.isAttended) return c.muted;
  return p.flagged ? c.danger : c.success;
}

/// Chấm sinh viên: số mét ở trên, chấm tròn đúng tại tọa độ.
class _StudentPin extends StatelessWidget {
  const _StudentPin({required this.point, required this.onTap});

  final MapPoint point;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = _pinColor(c, point);
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            height: 20,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(10)),
            alignment: Alignment.center,
            child: Text(
              point.distanceM == null ? '?' : '${point.distanceM} m',
              style: AppText.mono(11, Colors.white, weight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 2),
          Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2.5),
            ),
          ),
          const SizedBox(height: 18),
        ],
      ),
    );
  }
}

class _AnchorPin extends StatelessWidget {
  const _AnchorPin({required this.source});

  final AnchorSource source;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      decoration: BoxDecoration(
        color: c.accent,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
      ),
      child: Icon(
        source == AnchorSource.lecturer ? Icons.person_pin_rounded : Icons.meeting_room_rounded,
        color: Colors.white,
        size: 20,
      ),
    );
  }
}

class _NoFence extends StatelessWidget {
  const _NoFence({required this.loading});

  final bool loading;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      color: c.bg,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(32),
      child: loading
          ? CircularProgressIndicator(color: c.accent)
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.map_outlined, size: 48, color: c.muted),
                const SizedBox(height: 12),
                Text('Chưa có tâm điểm danh', style: AppText.display(20, c.text)),
                const SizedBox(height: 6),
                Text(
                  'Mở điểm danh cho buổi này để đặt tâm tại vị trí của bạn.',
                  textAlign: TextAlign.center,
                  style: AppText.body(14, c.muted, height: 1.4),
                ),
              ],
            ),
    );
  }
}
