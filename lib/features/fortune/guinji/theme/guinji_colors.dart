// ═══════════════════════════════════════════════════════════════
// SINTONG COLORS — Night Lantern Palette (야명 등불)
// [관상·손금 귀인지도 리디자인 v2 — 2026-12] 디자인 핸드오프 이식.
//
// 남색 밤하늘 배경 + 금빛 랜턴 CTA + 산호 인장.
// 이 팔레트는 관상·손금 화면에만 국소 적용되며, 앱 전역 테마와는 무관하다.
// 클래스명/필드명은 구판(Dawn Hanji)과 동일하게 유지 — 값만 교체(최소 침습).
// ═══════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';

class GuinjiColors {
  GuinjiColors._();

  // ── Background ─────────────────────────────────────────────
  /// 스크린 상단 틴트.
  static const Color bg1 = Color(0xFF1C2C4D);
  /// 라디얼 중간톤(70%×38% at 50% 36%).
  static const Color bgMid = Color(0xFF24375C);
  /// 스크린 하단 base.
  static const Color bg2 = Color(0xFF0E172D);
  /// 앱 공통 하단바와 동일한 남색(참고용).
  static const Color navBar = Color(0xFF162441);
  /// 무대 배경(프리뷰용) — 하단바와 통일.
  static const Color stageBg = Color(0xFF162441);

  // ── Foreground / Text ──────────────────────────────────────
  /// 본문 색(설백).
  static const Color fg = Color(0xFFF4F6FC);
  /// 보조 전경(카드 본문 등).
  static Color fg2 = const Color(0xFFE8EEFC).withValues(alpha: 0.84);
  /// 부차 텍스트.
  static Color muted = const Color(0xFFCDD6EB).withValues(alpha: 0.62);
  /// 더 옅은 메타 라벨용.
  static Color mutedSoft = const Color(0xFFCDD6EB).withValues(alpha: 0.48);

  // ── Semantic ───────────────────────────────────────────────
  /// Primary CTA 배경(금빛 랜턴).
  static const Color cta = Color(0xFFFEE500);
  /// CTA 위 잉크색 글자.
  static const Color ctaInk = Color(0xFF191919);
  /// 드로잉·수치·별점·강조 글로우(버튼에는 쓰지 않음).
  static const Color glow = Color(0xFFF5CF6A);
  /// 마법진/실루엣 스트로크.
  static const Color sigil = Color(0xFFC9D6F2);
  /// 인장색 — 산호 레드 (觀·紋 스탬프, 강조).
  static const Color accent = Color(0xFFC94A3B);
  /// 보조 강조(제이드→스카이).
  static const Color crystal = Color(0xFFA8D5E3);

  // ── Utility ────────────────────────────────────────────────
  /// 카드 배경.
  static Color card = const Color(0xFFC8D7F5).withValues(alpha: 0.07);
  /// 하이라이트 카드(관상·손금 통합 카드).
  static Color cardAccent = const Color(0xFFF5CF6A).withValues(alpha: 0.10);
  /// 헤어라인.
  static Color line = const Color(0xFFBECDF0).withValues(alpha: 0.14);
  /// 대시 라인.
  static Color lineDashed = const Color(0xFFBECDF0).withValues(alpha: 0.30);
  /// CTA 버튼 glow shadow(halo).
  static Color glowShadow = const Color(0xFFFEE500).withValues(alpha: 0.22);
  /// 강조용 glow shadow(수치/배지 등).
  static Color accentGlowShadow = const Color(0xFFF5CF6A).withValues(alpha: 0.35);
  /// 풀스크린 스크림(카메라 마스크 등).
  static Color scrim = const Color(0xFF08101C).withValues(alpha: 0.66);

  // ── Hanja stamp seals (호환용 — 신규 디자인은 한자 미노출) ──
  /// 觀(관상용) 스탬프 색 — 인장색으로 통일.
  static const Color stampGuan = Color(0xFFC94A3B);
  /// 紋/掌(손금용) 스탬프 색 — 인장색으로 통일.
  static const Color stampMun = Color(0xFFC94A3B);
}
