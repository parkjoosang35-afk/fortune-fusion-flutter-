// ============================================================
//  복주머니 탭 V3 · Design Tokens (Flutter)
//  [복주머니 탭 V3 — project(3).zip "지금 개발된 화면 → V3로 바꿀 것
//  15가지" 핸드오프 매핑] handoff/tokens.dart의 `LB` 값을 그대로 가져와
//  기존 `LuckyBoxTokens`/`RewardConfig` 클래스 "안"에 덮어썼다 — 클래스
//  이름과 필드 이름은 그대로 두어(여러 기존 파일의 import가 전부 그대로
//  컴파일되게) 값(색/그라디언트)만 V2(네이비 그라디언트 bg1≠bg2) →
//  V3(배경·하단바·헤더·CTA 페이드 전부 동일한 단색 #111C33)로 교체한다
//  (dev-spec.md §0 매핑표 #1 "배경: 그라디언트 → 단색 #111c33" — 이전 턴의
//  "배경색이 안 맞았던" 버그 원인이 bg1≠bg2 그라디언트였다).
//  fontDisplay/fontBody/fontMono family 이름은 변경 없음(기존 폰트 3종 재사용).
// ============================================================

import 'package:flutter/material.dart';

class LuckyBoxTokens {
  LuckyBoxTokens._();

  // ─── Colors (V3: 배경=하단바=헤더=CTA페이드 전부 단일 #111C33) ──
  static const base = Color(0xFF111C33); // V3 유일 기준색
  static const bg1 = base; // 화면 위쪽(V3: bg2와 동일)
  static const bg2 = base; // 화면 아래쪽(V3: bg1과 동일)
  static const navBg = base; // 하단바 배경(참고용 — 실제 하단바는 MidnightBottomNavBar가 담당, app_shell.dart에서 복주머니 탭일 때만 이 색으로 오버라이드)
  static const headerScrolled = Color(0xE0111C33); // 스크롤 시 헤더 블러 배경(88%, base 기준)

  static const gold = Color(0xFFE2BF6A);
  static const goldLight = Color(0xFFF3DC9C);
  static const goldDeep = Color(0xFFB8913E);

  // 기존 코드가 참조하는 필드명을 그대로 두고 값만 네이비/골드로 교체.
  static const bgBase = bg2; // 카드/오버레이 배경(검정 대체)
  static const bgSoft = bg1; // Scaffold 배경 · 보조 서피스
  static const bgSofter = Color(0x0DFFF0C8); // 카드/필 반투명 배경(5%)
  static const bgLavender = Color(0x14E2BF6A); // 과거 "라벤더 섹션" 배경 자리 — 약한 골드 틴트로 대체

  static const fgPrimary = Color(0xFFFFFAF0); // 본문 글씨(아이보리)
  static const fgSecondary = Color(0xDBF5ECD6); // 보조 글씨(86%)
  static const fgMuted = Color(0x9EF5ECD6); // 흐린 글씨(62%)
  static const fgOnGlow = Color(0xFF1A1408); // 골드 버튼 위 글씨

  static const accentGlow = gold; // 기본 골드(테두리/배지)
  static const accentGlowDark = goldDeep;
  static const accentGold = goldLight; // 발광(밝은 골드)
  static const accentRust = Color(0xFFC94A3B); // 복주머니 비단 레드 · 그라디언트 끝
  static const accentSparkle = Color(0xFFFFF3C4); // 스파클

  static const line = Color(0x42E2BF6A); // 26%
  static const lineSubtle = Color(0x2AE2BF6A); // 더 흐린 라인
  static const lineHint = Color(0x99E2BF6A); // 60% — 강조 라인

  static const ctaPrimaryBg = gold; // 골드 CTA(검정 CTA 대체)
  static const ctaPrimaryFg = fgOnGlow;
  static const ctaDisabledBg = Color(0x1AFFF0C8);

  static const pouchRed = accentRust;
  static const cardTint = Color(0x0DFFF0C8); // rgba(255,240,200,0.05)
  static const resultDim = Color(0xE6080D1A);
  static const sheetDim = Color(0x99050912);

