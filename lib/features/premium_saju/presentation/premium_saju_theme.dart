import 'package:flutter/material.dart';

/// 정통종합사주 — 색상 테마 7종 (`design_handoff_review/README.md` §4-1,
/// `design_files/saju/v3/themes3.css` [data-th3] 1:1 포팅).
///
/// 기본 테마는 `sintong`(귀인지도) — navy 배경 + gold 강조의 "심야의 신전" 톤.
/// 이 테마는 정통종합사주 메뉴 28개 화면 전체(+PDF 표지 미리보기)에서만 쓰이고,
/// 앱의 다른 메뉴(AppTheme.light 등)에는 영향을 주지 않는다 — 별도 Theme.of
/// 경로가 아니라 `PremiumSajuTheme.of(context)` 전용 접근자로 읽는다.
enum PremiumSajuThemeId {
  sintong, // 기본 — 귀인지도
  navy, // 미드나잇 네이비
  midnight, // 심야의 신전
  celadon, // 청자의 밤
  dancheong, // 단청
  plum, // 홍매
  ink, // 먹과 금
}

extension PremiumSajuThemeIdLabel on PremiumSajuThemeId {
  /// 06h/13c 색상 선택 카드에 쓰는 한글 이름 (고객 화면 — 한자/영문 금지).
  String get label {
    switch (this) {
      case PremiumSajuThemeId.sintong:
        return '귀인지도';
      case PremiumSajuThemeId.navy:
        return '미드나잇 네이비';
      case PremiumSajuThemeId.midnight:
        return '심야의 신전';
      case PremiumSajuThemeId.celadon:
        return '청자의 밤';
      case PremiumSajuThemeId.dancheong:
        return '단청';
      case PremiumSajuThemeId.plum:
        return '홍매';
      case PremiumSajuThemeId.ink:
        return '먹과 금';
    }
  }

  /// 서버/로컬 저장용 key (`reportTheme`/`appTheme` 상태값, API 전송값).
  String get apiKey => name;

  static PremiumSajuThemeId fromApiKey(String? key) {
    return PremiumSajuThemeId.values.firstWhere(
      (e) => e.apiKey == key,
      orElse: () => PremiumSajuThemeId.sintong,
    );
  }
}

/// 테마 1종의 원색 9개(README §4-1 표 그대로). 파생값(muted/line/line2/card)은
/// [PremiumSajuColors]가 계산해서 제공한다.
@immutable
class PremiumSajuPalette {
  const PremiumSajuPalette({
    required this.navy,
    required this.gold,
    required this.ivory,
    required this.ivory2,
    required this.paper,
    required this.ink,
    required this.tint,
    required this.btn,
    required this.onBtn,
  });

  final Color navy;
  final Color gold;
  final Color ivory;
  final Color ivory2;
  final Color paper;
  final Color ink;
  final Color tint;
  final Color btn;
  final Color onBtn;
}

