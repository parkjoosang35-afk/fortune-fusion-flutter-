/// [정통종합사주 · 도완녀 리포트 PDF] 인연(love) 엔진 — README §5 "06 사람과
/// 사랑 이야기"에 대응한다(`report.schema.json`의 `love.*`).
///
/// [도화살 재사용] "인연이 또렷해지는 해"는 전통적으로 도화살(桃花殺,
/// 12신살 체계의 '년살')이 세운에 들어오는 해로 본다. [SinsalEngine]이
/// 이미 계산해 둔 `computeTwelveSinsalTable()`(일지 기준 고정표)의 '년살'
/// 지지를 그대로 재사용한다(재구현 금지 원칙).
///
/// [배우자 카드 — 십신 대응 전통 고정표] 관성(정관+편관)은 전통 명리학에서
/// 남녀 공통으로 "배우자궁과 연결된 통제·책임의 기운"으로 통용된다(여명은
/// 정관=남편, 남명은 관성이 사회적 책임·구속을 상징한다는 통설을 이
/// 리포트는 성별 구분 없이 "배우자와의 관계 방식"으로 일반화해 다룬다).
/// [family_engine.dart]와 동일한 패턴(개수 구간별 고정 문구 3단)을 쓴다.
library;

import '../../../home/domain/manseryeok/saju_profile.dart' show SewoonEntry;
import '../../../home/domain/manseryeok/sinsal_engine.dart' show SinsalEngine;
import 'ten_god_category_counts.dart' show TenGodCategoryCounts;

/// 카드 1장 — README `card` 스키마({title≤20자, desc≤40자}) 그대로.
class LoveCard {
  const LoveCard({required this.title, required this.desc});
  final String title;
  final String desc;
}

class LoveProfile {
  const LoveProfile({required this.highlightYears, required this.spouse});

  /// 인연이 또렷해지는 해(도화살=년살이 세운에 들어오는 해, 최대 6개).
  final List<int> highlightYears;

  /// 배우자와의 관계 방식 카드(관성 개수 기준).
  final LoveCard spouse;
}

class LoveEngine {
  LoveEngine._();

  static LoveCard _spouseCardFor(int gwanseongCount) {
    if (gwanseongCount >= 2) {
      return const LoveCard(
        title: '서로를 이끄는 관계',
        desc: '책임감이 강해 서로에게 기대는 부분이 뚜렷해요',
      );
    }
    if (gwanseongCount == 1) {
      return const LoveCard(
        title: '안정적인 관계',
        desc: '서로의 역할을 존중하며 꾸준히 맞춰가요',
      );
    }
    return const LoveCard(
      title: '자유로운 관계',
      desc: '구속보다 서로의 영역을 지켜줄 때 편안해요',
    );
  }

  static LoveProfile analyze({
    required String dayBranchHanja,
    required List<SewoonEntry> sewoonNext20Years,
    required TenGodCategoryCounts tenGodCounts,
  }) {
    final table = SinsalEngine.computeTwelveSinsalTable(dayBranchHanja);
    final dohwaBranch = table['년살'];
    final highlightYears = <int>[
      for (final s in sewoonNext20Years)
        if (s.pillar.branchHanja == dohwaBranch) s.year,
    ];
    if (highlightYears.length > 6) {
      highlightYears.removeRange(6, highlightYears.length);
    }
    final spouse = _spouseCardFor(tenGodCounts.of('관살'));
    return LoveProfile(highlightYears: highlightYears, spouse: spouse);
  }
}
