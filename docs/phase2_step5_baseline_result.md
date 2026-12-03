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

- **11/12 재현 성공**(동일 PNG와 비교해 통과, 이하 "확정 11장"으로 동결).
- **1건 실패**: `baseline: complete_screen`.

### 3-1. `complete_screen` 재현성 진단 결론 — **화면 비결정 (확정)**

**진단 절차 및 결과**:
1. **단독 3회 반복 실행** (`--plain-name 'baseline: complete_screen'`):
   **3/3 전부 실패**. → 전체 실행에서만 실패하는 "테스트 간 상태 오염"
   가설은 기각됨(단독 실행도 실패하므로 상태 오염이 원인이 아님).
2. **diff 비율 확인**: 매 실행마다 `Pixel test failed`, 픽셀 diff가
   **95.71~95.76%** (315,050~315,188px) — 서브픽셀/폰트/허용오차 경계
   수준(0.1~1%대)이 전혀 아니라 **화면 거의 전체가 매번 다름**.
3. **diff 영역 육안 확인** (`test/failures/390x844_masterImage.png` vs
   `390x844_testImage.png`): 레이아웃·텍스트·버튼 위치는 동일하지만,
   배경의 **촛불 보케/파티클(벚꽃잎·버스트) 분포와 밝기 그라데이션이
   완전히 다른 패턴**으로 렌더링됨 — 한 위젯 영역에 diff가 집중되는
   게 아니라 화면 전역에 랜덤 입자가 흩뿌려진 형태.
4. **소스 확인**: `lib/features/wishroom/core/fx/wr_fx.dart`에
   `WrBurst`, `WrPetalRain`, `WrButterflies` 등 파티클 효과가 전부
   **시드 없는 `math.Random()`** 을 사용(24, 79, 140, 547행 등). 테스트가
   `pump(Duration(seconds: 3))`으로 진행 시간을 고정해도, 입자의 초기
   위치·속도·각도 자체가 매 실행마다 새로 샘플링되어 **동일 duration에
   도달해도 화면이 매번 다름**. 또한 실행마다 diff 픽셀 수가 미세하게
   다른 점(315,064 → 315,078 → 315,188 → 315,050)도 비결정성의 직접
   증거.

**결론 (결정 규칙 적용)**: "단독에서도 실패 = 화면 비결정. 캡처 상태를
재정의한다." → **`complete_screen`은 테스트 결함이 아니라 화면 자체의
비결정적 렌더링(후보 4개 중 "③ 시간·랜덤"에 해당)으로 확정**. 화면
코드(`wr_fx.dart`의 `Random()` 시딩 등)는 기준선 미확보 상태에서
수정하지 않았음(lib/ 변경 금지 원칙 준수) — 시딩 여부 결정은 STEP5
스케일러 변경과 무관한 별도 작업이므로 범위 밖으로 분리.

**조치**: `complete_screen`은 **미확정(비결정 확인됨)** 으로 표시하고
STEP 5 리팩터링 판정 대상에서 **제외**한다. 다른 11장은 그대로 "확정
기준선"으로 동결하고 STEP 5를 진행한다. `complete_screen`은 STEP 5
변경 완료 후 별도로 "레이아웃·텍스트·버튼 위치가 동일한지"만 육안
비교하는 방식으로 마지막에 단독 검증한다(픽셀 단위 golden 비교는
이 화면에 적용하지 않는다).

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

- `complete_screen`: 재현성 실패 원인 **확정됨(화면 비결정 — §3-1 참고)**.
  픽셀 단위 golden 비교 대상에서 제외, STEP5 판정에서 제외, 마지막에
  레이아웃 육안 검증만 별도 수행.
- WrCanvasScaler 코드 변경(사용자 지시 3번)은 **착수하지 않음** — 확정
  기준선 11장을 기반으로 다음 세션에서 별도 커밋으로 진행 예정.
- decor_screen/wish_light_screen의 캔버스 바깥 Column 넘침은 이번 범위에서
  "성공 기준"으로 다루지 않았고, baseline 캡처 대상으로만 포함함(정정 반영).
- 키보드 테스트(decor 370px, wish_light 100px) 재측정 — 미수행(범위 밖, 3번
  완료 후 진행 예정).
- 실기기 검증 — 미수행.
- `wr_fx.dart`의 `Random()` 비시딩으로 인한 `complete_screen` 비결정성
  자체를 "고칠지 말지"는 이번 범위 밖(STEP5 스케일러 변경과 무관) —
  필요시 별도 티켓으로 분리할 것을 제안.

## 6. 다음 세션 시작점 (기준선 11장 확정됨 — STEP5 착수 가능)

1. **STEP 5 스케일러 변경을 별도 커밋으로 진행**(사용자 지시 3번):
   고정 비율이 필요한 시각 영역에만 적용, `main_room`과
   `decor_screen:277`의 `legacyFitWidth:true` 미리보기는 유지,
   decor/wish_light의 캔버스 외부 Column 넘침은 이번 변경에서 제외.
2. 변경 후 확정 11장(`complete_screen` 제외)을 **재생성 없이 비교**해
   390×844 기준 크기에서 의도치 않은 디자인 차이가 0인지 확인
   (`flutter test test/phase2_step5_baseline_golden_test.dart`,
   update-goldens 없이).
3. `complete_screen`은 변경 후 마지막에 단독 실행해 레이아웃·텍스트·버튼
   위치만 육안 비교(픽셀 비교는 적용하지 않음).
4. 키보드 합성 테스트(decor 370px, wish_light 100px) 같은 조건으로
   재측정, 남으면 "이번 범위 밖 외부 Column 결함"으로 기록.
5. 실기기에서 확인하지 않은 항목은 "실기기 미검증"으로 표기.
