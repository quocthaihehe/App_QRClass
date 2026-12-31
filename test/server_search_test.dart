import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qrclass/Utils/Network/ServerFinder.dart';
import 'package:qrclass/Utils/Network/ServerSettings.dart';
import 'package:qrclass/Utils/Parameter.dart';
import 'package:qrclass/Utils/Theme/ThemeController.dart';
import 'package:qrclass/Views/Auth/LoginView.dart';
import 'package:qrclass/Views/Auth/ServerSearchView.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Thay cho việc hỏi cả mạng WiFi: trả sẵn danh sách địa chỉ
class FakeFinder extends ServerFinder {
  List<String> urls;
  int searchCount = 0;

  FakeFinder(this.urls);

  @override
  Future<List<String>> search() async {
    searchCount++;
    return urls;
  }
}

/// Chỉ gửi câu hỏi trong máy chạy test, không gửi ra mạng thật
class LocalFinder extends ServerFinder {
  LocalFinder(int port) : super(port: port);

  @override
  Future<List<InternetAddress>> getTargets() async {
    return [InternetAddress.loopbackIPv4];
  }
}

/// Chỉ các địa chỉ trong onlineUrls là có server đang chạy
class FakeSettings extends ServerSettings {
  List<String> onlineUrls;

  FakeSettings(super.prefs, {required super.onChanged, required super.finder, required this.onlineUrls});

  @override
  Future<String> checkServer(String url, Duration timeout) async {
    if (onlineUrls.contains(url)) return '';
    return 'Không kết nối được';
  }
}

void main() {
  String wifiUrl = 'http://192.168.1.10:3000';
  int openCount = 0;

  /// Tạo ServerSettings giả: savedUrl là địa chỉ đã lưu, onlineUrls là nơi có server
  Future<FakeSettings> create({
    String? savedUrl,
    List<String> onlineUrls = const [],
    List<String> foundUrls = const [],
  }) async {
    Map<String, Object> values = {};
    if (savedUrl != null) {
      values[ServerSettings.key] = savedUrl;
    }
    SharedPreferences.setMockInitialValues(values);
    SharedPreferences prefs = await SharedPreferences.getInstance();
    return FakeSettings(
      prefs,
      finder: FakeFinder(foundUrls),
      onlineUrls: onlineUrls,
      onChanged: () async {
        openCount++;
      },
    );
  }

  setUp(() {
    openCount = 0;
    Parameter.baseUrl = Parameter.emulatorUrl;
  });

  tearDown(() {
    Parameter.baseUrl = Parameter.emulatorUrl;
  });

  group('Hỏi server qua UDP', () {
    test('server trả lời thì ra đúng địa chỉ', () async {
      // Server giả nghe ở một cổng trống bất kỳ
      RawDatagramSocket server = await RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((event) {
        Datagram? packet = server.receive();
        if (packet == null) return;
        expect(String.fromCharCodes(packet.data), ServerFinder.question);
        server.send('QRCLASS_SERVER:3000'.codeUnits, packet.address, packet.port);
      });

      List<String> urls = await LocalFinder(server.port).search();
      server.close();
      expect(urls, ['http://127.0.0.1:3000']);
    });

    test('không ai trả lời thì danh sách trống', () async {
      // Mở rồi đóng ngay để có một cổng chắc chắn không ai nghe
      RawDatagramSocket unused = await RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0);
      int port = unused.port;
      unused.close();
      expect(await LocalFinder(port).search(), isEmpty);
    });

    test('đọc câu trả lời', () {
      expect(ServerFinder.readUrl('QRCLASS_SERVER:8080', '192.168.1.10'), 'http://192.168.1.10:8080');
      expect(ServerFinder.readUrl('MAY_IN:3000', '192.168.1.10'), isNull);
      expect(ServerFinder.readUrl('QRCLASS_SERVER:abc', '192.168.1.10'), isNull);
      expect(ServerFinder.broadcastOf('192.168.43.17'), '192.168.43.255');
    });
  });

  group('Chọn địa chỉ server', () {
    test('máy ảo: vào 10.0.2.2, không cần hỏi mạng', () async {
      FakeSettings settings = await create(onlineUrls: [Parameter.emulatorUrl]);
      expect(await settings.autoConnect(), isTrue);
      expect(Parameter.baseUrl, Parameter.emulatorUrl);
      expect((settings.finder as FakeFinder).searchCount, 0);
      expect(openCount, 1);
    });

    test('điện thoại cắm cáp: vào qua cổng USB', () async {
      FakeSettings settings = await create(savedUrl: wifiUrl, onlineUrls: [Parameter.usbUrl, wifiUrl]);
      await settings.autoConnect();
      expect(Parameter.baseUrl, Parameter.usbUrl);
    });

    test('điện thoại dùng WiFi: hỏi mạng rồi lưu lại', () async {
      FakeSettings settings = await create(onlineUrls: [wifiUrl], foundUrls: [wifiUrl]);
      expect(await settings.autoConnect(), isTrue);
      expect(Parameter.baseUrl, wifiUrl);
      expect(settings.prefs.getString(ServerSettings.key), wifiUrl);
    });

    test('laptop đổi IP: bỏ địa chỉ cũ, dùng địa chỉ mới', () async {
      String oldUrl = 'http://192.168.1.99:3000';
      FakeSettings settings = await create(savedUrl: oldUrl, onlineUrls: [wifiUrl], foundUrls: [wifiUrl]);
      Parameter.baseUrl = oldUrl;
      await settings.serverLost();
      expect(Parameter.baseUrl, wifiUrl);
      expect(openCount, 1);
    });

    test('mạng chập chờn nhưng địa chỉ vẫn đúng thì không mở lại app', () async {
      FakeSettings settings = await create(savedUrl: wifiUrl, onlineUrls: [wifiUrl]);
      Parameter.baseUrl = wifiUrl;
      await settings.serverLost();
      expect(openCount, 0);
    });
  });

  test('tài khoản đăng nhập nhanh có trong dữ liệu mẫu của server', () {
    String seed = File('server/src/db/seed.ts').readAsStringSync();
    expect(seed.contains("'$quickStudent'"), isTrue);
    expect(seed.contains("'$quickLecturer'"), isTrue);
    expect(seed.contains("SEED_PASSWORD = '$quickPassword'"), isTrue);
  });

  testWidgets('chưa thấy server thì hiện hướng dẫn, server mở lên thì tự vào', (tester) async {
    FakeSettings settings = await create();
    await tester.pumpWidget(ServerSearchApp(
      theme: ThemeController(settings.prefs),
      serverSettings: settings,
    ));
    expect(find.text('Đang kết nối với máy chủ...'), findsOneWidget);
    await tester.pump();
    await tester.pump();
    expect(find.text('Nhập địa chỉ bằng tay'), findsOneWidget);
    expect(openCount, 0);

    settings.onlineUrls = [Parameter.emulatorUrl];
    await tester.pump(Duration(seconds: 2));
    await tester.pump();
    expect(openCount, 1);
    await tester.pumpWidget(SizedBox());
  });
}
