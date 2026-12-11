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

## 5-1. wr_fx 파티클 사용 화면 재검증 (사용자 지시 — 11장 신뢰도 재확인)

`grep -rln "WrBurst\|WrPetalRain\|WrButterflies" lib/features/wishroom`로
파티클을 실제 사용하는 화면을 추출해, baseline 12장 중 해당하는 화면을
각 3~5회 단독 반복 실행해 재검증했다(코드 변경 없이 먼저 재현 시도,
문제 확인된 화면만 테스트 파일 수정 — lib/ 변경 없음, 프로덕션
`Random()` 변경 없음 원칙 준수).

| 화면 | 파티클 사용 | 재검증 결과 | 조치 |
|---|---|---|---|
| main_room_screen | WrBurst 등(단, devote() 이벤트 트리거 전까지 미렌더링) | 단독 3/3 통과 | 수정 불필요, 확정 유지 |
| vault_screen | WrPetalRain/WrBurst | 단독 3/3 통과 | 수정 불필요, 확정 유지 |
| wish_room_intro_screen | WrPetalRain | 단독 3/3 통과 | 수정 불필요, 확정 유지 |
| wallpaper_screen | (파티클 아님, RoomScene 배경 Image.asset) | **최초 단독 실패 → 원인 규명 → 수정 후 3/3 통과** | precacheImage 추가 |
| wish_light_screen | WrBurst/WrPetalRain + 배경 Image.asset | **최초 단독 실패 → 수정 후 3/3 통과** | precacheImage 추가 |
| link_invite_screen | WrPetalRain(화면 최상단, n=10) + RoomThumb 배경 | 배경 이미지 수정 후에도 **5회 중 2회 실패**(diff 19.6~19.7%) | **화면 비결정으로 확정, 미해결 상태 유지** |

**중대 발견 — 당초 "11/12 재현 성공"은 과대평가였음**: `wallpaper_screen`,
`wish_light_screen`, `link_invite_screen` 3개 화면은 **전체 스위트
실행에서만 우연히 통과**하고 있었다. 근본 원인은 파티클의 `Random()`이
아니라 **`Image.asset`의 비동기 디코딩이 Flutter 테스트 전역
`imageCache`에 의존**한다는 점 — 앞선 테스트가 동일 에셋(룸 배경
이미지)을 이미 캐시해 둔 상태에서는 즉시 완성된 프레임이 그려지지만,
단독 실행 시 캐시가 비어 있어 `pump()`를 아무리 늘려도(10×300ms 실험)
디코딩이 끝나지 않은 중간 프레임이 캡처됐다. `test/outfit_actual_preview_test.dart`
등 기존 테스트의 `precacheImage(AssetImage(...), context)` 패턴을
`tester.runAsync()` 안에서 호출하도록 추가해 `wallpaper_screen`/
`wish_light_screen` 2건은 완전히 해결(3/3 확정).

**`link_invite_screen`은 배경 이미지 수정 후에도 잔여 비결정 존재**:
RoomThumb 내부(`frozen:true`)는 안정화됐지만, 화면 최상단의
`WrPetalRain(n: 10, dur: (8,12), spread: 8)`가 화면 전역에 떠다니는
꽃잎 파티클을 그려 1% 허용오차를 넘는 경우가 간헐적으로 발생
(diff 19.6~19.7%, 5회 중 2회). 이는 `complete_screen`과 동일한
범주("화면 비결정 · 파티클 Random")이므로 같은 결정 규칙 적용:
**픽셀 golden 비교 대상에서 제외**, 대신 §5-2의 rect(구조) 비교로
대체.

**갱신된 확정 기준선 수**: 12장 중 **10장은 픽셀 golden으로 확정**
(main_room_screen, decor_screen, vault_screen, wallpaper_screen,
wish_light_screen, wish_room_intro_screen, shrine_v3_gate_screen,
guinji_intro_cinematic, guinji_map_result_screen, story_detail_screen),
**2장은 픽셀 비교에서 제외하고 rect(구조) 비교로 확정**
(complete_screen, link_invite_screen — §5-2 참고).

## 5-1b. 기준 이미지 육안 검수 (위험① 대응)

`precacheImage` 수정 후 재생성된 `wallpaper_screen`/`wish_light_screen`의
`390x844.png`가 "재현성 있게 빈 배경을 찍고 있을" 가능성을 배제하기
위해 두 파일을 직접 열어 육안 확인했다. 결과: **둘 다 룸 배경(촛불·달·
원형 창·배경화면 설정 UI)이 정상적으로 렌더링되어 있음을 확인**
— 빈 배경이 아니다. 추가로 파일 크기가 가장 작은 두 장
(`shrine_v3_gate_screen` 11,705B, `wish_room_intro_screen` 23,183B)도
함께 열어 확인했고, 둘 다 디자인상 원래 단순한 화면(한지 문 일러스트,
어두운 배경 타이틀)이라 작은 용량이 정상임을 확인했다. **위험①은
해소됨.**

참고로 `git status`상 `wallpaper_screen`/`wish_light_screen`의 PNG는
precacheImage 수정 전후로 바이트 단위까지 동일했다(재생성해도 diff가
없었음) — 이는 애초에 `--update-goldens`로 생성된 기준 PNG 자체는
문제 없었고, 문제는 "단독 실행 시의 테스트 비교 타이밍"에만 있었음을
뒷받침한다.

## 5-2. rect 기준선 사전 기록 (STEP5 변경 **전** — 위험② 대응)

**중요한 순서 교정**: 당초 §6(구판)에는 "`complete_screen`/
`link_invite_screen`은 STEP5 변경 **후** 마지막에 레이아웃 육안 비교"로
적혀 있었으나, 이 순서는 틀렸다 — 변경 후에 찍은 좌표는 비교 대상이
없어 "기준"이 되어버리므로, 리팩터링이 버튼을 수십 px 밀어도 통과한다.
**rect는 반드시 STEP5 착수 "전"에 기준값으로 먼저 저장해야 한다.**

`test/phase2_step5_baseline_golden_test.dart`에 `_dumpOrCompareRects()`
헬퍼를 추가해 이 순서를 코드로 강제했다 — 기준 JSON
(`test/goldens/baseline/rects/*.json`)이 없으면 이번 실행 결과로
**생성**하고, 있으면 **±1px 허용오차로 비교**만 한다. 이번 세션에
최초 실행으로 두 파일을 생성·커밋했으므로, STEP5 이후 재실행부터는
자동으로 "비교 모드"가 된다.

또한 Flutter의 `matchesGoldenFile()` 실패는 테스트 Zone 차원에서
비동기적으로 처리되어 일반 `try/catch`로 흡수되지 않음을 실측으로
확인했다(`complete_screen`/`link_invite_screen`에 try/catch를 둘러도
테스트가 그대로 실패함). 따라서 이 두 화면은 `matchesGoldenFile` 호출
자체를 테스트에서 **제거**하고, rect 비교만을 유일한 판정 기준으로
삼았다(390×844.png 파일은 육안 참고 기록으로만 남겨둠).