const Map<PremiumSajuThemeId, PremiumSajuPalette> kPremiumSajuPalettes = {
  // [2026-12 전역 배경 통일 — 정통종합사주 누락분 보정] 귀인지도/정통사주/
  // 궁합지도/복주머니 등은 이미 AppBackground.base(#111C33)로 통일됐는데,
  // 정통종합사주(이 파일) 기본 테마(sintong)만 전용 보라빛 navy(#1E1838)를
  // 써서 누락되어 있었다 — 사용자가 "정통종합사주도 네이비로 전환" 요청.
  // navy/tint 2개 값만 다른 화면과 동일한 톤으로 교체하고(단일 소스라
  // 28화면 전체에 일괄 적용됨), gold/ivory 등 텍스트·강조색은 이미 이
  // 네이비 톤에서도 충분한 대비를 갖고 있어 그대로 유지한다.
  PremiumSajuThemeId.sintong: PremiumSajuPalette(
    navy: Color(0xFF111C33), // (= AppBackground.base, 전역 통일 네이비)
    gold: Color(0xFFF5CF6A),
    ivory: Color(0xFFF8F2E6),
    ivory2: Color(0xFFC4BCDD),
    paper: Color(0xFFF7F2E6),
    ink: Color(0xFF241D3A),
    tint: Color(0xFF1C2A4D), // navy보다 살짝 밝은 톤(상단 라디얼 그라디언트용)
    btn: Color(0xFFFFD23F),
    onBtn: Color(0xFF241B3A),
  ),
  PremiumSajuThemeId.navy: PremiumSajuPalette(
    navy: Color(0xFF0B1326),
    gold: Color(0xFFD4AF37),
    ivory: Color(0xFFF5F5F0),
    ivory2: Color(0xFFB9B9B0),
    paper: Color(0xFFF4F0E7),
    ink: Color(0xFF202634),
    tint: Color(0xFF18243F),
    btn: Color(0xFFD4AF37), // =gold
    onBtn: Color(0xFF0B1326), // =navy
  ),
  PremiumSajuThemeId.midnight: PremiumSajuPalette(
    navy: Color(0xFF160B28),
    gold: Color(0xFFE9C766),
    ivory: Color(0xFFF8F2E6),
    ivory2: Color(0xFFC2B8A8),
    paper: Color(0xFFF7F0E1),
    ink: Color(0xFF2A1F2E),
    tint: Color(0xFF2A1748),
    btn: Color(0xFFE9C766),
    onBtn: Color(0xFF160B28),
  ),
  PremiumSajuThemeId.celadon: PremiumSajuPalette(
    navy: Color(0xFF0D2624),
    gold: Color(0xFFA9DCC2),
    ivory: Color(0xFFEEF5EE),
    ivory2: Color(0xFFA9BDB3),
    paper: Color(0xFFEEF3EA),
    ink: Color(0xFF1C2B25),
    tint: Color(0xFF17403B),
    btn: Color(0xFFA9DCC2),
    onBtn: Color(0xFF0D2624),
  ),
  PremiumSajuThemeId.dancheong: PremiumSajuPalette(
    navy: Color(0xFF0C1C33),
    gold: Color(0xFFEAB54E),
    ivory: Color(0xFFF6EFE2),
    ivory2: Color(0xFFBCB2A2),
    paper: Color(0xFFF8F0E3),
    ink: Color(0xFF1E1A16),
    tint: Color(0xFF17305A),
    btn: Color(0xFFEAB54E),
    onBtn: Color(0xFF0C1C33),
  ),
  PremiumSajuThemeId.plum: PremiumSajuPalette(
    navy: Color(0xFF2A0F21),
    gold: Color(0xFFF0A9BC),
    ivory: Color(0xFFFBEFF1),
    ivory2: Color(0xFFC7AEB5),
    paper: Color(0xFFFBF2EF),
    ink: Color(0xFF2D1A20),
    tint: Color(0xFF4A1A39),
    btn: Color(0xFFF0A9BC),
    onBtn: Color(0xFF2A0F21),
  ),
  PremiumSajuThemeId.ink: PremiumSajuPalette(
    navy: Color(0xFF161616),
    gold: Color(0xFFD8B86A),
    ivory: Color(0xFFF2EEE6),
    ivory2: Color(0xFFB2ADA4),
    paper: Color(0xFFF6F4EF),
    ink: Color(0xFF161514),
    tint: Color(0xFF2A2A28),
    btn: Color(0xFFD8B86A),
    onBtn: Color(0xFF161616),
  ),
};

/// 경고(복주머니 부족 등) 전용 고정 색 — 테마와 무관(README §4-1 "기능 색").
const Color kPremiumSajuWarning = Color(0xFFFF8A6B);

/// 정상 표시 점(자동 연결 등) 전용 고정 색.
const Color kPremiumSajuOk = Color(0xFF4E8B6F);

/// 오행 색(03 무료 미리보기 원국 카드).
const Map<String, Color> kPremiumSajuFiveElements = {
  '목': Color(0xFF4E8B6F),
  '화': Color(0xFFC2553F),
  '토': Color(0xFFB38B3E),
  '금': Color(0xFF8E8A80),
  '수': Color(0xFF3D5F8F),
};

/// 원색 9개 + 파생값(muted/line/line2/card)을 함께 담은 `ThemeExtension`.
/// `Theme.of(context).extension<PremiumSajuColors>()!` 또는
/// [PremiumSajuTheme.of]로 접근한다.
@immutable
class PremiumSajuColors extends ThemeExtension<PremiumSajuColors> {
  const PremiumSajuColors({
    required this.id,
    required this.navy,
    required this.gold,
    required this.ivory,
    required this.ivory2,
    required this.paper,
    required this.ink,
    required this.tint,
    required this.btn,
    required this.onBtn,
  });

  factory PremiumSajuColors.of(PremiumSajuThemeId id) {
    final p = kPremiumSajuPalettes[id]!;
    return PremiumSajuColors(
      id: id,
      navy: p.navy,
      gold: p.gold,
      ivory: p.ivory,
      ivory2: p.ivory2,
      paper: p.paper,
      ink: p.ink,
      tint: p.tint,
      btn: p.btn,
      onBtn: p.onBtn,
    );
  }

  final PremiumSajuThemeId id;
  final Color navy;
  final Color gold;
  final Color ivory;
  final Color ivory2;
  final Color paper;
  final Color ink;
  final Color tint;
  final Color btn;
  final Color onBtn;

  /// `--muted`/`--ivory2`(화면용) — ivory 88% (themes3.css "선명하게 v3.4" 보정값).
  Color get muted => ivory.withValues(alpha: 0.88);

  /// `--line` — gold 26%. 카드 아닌 일반 구분선/강조 테두리.
  Color get line => gold.withValues(alpha: 0.26);

  /// `--line2` — ivory 10%. 일반 보더.
  Color get line2 => ivory.withValues(alpha: 0.10);

  /// 카드 테두리 — ivory 14% (README §4-4 "카드: 테두리 1px ivory 14%").
  Color get cardBorder => ivory.withValues(alpha: 0.14);

