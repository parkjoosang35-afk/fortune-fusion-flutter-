// [복주머니 결제 2026-12-06 수정 핸드오프] "운세 네이비" 팔레트 —
// design_handoff_pouch_update_1206/README.md §1~§2 1:1.
//
// 기존 결제 화면들은 서로 다른 두 팔레트를 섞어 쓰고 있었다 —
// WishRoomColors(라벤더/크리스탈, 곳간·부족시트)와 WrC/WrF(핑크/모란,
// 체크아웃·영수증·길게누르기버튼). 이번 핸드오프는 "운세 엔진 앱과 동일한
// 남색+금색"으로 배경을 통일하라고 요구하므로, 다른 소원방 화면(WishRoomColors/
// WrC를 계속 쓰는 화면들)에 영향을 주지 않도록 복주머니 결제 모듈 전용
// 네임스페이스로 새로 둔다 — 기존 두 팔레트 파일은 그대로 두고 손대지 않는다.
import 'package:flutter/material.dart';

/// README §1 운세 네이비 토큰 1:1.
class PouchNavy {
  PouchNavy._();

  static const bg1 = Color(0xFF13264C); // --bg-1 화면 위쪽
  static const bg2 = Color(0xFF071024); // --bg-2 화면 아래쪽
  static const fg = Color(0xFFFBF6EA); // --fg 본문 글씨
  static const muted = Color(0xD1F4ECD8); // --muted rgba(244,236,216,.82)
  static const glow = Color(0xFFE6C36D); // --glow 금색 강조 · 기본 버튼 · 선택 탭
  static const glowShadow = Color(
    0x52E6C36D,
  ); // --glow-shadow rgba(230,195,109,.32)
  static const card = Color(0x12E6C36D); // --card rgba(230,195,109,.07)
  static const line = Color(0x3DE6C36D); // --line rgba(230,195,109,.24)
  static const ink = Color(0xFF1A1406); // --ink 금색 버튼 위 글씨
  static const silk = Color(0xFFC94A3B); // 복주머니 비단
  static const gold = glow; // 복주머니 금사
  static const success = Color(0xFF8CD9B3);
  static const danger = Color(0xFFE58A8A);

  /// 화면 배경 — --bg-1 → --bg-2 위→아래 그라데이션.
  static const background = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [bg1, bg2],
  );

  /// --sheet #15284f → #0a1530 — 아래에서 올라오는 창(시트) 배경.
  static const sheetGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF15284F), Color(0xFF0A1530)],
  );

  /// --nav-bg #0d1c3b → #08122a — 하단바 배경.
  static const navBgGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF0D1C3B), Color(0xFF08122A)],
  );
}

/// README §2 글씨 선명도 규칙 — 모든 글씨 최소 10px, 보조 글씨는
/// PouchNavy.muted(82%) 한 가지만 쓰고 그보다 더 흐린 색은 쓰지 않는다.
class PouchNavyText {
  PouchNavyText._();
  static const _sans = 'Pretendard';
  static const _mono = 'IBMPlexMono';

  static double _min10(double size) => size < 10 ? 10 : size;

  static TextStyle title(
    double size, {
    Color color = PouchNavy.fg,
    FontWeight w = FontWeight.w800,
    double? height,
  }) => TextStyle(
    fontFamily: _sans,
    fontSize: _min10(size),
    fontWeight: w,
    color: color,
    height: height ?? 1.25,
  );

  static TextStyle body(
    double size, {
    FontWeight w = FontWeight.w400,
    Color color = PouchNavy.fg,
    double? height,
  }) => TextStyle(
    fontFamily: _sans,
    fontSize: _min10(size),
    fontWeight: w,
    color: color,
    height: height,
  );

  /// 보조 글씨 전용 — 항상 PouchNavy.muted.
  static TextStyle muted(
    double size, {
    FontWeight w = FontWeight.w400,
    double? height,
  }) => body(size, w: w, color: PouchNavy.muted, height: height);

