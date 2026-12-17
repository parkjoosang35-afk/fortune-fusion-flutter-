/// [귀인지도 수정요청 1 — 전문 용어 가독성 개선] 일간·식상·재성·일지·십성·
/// 합충·비견·겁재·비화 등 전문 용어가 그대로 노출되어 일반 사용자가 이해하기
/// 어렵다는 리포트에 따라, 용어를 터치하면 쉬운 설명을 보여주는 용어 사전.
///
/// `lib/features/saju_renewal/data/saju_term_dictionary.dart`(admin_web
/// `interpret-term-dictionary.ts`의 1:1 이식)와 같은 패턴을 따르되, 그
/// 사전은 saju_renewal 서버 응답(`[[termKey|..]]` 마크업)과 termKey가 반드시
/// 일치해야 하는 별도 계약이라 귀인지도가 직접 재사용/증설할 수 없다
/// (termKey 1개라도 추가하면 서버-클라이언트 계약을 벗어난 "임의 사전"이
/// 됨). 귀인지도의 용어는 서버가 아니라 이 앱(`guinji_reasons.dart`,
/// `guinji_h4_sheets.dart`, `guinji_deep_result_screen.dart`)이 직접 만든
/// 고정 한국어 문장 안에 있으므로, 같은 "탭하면 쉬운 설명" 메커니즘을
/// 귀인지도 전용 사전/termKey로 독립적으로 둔다(가짜 데이터 금지 원칙과는
/// 무관 — 이 사전 자체가 설명 콘텐츠의 실체이며 외부 엔진 값을 흉내 내지
/// 않는다).
library;

class GuinjiTermEntry {
  const GuinjiTermEntry({
    required this.termKey,
    required this.sheetTitle,
    required this.note,
  });

  final String termKey;

  /// 시트 제목 — 탭했을 때 보여줄 한자 병기 용어.
  final String sheetTitle;

  /// 쉬운 설명 1~2문장.
  final String note;
}

const List<GuinjiTermEntry> kGuinjiTermDictionary = [
  GuinjiTermEntry(
    termKey: 'ilgan',
    sheetTitle: '일간 (日干)',
    note:
        '태어난 날의 하늘 기운(천간)으로, 사주에서 "나 자신"을 나타내는 중심 글자예요. '
        '두 사람의 일간이 서로 어떤 오행 관계인지가 궁합 판정의 출발점이 돼요.',
  ),
  GuinjiTermEntry(
    termKey: 'ilji',
    sheetTitle: '일지 (日支)',
    note:
        '태어난 날의 땅 기운(지지)으로, 배우자·가장 가까운 관계의 자리를 뜻해요. '
        '두 사람의 일지가 합을 이루면 자연스럽게 끌리고, 충을 이루면 부딪히기 쉬워요.',
  ),
  GuinjiTermEntry(
    termKey: 'siksang',
    sheetTitle: '식상 (食傷)',
    note: '내가 표현하고 베푸는 기운이에요. 재능·말솜씨·돌봄처럼 밖으로 흘러나가는 에너지를 뜻해요.',
  ),
  GuinjiTermEntry(
    termKey: 'jaesung',
    sheetTitle: '재성 (財星)',
    note:
        '내가 다루고 관리하는 대상(돈·결과물 등)을 나타내는 기운이에요. '
        '식상이 만든 것을 재성이 결실로 거둬들이는 흐름이 자연스러운 조합이에요.',
  ),
  GuinjiTermEntry(
    termKey: 'sipseong',
    sheetTitle: '십성 (十星)',
    note:
        '두 사람의 기운을 10가지 역할(비견·식상·재성·관성·인성 등)로 나눠 보는 분류예요. '
        '어떤 십성이 강한지에 따라 관계의 색깔이 달라져요.',
  ),
  GuinjiTermEntry(
    termKey: 'hap',
    sheetTitle: '합 (合)',
    note: '두 기운이 서로 끌어당겨 하나로 뭉치는 작용이에요. 자연스럽게 가까워지는 힘을 뜻해요.',
  ),
  GuinjiTermEntry(
    termKey: 'chung',
    sheetTitle: '충 (沖)',
    note: '두 기운이 정반대로 부딪히는 작용이에요. 긴장과 변화를 만들지만 나쁘기만 한 건 아니에요.',
  ),
  GuinjiTermEntry(
    termKey: 'hapchung',
    sheetTitle: '합충 (合沖)',
    note:
        '합(끌어당김)과 충(부딪힘)을 함께 이르는 말이에요. 합이 많으면 관계가 편안하고, '
        '충이 많으면 자극과 변화가 많은 관계가 돼요.',
  ),
  GuinjiTermEntry(
    termKey: 'bigyeon',
    sheetTitle: '비견 (比肩)',
    note: '나와 같은 기운의 십성이에요. 서로를 동료처럼 느끼게 하고, 자기 기준이 뚜렷해지는 힘이에요.',
  ),
  GuinjiTermEntry(
    termKey: 'geopjae',
    sheetTitle: '겁재 (劫財)',
    note:
        '비견과 비슷하게 나와 같은 결의 기운이지만 조금 더 경쟁적인 성격이에요. '
        '함께 있으면 서로 자극을 주고받는 사이가 되기 쉬워요.',
  ),
  GuinjiTermEntry(
    termKey: 'bihwa',
    sheetTitle: '비화 (比和)',
    note: '두 사람의 일간 오행이 똑같은 관계예요. 결이 비슷해 서로의 입장을 가장 잘 이해해요.',
  ),
  GuinjiTermEntry(
    termKey: 'gwanseong',
    sheetTitle: '관성 (官星)',
    note:
        '나를 다듬고 통제하는 기운이에요. 책임감·규율을 뜻하지만, 강하면 상대를 이끌거나 '
        '압박하려는 긴장감이 생기기도 해요.',
  ),
];

GuinjiTermEntry? guinjiTermLookup(String termKey) {
  for (final e in kGuinjiTermDictionary) {
    if (e.termKey == termKey) return e;
  }
  return null;
}
