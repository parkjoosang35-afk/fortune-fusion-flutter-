// [정통종합사주 · 도완녀 리포트 PDF] career_engine.dart 검증.
import 'package:flutter_app/features/premium_saju/domain/engines/career_engine.dart';
import 'package:flutter_app/features/premium_saju/domain/engines/ten_god_category_counts.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_helpers.dart';

TenGodCategoryCounts _counts({
  int bigeop = 0,
  int siksang = 0,
  int jaeseong = 0,
  int gwansal = 0,
  int inseong = 0,
}) {
  return TenGodCategoryCounts(
    counts: {
      '비겁': bigeop,
      '식상': siksang,
      '재성': jaeseong,
      '관살': gwansal,
      '인성': inseong,
    },
    jeongjaeCount: 0,
    pyeonjaeCount: 0,
  );
}

void main() {
  group('CareerEngine.analyze', () {
    test('관살이 식상+비겁보다 많으면 org(조직 중심) 경로가 선택된다', () {
      final profile = CareerEngine.analyze(
        tenGodCounts: _counts(gwansal: 4, siksang: 1, bigeop: 1),
        yongsinElement: '목',
        heesinElement: '수',
        dayBranchHanja: '寅',
        daewoon: const [],
        sewoonNext20Years: const [],
      );
      expect(profile.pathType, 'org');
      expect(profile.pathDescription, kCareerPathDescription['org']);
    });

    test('식상+비겁이 관살보다 뚜렷이 많으면 indep(독립 중심) 경로가 선택된다', () {
      final profile = CareerEngine.analyze(
        tenGodCounts: _counts(gwansal: 1, siksang: 3, bigeop: 2),
        yongsinElement: '목',
        heesinElement: '수',
        dayBranchHanja: '寅',
        daewoon: const [],
        sewoonNext20Years: const [],
      );
      expect(profile.pathType, 'indep');
    });

    test('비슷한 수준이면 mixed(혼합형) 경로로 판정된다', () {
      final profile = CareerEngine.analyze(
        tenGodCounts: _counts(gwansal: 2, siksang: 1, bigeop: 1),
        yongsinElement: '목',
        heesinElement: '수',
        dayBranchHanja: '寅',
        daewoon: const [],
        sewoonNext20Years: const [],
      );
      expect(profile.pathType, 'mixed');
    });

    test('기본/보완 업종은 용신/희신 원소 사전에서 최대 4개까지 채워진다', () {
      final profile = CareerEngine.analyze(
        tenGodCounts: _counts(),
        yongsinElement: '토',
        heesinElement: '화',
        dayBranchHanja: '寅',
        daewoon: const [],
        sewoonNext20Years: const [],
      );
      expect(profile.baseIndustries, ['부동산', '농식품', '건설', '컨설팅']);
      expect(profile.supplementIndustries, hasLength(4));
      expect(profile.baseIndustries.length, lessThanOrEqualTo(4));
    });

    test('알 수 없는 원소를 넘기면 업종 목록이 빈 리스트로 안전하게 처리된다', () {
      final profile = CareerEngine.analyze(
        tenGodCounts: _counts(),
        yongsinElement: '없는원소',
        heesinElement: '없는원소',
        dayBranchHanja: '寅',
        daewoon: const [],
        sewoonNext20Years: const [],
      );
      expect(profile.baseIndustries, isEmpty);
      expect(profile.supplementIndustries, isEmpty);
    });

    test('일지 역마(寅→申)가 세운 지지에 등장하는 해만 이동 연도로 뽑힌다', () {
      final sewoon = [
        testSewoon(year: 2025, stemHanja: '乙', branchHanja: '巳'),
        testSewoon(year: 2026, stemHanja: '丙', branchHanja: '午'),
        testSewoon(year: 2027, stemHanja: '丁', branchHanja: '申'), // 역마 적중.
      ];
      final profile = CareerEngine.analyze(
        tenGodCounts: _counts(),
        yongsinElement: '목',
        heesinElement: '수',
        dayBranchHanja: '寅', // 寅의 역마 = 申.
        daewoon: const [],
        sewoonNext20Years: sewoon,
      );
      expect(profile.moveYears, [2027]);
    });

    test('역마 지지가 세운에 하나도 없으면 이동 연도는 비어 있다', () {
      final sewoon = [
        testSewoon(year: 2025, stemHanja: '乙', branchHanja: '巳'),
        testSewoon(year: 2026, stemHanja: '丙', branchHanja: '午'),
      ];
      final profile = CareerEngine.analyze(
        tenGodCounts: _counts(),
        yongsinElement: '목',
        heesinElement: '수',
        dayBranchHanja: '寅',
        daewoon: const [],
        sewoonNext20Years: sewoon,
      );
      expect(profile.moveYears, isEmpty);
    });

    test('workStyle은 중복 없이 최대 3개까지만 반환된다', () {
      final profile = CareerEngine.analyze(
        tenGodCounts: _counts(gwansal: 5, bigeop: 4, siksang: 3, inseong: 2, jaeseong: 1),
        yongsinElement: '목',
        heesinElement: '수',
        dayBranchHanja: '寅',
        daewoon: const [],
        sewoonNext20Years: const [],
      );
      expect(profile.workStyle.length, lessThanOrEqualTo(3));
      expect(profile.workStyle.toSet().length, profile.workStyle.length);
    });
  });
}