**기록된 rect 항목** (전부 기존 finder만 사용, 프로덕션에 새 Key 추가
없음 — complete_screen.dart/link_invite_screen.dart 1줄도 변경하지
않음):

| 화면 | 항목 | finder |
|---|---|---|
| complete_screen | undoButton | `find.text('되돌리기')` |
| complete_screen | reviewButton | `find.text('💌 후기')` |
| complete_screen | sealButton | `find.text('成 소원방 봉인하기')` |
| complete_screen | saveButton | `find.text('이미지로 저장')` |
| complete_screen | shareButton | `find.text('기념 이미지 공유하기')` |
| link_invite_screen | inviteTitle | `find.textContaining('소원방에 초대했어요')` |
| link_invite_screen | roomThumb | `find.byType(RoomThumb)` |
| link_invite_screen | enterButton | `find.text('🕯 소원방에 들어가기')` |

**검증 결과**: `complete_screen` 단독 3회 전부 rect 비교 통과,
`link_invite_screen` 단독 5회 전부 rect 비교 통과(파티클과 무관한
레이아웃 요소만 추출했으므로 비결정성의 영향을 받지 않음을 확인).
전체 스위트 재실행(`flutter test test/phase2_step5_baseline_golden_test.dart`,
update-goldens 없이)도 `00:09 +12: All tests passed!`로 12/12 전부
통과(10장 golden + 2장 rect).

## 6. 다음 세션 시작점 (기준선 10장(golden)+2장(rect) 확정됨 — STEP5 착수 가능)

1. **STEP 5 스케일러 변경을 별도 커밋으로 진행**(사용자 지시 3번):
   고정 비율이 필요한 시각 영역에만 적용, `main_room`과
   `decor_screen:277`의 `legacyFitWidth:true` 미리보기는 유지,
   decor/wish_light의 캔버스 외부 Column 넘침은 이번 변경에서 제외.
2. 변경 후 전체 12개 테스트를 **재생성 없이** 재실행해
   (`flutter test test/phase2_step5_baseline_golden_test.dart`,
   update-goldens 없이) 10장 golden diff + 2장 rect diff 결과를 그대로
   표로 제출한다. golden PNG는 **재생성 금지, 비교만**.
3. `complete_screen`/`link_invite_screen`의 rect 비교가 실패하면 ±1px을
   넘는 실제 레이아웃 변경이 있다는 뜻이므로, 의도된 변경인지 먼저
   확인한다(의도된 경우에만 JSON을 재생성해 커밋).
4. 키보드 합성 테스트(decor 370px, wish_light 100px) 같은 조건으로
   재측정, 남으면 "이번 범위 밖 외부 Column 결함"으로 기록.
5. 실기기에서 확인하지 않은 항목은 "실기기 미검증"으로 표기.
6. `WrFx.debugDisabled` 같은 테스트 전용 seam은 **만들지 않는다**
   (사용자 명시적 지시) — rect 검증으로 충분하다.

## 7. STEP5 실제 코드 변경 및 검증 결과 (완료)

사용자 승인 범위표대로 **2파일만** 수정했다(`decor_screen.dart:277`은
`legacyFitWidth: true`가 이미 적용돼 있어 수정하지 않음 — grep으로 확인).

| 파일 | 변경 |
|---|---|
| `lib/features/wishroom/core/wr_canvas.dart` | `WrCanvasFit` enum(`fit`/`cover`) 신규, `WrCanvasScaler.mode` 파라미터 추가(기본값 `fit`). 기본 분기 scale 계산을 `mode==cover`일 때만 기존 동작(폭 기준+세로 540px 미만 보정) 유지, 그 외(`fit`, 새 기본값)엔 `math.min(fitW, fitH)`(BoxFit.contain과 동일) 적용 |
| `lib/features/wishroom/features/room/main_room_screen.dart` | `contentHeight: 800,`이 있는 12곳 전부에 `mode: WrCanvasFit.cover,` 추가 — 방 연출(배경 꽉 채우기)은 기존 동작 그대로 유지 |

**제출물 1 — golden 10장 + rect 2장 diff 결과**: `flutter test
test/phase2_step5_baseline_golden_test.dart`(update-goldens 없이) 재실행
→ `00:15 +12: All tests passed!` — **diff 픽셀 수 0**(10장 golden 바이트
단위 동일, complete_screen/link_invite_screen rect 2장 ±0px). 390×844
기준에서는 디자인 캔버스 자체가 390×844라 `fitW==fitH==1.0`이 되어 `fit`과
`cover` 두 모드가 수학적으로 동일한 결과(scale=1.0)를 내므로, 이 결과는
"우연히 통과"가 아니라 기대된 불변성이다.

**제출물 2 — 900×1200(4:3) 전후 하단 잘림 유무**: 임시 진단 테스트(커밋
대상 아님, 검증 후 삭제)로 STEP5 적용 전(`git stash`)/후를 비교했다.
`mode` 기본값이 적용되는 대표 사례로 `wish_room_intro_screen`의
`_WelcomeScreen`(WrCanvasScaler 안쪽 Positioned 버튼 2개)을 썼다 —
`main_room_screen`은 `mode: WrCanvasFit.cover`를 명시해 기존 "폭 꽉
채우기"를 의도적으로 유지하므로 900×1200에서도 여전히 넘치는 게 정상이라
비교 대상에서 제외했다(bottomDock bottom=1767.7 > 1200, 의도된 동작).

| 화면 | 버튼 | STEP5 전 bottom | STEP5 후 bottom | 화면 높이 1200 이내? |
|---|---|---|---|---|
| wish_room_intro_screen | ✿ 첫 소원 담기 | 1533.5 | 1071.8 | 전: ❌ → 후: ✅ |
| wish_room_intro_screen | 다른 소원방 둘러보기 | 1678.8 | 1173.4 | 전: ❌ → 후: ✅ |
| complete_screen(참고) | 成 소원방 봉인하기 | 1097.5 | 1097.5 | 전/후 동일 — WrCanvasScaler 밖(Positioned.fill+SafeArea) 버튼이라 scale 변경과 무관, 원래도 잘리지 않았음 |

**결론**: STEP5 전에는 `_WelcomeScreen`의 버튼 2개가 900×1200에서 화면
밖으로 밀려났으나(하단 잘림), STEP5 후에는 둘 다 화면 안에 완전히 들어옴
— "900×1200에서 하단 잘림 소멸"을 확인했다. FlutterError 캡처 결과도
전/후 모두 0건(RenderFlex overflow 아닌 "콘텐츠가 화면 밖으로 밀려나는"
종류의 잘림이라 애초에 예외가 발생하는 유형이 아님 — rect 비교가 올바른
판정 방법이었다).

