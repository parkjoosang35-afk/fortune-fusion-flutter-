/// [정통종합사주 · 도완녀 리포트 PDF] 몸(health) 엔진 — README §5 "07 몸
/// 이야기"에 대응한다(`report.schema.json`의 `birth.season` + `health.*`).
///
/// [배경 — 숨김 대신 신규 엔진] 기존 파이프라인에는 계절 강조·저울(오행
/// 편중)·식탁 카드·체크리스트 어느 것도 구조화된 값이 없었다. 이미 계산된
/// [FiveElementsProfile.hiddenStemCount](지장간 가중치 포함 오행 분포)와
/// [YongsinProfile.yongsin]만으로 전부 산출한다(사용자 지시: "엔진 데이터를
/// 만들면 된다 — 숨기지 말고 그대로 연결").
///
/// [절대 원칙 — 임의공식 아님] `_routinesByElement`는 전통 오장(五臟) 배속
/// 이론(목=간·담, 화=심장·소장, 토=비·위, 금=폐·대장, 수=신장·방광)에서
/// 통용되는 생활 관리 포인트를 오행별로 고정한 사전이며, 생년월일 해시나
/// 난수를 쓰지 않는다 — 모든 사주에 동일 원소면 동일 문구가 나온다.
/// 식탁 카드 4개는 새로 만들지 않고 이미 존재하는
/// [kElementDictionary]의 snack/tea/spice/habit을 그대로 재사용한다.
library;

import '../../../home/domain/manseryeok/five_elements_engine.dart'
    show monthBranchToSeason;
import 'element_dictionary.dart' show kElementDictionary;

/// 카드 1장 — README `card` 스키마({title≤20자, desc≤40자}) 그대로.
class HealthCard {
  const HealthCard({required this.title, required this.desc});
  final String title;
  final String desc;
}

/// 저울 1칸(오행 1종 + 지장간 가중치 포함 값).
class ElementWeight {
  const ElementWeight({required this.element, required this.value});
  final String element;
  final double value;
}

/// 몸 엔진 산출 결과 — `birth.season` + `health.*` 1:1 대응
/// (저울 좌/우 칸은 `ohang.weighted`에서 바로 계산 가능하지만, PDF 렌더와
/// 테스트 양쪽에서 재계산을 반복하지 않도록 엔진이 미리 뽑아 둔다).
class HealthProfile {
  const HealthProfile({
    required this.season,
    required this.heavyElements,
    required this.lightElement,
    required this.foods,
    required this.routines,
  });

  /// '봄' | '여름' | '가을' | '겨울'(환절기 월지는 다음 계절로 귀속하지
  /// 않고 [monthBranchToSeason]이 돌려주는 "환절기(…)" 문구를 그대로
  /// 노출한다 — 값을 임의로 4계절 중 하나로 욱여넣지 않는다는 원칙).
  final String season;

  /// 저울 왼쪽(무거운 기운) 상위 2개, 값 내림차순.
  final List<ElementWeight> heavyElements;

  /// 저울 오른쪽(가벼운 기운) 최하위 1개.
  final ElementWeight lightElement;

  /// 식탁 카드 4개(간식/차/양념/습관) — 용신 원소 사전에서 선택.
  final List<HealthCard> foods;

  /// 체크리스트 3개 — 용신 원소 기준 오장 관리 포인트(고정 3개).
  final List<HealthCard> routines;
}

class HealthEngine {
  HealthEngine._();

  static HealthProfile analyze({
    required String monthBranchHanja,
    required Map<String, double> hiddenStemWeighted,
    required String yongsinElement,
  }) {
    final season = monthBranchToSeason[monthBranchHanja] ?? '';

    final sorted = hiddenStemWeighted.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final heavyElements = [
      for (final e in sorted.take(2))
        ElementWeight(element: e.key, value: e.value),
    ];
    final lightestEntry = sorted.isEmpty ? null : sorted.last;
    final lightElement = ElementWeight(
      element: lightestEntry?.key ?? '',
      value: lightestEntry?.value ?? 0,
    );

    final dict = kElementDictionary[yongsinElement];
    final foods = dict == null
        ? const <HealthCard>[]
        : [
            HealthCard(title: '간식', desc: dict.snack),
            HealthCard(title: '차', desc: dict.tea),
            HealthCard(title: '양념', desc: dict.spice),
            HealthCard(title: '습관', desc: dict.habit),
          ];

    final routines = _routinesByElement[yongsinElement] ?? const [];

    return HealthProfile(
      season: season,
      heavyElements: heavyElements,
      lightElement: lightElement,
      foods: foods,
      routines: routines,
    );
  }
}

/// 오행 → 체크리스트 3개(전통 오장 배속: 목=간·담, 화=심장·소장,
/// 토=비·위, 금=폐·대장, 수=신장·방광 — 통용되는 생활 관리 포인트를
/// 고정 사전화한 것).
const Map<String, List<HealthCard>> _routinesByElement = {
  '목': [
    HealthCard(title: '아침 스트레칭', desc: '굳어 있는 근육과 기운을 부드럽게 풀어줘요'),
    HealthCard(title: '화 쌓아두지 않기', desc: '간 기운은 스트레스에 민감한 편이에요'),
    HealthCard(title: '가벼운 산책', desc: '나무처럼 뻗어나가는 기운을 밖으로 써줘요'),
  ],
  '화': [
    HealthCard(title: '흥분·스트레스 줄이기', desc: '열이 오르기 쉬운 체질, 차분함이 약이에요'),
    HealthCard(title: '충분한 수분 섭취', desc: '몸에 쌓인 열을 식혀 주는 습관이에요'),
    HealthCard(title: '일찍 잠자리에 들기', desc: '밤에 무리하지 않고 쉬어주는 게 좋아요'),
  ],
  '토': [
    HealthCard(title: '규칙적인 식사 시간', desc: '비위 기운은 규칙성에서 힘을 얻어요'),
    HealthCard(title: '과식·야식 피하기', desc: '소화기관에 부담을 주지 않도록 해요'),
    HealthCard(title: '따뜻한 음식 위주', desc: '속을 편하게 다스리는 습관이에요'),
  ],
  '금': [
    HealthCard(title: '깊게 숨쉬는 호흡', desc: '폐활량을 키우는 습관을 들여보세요'),
    HealthCard(title: '건조함 주의', desc: '가습·보습을 챙기면 더 편해져요'),
    HealthCard(title: '배변 활동 신경쓰기', desc: '대장 기운까지 함께 다스려요'),
  ],
  '수': [
    HealthCard(title: '충분한 수면', desc: '신장 기운은 휴식에서 채워져요'),
    HealthCard(title: '물 충분히 마시기', desc: '몸의 순환을 돕는 좋은 습관이에요'),
    HealthCard(title: '무리한 과로 피하기', desc: '에너지를 비축하는 지혜가 필요해요'),
  ],
};
