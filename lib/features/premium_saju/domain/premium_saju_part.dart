/// `design_files/saju/v3/report3-parts.jsx`의 `PARTS3` 1:1 포팅 — 8개 PART
/// 메타데이터. 한자(`h`)는 PDF 내부 장식용으로만 쓰고, 앱 화면에는
/// [title]만 노출한다(README §3 한자 금지 원칙).
class PremiumSajuPart {
  const PremiumSajuPart({
    required this.no,
    required this.title,
    required this.from,
    required this.to,
  });

  /// PART 번호(1~8).
  final int no;

  /// 화면에 보이는 한글 이름(README §5 "여덟 개의 이야기" 표).
  final String title;

  /// PDF 기준 시작 페이지(앱 화면에는 노출하지 않음 — 내부 데이터 전용).
  final int from;

  /// PDF 기준 종료 페이지(앱 화면에는 노출하지 않음).
  final int to;

  /// PART 그림 에셋 경로(`part1.png`~`part8.png`).
  String get artAsset => 'assets/premium_saju/art/part$no.png';
}

/// README §5 "여덟 개의 이야기" 표 — PART 1~8.
const List<PremiumSajuPart> kPremiumSajuParts = [
  PremiumSajuPart(no: 1, title: '나의 타고난 운명과 본질', from: 1, to: 10),
  PremiumSajuPart(no: 2, title: '타고난 성격과 재능', from: 11, to: 15),
  PremiumSajuPart(no: 3, title: '직업 · 사업 · 재물운', from: 16, to: 23),
  PremiumSajuPart(no: 4, title: '사랑 · 결혼 · 가족운', from: 24, to: 29),
  PremiumSajuPart(no: 5, title: '평생 운의 흐름과 대운', from: 30, to: 36),
  PremiumSajuPart(no: 6, title: '앞으로의 운세와 시기별 변화', from: 37, to: 42),
  PremiumSajuPart(no: 7, title: '건강 · 생활 · 삶의 균형', from: 43, to: 45),
  PremiumSajuPart(no: 8, title: '나만의 인생 전략과 최종 총평', from: 46, to: 50),
];
