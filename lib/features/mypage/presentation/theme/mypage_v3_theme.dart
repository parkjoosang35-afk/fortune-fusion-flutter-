import 'package:flutter/material.dart';

/// 마이페이지 v3 "Midnight Navy + Gold" 디자인 토큰.
///
/// 출처: `design_handoff_mypage_v3.zip`의 `tokens.css` (82 lines).
/// 기존 "미니멀(Variant B, 한지 크림)" 핸드오프를 대체하는 신규 핸드오프로,
/// 운세 엔진 화면과 같은 남색 그라데이션 + 금색 포인트 테마를 쓴다.
/// 한자 글리프는 전부 빼고 `mypage_v3_icons.dart`의 라인 아이콘 40종으로
/// 바꾼다 — 기존 `MyPageColors`(크림톤, `mypage_minimal_theme.dart`)와는
/// 완전히 분리된 v3 전용 토큰이다(클래스명이 겹치지 않도록 전부 `MpV3` 접두를
/// 사용한다). 값은 tokens.css의 원본 주석/변수명을 그대로 보존해 추적
/// 가능하게 했다.
class MpV3Colors {
  MpV3Colors._();

  // ---------- Background ----------
  /// --mp-bg-top
  static const bgTop = Color(0xFF14244C);
  /// --mp-bg-mid (38% 지점)
  static const bgMid = Color(0xFF0B1530);
  /// --mp-bg-bottom
  static const bgBottom = Color(0xFF070D1F);

  static const List<Color> bgGradient = [bgTop, bgMid, bgBottom];
  static const List<double> bgGradientStops = [0.0, 0.38, 1.0];

  /// 우상단 금색 radial wash
  static const bgGoldWash = Color(0x1AD9B45A); // rgba(217,180,90,.10)
  /// 좌측 블루 radial wash
  static const bgBlueWash = Color(0x2E3C5AAA); // rgba(60,90,170,.18)

  // ---------- Gold ----------
  /// --mp-gold: 아이콘, 활성 테두리
  static const gold = Color(0xFFD9B45A);
  /// --mp-gold-2: 강조 텍스트(잔액, 활성 탭)
  static const gold2 = Color(0xFFF1D58A);
  /// --mp-gold-3: 그림자/하드섀도
  static const gold3 = Color(0xFFA8843A);
  /// --mp-gold-grad: Primary 버튼
  static const goldGrad = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFF3D991), Color(0xFFD6B057)],
  );
  /// --mp-on-gold: 금색 위 텍스트
  static const onGold = Color(0xFF14203F);

  // ---------- Ink ----------
  /// --mp-ink: 본문
  static const ink = Color(0xFFF6EEDB);
  /// --mp-ink-2: 보조  rgba(246,238,219,.78)
  static const ink2 = Color(0xC7F6EEDB);
  /// --mp-ink-3: 캡션/비활성  rgba(246,238,219,.52)
  static const ink3 = Color(0x85F6EEDB);

  // ---------- Surface / Line ----------
  /// --mp-surface: 출석/보관함/설정 패널  rgba(255,236,190,.04)
  static const surface = Color(0x0AFFECBE);
  static const surfaceBd = Color(0x17FFECBE); // --mp-surface-bd .09
  /// --mp-btn-2: Secondary 버튼  rgba(255,236,190,.05)
  static const btn2 = Color(0x0DFFECBE);
  static const btn2Bd = Color(0x1AFFECBE); // .10
  /// --mp-hair
  static const hair = Color(0x29D9B45A); // rgba(217,180,90,.16)
  static const hair2 = Color(0x12FFFFFF); // rgba(255,255,255,.07)
  /// --mp-card-grad (165deg 근사: topLeft → bottomRight)
  static const cardGrad = LinearGradient(
    begin: Alignment(-0.7, -1),
    end: Alignment(0.7, 1),
    colors: [Color(0xB81E3468), Color(0xD10E1A3A), Color(0xE60A132C)],
    stops: [0.0, 0.6, 1.0],
  );
  /// --mp-card-stroke 근사용 단색(그라데이션 테두리는 위젯에서 별도 처리)
  static const cardStroke = Color(0x8DF1D58A);
  /// --mp-tile-bg (radial 근사 — 평균 톤의 단색으로 대체, 필요 시 RadialGradient 사용)
  static const tileBg = Color(0x24D9B45A);
  /// --mp-nav-bg
  static const navBg = Color(0xEB080E22); // rgba(8,14,34,.92)
  /// --mp-header-stuck
  static const headerStuck = Color(0xDB0C1632); // rgba(12,22,50,.86)

  // ---------- Semantic ----------
  static const bronze = Color(0xFFE5B27E);
  static const bronzeBg = Color(0x24C58B55); // rgba(197,139,85,.14)
  static const bronzeBd = Color(0x4DC58B55); // rgba(197,139,85,.30)
  /// --mp-alert: 알림 dot
  static const alert = Color(0xFFC94A3B);
  /// --mp-danger: 회원탈퇴, 일요일
  static const danger = Color(0xFFE98A7C);

  /// [등급 4단계 확장] v3 README는 `BRONZE|SILVER|GOLD` 3단계만 가정하지만,
  /// 실제 서버(`GradeModel.code` — bronze/silver/gold/vip)는 4단계다.
  /// 디자인에 없는 VIP는 골드보다 한 단계 위 톤(차분한 플래티넘/화이트골드
  /// 계열)으로 임시 확장해 배지가 비지 않도록 한다 — 최종 색상은 기획 확정
  /// 필요(README §11 "등급 단계" 항목과 동일한 성격의 open item).
  static const vip = Color(0xFFE6E9F5);
  static const vipBg = Color(0x24C7CCE8);
  static const vipBd = Color(0x4DC7CCE8);
}