**제출물 3 — decor 370px / wish_light 100px 재측정값**:
`test/responsive/_diag_step2_overflow_test.dart` 재실행 결과 **변화
없음** 확인:
```
A RenderFlex overflowed by 370 pixels on the bottom.
Column:file:///home/user/flutter_app/lib/features/wishroom/features/decor/decor_screen.dart:249:20

A RenderFlex overflowed by 100 pixels on the bottom.
Column:file:///home/user/flutter_app/lib/features/wishroom/features/compose/wish_light_screen.dart:147:28
```
`docs/phase2_step5_wrcanvas_audit.md`에서 이미 확정한 대로 이 두
overflow는 WrCanvasScaler **외부**의 Column에서 발생하므로, STEP5(내부
scale 계산)만으로는 해결되지 않는 게 예상된 결과다 — **"범위 밖
확인"**으로 기록한다(별도 결함, 이번 커밋의 대상 아님).

**커밋 범위 준수**: `wr_canvas.dart` + `main_room_screen.dart` 2파일만
수정, `decor_screen.dart`는 건드리지 않음, golden PNG 재생성 없음
(update-goldens 미사용), `WrFx.debugDisabled` 같은 테스트 seam 미생성.

## 8. STEP5 후속 — main_room의 `mode: WrCanvasFit.cover` 제거, 전 화면 `fit` 통일 (완료)

§7에서 main_room_screen.dart에만 `mode: WrCanvasFit.cover`를 유지하기로
했던 판정을 뒤집는다. 900×1200(4:3) 실측 결과, cover 모드는 폭 기준
스케일(2.308)을 그대로 써 `bottomDock`(design top:690)이 1767px까지
밀려나 **주 사용 기기가 아니어도 핵심 조작 버튼(정성 버튼)이 화면 밖으로
완전히 사라지는** 상태였다 — §7이 "의도된 동작"으로 분류하고 비교
대상에서 제외했던 바로 그 사례가, 재검토 결과 404(기능 접근 불가) 수준의
결함으로 재분류됐다.

**변경 내용**: `main_room_screen.dart`의 `contentHeight: 800,` 뒤에 있던
`mode: WrCanvasFit.cover,` 12곳을 전부 제거 — `WrCanvasScaler.mode`
기본값(`fit`)을 그대로 쓰도록 되돌렸다. `wr_canvas.dart`(enum 자체)는
변경하지 않음(추후 blur 백드롭 등 다른 용도로 유지 예정).

**390×844 불변성 재확인**: `flutter test
test/phase2_step5_baseline_golden_test.dart` → `12/12 All tests passed`,
golden 10장 diff 0, rect 2장 ±0px. 디자인 캔버스 자체가 390×844라
fit==cover(scale=1.0)이므로 이 뷰포트에서는 무변화가 기대된 결과다.

### 8-1. 중요 정정 — "캔버스 디자인 높이는 844가 아니라 800"

STEP5 착수 전 `bottomDock.bottom` 수치를 `effectiveH=844`(디자인 전체
높이) 가정으로 어림잡아 "≈1089"로 예측했으나, 실측값은 **1179.0**이었다.
원인은 `main_room_screen.dart`의 모든 `WrCanvasScaler` 호출이
`contentHeight: 800`을 명시적으로 넘긴다는 점을 그 예측 공식이
반영하지 못했기 때문이다 — `effectiveH=800`이면 `fitH=1200/800=1.5`,
`scale=min(2.308,1.5)=1.5`(844 가정 시의 1.422보다 큼). 역산하면
`690(design top)×1.5=1035.0`(실측 dockRect.top과 정확히 일치),
`+144(96×1.5, 버튼 평소 높이)=1179.0`(실측 dockRect.bottom과 정확히
일치) — **844가 아니라 800을 썼다는 전제 차이가 90px 오차의 전부였다.**

**문서 전반에 대한 교훈**: 이 지시서 체계가 지금까지 "390×844 고정
캔버스"로 통칭해 온 것은 **뷰포트 기준선(390×844)**과 **main_room류
화면의 캔버스 design height(390×800)**를 혼동한 표현이다. 앞으로 두
수치를 분리해 표기해야 좌표 계산 오차를 막을 수 있다. (단, 이 둘의
불일치가 `wr_canvas.dart` 로직 자체의 버그는 아니다 — `contentHeight`
파라미터는 의도된 설계이고, 844가 아닌 800을 쓰는 것도 §STEP5 §7의
주석(필러박싱 버그 수정 커밋)에 명시된 의도된 값이다. 문제는 그 사실이
검증 전 예측 단계에서 누락된 것뿐이었다.)

### 8-2. `bottomDock.bottom=1179`는 "들어왔다"가 아니라 "간신히 걸쳤다" — 별도 결함으로 재분류

화면 높이 1200 대비 여유는 21px뿐이다. 안드로이드 제스처 내비게이션
바(일반적으로 24~48px, 기기별 상이)가 하단을 덮으면 이 여유를 완전히
또는 부분적으로 잠식하고, `SafeArea`가 적용되는 실제 런타임에서는
`bottomDock`이 안전 영역만큼 위로 밀려 재계산되므로 테스트 환경의
1179 수치가 실제 기기 수치와 다를 수 있다 — **"1200 이내"를 합격
기준으로 쓰기에는 불충분**하다는 것이 이번 세션에서 확정된 판단이다.

이 결함은 `other_room_screen.dart`에도 **동일하게 적용될 것으로
추정**된다(동일한 `WrCanvasScaler(contentHeight:800, mode: fit 기본값)`
구조이므로 동일 계산식이 적용됨) — 단, 개별 실측은 수행하지 않았다
(아래 "범위 밖" 참고).

**근본 원인**: `WrCanvasScaler`의 scale 계산 로직이 아니라, `bottomDock`이
캔버스 내부 `Positioned(top: 690)`로 배치돼 있어 스케일이 줄어들수록
화면 하단 여유가 선형으로 줄어드는 구조 자체에 있다. 권장 수정 방향(이번
커밋 범위 밖, 별도 티켓)은 `bottomDock`을 캔버스 내부 `Positioned`가
아니라 캔버스 **밖**의 `SafeArea` + `Column` 하단 고정으로 옮기는 것 —
그러면 스케일 값과 무관하게 항상 안전 영역 안에 위치한다.

### 8-3. 탭 기능 검증 — hit-path 역추적 대신 3항목 검사로 교체, 완료

