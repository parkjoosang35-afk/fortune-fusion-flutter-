/// 11 "풀이 열람"(반응형 스크롤) 화면 전용 — 실제 읽기 콘텐츠의
/// "아홉 개 이야기" 구조.
///
/// ⚠️ [kPremiumSajuParts]의 "여덟 개 PART"(README §5 "여덟 개의 이야기" 표)와는
/// **서로 다른 분류축**이다.
/// - PART(8개): 01 소개 · 10 요약 · 10b PART 상세 화면에서 쓰는 "PDF 챕터
///   탐색" 단위(`report3-parts.jsx`의 `PARTS3`, "PART n / 08" 라벨).
/// - Story(9개, 이 파일): 11 화면에서 실제로 읽는 글 흐름 단위. 디자인
///   원본 `design_files/dowannyeo/report.json`의 `sections`(9개) 및
///   `design_files/귀인지도 정통종합사주 · 도완녀 풀이.html`의
///   `NO`/`ART` 배열을 1:1로 포팅했다.
///
/// 과거 구현은 이 Story 구조를 따로 두지 않고 11 화면에서 [kPremiumSajuParts]
/// (8개)를 그대로 재사용하며 "첫째~마지막" 라벨만 덧붙였던 버그가 있었다
/// — 실제로는 아홉 번째 이야기("도완녀의 살림 처방 · 마지막 당부")가
/// 통째로 빠져 있었다. 이 파일로 올바른 9개 구조를 분리했다.
class PremiumSajuStory {
  const PremiumSajuStory({
    required this.no,
    required this.title,
    required this.ordinal,
    required this.artAsset,
  });

  /// 이야기 번호(1~9).
  final int no;

  /// 화면에 보이는 한글 제목.
  final String title;

  /// "첫째 이야기" ~ "마지막 이야기" 레이블(원본 HTML의 `NO` 배열과 동일).
  final String ordinal;

  /// 그림 에셋 경로. 원본 HTML의 `ART` 배열을 그대로 따른다 — PART 그림을
  /// 번호 순서가 아니라 이야기 분위기에 맞춰 재배치해 쓴다(원본 설계 그대로).
  final String artAsset;
}

/// `design_files/dowannyeo/report.json`의 `sections`(9개) 1:1 포팅.
const List<PremiumSajuStory> kPremiumSajuStories = [
  PremiumSajuStory(
    no: 1,
    title: '여는 글',
    ordinal: '첫째 이야기',
    artAsset: 'assets/premium_saju/art/hero.png',
  ),
  PremiumSajuStory(
    no: 2,
    title: '선생님은 이런 분입니다',
    ordinal: '둘째 이야기',
    artAsset: 'assets/premium_saju/art/part2.png',
  ),
  PremiumSajuStory(
    no: 3,
    title: '선생님 안의 다섯 기운',
    ordinal: '셋째 이야기',
    artAsset: 'assets/premium_saju/art/part7.png',
  ),
  PremiumSajuStory(
    no: 4,
    title: '돈 이야기',
    ordinal: '넷째 이야기',
    artAsset: 'assets/premium_saju/art/part3.png',
  ),
  PremiumSajuStory(
    no: 5,
    title: '일 이야기',
    ordinal: '다섯째 이야기',
    artAsset: 'assets/premium_saju/art/part6.png',
  ),
  PremiumSajuStory(
    no: 6,
    title: '사람과 사랑 이야기',
    ordinal: '여섯째 이야기',
    artAsset: 'assets/premium_saju/art/part4.png',
  ),
  PremiumSajuStory(
    no: 7,
    title: '몸 이야기',
    ordinal: '일곱째 이야기',
    artAsset: 'assets/premium_saju/art/part1.png',
  ),
  PremiumSajuStory(
    no: 8,
    title: '인생의 계절',
    ordinal: '여덟째 이야기',
    artAsset: 'assets/premium_saju/art/part5.png',
  ),
  PremiumSajuStory(
    no: 9,
    title: '도완녀의 살림 처방 · 마지막 당부',
    ordinal: '마지막 이야기',
    artAsset: 'assets/premium_saju/art/part8.png',
  ),
];

/// 10b PART 상세("풀이서에서 읽기")에서 11 화면으로 넘어갈 때 어느 이야기로
/// 스크롤할지 정하는 근사 매핑.
///
/// PART(8개)와 Story(9개)는 원본 디자인에도 공식 1:1 대응표가 없다 —
/// PART는 "PDF 페이지 묶음" 축, Story는 "글 흐름" 축으로 서로 다른
/// 분류 기준이기 때문이다. 아래는 제목 의미가 가장 가까운 이야기를
/// 고른 근사치이며, 추후 서버 콘텐츠 연동 시 실제 페이지-이야기 매핑으로
/// 교체될 수 있다.
const Map<int, int> kPremiumSajuPartToStoryNo = {
  1: 2, // 나의 타고난 운명과 본질 → 선생님은 이런 분입니다
  2: 3, // 타고난 성격과 재능 → 선생님 안의 다섯 기운
  3: 4, // 직업 · 사업 · 재물운 → 돈 이야기
  4: 6, // 사랑 · 결혼 · 가족운 → 사람과 사랑 이야기
  5: 8, // 평생 운의 흐름과 대운 → 인생의 계절
  6: 8, // 앞으로의 운세와 시기별 변화 → 인생의 계절
  7: 7, // 건강 · 생활 · 삶의 균형 → 몸 이야기
  8: 9, // 나만의 인생 전략과 최종 총평 → 도완녀의 살림 처방 · 마지막 당부
};