  /// `--card` — ivory 4.5%.
  Color get card => ivory.withValues(alpha: 0.045);

  /// 화면 배경 라디얼 그라디언트(README §4-1) — 상단 20%/0%에 tint, 우하단에
  /// gold 8%, 바탕은 navy.
  Decoration get screenBackground => BoxDecoration(
    gradient: RadialGradient(
      center: const Alignment(-0.6, -1.0),
      radius: 1.3,
      colors: [tint, navy.withValues(alpha: 0)],
    ),
    color: navy,
  );

  @override
  PremiumSajuColors copyWith({
    PremiumSajuThemeId? id,
    Color? navy,
    Color? gold,
    Color? ivory,
    Color? ivory2,
    Color? paper,
    Color? ink,
    Color? tint,
    Color? btn,
    Color? onBtn,
  }) {
    return PremiumSajuColors(
      id: id ?? this.id,
      navy: navy ?? this.navy,
      gold: gold ?? this.gold,
      ivory: ivory ?? this.ivory,
      ivory2: ivory2 ?? this.ivory2,
      paper: paper ?? this.paper,
      ink: ink ?? this.ink,
      tint: tint ?? this.tint,
      btn: btn ?? this.btn,
      onBtn: onBtn ?? this.onBtn,
    );
  }

  @override
  PremiumSajuColors lerp(ThemeExtension<PremiumSajuColors>? other, double t) {
    if (other is! PremiumSajuColors) return this;
    return PremiumSajuColors(
      id: t < 0.5 ? id : other.id,
      navy: Color.lerp(navy, other.navy, t)!,
      gold: Color.lerp(gold, other.gold, t)!,
      ivory: Color.lerp(ivory, other.ivory, t)!,
      ivory2: Color.lerp(ivory2, other.ivory2, t)!,
      paper: Color.lerp(paper, other.paper, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      tint: Color.lerp(tint, other.tint, t)!,
      btn: Color.lerp(btn, other.btn, t)!,
      onBtn: Color.lerp(onBtn, other.onBtn, t)!,
    );
  }
}

/// 정통종합사주 전용 글꼴/반경/간격 상수(README §4-2~4-4).
class PremiumSajuTokens {
  PremiumSajuTokens._();

  // 글꼴 — 기존 앱 번들과 동일한 Pretendard, 제목만 Noto Serif KR.
  static const String fontUi = 'Pretendard';
  static const String fontDisplay = 'NotoSerifKR';

  // 반경
  static const double radiusCard = 12;
  static const double radiusSheetTop = 22;
  static const double radiusPill = 999;

  // 버튼
  static const double buttonHeight = 52;
  static const double ghostButtonMinHeight = 44;
  static const double iconCircleSize = 40;
  static const double chipMinHeight = 38;

  // 글자 크기
  static const double screenTitleSize = 25; // a3-title
  static const double bodySize = 14.5; // a3-body
  static const double smallBodySize = 12.5;
  static const double labelSize = 13.5; // a3-label
  static const double chipFontSize = 12.5;
  static const double buttonFontSize = 15;
  static const double headerTitleSize = 13; // 상단바 제목

  // 애니메이션
  static const Duration sheenDuration = Duration(milliseconds: 4500);
  static const Duration pulseDuration = Duration(milliseconds: 3200);
  static const Duration fadeDuration = Duration(milliseconds: 1200);
  static const Duration sigilSpinFast = Duration(seconds: 40);
  static const Duration sigilSpinSlow = Duration(seconds: 90);
}

/// 정통종합사주 전용 `ThemeData` 빌더 — 화면 최상위(MaterialApp이 아니라
/// 각 화면/네비게이터를 감싸는 지점)에 `Theme(data: PremiumSajuTheme.build(id), ...)`
/// 로 씌운다. 앱의 전역 `AppTheme.light`는 건드리지 않는다.
class PremiumSajuTheme {
  PremiumSajuTheme._();

  static ThemeData build(PremiumSajuThemeId id) {
    final colors = PremiumSajuColors.of(id);
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: PremiumSajuTokens.fontUi,
      scaffoldBackgroundColor: colors.navy,
      colorScheme: ColorScheme.dark(
        primary: colors.gold,
        secondary: colors.btn,
        surface: colors.navy,
        onSurface: colors.ivory,
        error: kPremiumSajuWarning,
      ),
      extensions: [colors],
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
    );
  }

  /// `Theme.of(context).extension<PremiumSajuColors>()!`의 축약형. 반드시
  /// [build]로 씌운 서브트리 안에서만 호출한다.
  static PremiumSajuColors of(BuildContext context) {
    final ext = Theme.of(context).extension<PremiumSajuColors>();
    assert(
      ext != null,
      'PremiumSajuTheme.of(context)는 PremiumSajuTheme.build()로 감싼 '
      '서브트리 안에서만 호출해야 합니다.',
    );
    return ext ?? PremiumSajuColors.of(PremiumSajuThemeId.sintong);
  }
}
