/// [정통종합사주 · 도완녀 리포트 PDF] 전체 리포트 데이터 오케스트레이터.
///
/// `report.schema.json`에 맞춘 단일 데이터 객체 [PremiumSajuReportData]를
/// 만든다 — [ManseryeokCoreEngine] → [Phase2AnalysisEngine] →
/// [Phase3AnalysisEngine](신강신약/용신) → [Phase4AnalysisEngine](대운) →
/// [DaeunFavorEngine] → [PureSewoonEngine](향후 20년 세운) → 이 문서가
/// 새로 만든 5개 도메인 엔진([WealthEngine]/[CareerEngine]/[LoveEngine]/
/// [FamilyEngine]/[HealthEngine]) + 보조 엔진([SeunThisYearEngine]/
/// [ChapterCardEngine])까지 한 번의 호출로 전부 계산한다.
///
/// [절대 원칙] 이 파일 자체는 새로운 산식을 정의하지 않는다 — 오직 이미
/// 검증된 엔진들을 올바른 순서로 호출해 배선(wiring)하는 역할만 한다
/// (사용자 지시: "엔진 데이터를 만들면 된다 — 숨기지 말고 그대로 연결").
library;

import '../../home/domain/manseryeok/five_elements_engine.dart'
    show monthBranchToSeason;
import '../../home/domain/manseryeok/manseryeok_core_engine.dart';
import '../../home/domain/manseryeok/manseryeok_policy.dart';
import '../../home/domain/manseryeok/phase2_analysis_engine.dart';
import '../../home/domain/manseryeok/phase3_analysis_engine.dart';
import '../../home/domain/manseryeok/phase4_analysis_engine.dart';
import '../../home/domain/manseryeok/pure_sewoon_engine.dart';
import '../../home/domain/manseryeok/saju_profile.dart';
import 'engines/career_engine.dart';
import 'engines/chapter_card_engine.dart';
import 'engines/daeun_favor_engine.dart';
import 'engines/daymaster_dictionary.dart';
import 'engines/element_dictionary.dart';
import 'engines/family_engine.dart';
import 'engines/health_engine.dart';
import 'engines/love_engine.dart';
import 'engines/seun_this_year_engine.dart';
import 'engines/ten_god_category_counts.dart';
import 'engines/wealth_engine.dart';

/// 대운 1건 + README가 요구하는 favor(0~100) 지수를 함께 묶은 표시용 값.
class DaeunWithFavor {
  const DaeunWithFavor({required this.entry, required this.favor});
  final DaewoonEntry entry;
  final int favor;
}

/// `PremiumSajuReportData` — `report.schema.json` 전체(챕터 본문 제외,
/// 챕터 본문은 기존 [PremiumSajuState.sections]가 서버/폴백 텍스트로
/// 별도 공급)에 대응하는 Dart 값 객체.
class PremiumSajuReportData {
  const PremiumSajuReportData({
    required this.profile,
    required this.daymasterKeywords,
    required this.daymasterImage,
    required this.daewoonWithFavor,
    required this.hasMeaningfulFavorSignal,
    required this.sewoonNext20Years,
    required this.seunThisYear,
    required this.wealth,
    required this.career,
    required this.love,
    required this.family,
    required this.health,
    required this.strengthCard,
    required this.cautionCard,
    required this.yongsinExtraCard,
  });

  /// Phase 1~4가 모두 채워진 사주 원국(= `pillars`/`strength`/`yongsin`/
  /// `daeun` 등 README §5 대부분의 원천 데이터).
  final SajuProfile profile;

  /// `daymaster.keywords` — 일간 10종 고정 사전([kDayStemKeywords]).
  final List<String> daymasterKeywords;

  /// `daymaster.image` — 일간 상징 설명([kDayStemImage]).
  final String daymasterImage;

  /// `daeun[]` — 각 대운에 [DaeunFavorEngine.favorOf] 지수를 더한 값.
  final List<DaeunWithFavor> daewoonWithFavor;

  /// README "엔진에 지수가 없으면 곡선 시안을 쓰지 말고 대운 8칸만 표시".
  final bool hasMeaningfulFavorSignal;

  /// `career.move_years`/`love.highlight_years` 계산에 쓰인, 현재부터
  /// 향후 20년의 세운 원본(호출부가 재사용할 수 있도록 함께 노출).
  final List<SewoonEntry> sewoonNext20Years;

  /// `seun_this_year.*`.
  final SeunThisYearProfile? seunThisYear;

  final WealthProfile wealth;
  final CareerProfile career;
  final LoveProfile love;
  final FamilyProfile family;
  final HealthProfile health;

  /// `llm.ch2.strength` / `llm.ch2.caution` / `llm.ch9.extra`.
  final ChapterCard strengthCard;
  final ChapterCard cautionCard;
  final ChapterCard yongsinExtraCard;
}

class PremiumSajuReportDataBuilder {
  PremiumSajuReportDataBuilder._();

