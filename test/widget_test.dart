import 'package:flutter_test/flutter_test.dart';
import 'package:qrclass/data/models/qr_token.dart';

void main() {
  group('QrTokenService', () {
    final now = DateTime.fromMillisecondsSinceEpoch(1700000030000);

    test('mã vừa tạo thì hợp lệ', () {
      final token = QrTokenService.issue('MOB301-20261207-0700', now);
      expect(QrTokenService.validate(token, 'MOB301-20261207-0700', now), QrCheck.valid);
    });

    test('mã của buổi khác thì không hợp lệ', () {
      final token = QrTokenService.issue('MOB301-20261207-0700', now);
      expect(QrTokenService.validate(token, 'NET302-20261208-0930', now), QrCheck.invalid);
    });

    test('mã quá cũ thì hết hạn', () {
      final token = QrTokenService.issue('MOB301-20261207-0700', now);
      final later = now.add(const Duration(minutes: 3));
      expect(QrTokenService.validate(token, 'MOB301-20261207-0700', later), QrCheck.expired);
    });

    test('chữ ký sai thì không hợp lệ', () {
      expect(
        QrTokenService.validate('QRC1|A|1|deadbeefdead', 'A', now),
        QrCheck.invalid,
      );
    });
  });
}
