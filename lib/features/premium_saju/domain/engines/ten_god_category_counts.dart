/// [정통종합사주 · 도완녀 리포트 PDF] 십신 5대 범주 집계 — 재물/직업/인연/
/// 가족 엔진이 공통으로 쓰는 기초 통계.
///
/// README §5의 04(돈)/05(일)/06(인연·가족) 인포그래픽은 모두 "이 사람의
/// 명식에 비겁/식상/재성/관살/인성이 얼마나 있는가"라는 같은 기초 통계에서
/// 출발한다. 이 파일은 그 기초 통계를 한 곳에서만 계산해, 각 엔진이 같은
/// 로직을 중복 구현하지 않도록 한다.
///
/// [계산 로직 재사용] 십신→5대 범주 축약은 [strength_engine.dart]의
/// `tenGodCategoryOf()`를 그대로 재사용한다(재구현 금지 원칙).
///
/// [집계 범위] `SajuProfile.tenGods`(천간 3개 + 지지 4개, 일간 자신 제외
/// 7칸)와 `SajuProfile.hiddenStems`(년/월/일/시 지지 각각의 지장간 1~3개,
/// 정기/중기/여기 모두)를 합산한다 — 지장간까지 포함해야 "재성이 몇 개
/// 있는가" 같은 질문에 전통 명리학이 실제로 참고하는 범위와 일치한다.
library;

import '../../../home/domain/manseryeok/saju_profile.dart'
    show HiddenStemEntry;
import '../../../home/domain/manseryeok/strength_engine.dart'
    show tenGodCategoryOf;

/// 집계 결과 — 5대 범주별 개수 + 재성 세부(정재/편재) 개수.
class TenGodCategoryCounts {
  const TenGodCategoryCounts({
    required this.counts,
    required this.jeongjaeCount,
    required this.pyeonjaeCount,
  });

  /// key: '비겁' | '식상' | '재성' | '관살' | '인성'.
  final Map<String, int> counts;

  /// 정재(正財) 개수(천간/지지 본기 + 지장간 전체에서).
  final int jeongjaeCount;

  /// 편재(偏財) 개수(천간/지지 본기 + 지장간 전체에서).
  final int pyeonjaeCount;

  /// [category]('비겁'|'식상'|'재성'|'관살'|'인성') 개수를 안전하게 조회한다.
  int of(String category) => counts[category] ?? 0;
}

/// [tenGods](7칸, 본기 기준)와 [hiddenStems](지장간 전체)를 합산해
/// [TenGodCategoryCounts]를 계산한다.
TenGodCategoryCounts computeTenGodCategoryCounts({
  required Map<String, String> tenGods,
  required Map<String, HiddenStemEntry> hiddenStems,
}) {
  final counts = <String, int>{'비겁': 0, '식상': 0, '재성': 0, '관살': 0, '인성': 0};
  var jeongjae = 0;
  var pyeonjae = 0;

  void tally(String tenGod) {
    final category = tenGodCategoryOf(tenGod);
    counts[category] = (counts[category] ?? 0) + 1;
    if (tenGod == '정재') jeongjae++;
    if (tenGod == '편재') pyeonjae++;
  }

  for (final tenGod in tenGods.values) {
    tally(tenGod);
  }
  for (final entry in hiddenStems.values) {
    for (final detail in entry.stems) {
      tally(detail.tenGod);
    }
  }

  return TenGodCategoryCounts(
    counts: counts,
    jeongjaeCount: jeongjae,
    pyeonjaeCount: pyeonjae,
  );
}
