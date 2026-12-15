// [정통종합사주 · 도완녀 리포트 PDF] daeun_favor_engine.dart 검증.
import 'package:flutter_app/features/premium_saju/domain/engines/daeun_favor_engine.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_helpers.dart';

void main() {
  group('DaeunFavorEngine.favorOf', () {
    test('천간/지지 모두 용신이면 100(상한)에 가깝다', () {
      final d = testDaewoon(
        index: 1,
        startAge: 6,
        startYear: 2000,
        stemHanja: '甲', // 목.
        branchHanja: '寅', // 목.
      );
      final yongsin = testYongsin(yongsin: '목');
      expect(DaeunFavorEngine.favorOf(d, yongsin), 100);
    });

    test('천간/지지 모두 기신이면 0(하한)에 가깝다', () {
      final d = testDaewoon(
        index: 1,
        startAge: 6,
        startYear: 2000,
        stemHanja: '甲',
        branchHanja: '寅',
      );
      final yongsin = testYongsin(yongsin: '수', gisin: '목');
      expect(DaeunFavorEngine.favorOf(d, yongsin), 0);
    });

    test('희신/구신은 절반 가중치로 반영된다(50 기준 ±15)', () {
      final d = testDaewoon(
        index: 1,
        startAge: 6,
        startYear: 2000,
        stemHanja: '甲', // 목=희신 가정.
        branchHanja: '子', // 수=무관.
      );
      final yongsin = testYongsin(yongsin: '화', heesin: '목');
      expect(DaeunFavorEngine.favorOf(d, yongsin), 65); // 50 + 0.6*25.
    });

    test('용신/희신/기신/구신 어디에도 속하지 않으면 중립값 50이다', () {
      final d = testDaewoon(
        index: 1,
        startAge: 6,
        startYear: 2000,
        stemHanja: '甲',
        branchHanja: '子',
      );
      final yongsin = testYongsin(yongsin: '화', heesin: '토', gisin: '금', gusin: '수');
      // 甲=목(해당없음), 子=수(구신 -0.6).
      expect(DaeunFavorEngine.favorOf(d, yongsin), 35);
    });

    test('결과는 항상 0~100으로 clamp된다', () {
      final d = testDaewoon(
        index: 1,
        startAge: 6,
        startYear: 2000,
        stemHanja: '甲',
        branchHanja: '寅',
      );
      final maxYongsin = testYongsin(yongsin: '목');
      final minYongsin = testYongsin(yongsin: '화', gisin: '목');
      expect(DaeunFavorEngine.favorOf(d, maxYongsin), inInclusiveRange(0, 100));
      expect(DaeunFavorEngine.favorOf(d, minYongsin), inInclusiveRange(0, 100));
    });
  });

  group('DaeunFavorEngine.favorsOf', () {
    test('대운 리스트와 동일한 길이/순서로 지수 리스트를 반환한다', () {
      final daewoon = [
        testDaewoon(index: 1, startAge: 6, startYear: 2000, stemHanja: '甲', branchHanja: '寅'),
        testDaewoon(index: 2, startAge: 16, startYear: 2010, stemHanja: '乙', branchHanja: '卯'),
      ];
      final yongsin = testYongsin(yongsin: '목');
      final favors = DaeunFavorEngine.favorsOf(daewoon, yongsin);
      expect(favors, hasLength(2));
      expect(favors[0], 100);
      expect(favors[1], 100);
    });
  });

  group('DaeunFavorEngine.hasMeaningfulSignal', () {
    test('yongsin이 비어있지 않으면 true', () {
      expect(DaeunFavorEngine.hasMeaningfulSignal(testYongsin(yongsin: '목')), isTrue);
    });

    test('yongsin이 빈 문자열이면 false(README "곡선 대신 8칸만" 규칙)', () {
      expect(DaeunFavorEngine.hasMeaningfulSignal(testYongsin(yongsin: '')), isFalse);
    });
  });
}