  /// V3 신규 — dev-spec.md §3-4 "idle: 세로 그라디언트 7.5% → 2%".
  /// idle 타일 배경에 쓰는 은은한 위→아래 골드 그라디언트.
  static const tileIdleGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x13FFF0C8), Color(0x05FFF0C8)], // 7.5% → 2%
  );

  /// V3: CTA 미선택 상태에서도 항상 골드 그라디언트를 쓰되 이 투명도만
  /// 낮춘다(dev-spec.md §3-5 "unselected: 골드그라디언트 88% opacity") —
  /// 더 이상 ctaOn==false일 때 disabledBg로 완전히 바꾸지 않는다.
  static const double ctaIdleOpacity = 0.88;

  // Gradients
  // V3: bg1==bg2라 사실상 단색이지만, 기존 호출부(PouchNavyBackground
  // 등)가 `gradient: LuckyBoxTokens.background`를 그대로 참조하므로 필드는
  // 유지한다 — 시각 결과는 완전한 단색 #111C33과 동일하다.
  static const background = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [bg1, bg2],
  );

  /// 상자 그리드 CTA(골드) — 과거 lavenderGradient 자리를 그대로 대체.
  static const lavenderGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [goldLight, gold, goldDeep],
    stops: [0.0, 0.6, 1.0],
  );

  /// "최대 100개" 히어로 숫자 그라디언트 — 과거 heroTextGradient 자리.
  static const heroTextGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [goldLight, goldDeep],
  );

  static const countUpGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFFF6D8), goldLight, goldDeep],
    stops: [0.0, 0.4, 1.0],
  );

  /// dev-spec.md §7 항목7 Jackpot 특수 연출 — 더 밝은 화이트→골드 카운트업.
  static const jackpotCountUpGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFFFFFF), goldLight, goldDeep],
    stops: [0.0, 0.35, 1.0],
  );

  static const sheetGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF1C2A49), bg2],
  );

  /// V3 신규 — "복주머니 판"(AltarPanel) 배경 그라디언트.
  /// dev-spec.md §3-3 "vertical gradient rgba(255,240,200,.06)→.015".
  static const panelBg = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x0FFFF0C8), Color(0x04FFF0C8)],
  );

  /// V3 신규 — AltarPanel 테두리(골드 22%).
  static const panelBorder = Color(0x38E2BF6A);

  /// V3 신규 — 타일 4-귀퉁이 장식 기본 색(골드 45%, 선택 시 goldLight로 교체).
  static const cornerIdle = Color(0x73E2BF6A);

  // Shadows
  static final cardShadow = [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.25),
      blurRadius: 20,
      offset: const Offset(0, 4),
    ),
  ];

  /// 골드 CTA/선택 타일 글로우 — 과거 lavenderShadow 자리.
  static final lavenderShadow = [
    BoxShadow(
      color: gold.withValues(alpha: 0.35),
      blurRadius: 24,
      offset: const Offset(0, 6),
    ),
  ];
  static final blackShadow = [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.4),
      blurRadius: 20,
      offset: const Offset(0, 6),
    ),
  ];
  static final selectedGlow = [
    BoxShadow(color: gold.withValues(alpha: 0.45), blurRadius: 22),
  ];

  static List<BoxShadow> ctaGlow([double a = 0.35]) => [
    BoxShadow(color: gold.withValues(alpha: a), blurRadius: 24, offset: const Offset(0, 6)),
  ];

  // ─── Typography ───────────────────────────────────────────
  static const fontDisplay = 'NotoSerifKR'; // 900
  static const fontBody = 'GowunBatang'; // 400 / 700
  static const fontUi = 'Pretendard'; // 400 ~ 700
  static const fontMono = 'IBMPlexMono'; // 500

  static const TextStyle hero = TextStyle(
    fontFamily: fontDisplay,
    fontWeight: FontWeight.w900,
    fontSize: 88,
    letterSpacing: -3.5,
    height: 1.0,
  );
  static const TextStyle display = TextStyle(
    fontFamily: fontDisplay,
    fontWeight: FontWeight.w900,
    fontSize: 34,
    letterSpacing: -1.0,
  );
  static const TextStyle title = TextStyle(
    fontFamily: fontDisplay,
    fontWeight: FontWeight.w900,
    fontSize: 22,
    color: gold,
    letterSpacing: -0.44,
  );
  static const TextStyle bodyText = TextStyle(
    fontFamily: fontBody,
    fontWeight: FontWeight.w400,
    fontSize: 15,
    height: 1.6,
    color: fgPrimary,
  );
  static const TextStyle button = TextStyle(
    fontFamily: fontBody,
    fontWeight: FontWeight.w700,
    fontSize: 16,
    letterSpacing: -0.16,
  );
  static const TextStyle caption = TextStyle(
    fontFamily: fontUi,
    fontWeight: FontWeight.w400,
    fontSize: 12,
    color: fgMuted,
  );
  static const TextStyle monoLabel = TextStyle(
    fontFamily: fontMono,
    fontWeight: FontWeight.w500,
    fontSize: 11,
    letterSpacing: 3.3,
  );
  static const TextStyle chip = TextStyle(
    fontFamily: fontUi,
    fontWeight: FontWeight.w700,
    fontSize: 12.5,
    color: goldLight,
  );

  // ─── Spacing (4pt base) ───────────────────────────────────
  static const double sp1 = 4;
  static const double sp2 = 8;
  static const double sp3 = 12;
  static const double sp4 = 16;
  static const double sp5 = 20;
  static const double sp6 = 24;
  static const double sp8 = 32;
  static const double sp10 = 40;
  static const double sp12 = 48;

  // ─── Radii ────────────────────────────────────────────────
  static const double rChip = 10;
  static const double rCard = 14;
  static const double rTile = 18;
  static const double rHero = 20;
  static const double rPill = 999;
  static const double rSheet = 24;

  // ─── Layout (dev-spec.md §2 반응형 규칙) ───────────────────
  static const double contentMaxWidth = 560.0;
  static const double sidePadding = 20.0;
  static const double headerHeight = 54.0;
  static const double navHeight = 84.0;
  static const double scrollBottomPadding = 190.0;
  static const double headerBlurThreshold = 8.0;
  static double gridGap(double width) => (width * 0.026).clamp(8, 14);
  static const double pouchIconRatio = 0.52;
  static const double pouchIconRatioOpened = 0.42;
  static double heroFontSize(double width) => (width * 0.085).clamp(28, 40);

  // ─── Animation durations ──────────────────────────────────
  static const Duration sheetUp = Duration(milliseconds: 450);
  static const Duration boxIdle = Duration(milliseconds: 3000);
  static const Duration boxShake = Duration(milliseconds: 350);
  static const Duration selectDuration = Duration(milliseconds: 350);
  static const Duration ctaGlowCycle = Duration(milliseconds: 2400);
  static const Duration adLength = Duration(seconds: 5);
  static const Duration openingShake = Duration(milliseconds: 1100);
  static const Duration flash = Duration(milliseconds: 900);
  static const Duration ringExpand = Duration(milliseconds: 1400);
  static const Duration burstTotal = Duration(milliseconds: 2100);
  static const Duration countUp = Duration(milliseconds: 900);
  static const Duration headerFade = Duration(milliseconds: 300);

  // Curves
  static const Curve sheetCurve = Cubic(0.22, 1.0, 0.36, 1.0);
  static const Curve particleCurve = Cubic(0.22, 0.61, 0.36, 1.0);
  static const Curve overshootCurve = Cubic(0.34, 1.56, 0.64, 1.0);
}

