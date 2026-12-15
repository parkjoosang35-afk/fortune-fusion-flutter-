import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/features/premium_saju/domain/engines/daymaster_dictionary.dart';

void main() {
  group('kDayStemKeywords', () {
    const stems = ['甲', '乙', '丙', '丁', '戊', '己', '庚', '辛', '壬', '癸'];

    test('모든 10개 일간이 존재한다', () {
      expect(kDayStemKeywords.keys.toSet(), stems.toSet());
    });

    test('각 일간마다 키워드가 정확히 3개이고 비어있지 않다', () {
      for (final stem in stems) {
        final keywords = kDayStemKeywords[stem]!;
        expect(keywords.length, 3, reason: '$stem keywords length');
        for (final k in keywords) {
          expect(k.trim(), isNotEmpty);
        }
      }
    });
  });
}
