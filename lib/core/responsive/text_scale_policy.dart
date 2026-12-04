// lib/core/responsive/text_scale_policy.dart
//
// [Phase1 완결] 귀인지도-반응형-Phase1-지시서.md §B-3 "결정 3"을 그대로
// 채택한다. 기존 `app_text_scale_guard.dart`(하한 0.9 — "사용자가 작게
// 설정한 것까지 0.9로 키운다 → 이건 명백한 버그다")를 대체하는 새 정책.
//
// 금지(§B-3 원문): "`app_text_scale_guard.dart`를 삭제하고 새 정책을
// 직접 적용하는 방식. 기존 파일을 **내부 구현만 교체**해 호출부
// (`lib/app.dart`)를 건드리지 않는다." — 이 파일 자체는 `app.dart`에서
// 직접 import하지 않는다. `app_text_scale_guard.dart`의 `clamp()` 내부
// 구현이 이 정책을 호출하도록 다음 커밋에서 교체한다.
import 'dart:math' as math;

import 'package:flutter/widgets.dart' show TextScaler;

/// 시스템 텍스트 배율과 앱 내부 배율(예: 결과 화면의 "가-/가+" 설정) 중
/// 큰 값을 채택해 단계적 상한으로 clamp하는 정책.
///
/// 하한은 **항상 1.0** — 사용자가 시스템에서 글자를 "작게" 설정했더라도
/// 그 의도를 꺾지 않는다(§B-3 "하한은 절대 1.0 미만으로 내리지 않는다
/// (사용자 설정을 축소하지 않는다)"). 상한은 Phase 진행에 따라
/// [currentMax] 값만 올린다 — 승격 조건은 Phase1-지시서 §B-3 표 참고:
///
/// | 단계 | 상한 | 승격 조건 |
/// |---|---|---|
/// | Phase 1~3 | 1.3 (현행) | — |
/// | Phase 4 | 1.6 | 매트릭스 15케이스 × 1.5에서 overflow 0 |
/// | Phase 6 | 2.0 | 매트릭스 15케이스 × 2.0에서 overflow 0 그리고 |
/// |   |   | P1 긴 글 화면에서 줄 길이·행간 유지 |
abstract final class TextScalePolicy {
  /// 단계별 상한. Phase 진행에 따라 이 값만 올린다.
  /// 하한은 절대 1.0 미만으로 내리지 않는다(사용자 설정을 축소하지 않음).
  static const double currentMax = 1.3; // Phase 1~3: 1.3
  // Phase 4 이후 1.6, Phase 6에서 2.0으로 승격(승격 조건 충족 시 표 참고).

  /// [system] 텍스트 배율(기기 접근성 설정 등)과 [appScale](앱 내부
  /// 사용자 설정, 없으면 1.0)을 받아 "둘 중 큰 값"을 [currentMax] 상한,
  /// 1.0 하한으로 clamp한 유효 배율을 반환한다.
  static double resolve(TextScaler system, double appScale) {
    final systemScale = system.scale(16) / 16;
    final effective = math.max(systemScale, appScale); // 둘 중 큰 값
    return effective.clamp(1.0, currentMax); // 하한 1.0 고정
  }
}
