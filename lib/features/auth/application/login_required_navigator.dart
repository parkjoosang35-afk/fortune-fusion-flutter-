import 'package:flutter/material.dart';

/// [로그인 유도 공용화, 2026-12]
///
/// 앱 전역에 흩어져 있던 "로그인이 필요하면 `/login`으로 보낸다"는
/// `Navigator.of(context).pushNamed('/login')` 호출(약 33곳 — 마이페이지
/// 지갑/설정/운세보관함, 귀인지도, 궁합지도, 복주머니 쿠폰, 신당, 프리패스,
/// 결과보기 게이트 시트 등)을 이 한 함수로 일원화한다.
///
/// [설계 원칙 — 동작 변경 없음] 각 호출부가 로그인 전에 하던 고유한 동작
/// (PendingXXXStore에 draft 저장, "로그인이 필요합니다" 토스트, 열려 있던
/// 바텀시트/다이얼로그 pop 등)은 전혀 사라지지 않는다 — 그 동작을
/// [beforeNavigate] 콜백으로 그대로 넘겨 받아 네비게이션 직전에 똑같이
/// 실행한다. 이 함수 자체는 "그 다음에 `/login`으로 이동한다"는 마지막
/// 한 줄만 공용화할 뿐이다.
///
/// 반환값은 기존처럼 `pushNamed`가 돌려주는 `Future`를 그대로 넘겨준다
/// (예: `saju_renewal_home_screen.dart`처럼 로그인 완료까지 `await`해서
/// 이어서 처리하던 호출부도 동작이 바뀌지 않는다).
Future<T?> requireLogin<T>(
  BuildContext context, {
  VoidCallback? beforeNavigate,
}) {
  beforeNavigate?.call();
  return Navigator.of(context).pushNamed('/login');
}