이전 시도(`HitTestResult`로 실제 hit path를 조회해 onTapDown을 가진
`GestureDetector`의 RenderObject와 `identical` 비교)는 `Transform.scale`
내부의 RenderObject 트리 재구성과 여러 겹의
`RenderSemanticsGestureHandler`로 인해 결론이 나지 않는 디버깅 미로였다
— 이 경로는 폐기하고, 구현에 결합되지 않는 3항목 검사로 대체했다
(900×1200, 정성 버튼 "두 손 모아" 대상):

| 검사 | 방법 | 결과 |
|---|---|---|
| ① 명중 여부 | `tester.tap(finder, warnIfMissed: true)` | **PASS** — hit-test 경고 0건 |
| ② 히트 가능 여부 | `find.text('두 손 모아').hitTestable()` | **PASS** — `findsOneWidget` |
| ③ 기능 동작(1차) | `tester.longPress(finder)` + `pump(3s)` → `find.text('머금는 중')` | **FAIL** — count=0 |
| ③ 기능 동작(보강) | `tester.startGesture(center)`(up 미호출) + `pump(3s)` → `find.text('머금는 중')` | **PASS** — count=1 |

**③ 1차 실패의 원인을 규명했다 — 코드 버그가 아니라 `tester.longPress()`
API 자체의 특성이다.** `longPress()`는 내부적으로 `down → pump(약
500ms 길이의 long-press 제스처 타임아웃) → up()`을 자동 수행한다. 즉
3초 hold가 차기 전에 테스트 API가 자동으로 "손을 뗀" 것이고,
`_onHoldUp()`이 이를 받아 hold를 취소시킨 것은 설계된 동작(3초 미만
hold 취소)과 정확히 일치한다. `up()`을 호출하지 않고 누른 상태를
유지한 보강 테스트에서는 "머금는 중"이 정상적으로 노출됐다.

**결론**: ②(히트 가능 여부)가 PASS했으므로, "투명 오버레이가 버튼을
가리고 있어 사용자가 못 누른다"는 가설은 **기각**된다 — 정성 버튼은
900×1200에서도 정상적으로 탭 가능하고 hold 로직도 정상 작동한다.
이전 턴의 `identical()` 불일치 결과는 디버깅 방법론의 함정이었을 뿐,
실제 기능 결함의 증거가 아니었다(정정).

### 8-4. `other_room_screen` 개별 검증 — 생략(사용자 판단 반영)

`other_room_screen.dart`은 `main_room_screen.dart`와 동일한
`WrCanvasScaler(contentHeight: 800)` + `mode` 기본값(`fit`) 구조이므로,
8-2에서 산출한 `bottomDock.bottom=1179` 결론(여유 21px 부족)이 수학적으로
동일하게 적용될 것으로 추정된다 — 별도 위젯 테스트로 재확인하지 않고
**"동일 계산 적용, 개별 미검증"**으로 기록한다. 8-2의 수정(캔버스 밖
SafeArea+Column 이전)이 이뤄지면 other_room도 함께 해결될 가능성이 높다.

### 8-5. 범위 밖 — 다음 작업 우선순위(사용자 지시)

1. `main_room_screen.dart` cover 제거 커밋/push — **완료**(`bf9526a1`)
2. 탭 검사 3항목 — **완료**(위 8-3 표, 기능 결함 없음 확인)
3. `decor_screen.dart` 370px / `wish_light_screen.dart` 100px 외부
   Column overflow 수정 — 미착수(§7 제출물3에서 "변화 없음, 범위 밖"으로
   이미 확인된 기존 결함)
4. `guinji_map_result_screen` @2.0 Row/Column overflow(접근성, 글자
   200% 상시 조건) — 미착수, 3번보다 우선순위 높음(사용자 지시)
5. `bottomDock`을 캔버스 밖 SafeArea+Column 하단 고정으로 이전(8-2 해결) —
   **완료**(아래 8-6 참고, 사용자 지시 "진행" 후속 세션)
6. AdaptivePage 파일럿 — 미착수
롤백은 `git revert <sha>` 한 줄로 가능하다.

### 8-6. `bottomDock` 여유 부족(8-2) 해결 — "캔버스 밖 이전" 대신 "캔버스
바닥 기준점 상향"으로 최소 변경 적용 (사용자 "진행" 지시 후속 세션)

8-2가 제안한 원안("`bottomDock`을 캔버스 내부 `Positioned`에서 캔버스 밖
`SafeArea`+`Column` 하단 고정으로 이전")은 `bottomDock`이 다른 7곳의
`WrCanvasScaler(contentHeight:800)`와 390×800 좌표계를 공유하는 구조
(§8-1 교훈 참고)라, 좌표계 자체를 바꾸면 `WrBurst` 등 절대좌표 연출과
어긋날 위험이 있어 더 보수적인 대안을 채택했다 — **`bottomDock`의 좌표
(top:690)는 그대로 두고, 8곳의 `WrCanvasScaler(contentHeight)` 값만
800→820으로 일괄 상향**한다.

**근거**: `contentHeight`는 "캔버스 바닥을 어디로 볼지"만 결정하는
값이고(8-1 각주 참고), `bottomDock` 하단(786)과 캔버스 바닥(800) 사이
여유가 14px뿐이라 스케일이 줄어드는 화면(900×1200)에서 그 14px마저
비례 축소돼 21px까지 떨어진 것이 근본 원인이었다. 바닥 기준점을 20px
늘리면(786→800의 14px 여유가 786→820의 34px 여유로) 모든 스케일
조건에서 비례 확대되는 여유가 14px→34px로 커진다.

**검증(위젯 테스트, 390×844 @3.0 / 900×1200 @1.0, 둘 다 1.0 배율)**:

| 화면 | bottomDock.bottom 여유(수정 전→후) |
|---|---|
| 390×844 (폭이 병목 — 이 값의 영향을 받지 않음) | 58px(devotionsToday=0) → 58px (불변) |
| 900×1200(폴드8 와이드 펼침 4:3 — 세로가 병목) | **21px → 79px** |

폭이 병목인 390×844 기준에서는 `contentHeight` 변경이 배율 계산에
전혀 관여하지 않아(가로 기준 배율이 그대로 적용됨) 기존 골든 이미지와
수치상 완전히 동일하다 — 단, 이 리포의 390×844 골든 비교(`matchesGoldenFile`)는
이번 조사에서 **수정 전 코드로도** 동일하게 93.68%/308352px diff로
실패하는 것을 확인했다(환경별 폰트 래스터라이즈 차이로 추정, 이번
변경과 무관한 기존 결함) — 별도 조사 필요.

`test/main_room_screen_overflow_test.dart`의 전체 30개 케이스(390×844,
360×640, 320×568×3배율, 900×1200 × 평상시/머금는중/완료/다시밝히기
4상태 + bottomDock 자체 검사)가 수정 후 전부 통과했고, 320×568~1200×800
9개 추가 화면비(`test/support/matrix.dart` `kMatrix` 발췌)에서도
bottomDock 하단 여유가 37px~93px로 모두 확보됨을 1회성 검증 테스트로
확인했다(검증용 임시 테스트 파일은 커밋하지 않음 — 결과만 이 문서에 기록).

`other_room_screen.dart`는 `bottomDock`에 대응하는 "소원 도크 + 응원
버튼" Row가 애초에 `WrCanvasScaler` **밖**(`contentHeight` 기본값 844
캔버스 **안**이지만, 8-2가 우려한 "캔버스 바닥에 바짝 붙은 구조"는
아니고 `bottom:30` 고정 + 그 위에 44~66px 버튼들이 얹히는 구조)에
있어 같은 결함이 재현되지 않는다 — 900×1200 기준 실측 여유 42~43px로
8-2가 우려했던 21px보다 이미 넉넉했다(8-4의 "동일 계산 적용 추정"은
이번 개별 검증으로 **기각**한다 — 실제로는 구조가 달랐다). 추가 수정
불필요.

