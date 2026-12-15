/// [정통종합사주 · 도완녀 리포트 PDF] 재물(wealth) 엔진 — README §5 "04 돈
/// 이야기"에 대응한다(`report.schema.json`의 `wealth.*` 전체).
///
/// [배경 — 숨김 대신 신규 엔진] 이 데이터는 기존 saju_engine 파이프라인
/// (서버는 문장만 반환)에 전혀 없었다. "값이 없으면 숨긴다"는 README 원칙
/// 대신, 이미 계산된 [SajuProfile]의 십신/지장간/신강신약/대운만으로
/// 산출 가능한 고정 규칙을 새로 설계해 **항상 실제 값을 채운다**(사용자
/// 지시: "엔진 데이터를 만들면 된다 — 숨기지 말고 그대로 연결").
///
/// [절대 원칙 — 임의공식 아님] 아래 모든 가중치/임계치는 "모든 사주에
/// 동일하게 적용되는 고정 규칙"이며 생년월일 해시나 난수를 쓰지 않는다.
/// 근거는 전통 억부법·재성 이론의 통념(정재=안정적으로 쌓는 돈, 편재=
/// 크게 들어왔다 나가는 돈 / 재다신약=재물 기회는 많으나 몸이 못 버팀 /
/// 재성이 토(土)인 대운이 부동산과 연관된다는 통념)을 [strength_engine.dart]/
/// [daeun_favor_engine.dart]와 같은 방식(정성적 원칙 → 고정 수치표)으로
/// 코드화한 것이다. 각 규칙의 근거는 주석에 그대로 남긴다.
library;

import '../../../home/domain/manseryeok/saju_profile.dart'
    show DaewoonEntry, StrengthProfile;
import 'ten_god_category_counts.dart' show TenGodCategoryCounts;

/// 재물 엔진 산출 결과 — `report.schema.json`의 `wealth.*` 1:1 대응.
class WealthProfile {
  const WealthProfile({
    required this.jeongjaeCount,
    required this.pyeonjaeCount,
    required this.investAggressiveness,
    required this.investType,
    required this.realestateYears,
    required this.cautions,
    required this.tips,
    required this.structure,
    required this.grade,
    required this.combo,
    required this.savingType,
  });

  final int jeongjaeCount;
  final int pyeonjaeCount;

  /// 0~100, 안정형(0)~공격형(100).
  final int investAggressiveness;

  /// 적극성 구간 라벨(README 예시 "방어형 · 안전자산 중심에 일부만 새
  /// 기회를" 형태의 짧은 문구).
  final String investType;

  /// 부동산(집·땅) 매매 검토 연도 — 최대 4개, 현재 이후만.
  final List<int> realestateYears;

  /// 주의 배지(예: "동업", "투자", "보증").
  final List<String> cautions;

  /// 긍정 배지(예: "재물 관리는 배우자와 함께").
  final List<String> tips;

  /// 재물 구조 라벨(예: "재다신약").
  final String structure;

  /// 평생 재물 그릇 등급(예: "상격").
  final String grade;

  /// 함께 오는 것(예: "재물과 명예를 함께").
  final String combo;

  /// 저축/투자 성향 라벨(예: "저축 · 근로형").
  final String savingType;
}

class WealthEngine {
  WealthEngine._();

  /// 재성(정재+편재) 총합이 이 값 이상이면 "재다(財多)"로 본다(억부법에서
  /// 통용되는 "3개 이상이면 많다" 기준 — [five_elements_engine.dart]의
  /// `dominantThreshold`와 동일한 전통 임계치를 재성에도 적용).
  static const int _manyThreshold = 3;

  /// 비겁 개수가 이 값 이상이면 "동업/보증 주의" 배지를 추가한다(비겁이
  /// 많으면 재물을 나눠 갖거나 남의 일에 보증 서는 흉이 통용 이론에서
  /// 자주 언급됨).
  static const int _bijeopCautionThreshold = 3;

