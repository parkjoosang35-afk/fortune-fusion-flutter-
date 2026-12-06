import 'package:flutter/material.dart';

/// [귀인지도 전체 배경색 하단바 통일 — 2026-12 사용자 요청]
/// "귀인지도에 있는 모든 섹션들은 이제 색상 배경은 하단바 색상으로
/// 통일" — 앱 전체 Scaffold의 배경색을 하단바 색(MidnightNavTokens.bgBottom,
/// #111C33)과 동일한 단일 색으로 맞추기 위한 전역 단일 소스.
///
/// 이 작업은 "방법 B — 일괄 치환" 방식으로 진행한다: 전체
/// `backgroundColor:` 값을 이 상수로 정규식 일괄 치환한 뒤, 각 화면을
/// 스크린샷으로 순회하며 이 어두운 배경 위에서 안 보이게 된 밝은 텍스트/
/// 카드(예: 마이페이지의 한지색 테마, 정통사주/타로/궁합 등 라이트 톤
/// 화면)를 건별로 보정한다. 보정 내역은 각 파일의 수정 지점에 주석으로
/// 남긴다.
class AppBackground {
  AppBackground._();

  /// 복주머니 탭 V3에서 쓰는 `LuckyBoxTokens.base`와 동일한 값
  /// (#111C33) — 하단바(MidnightNavTokens.bgBottom은 #162544로 살짝
  /// 밝은 보정값이지만, 사용자가 지정한 "하단바 색상"은 복주머니 V3
  /// 작업에서 이미 확정한 단색 #111C33을 가리킨다).
  static const Color base = Color(0xFF111C33);
}
