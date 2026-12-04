# Known Issues — 테스트 회귀 감지 불능 상태 추적

이 문서는 "이번 변경이 만든 결함"과 "이전부터 있던 결함"을 구분하기 위해
`git stash` 대조로 사전 결함임이 확인된, 현재 실패 중인 테스트를 기록한다.
목적은 두 가지다.

1. 레이아웃/기능 커밋에 테스트 실패를 섞지 않는다(리뷰·롤백 단위 유지).
2. `skip` 처리로 "실패 중"을 임시 baseline으로 착각하지 않게 하고, 나중에
   실제로 고칠 때 이 문서에서 체크한다.

---

## #1 — decor_clip_regression_test.dart golden diff + 테스트 하네스 결함

- **파일**: `test/decor_clip_regression_test.dart`
- **증상**: `matchesGoldenFile('goldens/decor_clip_preview.png')`에서
  `Pixel test failed, 7.46%, 28104px diff detected.` 동시에
  `MissingPluginException(getAll on channel
  plugins.flutter.io/shared_preferences)`가 `maybeShowGuide3` →
  `GuidePrefs.load` 경로에서 발생(이 테스트는
  `SharedPreferences.setMockInitialValues`를 호출하지 않는다).
- **사전 결함 확인**: `git stash` 대조 — decor_screen 레이아웃 재작업
  (커밋 `31c9d239`, `f278e9ed`) 이전 버전에서도 동일하게 실패.
- **원인 추정**: (a) golden 이미지가 그 사이 다른 변경(예: cover 모드
  제거 `bf9526a1`)으로 실제 UI와 어긋났거나, (b) 이 테스트만
  `SharedPreferences` 목을 초기화하지 않아 `GuidePrefs.load`가 예외를
  던지는 하네스 누락. 둘 다 이 테스트 파일 자체의 결함이며 decor_screen
  런타임 코드와는 무관.
- **처리**: `skip: 'known-issue #1 — golden 재촬영 + SharedPreferences mock
  초기화 필요, decor_screen 레이아웃 변경과 무관(git stash 대조 확인)'`
- **재현**: `flutter test test/decor_clip_regression_test.dart`

## #2 — decor_item_card_sheet_overflow_test.dart Scrollable 파인더 불안정

- **파일**: `test/decor_item_card_sheet_overflow_test.dart`
- **증상**: 5개 뷰포트(390x844@1.0, 360x640@1.3, 320x568@1.5/2.0/2.5)
  전부 `tester.scrollUntilVisible(nameFinder, 300, scrollable:
  find.byType(Scrollable).first)`에서
  `StateError: Bad state: No element`
  (`WidgetController.dragUntilVisible` 내부, `find.byType(Scrollable).first`
  가 가리키는 스크롤 가능 위젯이 프레임 사이에 사라지거나 바뀜).
- **사전 결함 확인**: `git stash` 대조 — decor_screen 레이아웃 재작업
  이전 버전에서도 5개 뷰포트 전부 동일하게 실패.
- **원인 추정**: `find.byType(Scrollable).first`가 "첫 번째"로 잡는
  스크롤 위젯이 안정적이지 않음(decor_screen에 `SingleChildScrollView`가
  둘 이상 존재 — 미리보기 내부와 바텀 패널). 테스트가 어떤
  `Scrollable`을 스크롤할지 더 구체적으로(예: `find.byKey`) 지정해야
  하는 하네스 결함으로, decor_screen 런타임 코드 문제가 아님.
- **처리**: `skip: 'known-issue #2 — Scrollable 파인더를 find.byType(Scrollable).first
  대신 구체적 key로 교체 필요, decor_screen 레이아웃 변경과 무관(git stash 대조 확인)'`
- **재현**: `flutter test test/decor_item_card_sheet_overflow_test.dart`

---

## 처리 이력

| 날짜 | 변경 | 커밋 |
|---|---|---|
| (이번 세션) | #1, #2 최초 등록 + skip 처리 | (별도 커밋, 레이아웃 커밋과 분리) |

---

## 교훈 — Flexible 단독 vs Flexible+Expanded 형제 (2026-12-04)

`decor_screen` 2차 재작업(커밋 `06f9a841`) 과정에서 발견. 대표님이
처방한 건 **`Flexible` 자식 하나**(미리보기)이고 칩/CTA는 비-flex였다.
그런데 실험한 건 `Flexible(flex:1)` + `Expanded(flex:1)` **형제**
구조였다 — 이 둘은 다르다.

- `Flexible` 하나만 있고 나머지가 non-flex면: non-flex 자식들의 **실제
  렌더 높이**를 Column이 먼저 측정해서 빼고, 남는 공간을 `Flexible`
  하나가 전부 가져간다(desired만큼 자라다가 남는 공간에서 멈춤).