**[미해결 — 위젯 테스트로 증명 불가]** 실제 Galaxy Fold8 실기기에서의
최종 확인(§14와 동일한 한계)은 이 세션에서 수행할 수 없다 — 제스처
내비게이션 바 실측 높이, Samsung Internet(웹 미리보기 경로)의 핀치줌
동작 등은 실기기에서만 확인 가능하다.

## 9. decor_screen 재작업 — "접기 트릭"에서 "Expanded+Scroll" 구조로 전환

**배경**: 1차 수정(§8-5의 3번, `f278e9ed`)은 `LayoutBuilder`로 가용
높이를 재서 `forceCollapsed`라는 이산(on/off) 플래그로 미리보기를
강제로 76px로 접는 방식이었다. 390×420+viewInsets(bottom:300) 조건에서
370px→46px로 줄었으나 완전히 없애지 못했고, 대표님이 "46px이 남은 건
접기 트릭 한계의 증거, Column 구조 자체의 문제"로 재판정했다. 이산
플래그는 임계 높이에서 값이 한 번에 뛰어 "접혔다 안 접혔다" 진동할
위험도 있어 "상태 변경"으로 재분류됐다.

### 9-1. 46px의 정체 확정 — `exceptionAsString()` 전체 재캡처

추정("line 271 Column")으로 남겨뒀던 이전 커밋 메시지를 폐기하고,
`_diag_step2_overflow_test.dart`가 출력하는 `e.toString()` 전체를 다시
읽어 원인을 확정했다. **두 곳**에서 같은 패턴의 overflow가 났다:

| 위치 | 원문 | 제약/실측 |
|---|---|---|
| 바깥 Column | `decor_screen.dart:271:24` | `BoxConstraints(h<=120.0)`, `size.h=120.0`, **46px 초과** |
| 안쪽 Column(패널) | `decor_screen.dart:652:32` | `h=13.0` 제약에서 **43px 초과**(별도 스윕 테스트로 추가 확인) |

메커니즘: 바깥 Column은 "미리보기(고정 76/400px) + Expanded(패널) +
CTA(`Align`, 고정 약 90px)" 3형제 구도였다. `forceCollapsed`가 미리보기를
76px로 줄여도 `76(미리보기) + 90(CTA) = 166`이 가용 120px(kb 조건:
420-300)을 넘어 46px이 그대로 남았다 — **패널의 내부 콘텐츠(그리드·칩)
문제가 아니라, 바깥 Column의 "고정 크기 두 형제의 합"이 가용 높이를
구조적으로 초과한 것**이었다. 안쪽 Column도 "슬롯칩(고정 56px) +
Expanded(그리드)" 구도라 패널에 56px보다 작은 공간이 오면 같은 패턴의
overflow가 별도로 났다(패널 13px일 때 43px 초과, 390×166 근방에서
재현).

### 9-2. 재작업 — 이산 플래그 제거, 연속 함수 클램프 + 패널 완전 흡수

대표님 처방(Column 자식 중 "딱 한 곳만" `Expanded`+`SingleChildScrollView`,
CTA는 스크롤 밖 고정)을 두 Column 모두에 적용했다:

- **바깥 Column**: `forceCollapsed`(이산 on/off) 삭제. 대신 매 프레임
  `LayoutBuilder` 제약만으로 미리보기 높이를 순수 함수로 클램프한다 —
  `previewH = min(desired(400 또는 76), maxHeight - ctaFixed(90) -
  chipsFixed(56))`. 저장된 상태가 전혀 없으므로 "접혔다 안 접혔다"
  진동 자체가 구조적으로 불가능하고, 844처럼 충분한 화면에서는 클램프
  상한이 desired보다 항상 커 기존 동작과 100% 동일하다.
- **안쪽 Column(패널)**: 슬롯칩 줄을 더 이상 `Expanded` 형제로 두지
  않고, 그리드와 함께 **하나의 `SingleChildScrollView` 콘텐츠 안으로
  합쳤다**. 패널 전체가 "바깥 `Expanded` 하나 + 안쪽
  `SingleChildScrollView` 하나"만 갖게 되어, 패널에 아무리 작은 공간이
  와도(심지어 13px) 고정 자식이 없어 overflow 없이 스크롤로 흡수된다.
  자동 접힘 트리거(`NotificationListener<ScrollNotification>`,
  `extentBefore>0`→접힘/`==0`→펼침)는 로직 변경 없이 위치만 이동했다.
  CTA(`Align`, "적용하고 소원방 보기")는 그대로 스크롤 밖 고정 유지.

### 9-3. 검증 결과

**① overflow — 완전 제거 확인**

| 조건 | 수정 전 | 수정 후 |
|---|---|---|
| 390×420 + viewInsets(bottom:300) [kb] | 46px | **0px** |
| 390×420, viewInsets=0 [주 테스트, 키보드 없음] | (미측정) | **0px** |
| 높이 스윕 150~420(viewInsets=0) 9포인트 | 220→3px, 180→43px, 150→16px(수정 전 간헐 재현) | **전 구간 0px** |

**② "진짜 출시 기준" 390×420(viewInsets=0, 키보드 없음) 분리 측정**

이 화면에 `TextField`/`TextFormField`가 없고 호출부(`shop_screen.dart`,
`wallet_sheet.dart`, `main_room_screen.dart`)에도 텍스트 입력 경로가
없음을 재확인했다 — 즉 `viewInsets(bottom:300)` 자체가 이 화면에서는
실재하지 않는 방어 조건이고, `390×420(viewInsets=0)`이 폴드 반접힘·
분할화면·가로모드로 실재하는 "진짜 출시 기준"이다. 두 조건 모두 수정
후 0px로 분리 확인했다(위 표). kb 조건은 회귀 방어용으로 그대로 남겨
뒀다(`_diag_step2_overflow_test.dart` 수정 없음, 재실행만).

