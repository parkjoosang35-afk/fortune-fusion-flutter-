// [정통종합사주 · 도완녀 리포트 PDF] ten_god_category_counts.dart 검증.
import 'package:flutter_app/features/home/domain/manseryeok/saju_profile.dart'
    show HiddenStemDetail, HiddenStemEntry;
import 'package:flutter_app/features/premium_saju/domain/engines/ten_god_category_counts.dart';
import 'package:flutter_test/flutter_test.dart';

HiddenStemEntry _entry(List<(String, String, String)> stemsRoleTenGod) {
  return HiddenStemEntry(
    branch: '子',
    stems: [
      for (final (stemHanja, role, tenGod) in stemsRoleTenGod)
        HiddenStemDetail(
          stemHanja: stemHanja,
          stemKr: stemHanja,
          role: role,
          tenGod: tenGod,
        ),
    ],
  );
}

void main() {
  group('computeTenGodCategoryCounts', () {
    test('천간 십신만 있을 때 5대 범주로 정확히 집계된다', () {
      final counts = computeTenGodCategoryCounts(
        tenGods: {
          'year_gan': '비견',
          'month_gan': '식신',
          'hour_gan': '정재',
          'year_zhi': '편재',
          'month_zhi': '정관',
          'day_zhi': '편관',
          'hour_zhi': '정인',
        },
        hiddenStems: const {},
      );

      expect(counts.of('비겁'), 1); // 비견
      expect(counts.of('식상'), 1); // 식신
      expect(counts.of('재성'), 2); // 정재+편재
      expect(counts.of('관살'), 2); // 정관+편관
      expect(counts.of('인성'), 1); // 정인
      expect(counts.jeongjaeCount, 1);
      expect(counts.pyeonjaeCount, 1);
    });

    test('지장간까지 함께 집계된다(천간+지장간 합산)', () {
      final counts = computeTenGodCategoryCounts(
        tenGods: {
          'year_gan': '비견',
          'month_gan': '비견',
          'hour_gan': '비견',
          'year_zhi': '비견',
          'month_zhi': '비견',
          'day_zhi': '비견',
          'hour_zhi': '비견',
        },
        hiddenStems: {
          'year': _entry([('癸', '본기', '정재'), ('甲', '여기', '편재')]),
          'month': _entry([('戊', '본기', '정관')]),
        },
      );

      expect(counts.of('비겁'), 7);
      expect(counts.of('재성'), 2);
      expect(counts.of('관살'), 1);
      expect(counts.jeongjaeCount, 1);
      expect(counts.pyeonjaeCount, 1);
    });

    test('아무 입력이 없으면 모든 범주가 0이다', () {
      final counts = computeTenGodCategoryCounts(
        tenGods: const {},
        hiddenStems: const {},
      );
      for (final cat in ['비겁', '식상', '재성', '관살', '인성']) {
        expect(counts.of(cat), 0);
      }
      expect(counts.jeongjaeCount, 0);
      expect(counts.pyeonjaeCount, 0);
    });

    test('존재하지 않는 범주 키를 조회하면 0을 반환한다', () {
      final counts = computeTenGodCategoryCounts(
        tenGods: const {},
        hiddenStems: const {},
      );
      expect(counts.of('없는범주'), 0);
    });
  });
}
