import 'manseryeok/jeontong_python_engine_gateway.dart';
import 'manseryeok/manseryeok_core_engine.dart';
import 'manseryeok/manseryeok_policy.dart';
import 'manseryeok/phase2_analysis_engine.dart';
import 'manseryeok/phase3_analysis_engine.dart';
import 'manseryeok/phase4_analysis_engine.dart';
import 'manseryeok/saju_profile.dart' show BirthInfo, SajuProfile;
import 'manseryeok/saju_result_adapter.dart';
import 'saju_engine.dart';

/// [귀인지도 정통사주 리뉴얼 — 69종 UI 레이어 제거]
///
/// 이 클래스는 과거 "정통사주 69종"(jeontong_eighty) UI 전용 콘텐츠
/// 생성기(`build()`, `_tryBuildRealReport()`, 결정론적 랜덤 콘텐츠 풀 등)를
/// 포함했었다. 69종 UI 레이어 전체(화면/디자인/캐시/캘큘레이터)가 완전히
/// 삭제됨에 따라 그 코드도 함께 제거되었다.
///
/// 이 파일에 남은 유일한 멤버 [buildProfileAndSajuResultViaPhase1to4]는
/// 69종과 무관하게 **귀인지도(guinji) 기능이 실사용하는 순수 계산 함수**다
/// (`guinji_provider.dart` 3곳에서 직접 호출). PHASE1(만세력 원국) →
/// PHASE2(오행/십신/지장간/십이운성/합충형파해/신살) → PHASE3(신강신약/
/// 용신희신기신구신) → PHASE4(대운/세운/월운) 순서로 검증 완료된 엔진을
/// 실행하고, [sajuResultFromProfile] 어댑터로 레거시 [SajuResult] 형태로
/// 변환한다. 이 함수는 만세력 계산을 다시 하지 않는다 — PHASE1~4가 유일한
/// 계산 기준이며, 어댑터는 이미 계산된 값을 옮기기만 한다. 계산 로직은
/// 한 글자도 바뀌지 않았다 — 69종 정리 작업은 이 함수를 호출하지 않는
/// 코드만 제거했을 뿐이다.
class JeontongReportBuilder {
  JeontongReportBuilder._();

  /// [kst]는 이미 KST(UTC+9) 벽시계 시각으로 변환된 값(호출부에서 변환
  /// 완료). [isLunar]가 true 이면 [kst]를 음력 생년월일시로 해석한다.
  static ({SajuResult saju, SajuProfile profile})
  buildProfileAndSajuResultViaPhase1to4({
    required DateTime kst,
    required String gender,
    required bool isLunar,
    required DateTime referenceDate,
    bool isLeapMonth = false,
  }) {
    final withCore = ManseryeokCoreEngine.buildProfileWithCore(
      year: kst.year,
      month: kst.month,
      day: kst.day,
      hour: kst.hour,
      minute: kst.minute,
      gender: gender,
      calendarType: isLunar ? CalendarInputType.lunar : CalendarInputType.solar,
      // 양력이면 윤달 개념 자체가 없으므로 항상 false로 강제한다.
      isLeapMonth: isLunar ? isLeapMonth : false,
    );
    final p2 = Phase2AnalysisEngine.analyze(
      baseProfile: withCore.profile,
      core: withCore.core,
    );
    final p3 = Phase3AnalysisEngine.analyze(baseProfile: p2);
    final p4 = Phase4AnalysisEngine.analyze(
      baseProfile: p3,
      core: withCore.core,
      referenceDate: referenceDate,
    );
    final saju = sajuResultFromProfile(p4, referenceDate: referenceDate);
    return (saju: saju, profile: p4);
  }