/// --mp-font-* 패밀리 이름. v3는 한자 폰트(NotoSerifKR)를 쓰지 않는다.
class MpV3Fonts {
  MpV3Fonts._();

  /// --mp-font: 모든 UI 텍스트
  static const ui = 'Pretendard';
  /// --mp-mono: 등급 배지, 날짜 라벨, 쿠폰 코드
  static const mono = 'IBMPlexMono';
}

/// tokens.css `--mp-t-*` 타이포 스타일.
class MpV3TextStyles {
  MpV3TextStyles._();

  /// --mp-t-header: 17px/700 — 상단바 타이틀
  static const header = TextStyle(
    fontFamily: MpV3Fonts.ui,
    fontWeight: FontWeight.w700,
    fontSize: 17,
    letterSpacing: -0.34,
    color: MpV3Colors.ink,
  );

  /// --mp-t-name: 22px/700 — 카드 이름
  static const name = TextStyle(
    fontFamily: MpV3Fonts.ui,
    fontWeight: FontWeight.w700,
    fontSize: 22,
    letterSpacing: -0.66,
    color: MpV3Colors.ink,
  );

  /// 이름 뒤 "님" — 15px/500 ink2
  static const nameSuffix = TextStyle(
    fontFamily: MpV3Fonts.ui,
    fontWeight: FontWeight.w500,
    fontSize: 15,
    color: MpV3Colors.ink2,
  );

