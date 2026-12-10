import 'package:flutter/material.dart';

/// 도완녀의 부적 디자인 토큰 — design_handoff_doawannyeo_app/prototype/v5.css
/// `:root` 남색 단일 팔레트를 그대로 옮긴 값이다.
/// (주의: 이전 "신당(THE SHRINE) v3"의 따뜻한 한지색 팔레트는 이 파일에서
/// 완전히 대체되었다 — 더 이상 사용하지 않는다.)
class ShrineV3Colors {
  ShrineV3Colors._();

  // v5.css --bg / --bg2
  static const paper = Color(0xFF0B1330);
  static const paperDark = Color(0xFF101B3D);

  // v5.css --ink / --ink2 / --ink3 (원래 rgba(243,234,215,x) 를 알파값으로 변환)
  static const ink = Color(0xFFF3EAD7);
  static const ink2 = Color(0xB8F3EAD7); // alpha .72
  static const ink3 = Color(0x7AF3EAD7); // alpha .48

  // v5.css --red (경고/배지 색 — 기존 seal 참조 자리를 대체)
  static const seal = Color(0xFFC4402F);
  static const jade = Color(0xFF2F7A5A); // 유지(사용처 적음)

  // v5.css --line
  static const line = Color(0x38D9B56A); // rgba(217,181,106,.22)

  // v5.css --card
  static const card = Color(0x0CFFFFFF); // rgba(255,255,255,.045)
  static const card2 = Color(0x12FFFFFF); // rgba(255,255,255,.07)

  // [버그 수정 2026-12 — 버튼 색상 통일] 사용자 리포트: "수능부적
  // 모두보기 박스을 [3번째 첨부한 색]으로 바꾸는데 이색의 박스을 찾아서
  // 전체 3번째 첨부한 색으로 바꿔". 3번째 첨부 이미지("가족에게 확인하고
  // 올게요" 버튼)는 귀인지도/정통종합사주/생년월일 입력 모달 등 앱
  // 전역에서 이미 쓰는 공용 금색(#F5CF6A)과 같은 톤이다. `gold`가 이
  // 파일(부적) 전체에서 버튼·테두리·강조색의 단일 소스로 쓰이므로, 이
  // 상수 하나만 교체하면 "같은 색의 박스" 전체(수능 부적 모두 보기 버튼
  // 포함)가 한 번에 전역 공용 금색으로 바뀐다(기존 v5.css 전용
  // #D9B56A는 더 이상 쓰지 않는다).
  // [2026-12 — 카카오 옐로 시도 롤백] 카카오 옐로(#FEE500)로 바꿨다가
  // 사용자가 "다시 원상복구" 요청 → 이 공용 금색(#F5CF6A)으로 되돌림.
  static const gold = Color(0xFFF5CF6A);
  static const goldDeep = Color(0xFFF5CF6A);
  static const gold2 = Color(0xFFF0D595);
  static const goldBtnEnd = Color(0xFFB8903F); // v5.css .btn 그라데이션 끝색

  // [버그 수정 2026-12-08] QA 1차 §2: 히어로 알약(「도완녀의 부적」)의
  // 배경은 v5.css `.pill{background:rgba(217,181,106,.15)}`로, 흰색
  // 틴트인 card2(rgba(255,255,255,.07))와는 다른 "금색" 틴트다. 두
  // 색이 이름만 보면 헷갈리기 쉬워 별도 상수로 분리해 혼동을 막는다.
  static const pillGoldBg = Color(0x26F5CF6A); // 통일된 gold 톤의 15% 틴트
}

class ShrineV3TextStyles {
  ShrineV3TextStyles._();

  static const title = TextStyle(
    fontFamily: 'NotoSerifKR',
    fontWeight: FontWeight.w900,
    color: ShrineV3Colors.ink,
  );

  // [폰트 전환 — 2026-11] GowunBatang -> Pretendard.
  static const body = TextStyle(
    fontFamily: 'Pretendard',
    fontWeight: FontWeight.w700,
    color: ShrineV3Colors.ink2,
  );

  static const ui = TextStyle(
    fontFamily: 'Pretendard',
    fontWeight: FontWeight.w600,
    color: ShrineV3Colors.ink2,
  );

  static const mono = TextStyle(
    fontFamily: 'IBMPlexMono',
    fontWeight: FontWeight.w600,
    color: ShrineV3Colors.gold,
    letterSpacing: 0.5,
  );
}

/// 9개 카테고리별 포인트 컬러 — 새 도완녀의 부적 디자인은 단일 남색/금색
/// 팔레트를 쓰므로 모든 카테고리가 동일한 gold 톤을 사용한다
/// (칩 on-상태 등은 ShrineV3Colors.gold 하나로 통일).
///
/// [버그 수정 2026-12 — 버튼 색상 통일] 이 맵은 모두
/// `ShrineV3Colors.gold`를 참조하므로, 위 상수 값이 바뀌면 이 맵의
/// 9개 항목도 자동으로 함께 바뀐다.
const Map<String, Color> kShrineCategoryTints = {
  'wealth': ShrineV3Colors.gold,
  'biz': ShrineV3Colors.gold,
  'love': ShrineV3Colors.gold,
  'harmony': ShrineV3Colors.gold,
  'exam': ShrineV3Colors.gold,
  'suneung': ShrineV3Colors.gold,
  'health': ShrineV3Colors.gold,
  'ward': ShrineV3Colors.gold,
  'wish': ShrineV3Colors.gold,
};

const Map<String, String> kShrineCategoryLabels = {
  'wealth': '재물',
  'biz': '사업 · 일',
  'love': '인연 · 사랑',
  'harmony': '화합 · 가정',
  'exam': '학업 · 목표',
  'suneung': '수능 · 합격',
  'health': '건강 · 평안',
  'ward': '액막이 · 수호',
  'wish': '소원 · 개운',
};

/// README §4-1 소망 최대 길이.
const int kShrineWishMaxLength = 40;

/// §6 唯一 수명/향 올리기 상수(화면단 표시 용도 — 실제 계산은 전부 서버가
/// 담당하고, 서버 응답의 daysRemaining/expiresDateKey를 그대로 표시한다).
const int kShrineLifeDays = 49;
const int kShrineIncenseBonusDays = 3;