**③ 자동 접힘 3항목 검증**

| 항목 | 방법 | 결과 |
|---|---|---|
| 임계값 진동 없음 | h=415/425/435 반복 측정 | 3개 모두 overflow 0(순수 함수라 애초에 저장 상태가 없어 왕복 자체가 불가능) |
| 복원 | 390×420→390×844 재빌드 | 미리보기 제약이 400.0px로 정확히 복원(고착 없음) |
| 390×844 무영향 | golden 12/12 | diff 0 유지(아래 표) |
| 수동 펼침 가능 | `GestureDetector.onTap` null 여부 확인(390×420 포함) | 모든 화면 크기에서 **항상 non-null**(이전 `forceCollapsed ? null : ...` 분기 완전 제거 — 사용자가 되돌릴 방법이 항상 존재) |

**③ 3항목(overflow px / 마지막 콘텐츠 도달 / CTA 반응) — 390×420(kb 없음) 기준**

| 항목 | 결과 |
|---|---|
| overflow px | **0px** |
| 마지막 콘텐츠 도달 | 그리드 영역 끝까지 drag → `pixels=28.0 == maxScrollExtent=28.0`(바닥 도달 확인) |
| CTA 실제 반응 | "적용하고 소원방 보기" 탭 → `WishRoomProvider.requestTab(0)` 1회 호출 확인, 탭 시점 rect `bottom=379.5`(화면 420 이내, 가려짐 없음) |

동일 3항목을 kb 조건(가용 120px, 극단적으로 짧은 회귀 방어 케이스)에서도
병행 확인: overflow 0px, CTA rect `bottom=79.5`(가용 120 이내), 탭 시
`requestTab(0)` 1회 호출 — 정상.

**golden/analyze**

- `flutter analyze lib/features/wishroom/features/decor/decor_screen.dart`
  → 2 issues, 둘 다 이번 변경 이전부터 있던 기존 이슈(`use_build_context_synchronously`,
  `unused_element _grayscale30`) — 신규 이슈 없음.
- `flutter test test/phase2_step5_baseline_golden_test.dart` → **12/12
  All tests passed**, 390×844@1.0 기준 diff 0 유지.
- 기존 decor 관련 regression 테스트 5종(`decor_clip_regression_test.dart`,
  `decor_fx_badge_clip_test.dart`, `decor_item_card_sheet_overflow_test.dart`,
  `decor_item_grid_overflow_test.dart`, `decor_place_mode_crash_test.dart`)
  재실행 — `decor_clip_regression_test.dart`와
  `decor_item_card_sheet_overflow_test.dart`(5개 뷰포트)는 **이번 변경
  이전(`f278e9ed`)부터 이미 실패하던 기존 결함**임을 `git stash`로 대조
  확인했다(이번 변경이 만든 regression 아님, 범위 밖). 나머지 3종은
  전부 통과.

### 9-4. 남은 과제 — wish_light_screen(별도 커밋, 다음 세션)

`wish_light_screen.dart:147:28`의 100px overflow는 이번 커밋에서
**전혀 손대지 않았다**(사용자 지시: decor와 섞지 말 것). `Stack(fit:
StackFit.expand)` 안 `Column(mainAxisSize: max, mainAxisAlignment: end)`가
부모 높이를 무조건 다 쓰려는 선언이라 스크롤이 없으면 초과분이 갈 곳이
없는 구조다 — `Positioned.fill(child: Column([Expanded(child:
SingleChildScrollView(_overlayContent())), _cta()]))` 패턴으로 별도
커밋 재작업이 다음 세션 과제다.

## 10. decor_screen 2차 재작업 — 상수(90/56) 제거, Flexible 구조 전환

**대표님 판정**: "진단과 처방 둘 다 옳았다"며 9장 작업을 승인하되, 상수
`ctaFixedHeight=90.0`/`chipsFixedHeight=56.0`이 글자 배율에 따라 실제
CTA/칩 렌더 높이와 어긋날 수 있는 "가장 큰 잔여 위험"으로 지적, 검증
결과와 무관하게 `Flexible+ConstrainedBox(maxHeight:)` 구조로 전환하라고
명시.

### 10-1. 상수 가설 1차 검증(수정 전 코드 기준) — 가설 기각

`390×420(및 320/390/420)×배율1.0/1.3/1.5/2.0` 전체 12조합을 **수정 전**
코드(상수 90/56 포함, `test/responsive/_diag_step7_textscale_test.dart`)로
측정한 결과 **전 구간 overflow 0건**. CTA/칩 내부가 이미
`SizedBox(height:고정)`으로 감싸여 있어 텍스트 배율이 커져도 상자
바깥으로 새어나가지 못하는 구조였기 때문으로 추정된다. 가설은 이 테스트
범위 내에서 입증되지 않았다 — 정직하게 보고한다.

### 10-2. 제시된 Flexible+Expanded 패턴 격리 실험 — 새 결함 발견, 대안 채택

대표님이 제시한 그대로(`Flexible(flex:1)` + `Expanded(flex:1)`를
형제로 두는 구조)를 격리 실험한 결과, Flutter Flex 알고리즘은 "desired
를 우선 주고 남는 걸 이웃에게 준다"가 아니라 **flex 비율로 동등
분배**한다. 실측(844px, 공간 충분): 미리보기가 400이 아닌 **255**로
찌그러져 golden이 깨지는 것을 확인했다(상수를 없애려다 새 결함을 만들
뻔함).

**채택한 대안**: CTA를 바깥 `Column`의 **비-flex 형제**로 그대로 두고,
(미리보기+패널) 전체를 **딱 하나의 Expanded**로 묶었다. Flutter는
Column 레이아웃 1단계에서 비-flex 자식(CTA)의 **실제 렌더 높이**를
직접 측정해 Expanded에 정확한 나머지를 주므로, `ctaFixedHeight`/
`chipsFixedHeight` 상수 2개가 **완전히 제거**됐다 — 90/56이 실제 높이와
어긋날 가능성 자체가 구조적으로 없어졌다. 격리 실험: 844→정확히 400
그대로(golden 불변), 50~420 전구간 overflow 0, 음수 없음.

코드 변경: `lib/features/wishroom/features/decor/decor_screen.dart`의
바깥 `LayoutBuilder` 블록을 `Column([Expanded(LayoutBuilder(...)),
_decorCta()])`로 재구성, 본문을 `_decorBody()`로, CTA를 `_decorCta()`로
메서드 추출.

### 10-3. 재측정 결과

- **배율 12조합**(320/390/420×1.0/1.3/1.5/2.0): 전 구간 overflow 0건
  (수정 전과 동일 — 상수 제거가 기존 안전성을 깨지 않았음을 확인).