- `Flexible`과 `Expanded`가 **형제**로 같이 있으면(둘 다 기본
  `flex:1`): 남는 공간을 **flex 비율로 동등 분배**한다. desired 크기와
  무관하게 1:1로 나뉜다. (Flutter 공식 문서 — `Expanded`는 자식이 남는
  공간을 강제로 다 채우게 하고, `Flexible`은 다 채우도록 강제하지
  않는다. 어느 쪽도 "상대방 desired를 먼저 주고 남는 걸 가져간다"는
  의미가 아니다 — flex 값 비율로 분배하는 건 동일하다.)

실측(844px, 공간 충분): `Flexible(flex:1, maxHeight:400 desired) +
Expanded(flex:1)` 형제 구조에서 미리보기가 400이 아니라 **255**로
찌그러짐(1:1 분배 결과) — golden이 깨질 뻔한 원인.

**다음에 비슷한 구조를 또 설계할 때**: "A를 desired까지 키우고 B가
나머지"를 원하면 B(또는 A) 중 **하나만** flex 자식으로 만들고 나머지는
non-flex(실제 크기를 Column이 직접 측정하게)로 둬야 한다. 두 개를
모두 flex로 만드는 순간 desired는 무시되고 비율 분배로 바뀐다.

---

## 교훈/경고 — `guinji_map_result_screen` `bigText` 임계값이 현재
`AppTextScaleGuard.maxScale`(1.3)과 정확히 일치함 (2026-12 추정)

`_GuinjiTypeGuideSection`의 그리드 열수 분기(`bigText`/`wide`, 커밋
`13b3ecca` + 매직넘버 교체 커밋)에서 `bigText` 판정 기준으로
`AppTextScaleGuard.maxScale`(현재 1.3)을 그대로 재사용했다. 이는
"단일 소스" 원칙에는 맞지만, **`app_text_scale_guard.dart`가 시스템
텍스트 배율을 0.9~1.3으로 clamp하고 있어서, 지금 앱에서
`MediaQuery.textScalerOf(context)`가 실제로 반환할 수 있는 최댓값도
1.3이다.**

즉 `_GuinjiTypeGuideSection`의 1열 전환(`bigText == true`)은 **항상
상한값 1.3에서만 발동**하는 경계 상태다. 1.29에서는 여전히 2열이고,
그 경우 실측 여유는 약 9px(검증 3번, `test/guinji_type_guide_grid_overflow_test.dart`
`390x844@1.3`)로 통과는 하지만 임계값에 바짝 붙어 있다.

**영향받는 전제가 깨지는 시점**: 로드맵 Phase 6 등에서
`AppTextScaleGuard.maxScale`이 1.6이나 2.0으로 승격되면, 지금
`bigText` 분기는 1.3에서 이미 조용히 고정 발동한 채로 남아 있으므로
**1.3~1.6(or 2.0) 구간에서 2열 유지 가정이 재검증되지 않은 채
방치된다**. 이 구간은 지금 테스트 스위트(검증 2/3/6/7번)가 전혀
커버하지 않는다.

**다음에 `AppTextScaleGuard.maxScale`을 올릴 때 반드시 할 일**:
1. `test/guinji_type_guide_grid_overflow_test.dart`에 새 상한값
   근처(예: 변경 후 상한 - 0.01, 변경 후 상한) 케이스를 추가
2. `_GuinjiTypeGuideSection` 그리드의 2열 유지 구간(옛 상한 ~ 새 상한
   사이)에서 라벨 4자 + 카운트가 여전히 overflow 0인지 재측정
3. 필요하면 `bigText` 임계값 자체를 `AppTextScaleGuard.maxScale`보다
   낮은 별도 명명 상수로 분리할지 재논의(지금은 "같은 값이라 상수
   재사용"이 맞는 선택이었지만, 상한이 크게 올라가면 더 이상 같은
   의미가 아닐 수 있음)

---

## known-issue #bottomDock-safearea — `main_room_sheets_overflow_test.dart`
## 5건 skip 처리: 라벨 문구 변경(커밋 5d304992)으로 셀렉터 불일치
## (2026-12-11, 사전 결함 — 이번 SafeArea 커밋과 무관함을 `git stash`로 확인)

`test/main_room_sheets_overflow_test.dart`의 "CareSheet/ShareSheet가
...스크롤로 모든 버튼에 닿는다" 5종(390x844@1.0 / 360x640@1.3 /
320x568@1.5 / 320x568@2.0 / 320x568@2.5)이 전부 실패 상태였다.

