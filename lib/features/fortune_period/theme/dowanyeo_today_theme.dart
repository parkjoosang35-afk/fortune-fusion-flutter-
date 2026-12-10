/// [오늘의 운세 — 도완녀체 전용 네이비+금색 디자인 토큰]
///
/// [2026-12 네이비+금색 리스킨] 기존 `fortune_period_theme.dart`(백자/보라
/// 팔레트)는 `fortune_period_screen.dart`와 `my_saju_info_screen.dart`가
/// 함께 참조하고 있어, 그 파일의 토큰 값을 직접 덮어쓰면 "사주정보 확인/
/// 수정" 화면(`my_saju_info_screen.dart`, 이번 리디자인 요청 범위 밖)까지
/// 의도치 않게 재스킨된다. 이를 피하기 위해 네이비+금색 전용 토큰을 이
/// 신규 파일에 완전히 분리해서 둔다 — `fortune_period_screen.dart`만 이
/// 파일을 참조하고, 기존 `FortunePeriodColors`/`FortunePeriodType`은 전혀
/// 건드리지 않는다.
///
/// 값은 디자인 핸드오프 `design_handoff_today_fortune/README.md` §4-1
/// (색상)·§4-2(서체)·§4-3(간격/모서리/효과)의 수치를 1:1로 옮긴 것이다
/// (하이파이 — 임의 변경 금지).
///
/// 폰트 패밀리(Pretendard/IBMPlexMono)는 이미 `pubspec.yaml`에 등록되어
/// 있다 — 새로 추가하지 않는다.
library;

import 'package:flutter/material.dart';

/// 귀인지도 네이비 팔레트 — README §4-1.
class DowanyeoColors {
  const DowanyeoColors._();

  static const Color bg1 = Color(0xFF162036); // 화면 상단 배경
  static const Color bg2 = Color(0xFF0D172E); // 화면 하단·기본 배경
  static const Color bar = Color(0xFF111C34); // 하단바 배경
  static const Color fg = Color(0xFFFFFFFF); // 기본 글씨
  static const Color muted = Color(0xDCF0ECE2); // rgba(240,236,226,.86)
  static const Color dim = Color(0xB3E8E4DA); // rgba(232,228,218,.70)
  static const Color glow = Color(0xFFF0CD72); // 금색 포인트
  static const Color glowShadow = Color(0x59E8C983); // rgba(232,201,131,.35)
  static const Color accent = Color(0xFFC94A3B); // 도장(길) 배경
  static const Color line = Color(0x33F0D7A0); // rgba(240,215,160,.20)
  static const Color card = Color(0x12C8D7FF); // rgba(200,215,255,.07)
  static const Color navInactive = Color(0xFFAAB2C4); // 하단바 비활성
  static const Color avoidLabel = Color(0xFFFF9585); // 조언 '삼가요'
  static const Color bubbleBg = Color(0x17F0CD72); // rgba(240,205,114,.09)
  static const Color bubbleBorder = Color(0x3DF0CD72); // rgba(240,205,114,.24)

  /// 결과 화면 배경(위→아래 겹침) — README §4-1.
  static const List<BoxShadow> none = [];

  static BoxDecoration get screenBackground => const BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [bg1, bg2],
      stops: [0.0, 0.6],
    ),
  );
}

/// 서체 — README §4-2. 굵기 규칙: 900(큰 숫자·로딩 타이틀) / 800(제목·이름·
/// 카드 제목·버튼·강조어) / 600~700(메뉴·보조 설명) / 500(본문).
class DowanyeoType {
  const DowanyeoType._();

  static const String body = 'Pretendard';
  static const String mono = 'IBMPlexMono';

  /// 날짜 라벨 — `2026 · 12 · 10 · 목요일`.
  static const TextStyle dateLabel = TextStyle(
    fontFamily: mono,
    fontWeight: FontWeight.w500,
    fontSize: 11.5,
    letterSpacing: 2.5, // .22em
    color: DowanyeoColors.glow,
  );

