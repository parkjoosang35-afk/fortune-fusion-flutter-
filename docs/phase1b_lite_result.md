# 1b-lite 실측 최종 결과 (12화면 × 4케이스 완료)

실행: `flutter test test/phase1b_lite_test.dart -r expanded`

[Phase2 런북](../귀인지도-Phase2-런북.md) STEP 1(하네스 결함 확인)→STEP 3(story_detail_screen)까지
반영해 "측정 인프라" 작업을 마무리한 최종 표다.

## 결과표

| 화면 | 320x568 | 900x1200 | 390x420+kb | @2.0 | 판정 |
|---|---|---|---|---|---|
| main_room_screen | ✅* | 미측정 | 미측정 | 미측정 | A(유지) — *기존 전용 테스트로 320x568 확인됨(phase1_high10_recheck.md) |
| complete_screen | ✅* | 미측정 | 미측정 | 미측정 | A(유지) — *동일 |
| link_invite_screen | ✅*(390x844만) | 미측정 | 미측정 | 미측정 | 미측정(320x568 케이스 자체 없음) |
| wallpaper_screen | ✅* | 미측정 | 미측정 | 미측정 | A(유지) — *동일 |
| shrine_v3_gate_screen | ✅* | ✅ | ✅ | ✅ | A(유지) |
| decor_screen | ✅* | ✅ | ❌(overflow) | ✅ | **C(전환)** — 390x420+keyboard, overflow 원문 확정(아래 참고) |
| vault_screen | ✅* | ✅ | ✅ | ✅ | A(유지) |
| wish_light_screen | ✅* | ✅ | ❌(overflow) | ✅ | **C(전환)** — 390x420+keyboard, overflow 원문 확정(아래 참고) |
| guinji_intro_cinematic | ✅ | ✅ | ✅ | ✅ | A(유지) — 겹침 재발 없음 |
| guinji_map_result_screen | ✅ | ✅ | ✅ | ❌(overflow) | **C(전환)** — 390x844@2.0만 overflow, 원인은 하네스가 아니라 화면(아래 참고) |
| story_detail_screen | ✅ | ✅ | ✅ | ✅ | A(유지) — 긴 본문(5블록) + kCritical 4케이스, 예외 없음 |

`✅`=예외 없음, `❌`=예외 발생(overflow 포함), `미측정`=실행 안 함. "정상"이라는 표현은 쓰지 않음.

## STEP 1 — guinji_map_result_screen: 하네스 결함 vs 화면 버그

이전 턴에 "4케이스 전부 실패"로 기록됐던 것은 **테스트 하네스 결함**이었다
(`test/responsive/_diag_map_result_test.dart` 진단: Provider 없이 pump →
`ProviderNotFoundException<GuinjiProvider>`, Provider 3종 주입 후 pump → 예외
없음). `test/support/matrix.dart`의 `pumpScreen()`에 `providers` 파라미터를
추가하고, `test/phase1b_lite_test.dart`의 해당 그룹에 AuthProvider/
GuinjiProvider/TextScaleProvider를 주입해 재측정했다.

재측정 결과 320x568/900x1200/390x420+keyboard 3케이스는 통과했지만,
**390x844@2.0(글자 200% 확대)에서 새로운 진짜 overflow가 나왔다** — 이번에는
하네스 결함이 아니라 `_TypeGuideCard`(`guinji_map_result_screen.dart:1003`
Column, `:1006` Row) 자체의 문제다. 상세 원문은
`docs/phase2_step1_step2_diag.md` "STEP 1 재측정 결과" 참고. 런북 §3 금지사항에
따라 이번 턴에는 화면 코드를 수정하지 않고 기록만 한다.

## STEP 2 — decor_screen / wish_light_screen: overflow 원문 확정

`test/responsive/_diag_step2_overflow_test.dart`로 `FlutterErrorDetails.toString()`
(전체 포맷)을 캡처해 "위젯 이름 + 파일:줄 + 픽셀 수"를 모두 확보했다. 두 건 모두
`Column`이 키보드로 줄어든 가용 높이보다 큰 고정 크기 자식들을 가진 전형적
overflow이며, 두 화면 모두 텍스트 입력 포커스가 없어 실사용자가 키보드를 띄울
경로가 불분명하다(과장하지 않고 기록만). 상세 원문은
`docs/phase2_step1_step2_diag.md` 참고.

## STEP 3 — story_detail_screen: 기존 pumpToDetail() 재사용, 신규 모킹 없음

`test/story_detail_screen_c07_test.dart`에 있던 `wrap()`/`pumpToDetail()`/
response 헬퍼 7개를 로직 변경 없이 `test/support/story_detail_harness.dart`로
이동했다(함수 이름만 `storyDetail` 접두사로 변경). 이동 후 기존 C-07a/c/d
테스트 3개가 전부 그대로 통과함을 확인했다(`flutter test
test/story_detail_screen_c07_test.dart` → 3/3 통과, 회귀 없음).

그 위에 kCritical 4케이스 루프를 추가했다 — 새 모킹을 만들지 않고, 1b-lite
측정 전용으로 "5블록 전부 긴 본문" detail 응답(`storyDetailInterpretLongBodyResponse()`)
하나만 추가해 `pumpToStoryDetail()`에 전달했다. `pumpToStoryDetail()`에는
`mediaQueryData`(기본값 `null`, 기존 호출부 영향 없음) 선택 인자를 추가해
`test/support/matrix.dart`의 `pumpScreen()`과 동일하게 MaterialApp 바깥에
MediaQuery를 두는 방식으로 kCritical 4케이스를 주입했다. 결과: 4케이스 전부
예외 없음(ClipRect+긴 글 overflow 재현 안 됨).

## 요약

12화면 × 4케이스(또는 해당 화면에 적용 가능한 케이스) 측정이 완료됐다.
남은 ❌ 3건(decor_screen/wish_light_screen의 390x420+keyboard, guinji_map_result_screen의
390x844@2.0)은 전부 "위젯 이름 + 파일:줄 + 픽셀 수"까지 원인이 확정된 상태이며,
런북 §3 금지사항(화면 코드 수정 금지, STEP5 전까지 lib/ diff 0줄 유지)에 따라
이번 턴에는 수정하지 않고 Phase 2 다음 라운드 수정 후보로 남긴다.