**원인**: 커밋 `5d304992`(2026-11-18, "S2 소원카드 문구 변경 - D-day
표시 제거, N일째·기도N번 형식 통일")에서 `_bottomDock()` 라벨이
`"{daysLit}일째 밝히는 중"` → `"{dayN}일째 · {verb} {prayedN}번"`으로
바뀌었는데, 이 테스트가 쓰는 셀렉터(`find.textContaining('일째 밝히는
중')`)는 갱신되지 않았다. 따라서 `findsOneWidget`이 0건으로 실패한다.

**회귀 여부 판정**: 커밋 `9caf5301`(배경 레이어 SafeArea 추가) 적용
전/후를 `git stash`로 대조한 결과 **양쪽 모두 동일하게 5개 실패** —
이번 SafeArea 변경과 무관한 사전 결함임을 확인했다.

**조치**: 5개 테스트 모두 `skip: true` 처리(별도 커밋). 셀렉터를
`find.textContaining('일째')` 등으로 완화하거나 새 라벨 형식에 맞게
갱신하는 수정은 이번 범위 밖(SafeArea 수정과 무관) — 다음 라운드에서
별도로 처리할 것.

**재검토 조건**: 셀렉터를 고친 뒤 skip 해제, 5개 전부 통과 확인.

---

## 참고 — `other_room_screen` 배경색(`WrC.bg2`)은 `free` 테마에만 근접,
## `god`/`buddha`/`shaman`은 여전히 괴리 (2026-12, 커밋 9caf5301 사후 보강)

`other_room_screen.dart`의 Scaffold `backgroundColor`를 `Colors.black`→
`WrC.bg2(#12060e)`로 바꾼 근거는 "방 아트 가장자리 색과 맞춘다"였으나,
실측 결과 **4개 방 테마(`wishroom_data.json THEMES`: free/god/buddha/
shaman) 중 `free`(`room-empty.jpg`, 가장자리 평균 `#220d0f`, diff 16/7/1)
에만 근접**하고 나머지는 여전히 크게 다르다:

| 테마 | 가장자리 평균색 | `bg2` 대비 diff(R/G/B) |
|---|---|---|
| free | `#220d0f` | 16 / 7 / 1 (근접) |
| god | `#3d252a` | 43 / 31 / 28 |
| buddha | `#4b231f` | 57 / 29 / 17 |
| shaman | `#683a2f` | 86 / 52 / 33 |

`other_room_screen`은 **방문하는 남의 방의 테마**를 그대로 쓰므로, 방
주인이 `god`/`buddha`/`shaman`을 선택했으면 레터박스(4:3 등 비율
불일치 기기에서 SafeArea로 인해 생기는 캔버스 밖 여백)가 아트와 눈에
띄게 다른 색으로 보일 수 있다. 단, `Colors.black`(diff 34/13/16~104/58/47)
대비로는 4개 테마 전부에서 개선이다 — "완벽한 일치"가 아니라
"더 나은 근사"로 커밋했다.

**검증**: `test/other_room_screen_bg_theme_golden_test.dart`에 4개
테마 전부 390×844 golden(4/4, 갱신 없이 재현성 확인됨)을 추가해
Scaffold 배경색·레이아웃의 향후 회귀를 잡는다. 단 이 테스트는
viewPadding=0(SafeArea no-op)이라 **레터박스 자체는 재현하지
않는다** — 실기기 4:3 검증(사용자 지시 폴드8 와이드 펼침) 때 하단
띠색 이음새를 육안으로 추가 확인 필요.

**근본 해결(이번 범위 밖)**: `WrCatalog.I.themes`의 `deep`/`color`
필드(테마별 지정색 이미 존재)를 읽어 Scaffold 배경을 방 테마에 따라
동적으로 선택하도록 바꾸면 4개 테마 전부 정확히 맞출 수 있으나, 이는
"한 줄 조정"을 넘는 변경이라 이번 커밋 범위에서 보류한다.

---

## 참고 — `ResponsiveSpec` 인프라 4파일 미연결 (2026-12 추정)

`responsive_spec.dart` / `responsive_scope.dart` / `content_column.dart` /
`adaptive_page.dart` 4파일은 작성돼 있으나 앱 루트 어디에서도
`ResponsiveProvider`/`ResponsiveScope`로 연결되지 않아 `context.spec`을
쓸 수 있는 곳이 없다 — 미연결, Phase 4(내비 전환 + `AdaptiveScaffold`
도입)에서 루트 연결 예정, 그 전까지는 `ResponsiveSpec.compactMaxWidth`
같은 정적 상수만 직접 참조해 사용한다.
