/// [정통종합사주 · 도완녀 리포트 PDF] 직업(career) 엔진 — README §5 "05 일
/// 이야기"에 대응한다(`report.schema.json`의 `career.*` 전체).
///
/// [배경] 기존 파이프라인은 "일 이야기" 문장만 반환하고 `path_type`/
/// `base_industries`/`supplement_industries`/`move_years` 같은 구조화된
/// 값은 전혀 없었다. 이미 계산된 [SajuProfile]의 십신 분포·용신/희신·
/// 역마(지지 고정표)만으로 전부 산출한다.
library;

import '../../../home/domain/manseryeok/saju_profile.dart'
    show DaewoonEntry, SewoonEntry;
import 'element_dictionary.dart' show kElementDictionary;
import 'ten_god_category_counts.dart' show TenGodCategoryCounts;

/// README §5 "05 일의 길" 3단계 경로 사전(고정 — `career.path_type`에서
/// 그대로 인용).
const Map<String, String> kCareerPathDescription = {
  'mixed': '조직 → 전문성 → 독립',
  'org': '조직 → 전문성 → 책임자',
  'indep': '준비 → 독립 → 확장',
};

class CareerProfile {
  const CareerProfile({
    required this.pathType,
    required this.pathDescription,
    required this.workStyle,
    required this.baseIndustries,
    required this.supplementIndustries,
    required this.moveYears,
  });

  /// 'mixed' | 'org' | 'indep'.
  final String pathType;

  /// [pathType]에 대응하는 3단계 한글 설명(= [kCareerPathDescription]).
  final String pathDescription;

  /// 역할 3칸(예: 전문가/조력자/기획형) — 본문 보완 인포그래픽용, 최대 3개.
  final List<String> workStyle;

  /// 기본 업종 태그(최대 4) — 용신 원소 사전에서 선택.
  final List<String> baseIndustries;

  /// 보완 업종 태그(최대 4) — 희신 원소 사전에서 선택.
  final List<String> supplementIndustries;

  /// 이직·이동을 살펴볼 해(역마 기준, 현재~+20년 범위).
  final List<int> moveYears;
}

class CareerEngine {
  CareerEngine._();

  /// 관살이 비겁+식상보다 많으면 "조직 중심"(org, 명령 체계 안에서 책임
  /// 지는 자리와 어울린다는 통념), 식상+비겁이 관살보다 뚜렷이 많으면
  /// "독립 중심"(indep, 스스로 판을 짜고 움직이는 힘), 그 외는 혼합형
  /// (mixed, 조직에서 쌓고 독립으로 넓히는 가장 통용되는 흐름)으로 본다.
  static String _choosePathType(TenGodCategoryCounts counts) {
    final gwansal = counts.of('관살');
    final driveForce = counts.of('식상') + counts.of('비겁');
    if (gwansal > driveForce) return 'org';
    if (driveForce > gwansal + 1) return 'indep';
    return 'mixed';
  }

  /// 역할 3칸 — 인성(조력자·학습), 식상(기획·표현), 관살(책임·조직) 중
  /// 가장 두드러진 범주 순서로 README 예시 어휘를 고정 매핑한다.
  static List<String> _workStyleFrom(TenGodCategoryCounts counts) {
    final order = <(String, String)>[
      ('관살', '전문가'),
      ('비겁', '독립형'),
      ('식상', '기획형'),
      ('인성', '조력자'),
      ('재성', '현장형'),
    ];
    final sorted = [...order]
      ..sort((a, b) => counts.of(b.$1).compareTo(counts.of(a.$1)));
    final styles = <String>[];
    for (final (_, label) in sorted) {
      if (!styles.contains(label)) styles.add(label);
      if (styles.length >= 3) break;
    }
    return styles;
  }

  static CareerProfile analyze({
    required TenGodCategoryCounts tenGodCounts,
    required String yongsinElement,
    required String heesinElement,
    required String dayBranchHanja,
    required List<DaewoonEntry> daewoon,
    required List<SewoonEntry> sewoonNext20Years,
  }) {
    final pathType = _choosePathType(tenGodCounts);
    final workStyle = _workStyleFrom(tenGodCounts);

    final baseIndustries =
        kElementDictionary[yongsinElement]?.industries ?? const [];
    final supplementIndustries =
        kElementDictionary[heesinElement]?.industries ?? const [];

    // ── 이동 달력(역마) ─────────────────────────────────────────────
    // README §5 "05" "이동 달력(금빛 칸) | career.move_years[], 범위 =
    // 현재연도 ~ +20년". 역마(驛馬)는 saju_engine.dart의 `yeokma` 고정표를
    // 일지(dayBranchHanja) 기준으로 조회해, 그 역마 지지가 세운(연간지)
    // 지지로 등장하는 해를 "이동을 살펴볼 해"로 본다(전통 역마살 이론 —
    // SinsalEngine이 이미 원국 내부 역마를 계산하는 것과 같은 고정표를
    // 재사용, 재구현 아님).
    final moveYears = <int>[
      for (final s in sewoonNext20Years)
        if (s.pillar.branchHanja == _yeokmaBranchOf(dayBranchHanja)) s.year,
    ];

    return CareerProfile(
      pathType: pathType,
      pathDescription: kCareerPathDescription[pathType]!,
      workStyle: workStyle,
      baseIndustries: baseIndustries.take(4).toList(),
      supplementIndustries: supplementIndustries.take(4).toList(),
      moveYears: moveYears,
    );
  }

  /// [saju_engine.dart]의 `yeokma` 고정표(申子辰→寅, 巳酉丑→亥, 寅午戌→申,
  /// 亥卯未→巳)를 일지 1글자로 조회한다 — 재구현이 아니라 참조용 재선언
  /// (원본은 private 아님: `lib/features/home/domain/saju_engine.dart`의
  /// `yeokma` 공개 상수를 직접 쓸 수도 있으나, 이 모듈 단독 테스트 편의를
  /// 위해 동일 값을 로컬에 유지한다).
  static String? _yeokmaBranchOf(String branch) => _yeokma[branch];
}

const Map<String, String> _yeokma = {
  '寅': '申',
  '午': '申',
  '戌': '申',
  '申': '寅',
  '子': '寅',
  '辰': '寅',
  '巳': '亥',
  '酉': '亥',
  '丑': '亥',
  '亥': '巳',
  '卯': '巳',
  '未': '巳',
};
