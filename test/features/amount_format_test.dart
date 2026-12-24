import 'package:flutter_test/flutter_test.dart';

import 'package:arta_app/features/wallet/amount_format.dart';

void main() {
  group('amount_format', () {
    test('artToBase whole', () {
      expect(artToBase('10'), BigInt.from(10000000));
      expect(artToBase('0'), BigInt.zero);
    });

    test('artToBase with decimals', () {
      expect(artToBase('1.5'), BigInt.from(1500000));
      expect(artToBase('0.000001'), BigInt.from(1));
      expect(artToBase('9.123456'), BigInt.from(9123456));
    });

    test('artToBase pads and truncates to 6 decimals', () {
      expect(artToBase('1.2'), BigInt.from(1200000));
      expect(artToBase('3.1415926535'), BigInt.from(3141592));
    });

    test('baseToArt round-trips', () {
      expect(baseToArt(BigInt.from(10000000)), '10');
      expect(baseToArt(BigInt.from(1500000)), '1.5');
      expect(baseToArt(BigInt.from(1)), '0.000001');
      expect(baseToArt(artToBase('7.25')), '7.25');
    });

    test('fee buffer example: 10 ART minus 0.05', () {
      final max = BigInt.from(10000000) - BigInt.from(50000);
      expect(baseToArt(max), '9.95');
    });
  });
}
