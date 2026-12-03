# Phase 2 런북 STEP 1 / STEP 2 — 진단 결과

귀인지도-Phase2-런북.md 지시 순서대로 STEP 1→2를 수행한 결과.

## STEP 1 — `guinji_map_result_screen` 하네스 결함 여부

**판정: 하네스 결함 확정. 화면 버그 아님.**

`test/responsive/_diag_map_result_test.dart`로 390×844 기준선에서 2단계 확인:

| 단계 | 결과 |
|---|---|
| DIAG 1 — Provider 없이 pump | `ProviderNotFoundException: Could not find the correct Provider<GuinjiProvider> above this GuinjiMapResultScreen Widget` |
| DIAG 2 — Provider(AuthProvider/GuinjiProvider/TextScaleProvider) 넣고 pump | 예외 없음(`null`) |

**근거**: `GuinjiMapResultScreen`은 내부에서 `ResultTextScaleOverlay`(`TextScaleProvider` 필요)로 감싸져 있고, 기존 `guinji_map_screens_smoke_test.dart`도 `AuthProvider`+`GuinjiProvider`+`TextScaleProvider` 3개를 함께 제공한다. 이전 턴의 1b-lite 테스트(`test/phase1b_lite_test.dart`)는 이 Provider 3개를 전혀 주입하지 않고 화면을 단독 pump했다 — **런북 예측이 정확히 들어맞았다.**

**조치**: `test/support/matrix.dart`의 `pumpScreen()`에 `providers` 파라미터를 추가(기본값 `const []`, 기존 호출부 영향 없음).

### STEP 1 재측정 결과 (providers 주입 후 kCritical 4케이스)

`test/phase1b_lite_test.dart`의 `guinji_map_result_screen` 그룹에 Provider 3종(AuthProvider/GuinjiProvider/TextScaleProvider)을 주입해 재실행했다.

| 케이스 | 결과 |
|---|---|
| 320x568 | ✅ |
| 900x1200 | ✅ |
| 390x420+keyboard | ✅ |
| 390x844@2.0 | ❌(overflow) — **신규 발견, 하네스 결함이 아니라 진짜 화면 버그** |

**390x844@2.0 overflow 원문**(`test/responsive/_diag_step1_mapresult_textscale_test.dart`로 재확인):

```
A RenderFlex overflowed by 10.0 pixels on the right.
  Row:file:///home/user/flutter_app/lib/features/guinji/presentation/guinji_map_result_screen.dart:1006:13
constraints: BoxConstraints(0.0<=w<=145.0, 0.0<=h<=Infinity)
size: Size(145.0, 43.0)
```
```
A RenderFlex overflowed by 24 pixels on the bottom.
  Column:file:///home/user/flutter_app/lib/features/guinji/presentation/guinji_map_result_screen.dart:1003:16
constraints: BoxConstraints(w=145.0, h=94.1)
size: Size(145.0, 94.1)
```

**맥락(소스 확인)**: `_TypeGuideCard`(1003행 Column, 1006행 Row) — `GridView.count(crossAxisCount: 2, childAspectRatio: 1.4)`(944행) 안의 카드. 카드 폭이 `(화면폭-여백)/2 ≈ 145px`로 고정되는데, 글자 200% 확대 시 아이콘 박스(26x26, 고정)+아이콘 글자(14pt→28pt 환산)+라벨 텍스트(15pt→30pt 환산)를 담은 `Row`가 가로 145px를 10px 초과하고, 그 아래 설명/카운터 줄까지 포함한 `Column` 전체 높이도 `childAspectRatio: 1.4`로 고정된 카드 높이(94.1px)를 24px 초과한다. 코드 주석(936행 부근)에 "320px 폭에서 이미 한 번 겹침 버그가 발생했었다"는 이력이 남아 있어, **글자 확대 환경에서 이 카드 레이아웃이 반복적으로 임계 상태**임을 시사한다.

