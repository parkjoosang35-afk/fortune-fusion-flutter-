# Transform.scale 3분류 — 최종 확정 (스크립트 1차 + 수동 전수 재검토)

- 전체 호출(주석 제외, 실제 코드만): **85건**
- 1차 스크립트 판정: A 23 / B 39 / **C 23**
- 사용자 지시(결정 1)에 따라 **C 23건 전수를 수동 코드 열람으로 재검토**함
- 재검토 결과: **C 23건 중 21건이 거짓양성**(실제로는 애니메이션, 5줄 윈도우 한계로 오분류) / **진짜 위반은 2건**

## 최종 집계 (수동 재검토 반영)

| 분류 | 스크립트 1차 | 수동 재검토 후 최종 | 설명 |
|---|---|---|---|
| A. 애니메이션 (제외) | 23 | **44** (23 + 거짓양성 21) | AnimationController/Tween/AnimatedBuilder/Ticker 기반 |
| B. 비주얼 연출 (허용) | 39 | **39** (변동 없음) | 장식 요소 확대, Text 미포함 |
| C. 레이아웃 스케일 (위반→수정 대상) | 23 | **2** | `wr_canvas.dart:101`, `:136`만 해당 |
| **합계** | 85 | 85 | |

## 결론

74건(→85건)은 **과대평가였습니다.** 실제 위반은 `WrCanvasScaler` 본체(`wr_canvas.dart`) 1개 클래스, 2개 호출 지점뿐입니다. 이는 사용자가 지시한 N2 원칙("전역 축소확대 금지")을 가장 전형적으로 위반하는 코드로, `legacyFitWidth` 분기(101행)와 기본 분기(136행) 둘 다 `LayoutBuilder` + `child: child`(외부에서 주입된 임의 서브트리, 실질적으로 화면 전체)를 감싸는 구조입니다.

**스크립트의 한계**: "상위 5줄 윈도우"로 애니메이션 마커를 찾는 방식은 `AnimatedBuilder`/`TweenAnimationBuilder`의 `builder:` 콜백이 계산 로직 여러 줄 뒤에 `Transform.scale`을 반환하는 흔한 패턴, 그리고 `TickerProviderStateMixin` + raw `Ticker`(Tween/AnimationController 미사용) 패턴을 탐지하지 못해 21건을 거짓양성으로 분류했습니다. 스크립트 자체의 윈도우를 넓히는 작업은 하지 않았습니다 — 이번 결정 1의 목표는 "최종 3분류 표 확정"이며, 85건 전수를 수동으로 직접 열람해 이미 완료했으므로 스크립트 정확도 개선은 효용이 없습니다(Phase 1b-lite 진행이 우선).

## C 23건 전수 재검토 상세

### 진짜 위반 (2건) — 수정 대상

| 파일:줄 | 근거 |
|---|---|
| `lib/features/wishroom/core/wr_canvas.dart:101` | `legacyFitWidth` 분기. `ClipRect(child: OverflowBox(..., child: Transform.scale(scale: c.maxWidth/wrCanvasW, alignment: topCenter, child: child)))` — 애니메이션 마커 없음, `child`는 외부에서 주입된 임의 서브트리(실질적으로 화면 전체) |
| `lib/features/wishroom/core/wr_canvas.dart:136` | 기본 분기. 동일 구조, `scale`은 `min(maxWidth/390, maxHeight/effectiveH)` 또는 `maxWidth/390` — 전형적인 "전역 축소확대" |

### 거짓양성 (21건) — 애니메이션 확인, 조치 불필요

