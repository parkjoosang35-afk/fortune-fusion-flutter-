import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/features/premium_saju/domain/engines/seun_this_year_engine.dart';

import 'test_helpers.dart';

void main() {
  group('SeunThisYearEngine.analyze', () {
    test('관살 십신이면 work 카드가 책임 관련 카드로 채워진다', () {
      final sewoon = testSewoon(
        year: 2026,
        stemHanja: '甲',
        branchHanja: '子',
        tenGodStem: '편관',
        tenGodBranch: '',
      );
      final result = SeunThisYearEngine.analyze(thisYearSewoon: sewoon);
      expect(result.work.title, '책임이 커지는 해');
      expect(result.year, 2026);
    });

    test('재성 십신이면 money 카드가 재물 관련 카드로 채워진다', () {
      final sewoon = testSewoon(
        year: 2027,
        stemHanja: '甲',
        branchHanja: '子',
        tenGodStem: '정재',
        tenGodBranch: '',
      );
      final result = SeunThisYearEngine.analyze(thisYearSewoon: sewoon);
      expect(result.money.title, '재물이 움직이는 해');
    });

    test('식상 십신이면 work 카드가 표현 관련 카드로 채워진다', () {
      final sewoon = testSewoon(
        year: 2028,
        stemHanja: '甲',
        branchHanja: '子',
        tenGodStem: '',
        tenGodBranch: '식신',
      );
      final result = SeunThisYearEngine.analyze(thisYearSewoon: sewoon);
      expect(result.work.title, '표현이 늘어나는 해');
    });

    test('비겁 십신이면 mind 카드가 관계 관련 카드로 채워진다', () {
      final sewoon = testSewoon(
        year: 2029,
        stemHanja: '甲',
        branchHanja: '子',
        tenGodStem: '비견',
        tenGodBranch: '',
      );
      final result = SeunThisYearEngine.analyze(thisYearSewoon: sewoon);
      expect(result.mind.title, '관계가 활발한 해');
    });

    test('인성 십신이면 mind 카드가 배움 관련 카드로 채워진다', () {
      final sewoon = testSewoon(
        year: 2030,
        stemHanja: '甲',
        branchHanja: '子',
        tenGodStem: '',
        tenGodBranch: '정인',
      );
      final result = SeunThisYearEngine.analyze(thisYearSewoon: sewoon);
      expect(result.mind.title, '배움이 깊어지는 해');
    });

    test('매칭되는 범주가 없으면 3칸 모두 중립 카드로 채워진다', () {
      final sewoon = testSewoon(
        year: 2031,
        stemHanja: '甲',
        branchHanja: '子',
        tenGodStem: '',
        tenGodBranch: '',
      );
      final result = SeunThisYearEngine.analyze(thisYearSewoon: sewoon);
      expect(result.mind.title, '평온한 마음');
      expect(result.work.title, '꾸준한 흐름');
      expect(result.money.title, '안정적인 흐름');
    });

    test('ganjiKo는 세운 Pillar.kr 값을 그대로 담는다', () {
      final sewoon = testSewoon(year: 2026, stemHanja: '甲', branchHanja: '子');
      final result = SeunThisYearEngine.analyze(thisYearSewoon: sewoon);
      expect(result.ganjiKo, '갑자');
    });
  });
}