**판정**: 이것은 STEP 1이 찾으려던 "하네스 결함"이 아니라, Provider를 정상 주입한 뒤에야 드러난 **진짜 화면 버그**다. 런북 §3 금지사항("guinji_map_result 화면 코드 수정")에 따라 이번 턴에는 수정하지 않고 기록만 한다 — Phase 2 다음 라운드(또는 STEP5 이후) 수정 후보로 남긴다.

## STEP 2 — `decor_screen` / `wish_light_screen` 390×420+keyboard overflow 원문

### `decor_screen` @390×420+keyboard

```
A RenderFlex overflowed by 370 pixels on the bottom.
The relevant error-causing widget was:
  Column
  Column:file:///home/user/flutter_app/lib/features/wishroom/features/decor/decor_screen.dart:249:20
constraints: BoxConstraints(0.0<=w<=390.0, 0.0<=h<=120.0)
size: Size(390.0, 120.0)
```

**맥락(소스 확인)**: 249행은 상단 "방 미리보기" 블록을 감싸는 최상위 `Column`(화면 전체 바디 Column — 미리보기 `AnimatedContainer` + 뱃지 목록 + 바텀패널을 세로로 쌓는 구조). 키보드가 올라와 가용 높이가 120px로 줄어든 상태에서 `_previewCollapsed`가 아닐 때 미리보기 높이(400px) + 하단 바텀패널 등 고정 높이 자식들의 합이 그대로 넘친다 — **키보드 등장 시 레이아웃이 전혀 축소되지 않는 전형적 "화면보다 콘텐츠가 크면 그냥 넘친다" 패턴**(이 화면 자체에 텍스트 입력 포커스가 없어 실사용자가 이 화면에서 키보드를 띄울 일은 드물지만, kCritical 4케이스 중 하나이므로 기록).

### `wish_light_screen` @390×420+keyboard

```
A RenderFlex overflowed by 100 pixels on the bottom.
The relevant error-causing widget was:
  Column
  Column:file:///home/user/flutter_app/lib/features/wishroom/features/compose/wish_light_screen.dart:147:28
constraints: BoxConstraints(w=342.0, h=76.0)
size: Size(342.0, 76.0)
```

**맥락(소스 확인)**: 147행은 ph3(암전+CTA) 단계의 `Column(mainAxisAlignment: MainAxisAlignment.end, children: [제목 Text, SizedBox(10), 부제 Text, SizedBox(22), CTA 버튼])` — `SafeArea > Padding(bottom:44)` 안에 있다. 키보드로 가용 높이가 76px까지 줄어든 상태에서 제목(2줄, 26pt)+부제(14pt)+버튼(고정 높이)을 전부 담을 수 없다. 이 화면도 텍스트 입력 포커스가 없는 연출 화면이라 실사용자가 키보드를 띄울 경로는 없지만, kCritical 4케이스 중 하나이므로 기록.

### STEP 2 판정

두 건 모두 **"위젯 이름 + 파일:줄 + 픽셀 수"가 확보됨** — 런북 §2 STEP2 기준대로 "원인 미특정"에서 벗어났다. 둘 다 `Column`이 가용 높이보다 큰 고정 크기 자식들을 가진 전형적 overflow이며, 실제 사용자가 도달 가능한 경로인지(이 두 화면 모두 텍스트 입력 포커스가 없어 키보드 등장 경로가 불분명)는 **별도 확인이 필요**하다 — Phase 2 수정 우선순위에 반영할 사안이지 지금 수정하지 않는다(런북 §3 "화면 코드 수정 금지" 범위에는 없지만, STEP 5(wr_canvas 교체) 전까지 lib/ diff 0줄 유지가 런북 §4 제출물 요구사항이므로 수정을 보류한다).

## 신규/수정 파일

- `test/responsive/_diag_map_result_test.dart` (신규) — STEP 1 진단
- `test/responsive/_diag_step2_overflow_test.dart` (신규) — STEP 2 진단
- `test/support/matrix.dart` (수정) — `pumpScreen()`에 `providers` 파라미터 추가(런북 지시 시그니처 그대로)