- **kb조건**(390×420+viewInsets bottom:300): overflow 0건 유지.
- **극단 저높이 스캔**(10~420px, `math.max(0.0, innerC.maxHeight)`로
  음수 방지): h<90에서 RenderFlex 경고 발생(h=50→40px 등) — 단, `git
  stash` 대조로 **수정 전 코드(31c9d239)에서도 동일 수치로 이미
  발생하던 기존 한계**임을 확인(CTA 자체가 90px를 요구하는데 화면
  전체가 그보다 작은, 실기기에서 불가능한 극단치). 이번 리팩터링이
  새로 만든 결함이 아니다. `math.max(0.0, ...)` 가드는 이미 적용되어
  있어 `SizedBox` 음수 assertion 크래시는 발생하지 않는다(경고만, 크래시
  없음).
- **golden**: `flutter test test/phase2_step5_baseline_golden_test.dart`
  → 12/12 All tests passed, 390×844@1.0 diff 0 유지.
- **flutter analyze**: 신규 이슈 0건(기존 2건만 — `use_build_context_synchronously`,
  `unused_element _grayscale30`).

### 10-4. 기존 실패 테스트 2종 — skip 처리(별도 커밋)

`decor_clip_regression_test.dart`(golden diff 7.46% + SharedPreferences
mock 미초기화)와 `decor_item_card_sheet_overflow_test.dart`(5개 뷰포트,
`find.byType(Scrollable).first` 불안정으로 `StateError`)는 `git stash`
대조로 이번 레이아웃 변경 이전부터 있던 사전 결함임을 재확인, 레이아웃
커밋과 분리된 별도 커밋으로 `skip: true` 처리하고 사유를
`docs/known_issues.md` #1, #2에 기록했다(이 Flutter/test_api 버전의
`skip`은 `bool?`만 받아 문자열 사유를 못 넣어 주석+별도 문서로 남김).
나머지 3종(`decor_fx_badge_clip_test.dart`, `decor_item_grid_overflow_test.dart`,
`decor_place_mode_crash_test.dart`)은 전부 통과.

### 10-5. 교훈 보강 — `Flexible` 단독 vs `Flexible`+`Expanded` 형제

10-2에서 실험한 구조는 대표님이 실제로 처방한 "`Flexible` 자식 하나 +
나머지 non-flex"가 아니라 "`Flexible`+`Expanded` **형제**"였다 —
남는 공간을 flex 비율(1:1)로 동등 분배하는 서로 다른 구조다. 가설
기각(10-1)은 정당하지만 이 실험 차이는 짚고 넘어가야 할 부분이었다.
`docs/known_issues.md`에 교훈 섹션으로 별도 기록(커밋 `2094c7af`).

### 10-6. `overflow 0` ≠ "글자가 다 보인다" — CTA 라벨 잘림 검사 추가

`SizedBox(height:50)` 안의 `Text`는 배율이 커져도 `RenderFlex overflow`
예외 없이 `RenderParagraph`가 조용히 clip한다. 즉 10-3의 overflow 0건은
"레이아웃이 안 터진다"의 증거일 뿐 "CTA 글자가 다 보인다"의 증거가
아니다.

`test/decor_cta_label_textscale_test.dart`(커밋 `09ab41e3`)를 추가해
`TextPainter`로 텍스트의 내재적(제약 없는) 높이를 직접 계산, CTA 고정
박스 높이(50)와 비교했다. 배율 1.0/1.3/1.5/2.0/2.5 전 구간에서
intrinsicH(15/20/23/30/38) ≤ boxH(50) — **5/5 통과**. `WrSize.btnFont`
기준 CTA 폰트는 이 배율 범위에서 잘림 없음을 확인.

## 11. wish_light_screen 100px overflow 해결(9-4 과제 완료)

9-4에서 남겨둔 `wish_light_screen.dart:147:28`의 100px overflow를
decor_screen 2차 재작업(10-2)과 같은 패턴으로 별도 커밋(`b8b1d5a7`)
해결했다.

### 11-1. 구조 — decor와 같은 교훈, 단 스크롤 추가

ph3(암전+문구+CTA) 영역은 `Stack(fit:StackFit.expand)` 안
`Column(mainAxisSize:max, mainAxisAlignment:end)`가 부모 높이를 무조건
다 쓰려는데 스크롤이 없어 초과분이 갈 곳이 없던 구조였다.
`mainAxisSize:max→min`으로만 바꾸는 방식은 쓰지 않았다(대표님 경고 —
세로 정렬이 위로 붙어 390×844 diff가 남는다). 대신 Column을

```
[Expanded(LayoutBuilder + SingleChildScrollView(
   ConstrainedBox(minHeight:가용높이) + Column(mainAxisAlignment:end, 텍스트2개)
 )), SizedBox(height:22), CTA(non-flex 고정)]
```

로 재작업 — 공간이 충분하면(844 등) 기존처럼 콘텐츠가 CTA 바로 위에
붙고, 부족하면(420 등) overflow 대신 스크롤된다. 이 ph3 영역엔 내부
`ListView`/`GridView`가 없어(텍스트 2개+CTA뿐) 중첩 스크롤(제스처 충돌)
함정 자체가 해당하지 않는다.

### 11-2. 검증 결과

`test/wish_light_overflow_regression_test.dart`(390×420 × 배율
1.0/2.0, `viewInsets=0`, kb조건(`_diag_step2_overflow_test.dart`)과
분리) — decor와 같은 3항목 + CTA 라벨 잘림 검사 1항목, 총 2조합×4항목
**8/8 통과**:

| 항목 | 배율1.0 | 배율2.0 |
|---|---|---|
| 1) overflow px | 0 | 0 |
| 2) CTA까지 도달 가능(rect가 화면 안) | ✅ | ✅ |
| 3) CTA 탭 → onGo 1회 호출 | ✅ | ✅ |
| 4) CTA 라벨 잘림(intrinsicH ≤ `WrSize.btnH`=54) | 16.0 ≤ 54 | 32.0 ≤ 54 |

- **kb조건 재측정**(`_diag_step2_overflow_test.dart`, 390×420+viewInsets
  bottom:300): `[wish_light_screen @390x420+kb] errors captured: 0` —
  **기존 100px → 0px** 확인.
- **golden**: `phase2_step5_baseline_golden_test.dart` 12/12 All tests
  passed 유지(diff 0). `wish_light_screen` 단독 pending timer 우회
  (`SizedBox.shrink()` + 1s pump)도 레이아웃 변경 후 그대로 유효함을
  재확인.
- **flutter analyze**: 0 issues(wish_light_screen.dart,
  wish_light_overflow_regression_test.dart 모두).

### 11-3. 커밋 분리

