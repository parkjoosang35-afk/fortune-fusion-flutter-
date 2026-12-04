# Phase 2 STEP 5 — "수정 전 기준선 확보" 진행 상태 (중간 보고)

커밋 687343e5(STEP4 완료 상태) 기준. 이번 턴 예산 안에서 완료한 것과
완료하지 못한 것을 명확히 구분해 기록한다. **추정이나 생략 없이, 못한
것은 "미완료"로 그대로 남긴다.**

## 완료

### 1) decor_screen / wish_light_screen 390×420+keyboard 재실행

687343e5 소스 그대로 `test/responsive/_diag_step2_overflow_test.dart`를
재실행해 STEP2에서 기록한 원문과 **동일한 결과**임을 재확인했다(코드
변경이 없었으므로 당연한 결과이지만, 사용자가 "현재 커밋 소스 그대로
다시 실행"을 명시했으므로 재실행 자체를 수행함):

```
[decor_screen @390x420+kb]
A RenderFlex overflowed by 370 pixels on the bottom.
Column:file:///home/user/flutter_app/lib/features/wishroom/features/decor/decor_screen.dart:249:20
constraints: BoxConstraints(0.0<=w<=390.0, 0.0<=h<=120.0)
size: Size(390.0, 120.0)
```

```
[wish_light_screen @390x420+kb]
A RenderFlex overflowed by 100 pixels on the bottom.
Column:file:///home/user/flutter_app/lib/features/wishroom/features/compose/wish_light_screen.dart:147:28
constraints: BoxConstraints(w=342.0, h=76.0)
size: Size(342.0, 76.0)
```

실행 로그: `flutter test test/responsive/_diag_step2_overflow_test.dart -r expanded` → 2/2 통과(테스트 자체는 예외를 캡처만 하고 assert하지 않는 진단용이라 "통과"는 "실행 완료"를 의미, overflow 재현 여부는 위 원문으로 판정).

이전(STEP2, `docs/phase2_step1_step2_diag.md`) 대비 **픽셀 수·위치 변화 없음**
(370px/100px 동일) — lib/ 코드가 그 사이 전혀 바뀌지 않았으므로 예상된 결과.

### 2) WrCanvasScaler 8개 호출부 판정표

`docs/phase2_step5_wrcanvas_audit.md`로 완성. main_room 제외 8개 호출부
전부 "여백 허용 여부"와 "스크롤 책임"을 표로 정리했고, 가장 중요한
발견으로 **decor_screen/wish_light_screen의 overflow Column이
WrCanvasScaler 외부에 있어 WrCanvasScaler 교체만으로는 해결되지 않을
가능성이 높다**는 점과, **decor_screen의 `legacyFitWidth:true` 미리보기
호출부는 공통 변경 일괄 적용 금지 대상**이라는 점을 확정했다.

### 3) 작업 브랜치 원격 반영 여부 확인

```
refactor/responsive-p1 [origin/refactor/responsive-p1: ahead 3]
```

로컬이 원격보다 3커밋 앞서 있다(STEP1~3 커밋 `22401c7c`, STEP4 커밋
`687343e5`, 그리고 그 사이 1커밋 — 원격 마지막 커밋은
`24932d76`(Phase1 1a)). **원격에는 아직 push되지 않은 상태**다. main
병합은 보류 지시에 따라 수행하지 않았고, 이 push 자체도 사용자가
명시적으로 요청한 바 없어 **이번 턴에는 push하지 않았다** — "확인만"
하라는 지시를 그대로 따름.

## 미완료 (다음 턴 최우선 — 추정하지 않고 명시)

### 12개 화면 golden capture 테스트 — **전혀 착수하지 못함**

이번 턴 예산을 WrCanvasScaler 9개 파일 28개 호출부 전수 조사, 8개
기존 overflow 테스트의 fixture 패턴 조사, STEP2 재실행에 모두 사용해
golden capture 테스트 파일 작성에 도달하지 못했다. **390×844/textScale
1.0 기준 12개 화면 중 단 하나도 PNG로 캡처되지 않았다** — 전부
"미측정" 상태다.

조사는 완료되어 있으므로 다음 턴은 바로 작성에 들어갈 수 있다:

- 재사용할 공통 설정: `test/support/golden_config.dart`
  (`loadAppFontsForGolden()`, `kGoldenBaselineDir`, `kBaselineWidth=390`,
  `kBaselineHeight=844`, `kBaselineDevicePixelRatio=3.0`,
  `kBaselineTextScale=1.0`).
- 재사용할 캡처 패턴 템플릿: `test/explore_golden_preview_test.dart`
  (physicalSize/devicePixelRatio 설정 → `runAsync`로 폰트+카탈로그 로드
  → `pumpWidget` → `pump` 반복 → `expectLater(matchesGoldenFile(...))`).
- 화면별로 재사용할 fixture(Provider/roomJson/pump 함수)는 아래 기존
  테스트에서 그대로 가져올 수 있음이 이번 조사로 확인됨:
  - main_room_screen → `test/main_room_screen_overflow_test.dart`
  - complete_screen → `test/complete_screen_overflow_test.dart`
  - decor_screen → `test/phase1_high_recheck_320x568_test.dart`(또는 1b-lite)
  - vault_screen → `test/phase1_high_recheck_320x568_test.dart`
  - wallpaper_screen → `test/wallpaper_screen_overflow_test.dart`
  - wish_light_screen → `test/phase1_high_recheck_320x568_test.dart`
  - link_invite_screen → `test/link_invite_screen_overflow_test.dart`
  - wish_room_intro_screen → `test/wish_room_intro_screen_ticker_test.dart`
    (단, `introMode:'full'`이면 1.1초 시점에 로딩바만 보임 — 어느 시점을
    "기준 이미지"로 볼지는 다음 턴에서 결정 필요, 미정)
  - shrine_v3_gate_screen → `test/phase1_high_recheck_320x568_test.dart`
    (AuthProvider만 필요, WrCanvasScaler 미사용 확인됨)
  - guinji_intro_cinematic → `test/guinji_intro_cinematic_retap_test.dart`
    (Provider 불필요, `onStart` 콜백만 필요)
  - guinji_map_result_screen → `test/guinji_map_screens_smoke_test.dart`
    (AuthProvider+GuinjiProvider+TextScaleProvider 필요, `people: []`과
    `_samplePeople` 두 상태 중 어느 것을 기준으로 할지 다음 턴 결정 필요)
  - story_detail_screen → `test/support/story_detail_harness.dart`의
    `pumpToStoryDetail()` + `storyDetailInterpretFullResponse()`(1b-lite의
    long-body 응답이 아니라 일반 full 응답을 기준선으로 쓸지 결정 필요)

**독립 화면이 아닌 대상 처리 방침(미확정)**: 사용자가 "독립 화면이
아닌 것은 실제로 표시되는 부모 화면이나 모달 상태에서 캡처"하라고
지시했으나, 이번 12개 목록 자체에는 (wr_level_up 같은) 순수 오버레이
단독 항목이 포함되어 있지 않은 것으로 조사됨 — 이 규칙이 실제로
적용될 대상이 있는지 자체를 다음 턴에서 재확인해야 한다(예단하지
않음).

**결론**: 390×844/textScale 1.0 기준 골든 이미지 — **12개 전부 미측정**.
decor_screen/wish_light_screen의 390×420+keyboard 조건은 위 "완료" 절의
원문 재확인으로 대체했으나, 이것은 golden PNG가 아니라 exception 원문
캡처다(사용자가 "기존 실패를 다시 실행해 원문을 남기라"고 명시했으므로
이 부분만은 완료로 분류).

## 이번 턴에 하지 않은 것 (금지사항 준수 확인)

- main 병합: 하지 않음.
- 배포: 하지 않음.
- decor_screen/wish_light_screen/guinji_map_result_screen 코드 수정: 하지
  않음(lib/ diff 0줄 유지).
- WrCanvasScaler 공통 변경 실제 적용: 하지 않음(판정표만 작성).
- STEP6(guinji_map_result_screen `_TypeGuideCard`) 작업: 하지 않음(사전
  경고만 숙지, 범위 밖).
