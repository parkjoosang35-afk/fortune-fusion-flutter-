/// [정통사주 80종 전용 신규 엔진] 십이운성(十二運星) 엔진 — PHASE 2 §10.
///
/// 37번 지시 §10 "장생/목욕/관대/건록/제왕/쇠/병/사/묘/절/태/양 12개를
/// 일간 기준으로 각 지지에 계산"에 대응한다.
///
/// [계산 로직 재사용] `lunar` 패키지의 `EightChar`가 이미 십이운성
/// (長生·沐浴·冠带·临官·帝旺·衰·病·死·墓·绝·胎·养, `CHANG_SHENG` 상수 +
/// `getDiShi()`)을 정확히 구현하고 있다(§10 조사 결과, `EightChar.dart`
/// 25~119라인). 이 파일은 그 결과를 한글 라벨로 변환해 [TwelveStagesProfile]
/// 형태로 정리하는 역할만 한다 — 계산 알고리즘 재구현 없음.
library;

import 'package:lunar/lunar.dart';

import 'saju_profile.dart';

/// `EightChar.CHANG_SHENG`(중국어 한자)과 정통사주 한글 명칭 매핑.
const Map<String, String> _changShengToKr = {
  '长生': '장생',
  '沐浴': '목욕',
  '冠带': '관대',
  '临官': '건록',
  '帝旺': '제왕',
  '衰': '쇠',
  '病': '병',
  '死': '사',
  '墓': '묘',
  '绝': '절',
  '胎': '태',
  '养': '양',
};

class TwelveStagesEngine {
  TwelveStagesEngine._();

  /// [eightChar]는 [ManseryeokCoreEngine.calculatePillars]가 반환한
  /// [ManseryeokCoreResult.eightChar]를 그대로 전달받는다(일간 기준
  /// 계산이므로 setSect() 등 자시 정책이 이미 반영된 인스턴스를 그대로
  /// 사용해야 회귀가 없다).
  static TwelveStagesProfile analyze(EightChar eightChar) {
    String label(String hanja) => _changShengToKr[hanja] ?? hanja;

    return TwelveStagesProfile(
      year: label(eightChar.getYearDiShi()),
      month: label(eightChar.getMonthDiShi()),
      day: label(eightChar.getDayDiShi()),
      hour: label(eightChar.getTimeDiShi()),
    );
  }

  /// [사주엔진 통일 — 3단계] "4주 간지(Pillar 4개)만" 입력받아 동일한
  /// 결과를 내는 순수함수 오버로드. Python saju_engine이 공급하는 4주
  /// 간지에는 `lunar` 패키지의 [EightChar] 인스턴스가 없으므로(진태양시
  /// 보정이 반영된 간지 문자열만 옴), [EightChar.getDiShi]가 실제로
  /// 사용하는 두 입력값 — "일간 한자 1글자"와 "지지 index"만 추출해
  /// 동일한 계산(`EightChar.dart` 109~119행, `CHANG_SHENG_OFFSET` 기반
  /// 순행/역행 오프셋)을 그대로 재현한다. 알고리즘 자체는 한 글자도
  /// 바꾸지 않았다 — 입력 공급 경로만 EightChar 인스턴스에서 Pillar
  /// 문자열로 바뀐 것뿐이다.
  static TwelveStagesProfile analyzeFromPillars({
    required Pillar yearPillar,
    required Pillar monthPillar,
    required Pillar dayPillar,
    required Pillar hourPillar,
  }) {
    final dayStemHanja = dayPillar.stemHanja;
    String label(String hanja) => _changShengToKr[hanja] ?? hanja;

    return TwelveStagesProfile(
      year: label(_diShi(dayStemHanja, yearPillar.branchHanja)),
      month: label(_diShi(dayStemHanja, monthPillar.branchHanja)),
      day: label(_diShi(dayStemHanja, dayPillar.branchHanja)),
      hour: label(_diShi(dayStemHanja, hourPillar.branchHanja)),
    );
  }

  /// [EightChar.getDiShi] 재현. `LunarUtil.GAN`/`LunarUtil.ZHI`는 인덱스
  /// 0이 빈 문자열인 1-베이스 배열이므로(`GAN[0]==''`, `GAN[1]=='甲'`),
  /// 0-베이스 간지 인덱스로 환산하려면 `indexOf(hanja) - 1`을 쓴다(원본
  /// `EightChar.getDayGanIndex()`/`_lunar.getYearZhiIndexExact()` 등이
  /// 반환하는 값과 동일한 기준).
  static String _diShi(String dayStemHanja, String branchHanja) {
    final offset = EightChar.CHANG_SHENG_OFFSET[dayStemHanja];
    if (offset == null) {
      throw ArgumentError('알 수 없는 일간 한자: $dayStemHanja');
    }
    final zhiIndex = LunarUtil.ZHI.indexOf(branchHanja) - 1;
    final dayGanIndex = LunarUtil.GAN.indexOf(dayStemHanja) - 1;
    if (zhiIndex < 0 || dayGanIndex < 0) {
      throw ArgumentError(
        '알 수 없는 지지/천간 한자: branch=$branchHanja, stem=$dayStemHanja',
      );
    }
    int index = offset + (dayGanIndex % 2 == 0 ? zhiIndex : -zhiIndex);
    if (index >= 12) {
      index -= 12;
    }
    if (index < 0) {
      index += 12;
    }
    return EightChar.CHANG_SHENG[index];
  }
}