  /// 작은 라벨 — 자간 0.1em(README: 0.3em은 너무 넓어 줄바꿈 생김).
  static TextStyle label(
    double size, {
    Color color = PouchNavy.fg,
    FontWeight w = FontWeight.w700,
  }) => TextStyle(
    fontFamily: _sans,
    fontSize: _min10(size),
    fontWeight: w,
    color: color,
    letterSpacing: 0.1 * _min10(size),
  );

  static TextStyle mono({double size = 10.5, Color color = PouchNavy.muted}) =>
      TextStyle(
        fontFamily: _mono,
        fontSize: _min10(size),
        fontWeight: FontWeight.w500,
        letterSpacing: 0.1 * _min10(size),
        color: color,
      );
}

class PouchNavyDeco {
  PouchNavyDeco._();

  static final card = BoxDecoration(
    borderRadius: BorderRadius.circular(16),
    color: PouchNavy.card,
    border: Border.all(color: PouchNavy.line),
  );

  static final sheet = BoxDecoration(
    borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
    border: Border.all(color: PouchNavy.line),
    gradient: PouchNavy.sheetGradient,
  );

  /// README §3 — 지름 36(창 안에서는 32)의 원, 배경 --card, 테두리 --line.
  static final backBtn = BoxDecoration(
    shape: BoxShape.circle,
    color: PouchNavy.card,
    border: Border.all(color: PouchNavy.line),
  );
}

/// README §6 — 마법진 회전/먼지 등 모든 배경 애니메이션 제거, 정지
/// 그라데이션만 남긴다(기존 WishRoomBgAtmosphere는 회전 마법진 +
/// 먼지 파티클을 포함하므로 이 화면들에서는 더 이상 쓰지 않는다).
class PouchNavyBackground extends StatelessWidget {
  const PouchNavyBackground({super.key});

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(gradient: PouchNavy.background),
    );
  }
}

/// README §6 반응형 레이아웃 — 휴대폰(~559px)은 화면 전체(100% 폭)를 그대로
/// 쓰고, 태블릿(560~959px)은 가운데 정렬 최대폭 480px + 양옆 테두리 선,
/// PC·웹(960px~)은 앱 영역을 왼쪽 420px 폭에 고정(오른쪽 정책 문서 영역은
/// 이번 라운드에서는 실제 콘텐츠가 없어 생략 — 앱 영역 레이아웃만 핸드오프
/// 스펙대로 좁혀서 모바일 UI가 PC에서 과도하게 늘어나는 문제만 먼저
/// 해결한다).
class PouchResponsiveShell extends StatelessWidget {
  const PouchResponsiveShell({super.key, required this.child});
  final Widget child;

  static const _tabletBreak = 560.0;
  static const _desktopBreak = 960.0;
  static const _appMaxWidth = 480.0;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width < _tabletBreak) return child;

    final appColumn = SizedBox(
      width: _appMaxWidth,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.symmetric(vertical: BorderSide(color: PouchNavy.line)),
        ),
        child: child,
      ),
    );

    if (width < _desktopBreak) {
      // 태블릿: 가운데 정렬.
      return ColoredBox(
        color: PouchNavy.bg2,
        child: Center(child: appColumn),
      );
    }
    // PC·웹: 왼쪽에 앱 영역 고정, 나머지는 여백.
    return ColoredBox(
      color: PouchNavy.bg2,
      child: Row(
        children: [
          appColumn,
          const Expanded(child: SizedBox.shrink()),
        ],
      ),
    );
  }
}

/// README §3 — 모든 화면 왼쪽 위 ← 버튼. 시트에서는 ✕와 같은 동작을 한다.
class PouchBackButton extends StatelessWidget {
  const PouchBackButton({
    super.key,
    required this.onTap,
    this.identifier = 'pouch_back_button',
    this.diameter = 36,
  });

  final VoidCallback onTap;
  final String identifier;
  final double diameter;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      identifier: identifier,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(diameter / 2),
        child: Container(
          width: diameter,
          height: diameter,
          decoration: PouchNavyDeco.backBtn,
          alignment: Alignment.center,
          child: Icon(
            Icons.arrow_back,
            size: diameter * 0.47,
            color: PouchNavy.fg,
          ),
        ),
      ),
    );
  }
}