| 파일:줄 | 실제 근거 (애니메이션 마커) |
|---|---|
| `lib/core/widgets/intro_shell.dart:178` | `pulse` 변수, 상위 애니메이션 빌더(윈도우 밖) |
| `lib/features/attendance/presentation/attendance_minimal_screen.dart:677` | `_stampController.value` 기반 (AnimatedBuilder, builder 콜백 내부 8줄) |
| `lib/features/fortune/tarot/presentation/oz/widgets/oz_card_spread.dart:538` | AnimatedBuilder 기반, builder 내부 계산 로직으로 윈도우 밖 |
| `lib/features/fortune/tarot/presentation/oz/widgets/oz_reveal_ritual_overlay.dart:122` | `breathe` 변수, AnimatedBuilder 기반 |
| `lib/features/fortune/tarot/presentation/tarot_category_detail_screen.dart:207` | `AnimatedBuilder(animation: controller, ...)` 명시 확인 (7줄 위) |
| `lib/features/guinji/widgets/guinji_intro_cinematic.dart:785` | `TickerProviderStateMixin` + raw `Ticker`(Tween/AnimationController 미사용 — 마커 자체 없음) |
| `lib/features/home/presentation/widgets/welcome_reward_modal.dart:481` | `AnimatedBuilder(animation: widget.sparkle, ...)` 명시 확인 |
| `lib/features/luckybag/presentation/luckybag_open_animation_screen.dart:129` | `_buildSparkles(sparkleT)`, builder 패턴 내부 |
| `lib/features/luckybag/presentation/luckybag_result_screen.dart:121` | `_controller.value` 기반 |
| `lib/features/pouch_box/presentation/widgets/pouch_opening_view.dart:55` | `AnimatedBuilder(animation: _controller, ...)` 명시 확인 |
| `lib/features/saju_renewal/screens/saju_intro_screen.dart:248` | `TweenAnimationBuilder<double>(tween: Tween<double>(...), builder: ...)` 명시 확인 |
| `lib/features/saju_renewal/widgets/saju_result_access_gate_sheet.dart:861` | `AnimatedBuilder(animation: _controller, ...)` 명시 확인 |
| `lib/features/wallet/presentation/widgets/send_bok_success_dialog.dart:166` | `AnimationController` + `AnimatedBuilder` 명시 확인 (`scaleValue = scale.value.clamp(...)`) |
| `lib/features/wishroom/core/fx/wr_fx.dart:621` | `AnimatedBuilder(animation: _c, ...)` 명시 확인 |
| `lib/features/wishroom/features/compose/sealed_done_screen.dart:76` | `AnimatedBuilder(animation: _c, ...)` 명시 확인 (두루마리 말림) |
| `lib/features/wishroom/features/compose/sealed_done_screen.dart:118` | `AnimatedBuilder(animation: _c, ...)` 명시 확인 (인장 쾅) |
| `lib/features/wishroom/features/compose/wish_light_screen.dart:250` | `animation: _c, builder: ...` 명시 확인 |
| `lib/features/wishroom/features/room/main_room_screen.dart:2233` | 애니메이션 값(v/t/op/scale/dy) 기반 |
| `lib/features/wishroom/features/room/main_room_screen.dart:2838` | 애니메이션 값(op/dy/scale) 기반 |
| `lib/features/wishroom/features/room/main_room_screen.dart:2959` | 애니메이션 값(v/op/scale) 기반, `child: widget.child`는 애니메이션 wrapper |
| `lib/features/wishroom/features/room/main_room_screen.dart:4687` | `AnimatedBuilder(animation: _c, builder: (_, child) {...return Transform.scale(scale: scale, child: child);})` 명시 확인 |

## 다음 조치

1. `wr_canvas.dart`는 수정하지 않습니다 — Phase 1은 **측정만**, 수정은 Phase 2입니다. 여기서는 "위반 확정"만 기록합니다.
2. Phase 2 리팩터링 범위는 **`WrCanvasScaler` 클래스 1개**로 축소됩니다(v1.0 §5.2 `FixedAspectCanvas`로 대체 예정) — `wr_canvas.dart`를 쓰는 모든 wishroom 화면(HIGH 9종 등)이 이 클래스 하나의 수정으로 함께 해결됩니다.
3. HIGH 10건 재검증(320×568 1케이스)으로 다음 단계 진행.
