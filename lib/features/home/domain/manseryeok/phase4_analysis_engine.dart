/// [정통사주 80종 전용 신규 엔진] PHASE 4 대운/세운/월운 오케스트레이터.
///
/// 37번 지시 §14~§16에 대응한다. PHASE 3까지 완료된 [SajuProfile]
/// (strength/yongsin이 채워진 상태)을 입력받아, [DaewoonEngine]/
/// [SewoonEngine]/[WolwoonEngine]을 순서대로 호출하고 결과를
/// [SajuProfile.copyWith]로 채워 반환한다.
///
/// [필수 선행 조건] [core]는 반드시 이 [baseProfile]과 같은 계산에서
/// 나온 [ManseryeokCoreResult](대운/세운/월운 계산에 필요한 `eightChar`
/// 보유)여야 한다 — [ManseryeokCoreEngine.buildProfileWithCore] 한 번의
/// 호출에서 나온 짝을 그대로 전달해야 재계산 없이 일관된 결과가 나온다.
///
/// [세운/월운 계산 범위] 세운/월운은 이론상 무한한 연도에 대해 계산할 수
/// 있으므로(대운처럼 "9개 고정"이 불가능), 이 오케스트레이터는 다음
/// 기본 정책을 취한다.
/// - 대운: 기존 `saju_engine.dart`와 동일하게 9라운드(90년) 계산.
/// - 세운: [referenceDate]가 속한 대운 구간(10년) 전체를 계산 — 80종
///   콘텐츠가 "현재 대운 동안의 연도별 흐름"을 조회할 수 있도록 한다.
/// - 월운: [referenceDate]가 속한 연도 1개년의 12개월을 계산 — 80종
///   콘텐츠가 "올해의 월별 흐름"을 조회할 수 있도록 한다.
/// 더 넓은 범위가 필요하면 [SewoonEngine.analyzeYears]/
/// [WolwoonEngine.analyzeYear]를 직접 호출해 원하는 연도 범위를 조회할
/// 수 있다(이 오케스트레이터는 SajuProfile에 담을 "기본값"만 정의).
library;

import 'daewoon_engine.dart' show DaewoonEngine;
import 'manseryeok_core_engine.dart' show ManseryeokCoreResult;
import 'pure_sewoon_engine.dart' show PureSewoonEngine;
import 'pure_wolwoon_engine.dart' show PureWolwoonEngine;
import 'python_luck_pillar_mapper.dart'
    show RawPythonLuckPillar, mapPythonLuckPillarsToDaewoon;
import 'saju_profile.dart';
import 'sewoon_engine.dart' show SewoonEngine;
import 'wolwoon_engine.dart' show WolwoonEngine;

class Phase4AnalysisEngine {
  Phase4AnalysisEngine._();

  static SajuProfile analyze({
    required SajuProfile baseProfile,
    required ManseryeokCoreResult core,
    DateTime? referenceDate,
    int daewoonCount = 9,
  }) {
    if (baseProfile.strength == null || baseProfile.yongsin == null) {
      throw StateError(
        'Phase4AnalysisEngine.analyze()는 PHASE 3 결과'
        '(strength/yongsin)가 이미 채워진 SajuProfile을 요구합니다 — '
        '먼저 Phase3AnalysisEngine.analyze()를 호출하세요.',
      );
    }

    final ref = referenceDate ?? DateTime.now();
    final gender = baseProfile.birthInfo.gender;
    final dayStemHanja = baseProfile.dayStemHanja;
    final precision = baseProfile.daewoonStartPrecision;

    final daewoon = DaewoonEngine.analyze(
      eightChar: core.eightChar,
      dayStemHanja: dayStemHanja,
      gender: gender,
      precision: precision,
      count: daewoonCount,
    );

    if (daewoon.isEmpty) {
      throw StateError(
        'Phase4AnalysisEngine.analyze(): daewoonCount=$daewoonCount로는 '
        '대운을 1개도 계산할 수 없습니다(count는 1 이상이어야 함).',
      );
    }

    // [referenceDate]가 속한 대운 구간(10년)을 찾는다 — 없으면(예: 아직
    // 첫 대운 시작 전인 소운기 구간이거나, 마지막 대운 이후) 가장 가까운
    // 대운 구간(이전 대운이 없으면 첫 대운, 이후 대운이 없으면 마지막
    // 대운)으로 대체한다.
    DaewoonEntry currentDaewoon = daewoon.first;
    for (final d in daewoon) {
      if (ref.year >= d.startYear && ref.year < d.startYear + 10) {
        currentDaewoon = d;
        break;
      }
      if (ref.year >= d.startYear) {
        currentDaewoon = d; // 소운기 이후 아직 도달한 대운 중 가장 최신.
      }
    }
    final sewoonFromYear = currentDaewoon.startYear;
    final sewoonToYear = currentDaewoon.startYear + 9;

    final sewoon = SewoonEngine.analyzeYears(
      eightChar: core.eightChar,
      dayStemHanja: dayStemHanja,
      gender: gender,
      fromYear: sewoonFromYear,
      toYear: sewoonToYear,
      precision: precision,
    );

    final wolwoon = WolwoonEngine.analyzeYear(
      eightChar: core.eightChar,
      dayStemHanja: dayStemHanja,
      gender: gender,
      year: ref.year,
      precision: precision,
    );

    return baseProfile.copyWith(
      daewoon: daewoon,
      sewoon: sewoon,
      wolwoon: wolwoon,
    );
  }