  /// 로딩 화면 상단 "귀인지도 · 오늘".
  static const TextStyle loadingEyebrow = TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w700,
    fontSize: 13,
    letterSpacing: 0.8,
    color: DowanyeoColors.muted,
  );

  /// 로딩 화면 "오늘의 운세" 큰 타이틀(금색 그라데이션은 별도 ShaderMask로 적용).
  static const TextStyle loadingTitle = TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w900,
    fontSize: 46,
    letterSpacing: -1.4,
  );

  /// 로딩 화면 하단 "도완녀 선생님이 / 오늘의 기운을 읽고 있어요".
  static const TextStyle loadingBody = TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w800,
    fontSize: 22,
    height: 1.5,
    color: DowanyeoColors.fg,
  );

  static const TextStyle loadingBodyEmphasis = TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w900,
    fontSize: 22,
    height: 1.5,
    color: DowanyeoColors.glow,
  );

  /// 진행 문구.
  static const TextStyle loadingProgress = TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w600,
    fontSize: 14,
    color: DowanyeoColors.muted,
  );

  /// 약력.
  static const TextStyle bio = TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w600,
    fontSize: 12.5,
    color: DowanyeoColors.dim,
  );

  /// 무료 표시 알약.
  static const TextStyle freeBadge = TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w700,
    fontSize: 12,
    color: DowanyeoColors.glow,
  );

  /// 결과 화면 상단바 제목.
  static const TextStyle appBarTitle = TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w800,
    fontSize: 20,
    color: DowanyeoColors.glow,
  );

  /// 대표 사진 위 표시 알약.
  static const TextStyle heroBadge = TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w700,
    fontSize: 12,
    color: DowanyeoColors.glow,
  );

  /// 대표 사진 위 이름.
  static const TextStyle heroName = TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w800,
    fontSize: 24,
    color: DowanyeoColors.fg,
    shadows: [
      Shadow(color: Color(0x80000000), offset: Offset(0, 2), blurRadius: 12),
    ],
  );

  /// 대표 사진 위 약력.
  static const TextStyle heroBio = TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w600,
    fontSize: 13,
    color: DowanyeoColors.muted,
  );

  /// 헤드라인 두 줄.
  static const TextStyle headline = TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w800,
    fontSize: 26,
    height: 1.35,
    letterSpacing: -0.6,
    color: DowanyeoColors.fg,
  );

  static const TextStyle headlineEmphasis = TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w900,
    fontSize: 26,
    height: 1.35,
    letterSpacing: -0.6,
    color: DowanyeoColors.glow,
    shadows: [Shadow(color: Color(0x59E8C983), blurRadius: 14)],
  );

  /// 말풍선 카드 제목 "도완녀 선생님의 이야기".
  static const TextStyle talksTitle = TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w800,
    fontSize: 17,
    color: DowanyeoColors.glow,
  );

  /// 말풍선 본문.
  static const TextStyle talkBody = TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w500,
    fontSize: 15.5,
    height: 1.75,
    color: DowanyeoColors.fg,
  );

  static const TextStyle talkEmphasis = TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w800,
    fontSize: 15.5,
    height: 1.75,
    color: DowanyeoColors.glow,
  );

  /// 섹션 제목(오늘의 행운 등).
  static const TextStyle sectionTitle = TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w800,
    fontSize: 17,
    color: DowanyeoColors.fg,
  );

  /// 행운 그리드 큰 값.
  static const TextStyle luckyBig = TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w900,
    fontSize: 20,
    color: DowanyeoColors.glow,
  );

  /// 행운 그리드 항목 이름.
  static const TextStyle luckyLabel = TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w600,
    fontSize: 12,
    color: DowanyeoColors.dim,
  );

  /// 행운 그리드 값.
  static const TextStyle luckyValue = TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w800,
    fontSize: 14,
    color: DowanyeoColors.fg,
  );

  /// 마무리 인용구.
  static const TextStyle quote = TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w600,
    fontSize: 15,
    color: DowanyeoColors.muted,
  );

  /// 마무리 서명.
  static const TextStyle signature = TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w700,
    fontSize: 12,
    color: DowanyeoColors.glow,
  );

  /// 공유 버튼 글자.
  static const TextStyle shareButton = TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w800,
    fontSize: 16,
    color: Color(0xFF141C30),
  );

  /// 하단 안내.
  static const TextStyle footnote = TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w600,
    fontSize: 12,
    color: DowanyeoColors.dim,
  );

  /// 지난 운세 아카이브 메타.
  static const TextStyle archiveWhen = TextStyle(
    fontFamily: mono,
    fontSize: 10,
    letterSpacing: 0.8,
    fontWeight: FontWeight.w600,
    color: DowanyeoColors.dim,
  );

  static const TextStyle archiveTitle = TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w800,
    fontSize: 13.5,
    color: DowanyeoColors.fg,
  );

  static const TextStyle archiveGo = TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w800,
    fontSize: 12,
    color: DowanyeoColors.glow,
  );

  static const TextStyle pastBanner = TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w800,
    fontSize: 13,
    color: DowanyeoColors.fg,
  );

  static const TextStyle errorTitle = TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w700,
    fontSize: 20,
    height: 1.4,
    color: DowanyeoColors.fg,
  );

  static const TextStyle errorBody = TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w500,
    fontSize: 13.5,
    height: 1.7,
    color: DowanyeoColors.muted,
  );
}

/// 4pt 간격 스케일 — README §4-3.
class DowanyeoSpace {
  const DowanyeoSpace._();
  static const double sp1 = 4;
  static const double sp2 = 8;
  static const double sp3 = 12;
  static const double sp4 = 16;
  static const double sp5 = 20;
  static const double sp6 = 24;
  static const double sp8 = 32;
  static const double sp10 = 40;
  static const double sp12 = 48;
}

/// 모서리 반경 — README §4-3 (도장 6 / 행운 칸 12 / 버튼 14 / 카드 18 /
/// 하단바 위쪽 20 / 알약 999).
class DowanyeoRadius {
  const DowanyeoRadius._();
  static const double seal = 6;
  static const double luckyCell = 12;
  static const double button = 14;
  static const double card = 18;
  static const double navTop = 20;
  static const double pill = 999;
}