  /// [year]/[month]/[day]/[hour]/[minute]/[gender]/[calendarType]/
  /// [isLeapMonth]는 [ManseryeokCoreEngine.buildProfileWithCore]와 동일한
  /// 의미다. [asOfYear]는 "현재 연도"(세운/부동산 연표/이동 달력의 기준
  /// 연도) — 기본값은 [DateTime.now].year.
  static PremiumSajuReportData build({
    required int year,
    required int month,
    required int day,
    required int hour,
    int minute = 0,
    required String gender,
    required CalendarInputType calendarType,
    bool isLeapMonth = false,
    int? asOfYear,
  }) {
    final refYear = asOfYear ?? DateTime.now().year;

    // ── PHASE 1~4: 기존에 검증된 오케스트레이터를 순서대로 호출 ──────
    final built = ManseryeokCoreEngine.buildProfileWithCore(
      year: year,
      month: month,
      day: day,
      hour: hour,
      minute: minute,
      gender: gender,
      calendarType: calendarType,
      isLeapMonth: isLeapMonth,
    );
    var profile = Phase2AnalysisEngine.analyze(
      baseProfile: built.profile,
      core: built.core,
    );
    profile = Phase3AnalysisEngine.analyze(baseProfile: profile);
    profile = Phase4AnalysisEngine.analyze(
      baseProfile: profile,
      core: built.core,
      referenceDate: DateTime(refYear, 6, 1),
    );

    final strength = profile.strength!;
    final yongsin = profile.yongsin!;
    final daewoon = profile.daewoon!;
    final dayStemHanja = profile.dayStemHanja;
    final dayBranchHanja = profile.dayPillar.branchHanja;

    // ── 십신 5대 범주 집계(공유 헬퍼) ────────────────────────────────
    final tenGodCounts = computeTenGodCategoryCounts(
      tenGods: profile.tenGods!,
      hiddenStems: profile.hiddenStems!,
    );

    // ── 대운 favor(0~100) ────────────────────────────────────────────
    final favors = DaeunFavorEngine.favorsOf(daewoon, yongsin);
    final daewoonWithFavor = [
      for (var i = 0; i < daewoon.length; i++)
        DaeunWithFavor(entry: daewoon[i], favor: favors[i]),
    ];
    final hasMeaningfulFavorSignal = DaeunFavorEngine.hasMeaningfulSignal(
      yongsin,
    );

    // ── 향후 20년 세운(현재 연도 ~ +20년) — 출생시각/대운 방향 불필요한
    // PureSewoonEngine 사용(이 엔진은 career.move_years/love.highlight_years
    // 둘 다 "현재~+20년" 범위를 요구하므로 공통으로 1회만 계산). ──────
    final sewoonNext20Years = PureSewoonEngine.analyzeYears(
      dayStemHanja: dayStemHanja,
      fromYear: refYear,
      toYear: refYear + 20,
    );

    SeunThisYearProfile? seunThisYear;
    for (final s in sewoonNext20Years) {
      if (s.year == refYear) {
        seunThisYear = SeunThisYearEngine.analyze(thisYearSewoon: s);
        break;
      }
    }

    // ── 5개 신규 도메인 엔진 ────────────────────────────────────────
    final wealth = WealthEngine.analyze(
      tenGodCounts: tenGodCounts,
      strength: strength,
      daewoon: daewoon,
      asOfYear: refYear,
    );

    final career = CareerEngine.analyze(
      tenGodCounts: tenGodCounts,
      yongsinElement: yongsin.yongsin,
      heesinElement: yongsin.heesin,
      dayBranchHanja: dayBranchHanja,
      daewoon: daewoon,
      sewoonNext20Years: sewoonNext20Years,
    );

    final love = LoveEngine.analyze(
      dayBranchHanja: dayBranchHanja,
      sewoonNext20Years: sewoonNext20Years,
      tenGodCounts: tenGodCounts,
    );

    final family = FamilyEngine.analyze(tenGodCounts: tenGodCounts);

    final health = HealthEngine.analyze(
      monthBranchHanja: profile.monthPillar.branchHanja,
      hiddenStemWeighted: profile.fiveElements!.hiddenStemCount,
      yongsinElement: yongsin.yongsin,
    );

    // ── 챕터 보조 카드 ──────────────────────────────────────────────
    final strengthCard = ChapterCardEngine.strengthCardOf(strength.verdict);
    final cautionCard = ChapterCardEngine.cautionCardOf(strength.verdict);
    final yongsinExtraCard = ChapterCardEngine.yongsinExtraCardOf(
      yongsin.yongsin,
    );

    // ── 일간 상징/키워드 ────────────────────────────────────────────
    final daymasterKeywords = kDayStemKeywords[dayStemHanja] ?? const [];
    final daymasterImage = kDayStemImage[dayStemHanja] ?? '';

    return PremiumSajuReportData(
      profile: profile,
      daymasterKeywords: daymasterKeywords,
      daymasterImage: daymasterImage,
      daewoonWithFavor: daewoonWithFavor,
      hasMeaningfulFavorSignal: hasMeaningfulFavorSignal,
      sewoonNext20Years: sewoonNext20Years,
      seunThisYear: seunThisYear,
      wealth: wealth,
      career: career,
      love: love,
      family: family,
      health: health,
      strengthCard: strengthCard,
      cautionCard: cautionCard,
      yongsinExtraCard: yongsinExtraCard,
    );
  }
}

/// README §5 "03 오행 막대그래프" "birth.season"/"ohang.*" 등 Phase2 결과를
/// 그대로 노출하는 값들은 별도 엔진 없이 [SajuProfile.fiveElements]를
/// 직접 읽으면 된다 — 호출부(PDF 빌더)가 쓰기 쉽도록 월지 → 계절 변환만
/// 편의 함수로 노출한다(재구현 아님, [monthBranchToSeason] 재사용).
String birthSeasonOf(SajuProfile profile) =>
    monthBranchToSeason[profile.monthPillar.branchHanja] ?? '';