  /// --mp-t-balance: 30px/700 — 잔액 숫자(tabular-nums)
  static const balance = TextStyle(
    fontFamily: MpV3Fonts.ui,
    fontWeight: FontWeight.w700,
    fontSize: 30,
    letterSpacing: -0.9,
    color: MpV3Colors.ink,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// --mp-t-hero: 26px/800 — 서브화면 2줄 타이틀(둘째 줄 gold-2)
  static const hero = TextStyle(
    fontFamily: MpV3Fonts.ui,
    fontWeight: FontWeight.w800,
    fontSize: 26,
    letterSpacing: -0.78,
    height: 1.25,
    color: MpV3Colors.ink,
  );

  /// --mp-t-wnum: 74px/900 — 지갑 잔액(S03)
  static const walletNumber = TextStyle(
    fontFamily: MpV3Fonts.ui,
    fontWeight: FontWeight.w900,
    fontSize: 74,
    letterSpacing: -2.96,
    color: MpV3Colors.gold2,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// --mp-t-section: 17px/700 — 섹션 헤더
  static const section = TextStyle(
    fontFamily: MpV3Fonts.ui,
    fontWeight: FontWeight.w700,
    fontSize: 17,
    color: MpV3Colors.ink,
  );

  /// --mp-t-card-t: 16px/700 — 출석체크 제목
  static const cardTitle = TextStyle(
    fontFamily: MpV3Fonts.ui,
    fontWeight: FontWeight.w700,
    fontSize: 16,
    color: MpV3Colors.ink,
  );

  /// --mp-t-btn: 14.5px/600 — Secondary 버튼(Primary는 w700)
  static const btn = TextStyle(
    fontFamily: MpV3Fonts.ui,
    fontWeight: FontWeight.w600,
    fontSize: 14.5,
    color: MpV3Colors.ink,
  );

  static const btnPrimary = TextStyle(
    fontFamily: MpV3Fonts.ui,
    fontWeight: FontWeight.w700,
    fontSize: 14.5,
    color: MpV3Colors.onGold,
  );

  /// --mp-t-row: 15px/500 — 설정/리스트 행
  static const row = TextStyle(
    fontFamily: MpV3Fonts.ui,
    fontWeight: FontWeight.w500,
    fontSize: 15,
    color: MpV3Colors.ink,
  );

  /// --mp-t-body: 14px/500, line-height 1.65 — 본문
  static const body = TextStyle(
    fontFamily: MpV3Fonts.ui,
    fontWeight: FontWeight.w500,
    fontSize: 14,
    height: 1.65,
    color: MpV3Colors.ink2,
  );

  /// --mp-t-caption: 12.5px/500 — 캡션
  static const caption = TextStyle(
    fontFamily: MpV3Fonts.ui,
    fontWeight: FontWeight.w500,
    fontSize: 12.5,
    color: MpV3Colors.ink3,
  );

  /// --mp-t-tab: 11px/500(비활성) — 하단 탭 라벨
  static const tab = TextStyle(
    fontFamily: MpV3Fonts.ui,
    fontWeight: FontWeight.w500,
    fontSize: 11,
    color: MpV3Colors.ink3,
  );

  static const tabActive = TextStyle(
    fontFamily: MpV3Fonts.ui,
    fontWeight: FontWeight.w700,
    fontSize: 11,
    color: MpV3Colors.gold2,
  );

  /// 등급 배지 — Mono 9.5px, 글자 간격 .22em, 색 #e5b27e
  static const gradeBadge = TextStyle(
    fontFamily: MpV3Fonts.mono,
    fontWeight: FontWeight.w500,
    fontSize: 9.5,
    letterSpacing: 2.09,
    color: MpV3Colors.bronze,
  );

  /// 페이지 타이틀(§2 상단바 가운데는 header 재사용, S01 전용 큰 타이틀 없음 —
  /// 하위 호환을 위해 보관) — 실제 S01은 AppHeader 17px/700을 공유한다.
}

/// --mp-r-* 모서리 반경.
class MpV3Radius {
  MpV3Radius._();

  static const card = 26.0; // --mp-r-card
  static const panel = 22.0; // --mp-r-panel
  static const btn = 16.0; // --mp-r-btn
  static const tile = 16.0; // --mp-r-tile
  static const sheet = 30.0; // --mp-r-sheet
  static const dialog = 24.0; // --mp-r-dialog
  static const pill = 999.0; // --mp-r-pill
}

/// --mp-pad-*/--mp-gap-* 간격.
class MpV3Spacing {
  MpV3Spacing._();

  /// --mp-pad-x: 메인 좌우(clamp 16~24 반응형 — 앱은 고정 20 사용)
  static const screenX = 20.0;
  /// --mp-pad-sub: 서브 좌우
  static const subX = 22.0;
  /// --mp-gap-block: 카드-버튼-출석 간격
  static const gapBlock = 12.0;
  /// --mp-gap-section
  static const gapSection = 34.0;
}

/// --mp-sh-* 그림자.
class MpV3Shadows {
  MpV3Shadows._();

  /// --mp-sh-card
  static const card = [
    BoxShadow(color: Color(0x59000000), blurRadius: 40, offset: Offset(0, 18)),
  ];

  /// --mp-sh-gold
  static const gold = [
    BoxShadow(color: Color(0x40D9B45A), blurRadius: 22, offset: Offset(0, 8)),
  ];

  /// --mp-sh-earn (S03 광고 카드)
  static const earn = [
    BoxShadow(color: Color(0x52D9B45A), blurRadius: 32, offset: Offset(0, 14)),
  ];

  /// --mp-sh-coupon (하드섀도, 눌리면 1px로 줄어듦은 위젯에서 애니메이션 처리)
  static const coupon = [
    BoxShadow(color: MpV3Colors.gold3, offset: Offset(4, 4)),
  ];
}

/// --mp-ease/--mp-dur-* 모션 상수.
class MpV3Motion {
  MpV3Motion._();

  static const ease = Cubic(0.2, 0.8, 0.2, 1);
  static const durPush = Duration(milliseconds: 550);
  static const durUi = Duration(milliseconds: 400);
  static const pressScale = 0.96;
}
