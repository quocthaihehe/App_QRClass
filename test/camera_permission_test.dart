import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qrclass/Components/Common/QrCameraView.dart';
import 'package:qrclass/Utils/Theme/AppPalettes.dart';
import 'package:qrclass/Utils/Theme/AppTheme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('từ chối quyền camera thì không hỏi lại, bấm Thử lại mới hỏi', (tester) async {
    // Người dùng đã bấm "Bật camera" từ trước
    SharedPreferences.setMockInitialValues({'qrclass.camera.rationale_seen': true});

    // Giả lập máy Android: chưa có quyền, hỏi lần nào cũng bị từ chối
    int askCount = 0;
    MethodChannel channel = MethodChannel('dev.steenbakker.mobile_scanner/scanner/method');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'state') return 2;
      if (call.method == 'request') {
        askCount++;
        return false;
      }
      return null;
    });

    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(AppPalettes.orange, Brightness.light),
      home: Scaffold(body: QrCameraView(onDetect: (raw) {})),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Chưa có quyền camera'), findsOneWidget);
    expect(askCount, 1);

    // Hộp xin quyền đóng lại làm app chuyển sang inactive rồi resumed
    for (int i = 0; i < 3; i++) {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
    }
    expect(askCount, 1);

    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(askCount, 2);
  });

  // Màn hẹp 320 và 360, cỡ chữ từ chuẩn tới lớn nhất mà app cho phép
  for (double width in [320, 360]) {
    for (double textScale in [1.0, 1.15, 1.3]) {
      testWidgets('màn rộng $width, chữ $textScale: nút trong khung camera bấm được', (tester) async {
        SharedPreferences.setMockInitialValues({});
        int askCount = 0;
        MethodChannel channel = MethodChannel('dev.steenbakker.mobile_scanner/scanner/method');
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'state') return 2;
          if (call.method == 'request') {
            askCount++;
            return false;
          }
          return null;
        });

        await tester.pumpWidget(MaterialApp(
          theme: buildAppTheme(AppPalettes.orange, Brightness.light),
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
            child: Scaffold(
              body: Center(child: QrCameraView(size: width * 0.77, onDetect: (raw) {})),
            ),
          ),
        ));
        await tester.pumpAndSettle();

        // Tràn khung thì test tự báo lỗi, bấm trượt nút thì askCount không tăng
        await tester.tap(find.text('Bật camera'));
        await tester.pumpAndSettle();
        expect(askCount, 1);
        await tester.tap(find.text('Thử lại'));
        await tester.pumpAndSettle();
        expect(askCount, 2);
      });
    }
  }
}
