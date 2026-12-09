/// README §5 공통 규칙 + `design_files/saju/v3/app3-screens.jsx`의
/// `A3_NO_GBAR`/`A3_NO_BACK` 1:1 포팅.
///
/// 정통종합사주 28화면 중 결제·생성 흐름 화면에서는 전역 하단바와
/// 뒤로가기를 숨겨 이탈/중복 결제를 막는다. 각 화면이 자신의
/// [PremiumSajuScreenId]를 선언하면, 공통 스캐폴드가 이 두 집합을 보고
/// 하단바 표시 여부와 `PopScope.canPop`을 함께 결정한다.
enum PremiumSajuScreenId {
  banner, // 00 — 홈 화면에 얹는 배너라 스캐폴드 대상 아님(참고용).
  intro, // 01
  basic, // 02
  timeSheet, // 02b(바텀시트)
  preview, // 03
  reality, // 04
  confirm, // 05
  useConfirmSheet, // 06
  pouchShort, // 06a — PouchShortageSheet(이미 구현됨)
  pouchShop, // 06b
  billing, // 06c
  pouchDone, // 06d
  payCancel, // 06e
  payFail, // 06f
  verify, // 06g
  style, // 06h
  progress, // 07
  progressError, // 07b
  push, // 08
  issued, // 09
  summary, // 10
  partDetail, // 10b
  reading, // 11
  viewer, // 11(PDF 열람, 뷰어 전용)
  share, // 12
  library, // 13
  refundInfo, // 13b
  restyle, // 13c
  restyleWait, // 13d
}

/// README §5 "결제 · 생성 중에는 하단바를 숨깁니다".
const Set<PremiumSajuScreenId> kPremiumSajuNoGlobalBar = {
  PremiumSajuScreenId.pouchShort,
  PremiumSajuScreenId.pouchShop,
  PremiumSajuScreenId.billing,
  PremiumSajuScreenId.pouchDone,
  PremiumSajuScreenId.payCancel,
  PremiumSajuScreenId.payFail,
  PremiumSajuScreenId.verify,
  PremiumSajuScreenId.style,
  PremiumSajuScreenId.progress,
  PremiumSajuScreenId.restyle,
  PremiumSajuScreenId.restyleWait,
  PremiumSajuScreenId.push,
  PremiumSajuScreenId.viewer,
};

/// README §5 "뒤로가기도 숨깁니다(이탈 · 중복 결제 방지)".
const Set<PremiumSajuScreenId> kPremiumSajuNoBack = {
  PremiumSajuScreenId.billing,
  PremiumSajuScreenId.verify,
  PremiumSajuScreenId.pouchDone,
  PremiumSajuScreenId.progress,
  PremiumSajuScreenId.restyleWait,
  PremiumSajuScreenId.push,
};

extension PremiumSajuScreenIdFlags on PremiumSajuScreenId {
  bool get hidesGlobalBottomBar => kPremiumSajuNoGlobalBar.contains(this);
  bool get hidesBackButton => kPremiumSajuNoBack.contains(this);
}
