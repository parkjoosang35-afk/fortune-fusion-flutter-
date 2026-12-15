// [정통종합사주 · 도완녀 리포트 PDF] wealth_engine.dart 검증.
import 'package:flutter_app/features/premium_saju/domain/engines/ten_god_category_counts.dart';
import 'package:flutter_app/features/premium_saju/domain/engines/wealth_engine.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_helpers.dart';

TenGodCategoryCounts _counts({
  int bigeop = 0,
  int siksang = 0,
  int jaeseong = 0,
  int gwansal = 0,
  int inseong = 0,
  int jeongjae = 0,
  int pyeonjae = 0,
}) {
  return TenGodCategoryCounts(
    counts: {
      '비겁': bigeop,
      '식상': siksang,
      '재성': jaeseong,
      '관살': gwansal,
      '인성': inseong,
    },
    jeongjaeCount: jeongjae,
    pyeonjaeCount: pyeonjae,
  );
}

void main() {
  group('WealthEngine.analyze', () {
    test('편재가 정재보다 많고 신강이면 공격형 쪽으로 기운다', () {
      final profile = WealthEngine.analyze(
        tenGodCounts: _counts(jaeseong: 3, jeongjae: 1, pyeonjae: 2),
        strength: testStrength(verdict: '신강', score: 0.8),
        daewoon: const [],
        asOfYear: 2025,
      );
      expect(profile.investAggressiveness, greaterThan(50));
      expect(profile.pyeonjaeCount, 2);
      expect(profile.jeongjaeCount, 1);
    });

    test('정재가 편재보다 많고 신약이면 방어형 쪽으로 기운다', () {
      final profile = WealthEngine.analyze(
        tenGodCounts: _counts(jaeseong: 3, jeongjae: 2, pyeonjae: 1),
        strength: testStrength(verdict: '신약', score: 0.2),
        daewoon: const [],
        asOfYear: 2025,
      );
      expect(profile.investAggressiveness, lessThan(50));
      expect(profile.savingType, '저축 · 근로형');
    });

    test('재성 3개 이상 + 신약이면 재다신약 구조로 판정된다', () {
      final profile = WealthEngine.analyze(
        tenGodCounts: _counts(jaeseong: 4, jeongjae: 2, pyeonjae: 2),
        strength: testStrength(verdict: '신약', score: 0.3),
        daewoon: const [],
        asOfYear: 2025,
      );
      expect(profile.structure, '재다신약');
      expect(profile.cautions, contains('투자는 신중하게'));
    });

    test('재성 3개 이상 + 신강이면 재다신강 구조로 판정된다', () {
      final profile = WealthEngine.analyze(
        tenGodCounts: _counts(jaeseong: 4, jeongjae: 2, pyeonjae: 2),
        strength: testStrength(verdict: '신강', score: 0.8),
        daewoon: const [],
        asOfYear: 2025,
      );
      expect(profile.structure, '재다신강');
    });

    test('비겁 3개 이상이면 동업/보증 주의 배지와 배우자 협업 팁이 붙는다', () {
      final profile = WealthEngine.analyze(
        tenGodCounts: _counts(bigeop: 3, jaeseong: 1, jeongjae: 1),
        strength: testStrength(verdict: '중화', score: 0.5),
        daewoon: const [],
        asOfYear: 2025,
      );
      expect(profile.cautions, containsAll(['동업은 신중하게', '보증은 신중하게']));
      expect(profile.tips, contains('재물 관리는 배우자와 함께'));
    });

    test('재성+토 대운이 현재 이후에 있으면 부동산 연표가 채워진다', () {
      final daewoon = [
        testDaewoon(
          index: 1,
          startAge: 36,
          startYear: 2030,
          stemHanja: '戊',
          branchHanja: '辰',
          tenGodStem: '정재',
          tenGodBranch: '편재',
        ),
      ];
      final profile = WealthEngine.analyze(
        tenGodCounts: _counts(jaeseong: 2, jeongjae: 1, pyeonjae: 1),
        strength: testStrength(verdict: '중화', score: 0.5),
        daewoon: daewoon,
        asOfYear: 2025,
      );
      expect(profile.realestateYears, containsAll([2037, 2038]));
    });

    test('재성+토 대운이 과거(현재 이전)면 부동산 연표에 포함되지 않는다', () {
      final daewoon = [
        testDaewoon(
          index: 1,
          startAge: 6,
          startYear: 1995,
          stemHanja: '戊',
          branchHanja: '辰',
          tenGodStem: '정재',
          tenGodBranch: '편재',
        ),
      ];
      final profile = WealthEngine.analyze(
        tenGodCounts: _counts(jaeseong: 2, jeongjae: 1, pyeonjae: 1),
        strength: testStrength(verdict: '중화', score: 0.5),
        daewoon: daewoon,
        asOfYear: 2025,
      );
      expect(profile.realestateYears, isEmpty);
    });

    test('재성 대운이지만 토 오행이 없으면 부동산 연표에 포함되지 않는다', () {
      final daewoon = [
        testDaewoon(
          index: 1,
          startAge: 36,
          startYear: 2030,
          stemHanja: '壬',
          branchHanja: '子',
          tenGodStem: '정재',
          tenGodBranch: '편재',
        ),
      ];
      final profile = WealthEngine.analyze(
        tenGodCounts: _counts(jaeseong: 2, jeongjae: 1, pyeonjae: 1),
        strength: testStrength(verdict: '중화', score: 0.5),
        daewoon: daewoon,
        asOfYear: 2025,
      );
      expect(profile.realestateYears, isEmpty);
    });

    test('investAggressiveness는 항상 0~100 범위로 clamp된다', () {
      final high = WealthEngine.analyze(
        tenGodCounts: _counts(jaeseong: 10, pyeonjae: 10),
        strength: testStrength(verdict: '신강', score: 1.0),
        daewoon: const [],
        asOfYear: 2025,
      );
      expect(high.investAggressiveness, lessThanOrEqualTo(100));

      final low = WealthEngine.analyze(
        tenGodCounts: _counts(jaeseong: 10, jeongjae: 10),
        strength: testStrength(verdict: '신약', score: 0.0),
        daewoon: const [],
        asOfYear: 2025,
      );
      expect(low.investAggressiveness, greaterThanOrEqualTo(0));
    });
  });
}