// ─── Reward config (표시/등급판정용 — 실제 지급량은 항상 서버가 결정) ──
class RewardConfig {
  RewardConfig._();

  static const int dailyLimit = 5;
  static const int resetHourKst = 4;
  static const int gotganAdDailyLimit = 5;
  static const int gotganAdReward = 3;
  static const int slots = 9;
  static const int rewardMin = 15;
  static const int rewardMax = 100;

  // [보상 티어 축소, 2026-11] particlesMin/Max는 "파티클 개수"(시각효과
  // 스케일)이지 복주머니 금액이 아니므로 서버 REWARD_TIERS 축소(300→100)와
  // 무관하게 그대로 유지한다.
  static const int particlesMin = 50;
  static const int particlesMax = 300;
  static const double particleSizeMin = 18;
  static const double particleSizeMax = 46;

  /// dev-spec.md §3 "폭발 파티클 수 = min(240, 40 + 보상×2)".
  static int particleCountForReward(int reward) {
    final v = 40 + reward * 2;
    return v > 240 ? 240 : v;
  }

  /// [핵심 원칙] 보상량 자체는 서버(`/api/pouch-box/complete`)만이 결정한다.
  /// 이 함수는 서버가 이미 응답한 [n]을 받아 결과 화면 카피만 고른다
  /// (dev-spec.md §5 "t = (n-15)/85" 공식 그대로).
  static String rewardMessage(int n) {
    final t = (n - rewardMin) / (rewardMax - rewardMin);
    if (t >= 0.95) return '오늘 밤하늘이 당신 편이었어요';
    if (t >= 0.6) return '드문 행운이 담겼습니다';
    if (t >= 0.3) return '오늘의 정성이 두 손 가득';
    return '조용히 쌓인 하루의 몫';
  }
}
