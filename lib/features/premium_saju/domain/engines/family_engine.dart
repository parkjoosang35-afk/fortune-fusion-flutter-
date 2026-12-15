/// [정통종합사주 · 도완녀 리포트 PDF] 가족(family) 엔진 — README §5 "06
/// 사람과 사랑 이야기" 관계 4종 카드 중 자녀/형제/부모 3종에 대응한다
/// (`report.schema.json`의 `family.*`).
///
/// [십신 대응 — 전통 이론 고정표] 명리학 십신 이론에서 일간 기준 가족
/// 관계는 다음과 같이 통용된다(개인별로 달라지는 임의 대응이 아니라
/// 모든 사주에 동일하게 적용되는 전통 고정 대응).
/// - 식상(식신+상관) → 자녀(여명 기준 통설이나, 이 리포트는 남녀 공통으로
///   "자녀 인연의 활발함"을 식상 개수로 본다 — 남명은 관살이 자녀라는
///   학설도 있으나, 템플릿 샘플(report.json) 자체가 "자녀 인연은 식상
///   1개"라는 문구를 쓰고 있어 그 관행을 그대로 따른다).
/// - 비겁(비견+겁재) → 형제·동료.
/// - 인성(편인+정인) → 부모·배움의 통로.
library;

import 'ten_god_category_counts.dart' show TenGodCategoryCounts;

/// 카드 1장 — README `card` 스키마({title≤20자, desc≤40자}) 그대로.
class FamilyCard {
  const FamilyCard({required this.title, required this.desc});
  final String title;
  final String desc;
}

class FamilyProfile {
  const FamilyProfile({
    required this.children,
    required this.siblings,
    required this.parents,
  });

  final FamilyCard children;
  final FamilyCard siblings;
  final FamilyCard parents;
}

class FamilyEngine {
  FamilyEngine._();

  /// 범주 개수(0개/1개/2개 이상)에 따라 README 예시 어휘를 그대로 고정
  /// 선택한다 — 개수 자체는 엔진이 계산한 실제 값, 문구는 그 구간에
  /// 대응하는 고정 해석 문장(새 숫자를 만들지 않는다는 원칙 준수).
  static FamilyCard _cardFor({
    required int count,
    required String manyTitle,
    required String manyDesc,
    required String oneTitle,
    required String oneDesc,
    required String noneTitle,
    required String noneDesc,
  }) {
    if (count >= 2) return FamilyCard(title: manyTitle, desc: manyDesc);
    if (count == 1) return FamilyCard(title: oneTitle, desc: oneDesc);
    return FamilyCard(title: noneTitle, desc: noneDesc);
  }

  static FamilyProfile analyze({required TenGodCategoryCounts tenGodCounts}) {
    final sikSang = tenGodCounts.of('식상');
    final bigeop = tenGodCounts.of('비겁');
    final inSeong = tenGodCounts.of('인성');

    final children = _cardFor(
      count: sikSang,
      manyTitle: '활발한 인연',
      manyDesc: '표현이 많고 생기 있는 관계를 이뤄요',
      oneTitle: '안정적인 인연',
      oneDesc: '요란하기보다 곁을 지키며 정을 쌓아요',
      noneTitle: '천천히 쌓는 인연',
      noneDesc: '조급해하지 않고 때를 기다리면 좋아요',
    );

    final siblings = _cardFor(
      count: bigeop,
      manyTitle: '활발한 인연',
      manyDesc: '경쟁을 협력으로 바꾸면 든든한 지원망',
      oneTitle: '든든한 인연',
      oneDesc: '서로의 자리를 지켜 주는 사이예요',
      noneTitle: '독립적인 인연',
      noneDesc: '적은 수라도 깊게 의지할 수 있어요',
    );

    final parents = _cardFor(
      count: inSeong,
      manyTitle: '배움이 많은 통로',
      manyDesc: '보살핌과 가르침을 넉넉히 받는 편이에요',
      oneTitle: '든든한 통로',
      oneDesc: '필요할 때 힘이 되어 주는 인연이에요',
      noneTitle: '자수성가형',
      noneDesc: '필요할 때 직접 찾아 익히는 힘이 강해요',
    );

    return FamilyProfile(
      children: children,
      siblings: siblings,
      parents: parents,
    );
  }
}
