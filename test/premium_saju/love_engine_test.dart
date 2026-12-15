// [정통종합사주 · 도완녀 리포트 PDF] love_engine.dart 검증.
import 'package:flutter_app/features/premium_saju/domain/engines/love_engine.dart';
import 'package:flutter_app/features/premium_saju/domain/engines/ten_god_category_counts.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_helpers.dart';

TenGodCategoryCounts _counts({int gwansal = 0}) {
  return TenGodCategoryCounts(
    counts: {'비겁': 0, '식상': 0, '재성': 0, '관살': gwansal, '인성': 0},
    jeongjaeCount: 0,
    pyeonjaeCount: 0,
  );
}

void main() {
  group('LoveEngine.analyze — highlightYears(도화살=년살)', () {
    test('일지 子 기준 년살(도화)은 酉 — 세운 지지가 酉인 해만 뽑힌다', () {
      final sewoon = [
        testSewoon(year: 2025, stemHanja: '乙', branchHanja: '巳'),
        testSewoon(year: 2026, stemHanja: '丙', branchHanja: '午'),
        testSewoon(year: 2027, stemHanja: '丁', branchHanja: '酉'), // 적중.
      ];
      final profile = LoveEngine.analyze(
        dayBranchHanja: '子',
        sewoonNext20Years: sewoon,
        tenGodCounts: _counts(),
      );
      expect(profile.highlightYears, [2027]);
    });

    test('일지 寅 기준 년살(도화)은 卯 — 세운 지지가 卯인 해만 뽑힌다', () {
      final sewoon = [
        testSewoon(year: 2030, stemHanja: '乙', branchHanja: '卯'), // 적중.
        testSewoon(year: 2031, stemHanja: '丙', branchHanja: '辰'),
      ];
      final profile = LoveEngine.analyze(
        dayBranchHanja: '寅',
        sewoonNext20Years: sewoon,
        tenGodCounts: _counts(),
      );
      expect(profile.highlightYears, [2030]);
    });

    test('일치하는 해가 없으면 highlightYears는 빈 리스트다', () {
      final sewoon = [testSewoon(year: 2025, stemHanja: '乙', branchHanja: '巳')];
      final profile = LoveEngine.analyze(
        dayBranchHanja: '子',
        sewoonNext20Years: sewoon,
        tenGodCounts: _counts(),
      );
      expect(profile.highlightYears, isEmpty);
    });

    test('highlightYears는 최대 6개로 제한된다', () {
      final sewoon = [
        for (var i = 0; i < 12; i++)
          testSewoon(year: 2020 + i * 12, stemHanja: '丁', branchHanja: '酉'),
      ];
      final profile = LoveEngine.analyze(
        dayBranchHanja: '子',
        sewoonNext20Years: sewoon,
        tenGodCounts: _counts(),
      );
      expect(profile.highlightYears.length, lessThanOrEqualTo(6));
    });
  });

  group('LoveEngine.analyze — spouse 카드(관살 개수 기준)', () {
    test('관살 2개 이상이면 "서로를 이끄는 관계" 카드가 나온다', () {
      final profile = LoveEngine.analyze(
        dayBranchHanja: '子',
        sewoonNext20Years: const [],
        tenGodCounts: _counts(gwansal: 2),
      );
      expect(profile.spouse.title, '서로를 이끄는 관계');
    });

    test('관살 1개면 "안정적인 관계" 카드가 나온다', () {
      final profile = LoveEngine.analyze(
        dayBranchHanja: '子',
        sewoonNext20Years: const [],
        tenGodCounts: _counts(gwansal: 1),
      );
      expect(profile.spouse.title, '안정적인 관계');
    });

    test('관살 0개면 "자유로운 관계" 카드가 나온다', () {
      final profile = LoveEngine.analyze(
        dayBranchHanja: '子',
        sewoonNext20Years: const [],
        tenGodCounts: _counts(gwansal: 0),
      );
      expect(profile.spouse.title, '자유로운 관계');
    });
  });
}
