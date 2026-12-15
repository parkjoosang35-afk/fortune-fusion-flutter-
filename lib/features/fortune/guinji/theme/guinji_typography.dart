// ═══════════════════════════════════════════════════════════════
// SINTONG TYPOGRAPHY — Font Families + Semantic Scale
// 귀인지도 소원방 · Design System v2.0 (야명 등불 리디자인)
//
// [폰트 전환 — 2026-12] 제목 계열 NotoSerifKR(세리프 900) -> Pretendard 700.
// 신규 디자인은 화면에 한자를 쓰지 않으므로 `hanja` 스타일은 더 이상
// 사용하지 않는다(단, 하위 호환을 위해 필드 자체는 삭제하지 않음).
//
// 사용법:
//   Text('관상', style: GuinjiType.displayLg)
//   Text('SINTONG · N°02', style: GuinjiType.mono)
// ═══════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'guinji_colors.dart';

class GuinjiType {
  GuinjiType._();

  // ── Font families (pubspec.yaml에 등록된 이름과 일치해야 함) ──
  // [폰트 전환 — 2026-12] NotoSerifKR -> Pretendard. 신규 디자인은
  // 제목까지 포함해 전부 Pretendard를 쓴다(세리프/한자 인장 폐기).
  static const String display = 'Pretendard'; // 700 · Hero, page titles
  static const String body = 'Pretendard'; // 400/700 · 본문
  static const String ui = 'Pretendard'; // 400-700 · 버튼, 칩
  static const String monoFamily = 'IBMPlexMono'; // 500 · UPPERCASE 메타 라벨

  // ── Semantic text styles ──────────────────────────────────

  /// Hero title. 24/1.2, 700, tight -0.02em
  static TextStyle displayXl = TextStyle(
    fontFamily: display, fontWeight: FontWeight.w700,
    fontSize: 24, height: 1.2, letterSpacing: -0.48,
    color: GuinjiColors.fg,
  );

  /// Page title. 21/1.25, 700, tight
  static TextStyle displayLg = TextStyle(
    fontFamily: display, fontWeight: FontWeight.w700,
    fontSize: 21, height: 1.25, letterSpacing: -0.42,
    color: GuinjiColors.fg,
  );

  /// Section h1. 19/1.3, 700
  static TextStyle h1 = TextStyle(
    fontFamily: display, fontWeight: FontWeight.w700,
    fontSize: 19, height: 1.3, letterSpacing: -0.38,
    color: GuinjiColors.fg,
  );

  /// Section h2. 17/1.3, 700
  static TextStyle h2 = TextStyle(
    fontFamily: display, fontWeight: FontWeight.w700,
    fontSize: 17, height: 1.3, letterSpacing: -0.34,
    color: GuinjiColors.fg,
  );

  /// Card title. Pretendard 15/1.4, 700
  static TextStyle cardTitle = TextStyle(
    fontFamily: body, fontWeight: FontWeight.w700,
    fontSize: 15, height: 1.4,
    color: GuinjiColors.fg,
  );

  /// Body text. Pretendard 15/1.6, 400 (읽기 텍스트)
  static TextStyle bodyText = TextStyle(
    fontFamily: body, fontWeight: FontWeight.w400,
    fontSize: 15, height: 1.6,
    color: GuinjiColors.fg2,
  );

  /// Body small. 13/1.72 for card copy
  static TextStyle bodySmall = TextStyle(
    fontFamily: body, fontWeight: FontWeight.w400,
    fontSize: 13, height: 1.72,
    color: GuinjiColors.fg2,
  );

  /// UI button label. Pretendard 15/1.5, 700 (Primary CTA)
  static TextStyle button = TextStyle(
    fontFamily: body, fontWeight: FontWeight.w700,
    fontSize: 15, height: 1.5,
    color: GuinjiColors.ctaInk,
  );

  /// UI chip / small button. Pretendard 14/1.5, 500
  static TextStyle uiChip = TextStyle(
    fontFamily: ui, fontWeight: FontWeight.w500,
    fontSize: 14, height: 1.5,
    color: GuinjiColors.fg,
  );

  /// Caption. Pretendard 12/1.5, 400
  static TextStyle caption = TextStyle(
    fontFamily: ui, fontWeight: FontWeight.w400,
    fontSize: 12, height: 1.5,
    color: GuinjiColors.muted,
  );

  /// Mono meta label. IBM Plex Mono 11/1.4, 500, UPPERCASE, tracked 0.18em
  /// [리디자인] 0.3em -> 0.16~0.2em (README §8)
  /// 사용 예: `SINTONG · N°02`, `NEW WISH · 001`
  static TextStyle mono = TextStyle(
    fontFamily: monoFamily, fontWeight: FontWeight.w500,
    fontSize: 11, height: 1.4,
    letterSpacing: 1.98, // 0.18em × 11px
    color: GuinjiColors.muted,
  );

  /// Mono small (배지, 좌표 라벨).
  static TextStyle monoSm = TextStyle(
    fontFamily: monoFamily, fontWeight: FontWeight.w500,
    fontSize: 9, height: 1.4,
    letterSpacing: 1.62, // 0.18em × 9px
    color: GuinjiColors.muted,
  );

  /// Mono eyebrow (섹션 시작 표시).
  static TextStyle eyebrow = TextStyle(
    fontFamily: monoFamily, fontWeight: FontWeight.w500,
    fontSize: 10, height: 1.4,
    letterSpacing: 1.8, // 0.18em
    color: GuinjiColors.muted,
  );

  /// Hanja glyph — [리디자인] 화면에 한자를 쓰지 않으므로 더 이상 사용하지
  /// 않는다. 필드는 과거 호출부 호환을 위해 유지(값만 Pretendard로 치환).
  static TextStyle hanja = TextStyle(
    fontFamily: display, fontWeight: FontWeight.w700,
    fontSize: 20, height: 1.0,
    color: GuinjiColors.accent,
  );
}