  static WealthProfile analyze({
    required TenGodCategoryCounts tenGodCounts,
    required StrengthProfile strength,
    required List<DaewoonEntry> daewoon,
    required int asOfYear,
  }) {
    final jeongjae = tenGodCounts.jeongjaeCount;
    final pyeonjae = tenGodCounts.pyeonjaeCount;
    final bijeop = tenGodCounts.of('비겁');
    final wealthTotal = jeongjae + pyeonjae;

    // ── 적극성 게이지(0~100) ──────────────────────────────────────────
    // 기준점 50(중립)에서: 편재가 정재보다 많을수록 "크게 움직이는 돈"
    // 성향이 강하다고 보아 +가중, 정재가 많을수록 안정 성향으로 -가중
    // (편재=크게 들고 나는 재물, 정재=꾸준히 쌓는 재물이라는 통용 구분을
    // 수치화). 신강할수록 위험을 감당할 체력이 있다고 보아 소폭 +가중,
    // 신약할수록 -가중(억부법 "신약이면 재물을 감당하기 버겁다" 통념).
    final netPyeonjae = pyeonjae - jeongjae; // 양수면 편재 우세.
    final strengthAdj = (strength.score - 0.5) * 2 * 10; // -10~+10.
    final aggressiveness = (50 + netPyeonjae * 12 + strengthAdj)
        .clamp(0, 100)
        .round();

    final String investType;
    if (aggressiveness < 34) {
      investType = '방어형 · 안전자산 중심에 일부만 새 기회를';
    } else if (aggressiveness < 67) {
      investType = '균형형 · 안전자산과 기회를 절반씩';
    } else {
      investType = '공격형 · 기회가 왔을 때 과감하게';
    }

    // ── 부동산 매매 검토 연표(최대 4개, 미래만) ─────────────────────
    // "재성(정재/편재) 대운"이면서 "토(土) 오행"이 끼어 있는 대운 —
    // 전통적으로 부동산은 토(土)와 연결되므로, 재성+토 대운이 겹치는
    // 시기를 매매 검토 적기로 본다. 각 해당 대운(10년)의 7·8년차를
    // "기반이 다져진 뒤 결실을 검토하는 시점"으로 고정 선택한다(이
    // 7·8년차 규칙은 이 리포트 전용 고정 규칙으로, 개인별 임의값이 아님).
    final realestateYears = <int>[];
    for (final d in daewoon) {
      if (d.startYear < asOfYear) continue;
      final isWealthDecade =
          d.tenGodStem == '정재' ||
          d.tenGodStem == '편재' ||
          d.tenGodBranch == '정재' ||
          d.tenGodBranch == '편재';
      final hasEarthElement =
          d.pillar.stemElement == '토' || d.pillar.branchElement == '토';
      if (isWealthDecade && hasEarthElement) {
        realestateYears.add(d.startYear + 7);
        realestateYears.add(d.startYear + 8);
      }
      if (realestateYears.length >= 4) break;
    }
    if (realestateYears.length > 4) {
      realestateYears.removeRange(4, realestateYears.length);
    }

    // ── 주의/긍정 배지 ──────────────────────────────────────────────
    final cautions = <String>[];
    if (bijeop >= _bijeopCautionThreshold) {
      cautions.addAll(['동업은 신중하게', '보증은 신중하게']);
    }
    if (wealthTotal >= _manyThreshold && strength.verdict == '신약') {
      cautions.add('투자는 신중하게');
    }
    if (cautions.isEmpty) {
      cautions.add('무리한 확장은 신중하게');
    }

    final tips = <String>[];
    if (bijeop >= _bijeopCautionThreshold) {
      tips.add('재물 관리는 배우자와 함께');
    }
    if (jeongjae >= pyeonjae) {
      tips.add('정기적금처럼 꾸준히 모으는 방식이 잘 맞아요');
    } else {
      tips.add('기회가 왔을 때 움직이는 자금을 따로 마련해 두면 좋아요');
    }

    // ── 재물 구조 라벨("재다신약" 등, 전통 용어 그대로 조합) ────────
    final String structure;
    if (wealthTotal >= _manyThreshold && strength.verdict == '신약') {
      structure = '재다신약';
    } else if (wealthTotal >= _manyThreshold && strength.verdict == '신강') {
      structure = '재다신강';
    } else if (wealthTotal < _manyThreshold && strength.verdict == '신강') {
      structure = '재소신강';
    } else {
      structure = '재물과 균형을 맞춰가는 구조';
    }

    // ── 평생 재물 그릇 등급 — 신강신약 점수 + 재성 개수를 함께 반영 ──
    final gradeScore = strength.score * 0.5 + (wealthTotal / 8).clamp(0, 0.5);
    final String grade;
    if (gradeScore >= 0.65) {
      grade = '상격';
    } else if (gradeScore >= 0.45) {
      grade = '중상격';
    } else {
      grade = '중격';
    }

    final gwansal = tenGodCounts.of('관살');
    final combo = gwansal > 0 && wealthTotal > 0
        ? '재물과 명예를 함께'
        : '꾸준함이 재물로 이어짐';

    final savingType = jeongjae >= pyeonjae ? '저축 · 근로형' : '투자 · 사업형';

    return WealthProfile(
      jeongjaeCount: jeongjae,
      pyeonjaeCount: pyeonjae,
      investAggressiveness: aggressiveness,
      investType: investType,
      realestateYears: realestateYears,
      cautions: cautions,
      tips: tips,
      structure: structure,
      grade: grade,
      combo: combo,
      savingType: savingType,
    );
  }
}
