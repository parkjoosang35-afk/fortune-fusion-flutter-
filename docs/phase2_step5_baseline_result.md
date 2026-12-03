# Phase2 STEP5 — 기준 이미지(golden baseline) 캡처 결과

브랜치: `refactor/responsive-p1` (base: e578a828)
테스트 파일: `test/phase2_step5_baseline_golden_test.dart`
뷰포트: 390×844 @3.0x, 글자 배율 1.0 (`test/support/golden_config.dart` 상수 사용)

## 1. 기준 상태 확정 (사용자 지시 반영)

- **wish_room_intro_screen**: `_WelcomeScreen`(room==null 분기) 채택.
  타이틀 "귀인지도 소원방" + 버튼 "✿ 첫 소원 담기"/"다른 소원방 둘러보기"가
  함께 보이는 시점. 연출 타이머가 없는 분기라 진행 시간 고정 불필요(수 회
  pump로 비동기 완료만 보장). 근거는 테스트 파일 상단 주석 참고.
- **guinji_map_result_screen**: 기존 `_samplePeople`(수아/민서) 샘플 데이터로
  지도·범례·주요 버튼이 보이는 초기 상태. 빈 화면 제외.
  `_TypeGuideCard` 글자 배율 2.0 넘침은 범위 밖(기존 진단 테스트로 추적).

## 2. `--update-goldens` 1회 실행 결과 (경로 버그 수정 + SharedPreferences mock 수정 후)

전체 12/12 통과 (`00:09 +12: All tests passed!`).

| 화면 | 이미지 경로 | 캡처 상태 |
|---|---|---|
| main_room_screen | test/goldens/baseline/main_room_screen/390x844.png | 캡처됨 |
| complete_screen | test/goldens/baseline/complete_screen/390x844.png | 캡처됨 |
| decor_screen | test/goldens/baseline/decor_screen/390x844.png | 캡처됨 |
| vault_screen | test/goldens/baseline/vault_screen/390x844.png | 캡처됨 |
| wallpaper_screen | test/goldens/baseline/wallpaper_screen/390x844.png | 캡처됨 |
| wish_light_screen | test/goldens/baseline/wish_light_screen/390x844.png | 캡처됨 |
| link_invite_screen | test/goldens/baseline/link_invite_screen/390x844.png | 캡처됨 |
| wish_room_intro_screen (_WelcomeScreen) | test/goldens/baseline/wish_room_intro_screen/390x844.png | 캡처됨 |
| shrine_v3_gate_screen | test/goldens/baseline/shrine_v3_gate_screen/390x844.png | 캡처됨 |
| guinji_intro_cinematic | test/goldens/baseline/guinji_intro_cinematic/390x844.png | 캡처됨 |
| guinji_map_result_screen | test/goldens/baseline/guinji_map_result_screen/390x844.png | 캡처됨 |
| story_detail_screen | test/goldens/baseline/story_detail_screen/390x844.png | 캡처됨 |

## 3. 갱신 옵션 없이 재실행 (재현성 확인)

`flutter test test/phase2_step5_baseline_golden_test.dart` (update-goldens 없음):
결과 `00:10 +11 -1: Some tests failed.`

- **11/12 재현 성공**(동일 PNG와 비교해 통과).
- **1건 실패**: `baseline: complete_screen` — 실패 로그에 골든 비교 실패
  (pixel mismatch) 메시지가 명확히 잡히지 않았고, 예산 제약으로 원인(실제
  디자인 차이 vs 비결정적 렌더링 vs flaky 네트워크/이미지 로딩)을 끝까지
  특정하지 못함. **미확정으로 남김** — 다음 세션에서 단독 재실행
  (`--plain-name 'baseline: complete_screen'`)으로 원인 규명 필요.

## 4. 이번 세션에서 함께 고친 테스트 인프라 버그 (서비스 코드 lib/ 변경 없음)

1. **golden 경로 중복 버그**: `matchesGoldenFile('$kGoldenBaselineDir/...')`을
   쓰면 `test/test/goldens/baseline/...`로 중복 생성됨
   (`kGoldenBaselineDir`가 이미 `'test/goldens/baseline'`이기 때문).
   → 테스트 파일에서 12곳 모두 하드코딩 `'goldens/baseline/...'`로 수정.
   기존 `explore_golden_preview_test.dart` 패턴과 동일하게 맞춤.
2. **wish_room_intro_screen pending timer**: `_precacheThemeRooms`(1500ms)와
   `_RiseInState.initState`(600ms) 타이머가 `_WelcomeScreen` 분기에서도
   생성되어 "A Timer is still pending" 어서션 실패 발생.
   → golden 비교 직후 `pumpWidget(SizedBox.shrink())` + `pump(1600ms)`로
   타이머를 모두 흘려보내고 dispose (테스트 파일 수정만, lib/ 변경 없음).
3. **main_room_screen / decor_screen / vault_screen의 MissingPluginException**:
   `GuidePrefs.load()` → `SharedPreferences.getInstance()` 호출이 mock 미설정
   상태에서 실패. → 각 테스트 시작부에 `SharedPreferences.setMockInitialValues({})`
   추가 (테스트 파일 수정만, lib/ 변경 없음).

## 5. 명시적 미완료 / 범위 밖 사항

- `complete_screen` 재현성 실패 원인 미규명 — 다음 세션 최우선 작업.
- WrCanvasScaler 코드 변경(사용자 지시 3번)은 **착수하지 않음** — 기준선이
  100% 확정(12/12 재현 성공)되지 않았으므로 의도적으로 보류.
- decor_screen/wish_light_screen의 캔버스 바깥 Column 넘침은 이번 범위에서
  "성공 기준"으로 다루지 않았고, baseline 캡처 대상으로만 포함함(정정 반영).
- 키보드 테스트(decor 370px, wish_light 100px) 재측정 — 미수행(범위 밖, 3번
  완료 후 진행 예정).
- 실기기 검증 — 미수행.

## 6. 다음 세션 시작점

1. `baseline: complete_screen` 단독 재실행으로 재현성 실패 원인 규명
   (`flutter test test/phase2_step5_baseline_golden_test.dart --plain-name 'baseline: complete_screen'`
   수 회 반복 실행해 flaky 여부 확인).
2. 12/12 재현 성공이 확정되면 그 시점의 git 상태를 "확정 기준선"으로 태깅/기록.
3. 기준선 확정 후에만 WrCanvasScaler 변경 착수(사용자 지시 3·4번).