  /// [사주엔진 통일 — 3단계, Task 7] [buildProfileAndSajuResultViaPhase1to4]의
  /// **Python saju_engine 경유 버전**. 파라미터 시그니처를 의도적으로 동일하게
  /// 맞췄다(`gateway`만 추가) — 기존 5개 소비처(`DoorEngineGateway`/
  /// `guinji_provider`/`gunghap_provider`/`shrine_v3_rec_screen`/
  /// `saju_visual_adapter`)가 동기 호출을 `await
  /// buildProfileAndSajuResultViaPythonEngine(...)`로만 바꾸면 되도록 하기
  /// 위함이다(Task 8~12).
  ///
  /// [계산 흐름 — "입력 공급처만 교체", 엔진 재구현 아님]
  /// 1. [gateway.fetchFromInput]으로 Python의 4주 간지(진태양시 보정) +
  ///    대운 9개(절기 보정, 소운기 혼입)를 받아온다(admin_web
  ///    `engine/pillars` 라우트 → `getSajuFacts()` → Python
  ///    `saju_calculator.py`, 전부 기존 재사용 — 수정 없음).
  /// 2. [ManseryeokCoreEngine.calculatePillars]는 "사주 간지 계산" 용도가
  ///    아니라 오직 "달력 변환"(양력↔음력 문자열 표기, [SajuProfile.solarDate]/
  ///    [lunarDate] 포맷팅) 용도로만 호출한다 — 그 결과의 4주 Pillar는
  ///    버리고 Python이 돌려준 Pillar로 전부 교체한다(아래 [SajuProfile]
  ///    생성자 인자 참고). 즉 "일주 간지가 어느 쪽 계산인지"는 Python
  ///    쪽으로 완전히 통일되며, 이 호출은 순수 달력 변환 유틸리티로만
  ///    쓰인다.
  /// 3. [Phase2AnalysisEngine.analyzeWithoutCore] → [Phase3AnalysisEngine.analyze]
  ///    → [Phase4AnalysisEngine.analyzeFromPythonLuckPillars] 순서로 기존
  ///    검증된 순수함수 엔진들을 그대로 실행한다(Task 3~5에서 준비한
  ///    오버로드들 — 알고리즘은 한 글자도 바뀌지 않음, core.eightChar
  ///    의존성만 제거됨).
  /// 4. [sajuResultFromProfile] 어댑터로 레거시 [SajuResult]를 만든다(기존
  ///    동기 버전과 동일한 어댑터 재사용).
  ///
  /// [실패 처리] 네트워크/서버 오류 등으로 [gateway] 호출이 실패하면
  /// [StateError]를 던진다 — "실패를 조용히 폴백으로 채우지 않는다"는
  /// 프로젝트 전역 원칙(AuthTokenStore 등)을 그대로 따른다. 호출부(기존
  /// 5개 소비처)는 이미 자신의 try/catch로 null 반환 등의 처리를 하고
  /// 있으므로 그 경계에서 자연스럽게 흡수된다.
  static Future<({SajuResult saju, SajuProfile profile})>
  buildProfileAndSajuResultViaPythonEngine({
    required JeontongPythonEngineGateway gateway,
    required DateTime kst,
    required String gender, // 'male' | 'female'
    required bool isLunar,
    required DateTime referenceDate,
    bool isLeapMonth = false,
  }) async {
    final effectiveIsLeapMonth = isLunar ? isLeapMonth : false;

    // [달력 변환 전용 호출] 아래 core의 4주 Pillar는 사용하지 않는다 —
    // solarDate/lunarDate 문자열 포맷팅에만 core.solar/core.lunar를 쓴다.
    final core = ManseryeokCoreEngine.calculatePillars(
      year: kst.year,
      month: kst.month,
      day: kst.day,
      hour: kst.hour,
      minute: kst.minute,
      calendarType: isLunar ? CalendarInputType.lunar : CalendarInputType.solar,
      isLeapMonth: effectiveIsLeapMonth,
    );

    final birthDateStr =
        '${kst.year.toString().padLeft(4, '0')}-'
        '${kst.month.toString().padLeft(2, '0')}-'
        '${kst.day.toString().padLeft(2, '0')}';
    final birthTimeStr =
        '${kst.hour.toString().padLeft(2, '0')}:'
        '${kst.minute.toString().padLeft(2, '0')}';

    final fetched = await gateway.fetchFromInput(
      birthDate: birthDateStr,
      birthTime: birthTimeStr,
      gender: gender,
      isLunar: isLunar,
      isLeapMonth: effectiveIsLeapMonth,
    );
    if (!fetched.success || fetched.data == null) {
      throw StateError(
        'JeontongReportBuilder.buildProfileAndSajuResultViaPythonEngine(): '
        'Python 엔진 호출 실패 -> ${fetched.errorMessage} '
        '(code=${fetched.errorCode})',
      );
    }
    final python = fetched.data!;
    final hourPillar = python.hourPillar;
    if (hourPillar == null) {
      throw StateError(
        'JeontongReportBuilder.buildProfileAndSajuResultViaPythonEngine(): '
        'Python 응답에 시주(hour pillar)가 없습니다.',
      );
    }

    final birthInfo = BirthInfo(
      calendarType: isLunar ? CalendarInputType.lunar : CalendarInputType.solar,
      year: kst.year,
      month: kst.month,
      day: kst.day,
      hour: kst.hour,
      minute: kst.minute,
      isLeapMonth: effectiveIsLeapMonth,
      gender: gender,
    );

    final baseProfile = SajuProfile(
      engineVersion: 'jeontong-python-engine-1.0.0',
      birthInfo: birthInfo,
      solarDate:
          '${core.solar.getYear().toString().padLeft(4, '0')}-${core.solar.getMonth().toString().padLeft(2, '0')}-${core.solar.getDay().toString().padLeft(2, '0')} '
          '${core.solar.getHour().toString().padLeft(2, '0')}:${core.solar.getMinute().toString().padLeft(2, '0')}',
      lunarDate: core.lunar.toString(),
      lunarLeapMonth: core.lunar.getMonth() < 0,
      utcOffsetMinutes: kstUtcOffsetMinutes,
      ziHourPolicy: ZiHourPolicy.lateZiSameDay,
      daewoonStartPrecision: DaewoonStartPrecision.traditionalApprox,
      yearPillar: python.yearPillar,
      monthPillar: python.monthPillar,
      dayPillar: python.dayPillar,
      hourPillar: hourPillar,
    );

    final p2 = Phase2AnalysisEngine.analyzeWithoutCore(baseProfile: baseProfile);
    final p3 = Phase3AnalysisEngine.analyze(baseProfile: p2);
    final p4 = Phase4AnalysisEngine.analyzeFromPythonLuckPillars(
      baseProfile: p3,
      rawLuckPillars: python.rawLuckPillars,
      referenceDate: referenceDate,
    );
    final saju = sajuResultFromProfile(p4, referenceDate: referenceDate);
    return (saju: saju, profile: p4);
  }
}
