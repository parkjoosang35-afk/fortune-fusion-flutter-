/// [정통종합사주 · 도완녀 리포트 PDF] 챕터 보조 카드 엔진 — README §5 "02 10년
/// 문턱 고리"의 `llm.ch2.strength`/`llm.ch2.caution`과 "09 처방전"의
/// `llm.ch9.extra`에 대응한다.
///
/// [배경] README는 이 두 필드를 "llm" 네임스페이스(해석 생성값)로 분류하지만,
/// 실제로는 이미 계산된 [StrengthProfile.verdict]와 [YongsinProfile.yongsin]
/// 만으로 결정되는 고정 문구다. 숨기거나 LLM 호출에 의존하지 않고, 두 값
/// 각각에 대해 전통 억부법 통념을 그대로 코드화한 고정 사전으로 채운다
/// (사용자 지시: "엔진을 만들어서 완전 무결하게").
library;

/// 카드 1장 — README `card` 스키마({title≤20자, desc≤40자}) 그대로.
class ChapterCard {
  const ChapterCard({required this.title, required this.desc});
  final String title;
  final String desc;
}

/// 신강/신약/중화 → "힘" 카드(현재 가진 기운의 장점을 짚는 고정 문구).
const Map<String, ChapterCard> _strengthCard = {
  '신강': ChapterCard(title: '뚜렷한 추진력', desc: '스스로 판을 끌고 가는 힘이 강한 편이에요'),
  '신약': ChapterCard(title: '섬세한 적응력', desc: '주변과 발맞추며 기회를 살리는 힘이 있어요'),
  '중화': ChapterCard(title: '균형 잡힌 중심', desc: '어느 쪽으로도 치우치지 않는 안정감이 강점이에요'),
};

/// 신강/신약/중화 → "살펴볼 점" 카드(주의할 흐름을 짚는 고정 문구).
const Map<String, ChapterCard> _cautionCard = {
  '신강': ChapterCard(title: '속도 조절', desc: '밀어붙이기 전에 주변을 한 번 더 살펴보세요'),
  '신약': ChapterCard(title: '무리한 확장 주의', desc: '체력과 자원을 넘어서는 일은 천천히 가세요'),
  '중화': ChapterCard(title: '결정의 때', desc: '균형이 좋은 만큼 결단이 늦어지지 않게 주의하세요'),
};

/// 용신 원소 → "처방전 추가 당부" 1칸(§5-1 색/방향/숫자/습관 사전에 이미
/// 포함되지 않은, 생활 속 한 줄 당부 — 오행별 전통 통념을 짧게 고정).
const Map<String, ChapterCard> _yongsinExtraCard = {
  '목': ChapterCard(title: '성장의 시간 주기', desc: '당장 결과보다 꾸준한 성장에 무게를 두세요'),
  '화': ChapterCard(title: '밝힐 땐 확실히', desc: '표현하고 나눌 때 기운이 더 잘 풀려요'),
  '토': ChapterCard(title: '중심 잡는 루틴', desc: '규칙적인 생활이 곧 좋은 기운의 바탕이에요'),
  '금': ChapterCard(title: '정리와 결단', desc: '불필요한 것을 덜어낼 때 기운이 맑아져요'),
  '수': ChapterCard(title: '흐름을 따라가기', desc: '막지 않고 흘러가게 둘 때 더 잘 풀려요'),
};

class ChapterCardEngine {
  ChapterCardEngine._();

  static ChapterCard strengthCardOf(String strengthVerdict) =>
      _strengthCard[strengthVerdict] ??
      const ChapterCard(title: '나만의 기운', desc: '타고난 기질이 삶의 바탕이 되어 줘요');

  static ChapterCard cautionCardOf(String strengthVerdict) =>
      _cautionCard[strengthVerdict] ??
      const ChapterCard(title: '꾸준함이 열쇠', desc: '서두르지 않고 쌓아가면 좋은 결과로 이어져요');

  static ChapterCard yongsinExtraCardOf(String yongsinElement) =>
      _yongsinExtraCard[yongsinElement] ??
      const ChapterCard(title: '나만의 속도', desc: '스스로에게 맞는 리듬을 찾아가 보세요');
}
