/// 정통종합사주(도완녀 9섹션 리포트)의 "아홉 개 이야기" 구조 — 01 소개,
/// 10 요약, 10b 이야기 상세, 11 풀이 열람 화면 전체가 이 리스트 하나를
/// 공유한다.
///
/// `saju_engine/ai_layer/dowanyeo_v2/dowanyeo_sections.py`의
/// `DOWANYEO_SECTIONS`(9개, `part_no` 1~9) 및 `design_files/dowannyeo/
/// report.json`의 `sections`, `design_files/귀인지도 정통종합사주 ·
/// 도완녀 풀이.html`의 `NO`/`ART` 배열을 1:1로 포팅했다.
///
/// [2026-12 정리] 예전에는 이 Story(9개) 외에 폐기된 premium_saju_v2용
/// 8-PART 축(`kPremiumSajuParts`)이 01/10/10b 화면에 따로 쓰이며 "아홉
/// 번째 이야기(도완녀의 살림 처방 · 마지막 당부)"가 통째로 빠지는 버그가
/// 있었다. 지금은 백엔드가 dowanyeo_v2(9섹션) 단일 체계로 확정되어, 모든
/// premium_saju 화면이 이 Story(9개) 하나만 기준으로 삼는다 — 8-PART
/// 체계(옛 `premium_saju_part.dart`)는 삭제했다.
class PremiumSajuStory {
  const PremiumSajuStory({
    required this.no,
    required this.title,
    required this.ordinal,
    required this.artAsset,
    required this.teaser,
  });

  /// 이야기 번호(1~9). `saju_engine/ai_layer/dowanyeo_v2/dowanyeo_sections.py`
  /// `DOWANYEO_SECTIONS`의 `part_no`(1~9)와 1:1 대응 — 백엔드 섹션 순서가
  /// 바뀌면 이 리스트도 같이 바꿔야 한다.
  final int no;

  /// 화면에 보이는 한글 제목. `dowanyeo_sections.py`의 `pdf_title`과 동일한
  /// 문구를 쓴다(09 진행 화면/실제 리포트 본문과 호칭이 어긋나지 않도록).
  final String title;

  /// "첫째 이야기" ~ "마지막 이야기" 레이블(원본 HTML의 `NO` 배열과 동일).
  final String ordinal;

  /// 그림 에셋 경로. 원본 HTML의 `ART` 배열을 그대로 따른다 — PART 그림을
  /// 번호 순서가 아니라 이야기 분위기에 맞춰 재배치해 쓴다(원본 설계 그대로).
  final String artAsset;

  /// 10b 이야기 상세 화면에서 보여줄 한 줄 소개(`dowanyeo_sections.py`의
  /// `section_brief`를 고객용으로 짧게 다듬은 요약 — section_brief 원문은
  /// LLM 프롬프트 전용이라 그대로 노출하지 않는다).
  final String teaser;
}

/// `design_files/dowannyeo/report.json`의 `sections`(9개) 1:1 포팅.
const List<PremiumSajuStory> kPremiumSajuStories = [
  PremiumSajuStory(
    no: 1,
    title: '여는 글',
    ordinal: '첫째 이야기',
    artAsset: 'assets/premium_saju/art/hero.png',
    teaser: '도완녀가 선생님을 맞이하며 이 풀이를 읽는 법을 먼저 안내해요.',
  ),
  PremiumSajuStory(
    no: 2,
    title: '선생님은 이런 분입니다',
    ordinal: '둘째 이야기',
    artAsset: 'assets/premium_saju/art/part2.png',
    teaser: '타고난 성격과 재능, 그리고 약점까지 이유와 위로를 담아 그려요.',
  ),
  PremiumSajuStory(
    no: 3,
    title: '선생님 안의 다섯 기운',
    ordinal: '셋째 이야기',
    artAsset: 'assets/premium_saju/art/part7.png',
    teaser: '오행의 균형을 숫자가 아니라 사람의 모습으로 풀어서 설명해요.',
  ),
  PremiumSajuStory(
    no: 4,
    title: '돈 이야기',
    ordinal: '넷째 이야기',
    artAsset: 'assets/premium_saju/art/part3.png',
    teaser: '돈을 대하는 습관과 재물운의 흐름을 짚어 드려요.',
  ),
  PremiumSajuStory(
    no: 5,
    title: '일 이야기',
    ordinal: '다섯째 이야기',
    artAsset: 'assets/premium_saju/art/part6.png',
    teaser: '직업·사업의 적성과 앞으로의 변화 시기를 함께 봐요.',
  ),
  PremiumSajuStory(
    no: 6,
    title: '사람과 사랑 이야기',
    ordinal: '여섯째 이야기',
    artAsset: 'assets/premium_saju/art/part4.png',
    teaser: '사랑·결혼·인간관계에서 선생님만의 흐름을 이야기해요.',
  ),
  PremiumSajuStory(
    no: 7,
    title: '몸 이야기',
    ordinal: '일곱째 이야기',
    artAsset: 'assets/premium_saju/art/part1.png',
    teaser: '체질과 생활 습관, 몸의 균형을 챙기는 법을 전해 드려요.',
  ),
  PremiumSajuStory(
    no: 8,
    title: '인생의 계절',
    ordinal: '여덟째 이야기',
    artAsset: 'assets/premium_saju/art/part5.png',
    teaser: '평생 운의 큰 흐름과 대운의 시기별 변화를 짚어 드려요.',
  ),
  PremiumSajuStory(
    no: 9,
    title: '도완녀의 살림 처방 · 마지막 당부',
    ordinal: '마지막 이야기',
    artAsset: 'assets/premium_saju/art/part8.png',
    teaser: '일상에서 챙기면 좋은 처방과 선생님께 드리는 마지막 당부예요.',
  ),
];

/// 이야기 번호(1~9)로 [PremiumSajuStory]를 바로 찾는 헬퍼 — 10b/11 화면이
/// `PremiumSajuStory` 객체 자체를 주고받으므로 번호만 있는 경우에 쓴다.
PremiumSajuStory premiumSajuStoryByNo(int no) =>
    kPremiumSajuStories.firstWhere((s) => s.no == no);
