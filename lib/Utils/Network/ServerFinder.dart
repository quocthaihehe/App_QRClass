import 'dart:io';

import '../Parameter.dart';

/// Tìm server trong mạng WiFi mà không cần biết trước địa chỉ IP
///
/// App gửi một câu hỏi tới mọi máy chung mạng bằng UDP
/// Chỉ laptop đang chạy server QRClass mới trả lời, xem server/src/discovery/discovery.ts
class ServerFinder {
  // Hai câu này phải giống hệt bên server
  static const String question = 'QRCLASS_FIND';
  static const String answer = 'QRCLASS_SERVER';

  // Hỏi 4 lần vì gói UDP có thể bị rơi, mỗi lần chờ nửa giây
  static const int maxTries = 4;
  static const Duration waitTime = Duration(milliseconds: 500);

  /// Cổng UDP mà server đang nghe
  int port;

  ServerFinder({this.port = Parameter.findPort});

  /// Trả danh sách địa chỉ server tìm thấy, không có thì danh sách trống
  Future<List<String>> search() async {
    List<String> urls = [];
    RawDatagramSocket? socket;
    try {
      // Mở một cổng UDP bất kỳ còn trống trên điện thoại
      socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      // Android bắt buộc bật quyền này mới được gửi cho cả mạng
      socket.broadcastEnabled = true;
      // Có gói tin tới thì đọc ngay, Windows chỉ nhận được khi đang lắng nghe như thế này
      socket.listen((event) => readAnswers(socket!, urls), onError: (error) {
        // Một mạng không gửi được thì bỏ qua, vẫn chờ trả lời từ mạng còn lại
      });
      List<InternetAddress> targets = await getTargets();

      for (int i = 0; i < maxTries && urls.isEmpty; i++) {
        sendQuestion(socket, targets);
        await Future.delayed(waitTime);
      }
    } on SocketException {
      // Máy đang tắt mạng thì coi như không tìm thấy, màn dò sẽ thử lại sau
      urls.clear();
    }
    socket?.close();
    return urls;
  }

  /// Các địa chỉ nhận câu hỏi
  Future<List<InternetAddress>> getTargets() async {
    // 255.255.255.255 nghĩa là gửi cho mọi máy trong mạng đang dùng
    List<InternetAddress> targets = [InternetAddress('255.255.255.255')];

    // Khi laptop bắt WiFi do chính điện thoại phát thì phải gửi riêng cho từng mạng
    List<NetworkInterface> networks = await NetworkInterface.list(type: InternetAddressType.IPv4);
    for (NetworkInterface network in networks) {
      for (InternetAddress address in network.addresses) {
        targets.add(InternetAddress(broadcastOf(address.address)));
      }
    }
    return targets;
  }

  /// Đổi số cuối thành 255: 192.168.1.23 thành 192.168.1.255
  static String broadcastOf(String ip) {
    List<String> parts = ip.split('.');
    return '${parts[0]}.${parts[1]}.${parts[2]}.255';
  }

  void sendQuestion(RawDatagramSocket socket, List<InternetAddress> targets) {
    for (InternetAddress target in targets) {
      try {
        socket.send(question.codeUnits, target, port);
      } on SocketException {
        // Một mạng không cho gửi thì bỏ qua, vẫn gửi tiếp cho mạng còn lại
        continue;
      }
    }
  }

  /// Đọc hết các câu trả lời đã nhận được rồi thêm vào urls
  void readAnswers(RawDatagramSocket socket, List<String> urls) {
    Datagram? packet = socket.receive();
    while (packet != null) {
      String? url = readUrl(String.fromCharCodes(packet.data), packet.address.address);
      if (url != null && !urls.contains(url)) {
        urls.add(url);
      }
      packet = socket.receive();
    }
  }

  /// QRCLASS_SERVER:3000 gửi từ 192.168.1.10 thành http://192.168.1.10:3000
  static String? readUrl(String text, String ip) {
    List<String> parts = text.split(':');
    if (parts.length != 2 || parts[0] != answer) return null;
    int? port = int.tryParse(parts[1]);
    if (port == null) return null;
    return 'http://$ip:$port';
  }
}