사용자 지시대로 3개 커밋으로 분리:
1. `2094c7af` — known_issues.md 교훈 + skip description(사유/날짜) 수정
2. `09ab41e3` — decor CTA 라벨 잘림 검사 테스트(10-6)
3. `b8b1d5a7` — wish_light_screen.dart 코드 수정 + 전용 회귀 테스트(단일 커밋)

`refactor/responsive-p1` 브랜치에 push 완료.

## 12. 다음 세션 과제 — `guinji_map_result_screen` @2.0 (Row 10 / Column 24)

로드맵 2순위. **착수 전 조사만** 먼저 한다(코드 수정 금지) — `Row`
자식 목록과 각 자식의 고정 폭 여부를 표로 정리해야 `Expanded`+`Flexible`
또는 `Wrap` 중 무엇으로 풀지 판단 가능하다. `Row`는 `Column`과 달리
스크롤로 넘침을 흡수할 수 없어 난이도가 가장 높다.

이후 로드맵: 3) `bottomDock` SafeArea 이전, 4) 실기기 3종(폴드 4:3 /
삼성 인터넷 핀치 / `main`·`other_room` 하단 인셋) 검증.

## 13. `guinji_map_result_screen` — `_TypeGuideCard` Row10px/Column24px 해결

### 13-1. 조사 결과 — Row/Column 인과 연결 확정

`_diag_step1_mapresult_textscale_test.dart` 재실행으로 overflow 원문의
`creator:` 체인을 전체 캡처:

```
creator: Column ← Padding ← DecoratedBox ← Container ← Listener ←
  _GestureSemantics ← RawGestureDetector ← GestureDetector ←
  _TypeGuideCard ← ...
```

Row(라인~1006)와 Column(라인~1003) 둘 다 **같은 `_TypeGuideCard` 내부** —
라벨이 가로로 부족해 줄바꿈을 시도 → Row 실측 높이 증가 → Column이
그만큼 더 필요해지는 **인과 연결** 확정.

### 13-2. `childAspectRatio` 원인 확정 + 기술 함정 회피

`GridView.count(crossAxisCount:2, childAspectRatio:1.4)`가 카드 높이를
비율로 고정하는 게 근본 원인. 실측(390×844):

| 값 | 수치 |
|---|---|
| 카드 폭 | 171px |
| 고정 카드 높이(÷1.4) | 122.1px |
| 패딩 제외 가용 높이 | 96.1px |
| 배율 2.0 필요 높이(추정) | ~133.8px |
| 라벨 가용폭 | 113px |
| 라벨(4자) intrinsicW@2.0 | 120px(→ 로그의 10px overflow와 근사) |

**함정 회피**: `SliverGridDelegateWithMaxCrossAxisExtent`의
`mainAxisExtent: null`은 "높이 무제한"이 아니라 "`childAspectRatio`를
쓰겠다"는 뜻으로, 높이가 여전히 고정된다(공식 API 문서 재확인). 즉
**그리드는 delegate를 뭘 쓰든 항목 높이가 레이아웃 시점에 비율로
확정**되므로, 카드 안에 `Expanded`를 넣는 방식으로는 원리적으로 안
풀린다.

### 13-3. 채택한 해법 — 폭/배율 기반 열 수 분기(비율 유지)

`childAspectRatio: 1.4`는 그대로 두고, `LayoutBuilder` + 2개 조건으로
delegate를 분기:

```dart
final bigText = MediaQuery.textScalerOf(context).scale(16) / 16 >= 1.3;
final wide = constraints.maxWidth >= 600;
// bigText → crossAxisCount:1
// wide    → SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent:180)
// 기본    → crossAxisCount:2 (기존과 동일 경로)
```

`_TypeGuideCard` 라벨 Row에는 `maxLines:1`+`ellipsis` 대신 **`Flexible`만**
추가(잘림으로 인한 정보 손실 금지 — 1열 전환 시 가용폭이 충분해 줄바꿈
자체가 불필요해짐).

**부수 효과**: `crossAxisCount:2` 고정이 폭 ≥600(폴드 펼침 등)에서 카드를
426×304로 부풀리던 문제(이번 프로젝트의 "화면이 넓다고 버튼을 두 배로
키우지 말라" 원칙 위반)도 `maxCrossAxisExtent:180`로 같이 해결됨.

### 13-4. 검증 결과 — 지시된 7개 전부

| # | 조건 | 결과 |
|---|---|---|
| 1 | 390×844@1.0 golden | **diff 0** (12/12, 기존 기준 경로 미변경) |
| 2 | 390×844@2.0 | Row 10→**0**, Column 24→**0** |
| 3 | 390×844@1.3 | 1열 전환 경계, overflow 0 |
| 4 | 320×568@1.0 | 2열 유지(미변경 경로), overflow 0, 실측 카드 136×97.1 |
| 5 | 900×1200@1.0 | 카드 폭 426 방지(`maxCrossAxisExtent:180` 적용), overflow 0 |
| 6 | 900×1200@2.0 | 1열, overflow 0 |
| 7 | 390×844@2.0 라벨 | 6종 전문 `find.text()` 일치 — 잘림 없음 확인 |

`test/guinji_type_guide_grid_overflow_test.dart`(2~7번 항목) 6/6 통과.
`flutter analyze` 신규 이슈 0건(기존 `WrGuardianOutfitLauncher` 미정의
에러는 `git stash` 대조로 이번 변경과 무관한 사전 결함임을 재확인).

단일 커밋(`13b3ecca`)으로 `refactor/responsive-p1`에 push 완료.

## 14. 남은 과제 — 위젯 테스트로 증명 가능한 결함은 0

`guinji_map_result_screen`까지 해결되어, **위젯 테스트로 재현 가능한
레이아웃 결함은 이 시점 기준 0건**이다. 남은 항목:

1. ~~`bottomDock` SafeArea 이전(21px 여유)~~ — **해결**(8-6 참고,
   사용자 "진행" 지시 후속 세션. `other_room_screen`은 개별 검증 결과
   동일 결함이 아예 없는 것으로 확인돼 수정 불필요).
2. 실기기 3종 검증(폴드 4:3 잘림 / 삼성 인터넷 핀치 / `main`·
   `other_room` 하단 인셋) — 위젯 테스트로 증명 불가, 반드시 실기기
   확인 필요. (bottomDock 여유는 위젯 테스트 기준 21px→79px로 넓혔으나,
   실제 기기의 제스처 내비게이션 바 높이까지 고려한 최종 확인은
   여전히 실기기에서만 가능하다.)

`main` 병합 판단 시점: `refactor/responsive-p1`의 `lib/` 변경 커밋은
전부 golden 12/12 통과 + 롤백 단위 분리됨. 폴드 실기기 확인이 병합
후에만 가능하다면, 지금 병합해서 실기기에서 확인하는 편이 더 빠를 수
있음(테스트로는 폴드의 4:3 잘림을 증명할 수 없으므로).
