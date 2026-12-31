import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../Components/Common/AppCard.dart';
import '../../Components/Common/NavScrollListener.dart';
import '../../Components/Common/SectionHeader.dart';
import '../../Components/Common/SegmentedBar.dart';
import '../../Components/Common/StatusChip.dart';
import '../../Components/Profile/MenuRow.dart';
import '../../Models/ApiResponse.dart';
import '../../Models/FaceStatusModel.dart';
import '../../Models/UserModel.dart';
import '../../Services/Auth/AuthService.dart';
import '../../Services/Face/FaceService.dart';
import '../../Utils/Parameter.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../../Utils/Theme/ThemeController.dart';

class ProfileView extends StatefulWidget {
  ProfileView({super.key, required this.user});

  final UserModel user;

  @override
  State<ProfileView> createState() {
    return _ProfileView();
  }
}

class _ProfileView extends State<ProfileView> {
  late FaceService faceService = context.read<FaceService>();

  FaceStatusModel? faceStatus;

  @override
  void initState() {
    super.initState();
    if (widget.user.isStudent) {
      faceService.changes.addListener(loadData);
      loadData();
    }
  }

  @override
  void dispose() {
    if (widget.user.isStudent) {
      faceService.changes.removeListener(loadData);
    }
    super.dispose();
  }

  Future<void> loadData() async {
    ApiResponse<FaceStatusModel> response = await faceService.getStatus();
    if (!mounted || !response.status) return;
    setState(() => faceStatus = response.data);
  }

  void logoutClick() {
    context.read<AuthService>().logout();
  }

  Widget userCard() {
    AppColors c = context.colors;
    UserModel user = widget.user;
    return AppCard(
      padding: EdgeInsets.all(18),
      radius: 28,
      child: Row(
        children: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle),
            child: Text(user.initials, style: AppText.display(22, c.onAccent)),
          ),
          SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.display(20, c.text),
                ),
                SizedBox(height: 3),
                Text(user.code, style: AppText.mono(13, c.muted)),
                SizedBox(height: 8),
                StatusChip(
                  label: user.isStudent ? 'Sinh viên' : 'Giảng viên',
                  tone: ChipTone.accent,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget? faceChip() {
    if (faceStatus == null) return null;
    if (faceStatus!.changePending) {
      return StatusChip(label: 'Chờ duyệt', tone: ChipTone.warning);
    }
    if (faceStatus!.registered) {
      return StatusChip(label: 'Đã đăng ký', tone: ChipTone.success);
    }
    return StatusChip(label: 'Chưa đăng ký', tone: ChipTone.warning);
  }

  Widget menuCard() {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          if (widget.user.isStudent)
            MenuRow(
              icon: Icons.history_rounded,
              title: 'Lịch sử điểm danh',
              onTap: () => context.push('/history'),
            ),
          if (widget.user.isStudent)
            MenuRow(
              icon: Icons.face_retouching_natural_rounded,
              title: 'Khuôn mặt',
              trailing: faceChip(),
              onTap: () => context.push('/face'),
            ),
          if (!widget.user.isStudent)
            MenuRow(
              icon: Icons.phonelink_setup_rounded,
              title: 'Yêu cầu cần duyệt',
              onTap: () => context.push('/device-changes'),
            ),
          MenuRow(
            icon: Icons.logout_rounded,
            title: 'Đăng xuất',
            danger: true,
            onTap: logoutClick,
          ),
        ],
      ),
    );
  }

  Widget themeBar() {
    ThemeController theme = context.watch<ThemeController>();
    List<ThemeMode> modes = [ThemeMode.system, ThemeMode.light, ThemeMode.dark];
    return SegmentedBar(
      labels: ['Theo máy', 'Sáng', 'Tối'],
      selected: modes.indexOf(theme.mode),
      height: 40,
      fontSize: 13,
      onChanged: (index) => theme.setMode(modes[index]),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    return SafeArea(
      bottom: false,
      child: NavScrollListener(
        child: ListView(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 140),
          children: [
            Text('Hồ sơ', style: AppText.display(32, c.text, spacing: -0.02)),
            SizedBox(height: 18),
            userCard(),
            SizedBox(height: 10),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Text(widget.user.department, style: AppText.body(13, c.muted)),
            ),
            SizedBox(height: 26),
            SectionHeader(title: 'Giao diện'),
            SizedBox(height: 12),
            themeBar(),
            SizedBox(height: 26),
            SectionHeader(title: 'Tài khoản'),
            SizedBox(height: 12),
            menuCard(),
            SizedBox(height: 22),
            Center(
              child: Text(
                'QRClass 1.0 · máy chủ ${Parameter.baseUrl}',
                style: AppText.body(12, c.muted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