  /// [사주엔진 통일 — 3단계, Task 7] Python saju_engine이 공급한 원본
  /// 대운 리스트([rawLuckPillars], `JeontongPythonEngineGateway` 참고)로
  /// 대운/세운/월운을 계산하는 오버로드. [analyze]와 동일한 창(window)
  /// 선택 정책(세운=현재 대운 10년 구간, 월운=referenceDate 연도 1개)을
  /// 그대로 따르되, 세 하위 계산을 다음으로 교체한다 — "엔진 재구현"이
  /// 아니라 "입력 공급처만 Python/순수공식으로 교체":
  /// - 대운: [DaewoonEngine.analyze](EightChar 필요) 대신
  ///   [mapPythonLuckPillarsToDaewoon](Task 5, 9번째 대운 보완 로직 포함).
  /// - 세운: [SewoonEngine.analyzeYears](EightChar 필요) 대신
  ///   [PureSewoonEngine.analyzeYears](Task 4, 출생시각 무관 순수공식,
  ///   100% 일치 검증 완료).
  /// - 월운: [WolwoonEngine.analyzeYear](EightChar 필요) 대신
  ///   [PureWolwoonEngine.analyzeYear](Task 4, 동일 근거).
  ///
  /// [필수 선행 조건] [baseProfile]은 [Phase2AnalysisEngine.analyzeWithoutCore]
  /// → [Phase3AnalysisEngine.analyze] 순서로 PHASE3까지 완료되어 있어야
  /// 한다(strength/yongsin non-null).
  static SajuProfile analyzeFromPythonLuckPillars({
    required SajuProfile baseProfile,
    required List<RawPythonLuckPillar> rawLuckPillars,
    DateTime? referenceDate,
  }) {
    if (baseProfile.strength == null || baseProfile.yongsin == null) {
      throw StateError(
        'Phase4AnalysisEngine.analyzeFromPythonLuckPillars()는 PHASE 3 결과'
        '(strength/yongsin)가 이미 채워진 SajuProfile을 요구합니다 — '
        '먼저 Phase3AnalysisEngine.analyze()를 호출하세요.',
      );
    }

    final ref = referenceDate ?? DateTime.now();
    final gender = baseProfile.birthInfo.gender;
    final dayStemHanja = baseProfile.dayStemHanja;

    final daewoon = mapPythonLuckPillarsToDaewoon(
      rawLuckPillars: rawLuckPillars,
      dayStemHanja: dayStemHanja,
      yearStemHanja: baseProfile.yearPillar.stemHanja,
      monthStemHanja: baseProfile.monthPillar.stemHanja,
      monthBranchHanja: baseProfile.monthPillar.branchHanja,
      gender: gender,
    );

    if (daewoon.isEmpty) {
      throw StateError(
        'Phase4AnalysisEngine.analyzeFromPythonLuckPillars(): '
        'rawLuckPillars에서 유효한 대운을 1개도 얻지 못했습니다.',
      );
    }

    // [analyze]와 동일한 "현재 대운 구간 탐색" 로직(재사용 — 새 판정 기준
    // 아님).
    DaewoonEntry currentDaewoon = daewoon.first;
    for (final d in daewoon) {
      if (ref.year >= d.startYear && ref.year < d.startYear + 10) {
        currentDaewoon = d;
        break;
      }
      if (ref.year >= d.startYear) {
        currentDaewoon = d;
      }
    }
    final sewoonFromYear = currentDaewoon.startYear;
    final sewoonToYear = currentDaewoon.startYear + 9;

    final sewoon = PureSewoonEngine.analyzeYears(
      dayStemHanja: dayStemHanja,
      fromYear: sewoonFromYear,
      toYear: sewoonToYear,
    );

    final wolwoon = PureWolwoonEngine.analyzeYear(
      dayStemHanja: dayStemHanja,
      year: ref.year,
    );

    return baseProfile.copyWith(
      daewoon: daewoon,
      sewoon: sewoon,
      wolwoon: wolwoon,
    );
  }
}
