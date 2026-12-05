/// [사주엔진 통일 — 3단계] 월운(月運) 순수계산 엔진.
///
/// [출생 무관성 — 실측 검증 완료] `lunar` 패키지 `LiuYue.getGanZhi()`는
/// "세운의 연간(年干)만으로" 오호둔법을 적용하는 순수 공식이다
/// (`LiuYue.dart` 18~34행: 甲己년→丙寅부터, 乙庚년→戊寅부터, 丙辛년→庚寅부터,
/// 丁壬년→壬寅부터, 戊癸년→甲寅부터 — `offset` 계산 후
/// `GAN[(index+offset)%10+1]` / `ZHI[(index+2)%12+1]`). 지지는 연간과
/// 완전히 무관하게 index 0부터 寅卯辰巳午未申酉戌亥子丑 순으로 고정
/// 순환한다. 21개 테스트케이스로 "기존 WolwoonEngine(EightChar/DaYun/
/// LiuNian 체인 경유)" 12개월 전체 결과와 "연간지만으로 직접 계산"한
/// 결과가 100% 일치함을 직접 실행하여 확인했다(검증 스크립트는 작업
/// 후 삭제).
///
/// 절기 이름 매핑([_liuYueJieQiOrder])은 기존 `WolwoonEngine`과 동일한
/// 근거(寅월=입춘 ... 丑월=소한, 명리학 보편 고정 정의)를 그대로
/// 재사용한다.
library;

import 'package:lunar/lunar.dart' show LunarUtil;

import '../saju_engine.dart' show getTenGod;
import 'luck_pillar_factory.dart' show buildLuckPillar;
import 'pure_sewoon_engine.dart';
import 'saju_profile.dart';

/// [WolwoonEngine]의 `_liuYueJieQiOrder`와 동일(寅월=입춘 ~ 丑월=소한).
const List<String> _liuYueJieQiOrder = [
  '입춘', '경칩', '청명', '입하', '망종', '소서',
  '입추', '백로', '한로', '입동', '대설', '소한',
];

/// [LiuYue.getGanZhi()] 오호둔법 오프셋 — 연간 한자 → 월간 오프셋.
const Map<String, int> _wolgeonOffsetByYearGan = {
  '甲': 2, '己': 2,
  '乙': 4, '庚': 4,
  '丙': 6, '辛': 6,
  '丁': 8, '壬': 8,
  '戊': 0, '癸': 0,
};

class PureWolwoonEngine {
  PureWolwoonEngine._();

  /// 주어진 [year](세운 연도) 1건에 대한 12개월 월운 전체를 계산한다.
  /// [month] 필드는 전통 월건 순서(1=寅월/입춘 ~ 12=丑월/소한)를 의미하며
  /// 기존 `WolwoonEngine.analyzeYear()`와 동일하다. [EightChar]/성별이
  /// 전혀 필요 없다 — 일간 한자([dayStemHanja])만 있으면 된다.
  static List<WolwoonEntry> analyzeYear({
    required String dayStemHanja,
    required int year,
  }) {
    final yearGanZhi = PureSewoonEngine.analyzeYears(
      dayStemHanja: dayStemHanja,
      fromYear: year,
      toYear: year,
    ).first;
    final yearGanHanja = yearGanZhi.pillar.stemHanja;
    final offset = _wolgeonOffsetByYearGan[yearGanHanja] ?? 0;

    final entries = <WolwoonEntry>[];
    for (var index = 0; index < 12; index++) {
      final stemHanja = LunarUtil.GAN[(index + offset) % 10 + 1];
      final branchHanja =
          LunarUtil.ZHI[(index + LunarUtil.BASE_MONTH_ZHI_INDEX) % 12 + 1];
      entries.add(
        WolwoonEntry(
          year: year,
          month: index + 1,
          pillar: buildLuckPillar(stemHanja, branchHanja),
          tenGodStem: getTenGod(dayStemHanja, stemHanja),
          tenGodBranch: getTenGod(dayStemHanja, branchHanja),
          jieQiName: _liuYueJieQiOrder[index],
        ),
      );
    }
    return entries;
  }
}
