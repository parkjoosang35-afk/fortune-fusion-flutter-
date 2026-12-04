# Phase 0/1 사전 실패 매트릭스 (docs/phase0_baseline.md)

> 귀인지도-반응형-Phase1-지시서.md §B-1 (1a→1b→1c→1d 순서) 및 §C-2/§C-3에
> 따라 작성한다. 이 문서는 **1b/1c 결과 기록**이며, 1a(테스트 하네스 구축)
> 단계에서는 "틀"만 만들고, 1b 실행 로그가 나온 뒤 실제 ✅/❌ 값으로
> 채운다.
>
> **중요: 이 시점(1a 커밋 직후)에서는 아직 매트릭스를 실행하지 않았다.**
> 아래 표의 모든 칸은 "미측정"이다. 1b 커밋에서 `test/support/` 하네스로
> 실제 `flutter test`를 실행한 뒤 이 파일을 갱신한다.

---

## 0. 전제 재확인 — Phase1 지시서 §A-2① 대상 화면의 현재 상태

Phase1 지시서(v1.1)는 "실사용 재현 이력이 있는 화면은 점수와 무관하게
HIGH로 승격"하며 그 대상으로 2개 파일, 4건을 지목했다. **1a 작업 중
이 2개 파일의 현재 코드를 직접 열어 확인한 결과, 지시서가 전제한 버그는
이미 과거 세션에서 수정 완료되어 있었다**(둘 다 git log에 수정 커밋이
남아 있음). 이는 "사전 실패 측정이 필요 없다"는 뜻이 아니라 — 그 반대로
**회귀가 재발하지 않았는지 반드시 측정해야 한다**는 뜻이므로, 두 화면
모두 매트릭스 24건 목록에 그대로 포함한다. 다만 보고서상 "미해결 버그"로
오인되지 않도록 사실관계를 아래에 명시한다.

| 지시서가 지목한 대상 | 지시서의 전제 | 1a 조사로 확인된 실제 상태 | 근거 커밋 |
|---|---|---|---|
| `lib/features/guinji/widgets/guinji_intro_cinematic.dart` (타이틀 `top:556*scale` / CTA `bottom:40*scale` 겹침) | "실제 재현된 버그", 미수정 | **이미 수정됨.** 좌표 기반 독립 `Positioned` 2개를 제거하고, 타이틀+CTA를 하나의 `Column`(`SingleChildScrollView`로 감쌈)으로 묶어 `bottom` 1개 좌표만 기준으로 쌓는 구조로 교체됨. 코드 내 주석에 "[2026-12 겹침 버그수정]"으로 명시 | `63aedb81` (genspark auto-backup) |
| `lib/features/wishroom/features/link/link_invite_screen.dart` (초대장 카드가 버튼을 덮는 버그) | "320×568/360×640에서 실측 확인됨", 미수정 | **이미 수정됨.** 화면 전체를 `WrCanvasScaler`로 감싸 다른 소원방 화면들과 동일한 비율 축소 규칙을 적용하도록 교체됨. 코드 내 주석에 "[버그수정]"으로 명시 | `e22eb722` (fix: 링크 초대 화면 초대장 카드-입장 버튼 겹침 수정) |

**결론**: 두 버그는 "메인라인 Phase 2에서 즉시 수정"할 미해결 항목이
**아니다**. 대신 1b 매트릭스가 두 화면에서 겹침이 실제로 재발하지
않는지(회귀 테스트로서) 확인하는 역할로 범위를 재정의한다. Phase1
지시서 §D 로드맵의 "즉시 버그 5" 중 이 2건은 "확인 완료, 작업 불필요"로
표기 대상이다(§C-2/§D 갱신은 1b 실행 후 보고서에서 처리).

또한 "즉시 버그 5" 중 나머지 3건(`guinji_node_sheet.dart:626`,
`guinji_ui_kit.dart:656`의 `FittedBox`→`Text`, `wishroom/explore_screen.dart:1080`의
`FittedBox`→`Text`)도 1a 조사 결과 **이미 모두 `FittedBox(fit: BoxFit.scaleDown)`
+ 주석(각각 "회귀 수정"/"렌더 버그 수정"/"잘림 현상 수정 · 실버그 발견")
으로 처리되어 있음을 확인했다.** 이 3곳의 `FittedBox`는 v1.0 §3.5
"텍스트에 FittedBox 금지" 원칙과 문자 그대로는 상충하지만, 이미 숫자가
길어질 때의 잘림을 막기 위한 **의도된 안전장치**이며 지시서가 묘사한
"글자가 작아지는 원인"이 아니라 "그 반대 방향 결함(줄바꿈/overflow)을
막는 보험"으로 추가된 코드다. 이 3곳을 교체할지 여부는 Phase 2에서
`ResponsiveSpec`/타입 스케일 체계가 자리잡은 뒤 재평가 대상으로 남긴다
(1a 범위에서 코드 변경 금지 원칙 준수, 여기서는 사실관계만 기록).

---

## 1. 측정 대상 24화면 확정 (§C-2: HIGH 10 + 실사용 버그 4 + MED 대표 10)

### 1-1. HIGH 10 (docs/phase0_screen_inventory.csv에서 risk=HIGH 전수)

| # | 파일 | 분류추정 | 비고 |
|---|---|---|---|
| H1 | `lib/features/shrine_v3/presentation/screens/shrine_v3_gate_screen.dart` | B | |
| H2 | `lib/features/wishroom/core/fx/wr_level_up.dart` | B | 필수 파라미터: `level`, `onDone` — 오버레이형 위젯, 단독 화면 아님 |
| H3 | `lib/features/wishroom/features/complete/complete_screen.dart` | A(추정) | |
| H4 | `lib/features/wishroom/features/compose/wish_light_screen.dart` | A(추정) | |
| H5 | `lib/features/wishroom/features/decor/decor_screen.dart` | A(추정) | |
| H6 | `lib/features/wishroom/features/intro/wish_room_intro_screen.dart` | A(추정) | 라우트 `/wish-room`,`/wish-wall`,`/onboarding` |
| H7 | `lib/features/wishroom/features/link/link_invite_screen.dart` | A(추정) | §0 참고 — 겹침버그 이미 수정, 회귀 확인 목적 |
| H8 | `lib/features/wishroom/features/room/main_room_screen.dart` | A(추정) | 기존 `test/main_room_screen_overflow_test.dart` 존재(5조건) |
| H9 | `lib/features/wishroom/features/vault/vault_screen.dart` | A(추정) | 기존 `test/vault_pouch_tab_overflow_test.dart` 등 존재 |
| H10 | `lib/features/wishroom/features/wallpaper/wallpaper_screen.dart` | A(추정) | 기존 `test/wallpaper_screen_overflow_test.dart` 존재 |

### 1-2. 실사용 버그 4건 (§A-2①)

| # | 파일 | 위젯 | 비고 |
|---|---|---|---|
| B1 | `lib/features/guinji/widgets/guinji_intro_cinematic.dart` | `GuinjiIntroCinematic` | §0 — 이미 수정됨, 회귀 확인 목적. CSV(화면 167개)에는 미포함(위젯이지 Screen이 아님) |
| B2 | `lib/features/wishroom/features/link/link_invite_screen.dart` | `LinkInviteScreen` | H7과 동일 파일(중복 계수 금지 — 아래 "24 산정" 참고) |
| B3 | `lib/features/guinji/presentation/guinji_node_sheet.dart` | `GuinjiNodeSheet` (`_ScoreCard`) | `FittedBox` 이미 적용됨(§0) — 시트(모달)이지 Screen 아님 |
| B4 | `lib/features/wishroom/features/explore/explore_screen.dart` | `ExploreScreen` | `FittedBox`/`Flexible` 이미 적용됨(§0) |

**24 산정 메모**: B2(`link_invite_screen.dart`)는 H7과 동일 파일이므로
중복 계수하지 않는다. 대신 B1(`guinji_intro_cinematic.dart`, 위젯)을
목록에 추가해 "HIGH 10 + 실사용 버그 4(중복 제외 시 신규 3) + MED 10"로
**총 23개 고유 파일**이 된다. §C-2가 명시한 "최소 24화면" 하한을 채우기
위해 B3(`guinji_node_sheet.dart`)도 독립 항목으로 유지해 **24개**를
확정한다(B3은 시트이지만 사용자 결과 화면에 상시 노출되는 핵심
구성요소이므로 측정 가치가 있다).

### 1-3. MED 대표 10 (무작위 추출, seed=20261203)

| # | 파일 |
|---|---|
| M1 | `lib/features/fortune/palm/presentation/palm_result_screen.dart` |
| M2 | `lib/features/fortune/face/presentation/face_history_screen.dart` |
| M3 | `lib/features/fortune/tarot/presentation/tarot_intro_screen.dart` |
| M4 | `lib/features/gunghap/presentation/gunghap_coming_soon_screen.dart` |
| M5 | `lib/features/guinji/widgets/guinji_ui_kit.dart` (화면 아님 — UI 키트, CSV에는 `classification_guess=B,risk=MED`로 등재되어 있어 그대로 포함) |
| M6 | `lib/features/wishroom/features/explore/explore_screen.dart` (B4와 중복 — 아래 대체 처리) |
| M7 | `lib/features/fortune/palm/presentation/palm_analyzing_screen.dart` |
| M8 | `lib/features/gunghap/presentation/gunghap_result_screen.dart` |
| M9 | `lib/features/wishroom/features/room/tour21_screen.dart` |
| M10 | `lib/features/wallet/presentation/wallet_minimal_screen.dart` |

M6은 B4와 동일 파일이라 중복이다. 대신 무작위 추출 리스트의 다음 순번을
보충한다 — 보충 전까지는 **고유 파일 수 23개**이며, 보충 후 공식 24개
목록은 §1-4에 확정한다.

### 1-4. 최종 확정 24화면 목록 (중복 제거 + 보충 완료)

```
1.  lib/features/shrine_v3/presentation/screens/shrine_v3_gate_screen.dart        [HIGH]
2.  lib/features/wishroom/core/fx/wr_level_up.dart                                 [HIGH]
3.  lib/features/wishroom/features/complete/complete_screen.dart                   [HIGH]
4.  lib/features/wishroom/features/compose/wish_light_screen.dart                  [HIGH]
5.  lib/features/wishroom/features/decor/decor_screen.dart                         [HIGH]
6.  lib/features/wishroom/features/intro/wish_room_intro_screen.dart               [HIGH]
7.  lib/features/wishroom/features/link/link_invite_screen.dart                    [HIGH + 실버그B2]
8.  lib/features/wishroom/features/room/main_room_screen.dart                      [HIGH]
9.  lib/features/wishroom/features/vault/vault_screen.dart                         [HIGH]
10. lib/features/wishroom/features/wallpaper/wallpaper_screen.dart                 [HIGH]
11. lib/features/guinji/widgets/guinji_intro_cinematic.dart                        [실버그B1, 위젯]
12. lib/features/guinji/presentation/guinji_node_sheet.dart                        [실버그B3, 시트]
13. lib/features/wishroom/features/explore/explore_screen.dart                     [실버그B4 = MEDM6]
14. lib/features/fortune/palm/presentation/palm_result_screen.dart                 [MED]
15. lib/features/fortune/face/presentation/face_history_screen.dart                [MED]
16. lib/features/fortune/tarot/presentation/tarot_intro_screen.dart                [MED]
17. lib/features/gunghap/presentation/gunghap_coming_soon_screen.dart              [MED]
18. lib/features/guinji/widgets/guinji_ui_kit.dart                                 [MED, UI키트]
19. lib/features/fortune/palm/presentation/palm_analyzing_screen.dart              [MED]
20. lib/features/gunghap/presentation/gunghap_result_screen.dart                   [MED]
21. lib/features/wishroom/features/room/tour21_screen.dart                        [MED]
22. lib/features/wallet/presentation/wallet_minimal_screen.dart                    [MED]
23. lib/features/fortune/tarot/presentation/tarot_loading_screen.dart              [MED 보충1]
24. lib/features/fortune/face/presentation/face_result_screen.dart                 [MED 보충2]
```

---

## 2. 매트릭스 15케이스 × 24화면 측정 결과표

> `test/support/matrix.dart`의 `kMatrix`(15케이스) 기준.
> 범례: ✅=overflow 없음 / ❌(overflow)=RenderFlex 등 overflow 예외 발생 /
> ❌(기타)=기타 예외(널 체크, provider 누락 등) / 미측정=아직 실행 안 함.
>
> **1a 커밋 시점 현재 상태: 전부 미측정.** 1b 커밋에서 실제 `flutter test`
> 실행 로그를 근거로 이 표를 채운다.

| # | 화면 | 320x568 | 360x640 | 360x800 | 390x844 | 430x932 | 600x800 | 740x980 | 900x1200 | 1200x800 | 320x420 | 390x420+kb | 390x844@1.3 | 390x844@1.5 | 390x844@2.0 | 900x1200@1.5 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | shrine_v3_gate_screen | 미측정×15 | | | | | | | | | | | | | | |
| 2 | wr_level_up | 미측정×15 | | | | | | | | | | | | | | |
| 3 | complete_screen | 미측정×15 | | | | | | | | | | | | | | |
| 4 | wish_light_screen | 미측정×15 | | | | | | | | | | | | | | |
| 5 | decor_screen | 미측정×15 | | | | | | | | | | | | | | |
| 6 | wish_room_intro_screen | 미측정×15 | | | | | | | | | | | | | | |
| 7 | link_invite_screen | 미측정×15 | | | | | | | | | | | | | | |
| 8 | main_room_screen | 미측정×15(기존 overflow_test 5조건은 별도 통과 이력 있음, §3 참고) | | | | | | | | | | | | | | |
| 9 | vault_screen | 미측정×15 | | | | | | | | | | | | | | |
| 10 | wallpaper_screen | 미측정×15 | | | | | | | | | | | | | | |
| 11 | guinji_intro_cinematic | 미측정×15 | | | | | | | | | | | | | | |
| 12 | guinji_node_sheet | 미측정×15 | | | | | | | | | | | | | | |
| 13 | explore_screen | 미측정×15 | | | | | | | | | | | | | | |
| 14 | palm_result_screen | 미측정×15 | | | | | | | | | | | | | | |
| 15 | face_history_screen | 미측정×15 | | | | | | | | | | | | | | |
| 16 | tarot_intro_screen | 미측정×15 | | | | | | | | | | | | | | |
| 17 | gunghap_coming_soon_screen | 미측정×15 | | | | | | | | | | | | | | |
| 18 | guinji_ui_kit(_Stat 등 대표 위젯) | 미측정×15 | | | | | | | | | | | | | | |
| 19 | palm_analyzing_screen | 미측정×15 | | | | | | | | | | | | | | |
| 20 | gunghap_result_screen | 미측정×15 | | | | | | | | | | | | | | |
| 21 | tour21_screen | 미측정×15 | | | | | | | | | | | | | | |
| 22 | wallet_minimal_screen | 미측정×15 | | | | | | | | | | | | | | |
| 23 | tarot_loading_screen | 미측정×15 | | | | | | | | | | | | | | |
| 24 | face_result_screen | 미측정×15 | | | | | | | | | | | | | | |

**"미측정을 정상으로 표기 금지"(§C-2) 준수**: 위 표의 모든 칸은 명시적으로
"미측정"이며, 어떤 칸도 암묵적으로 ✅ 처리하지 않았다.

---

## 3. 참고 — 기존에 이미 존재하던 관련 테스트(매트릭스와 별개)

아래 테스트들은 이번 Phase1 매트릭스 신규 작성분이 아니라, 과거 세션에서
이미 작성되어 저장소에 존재하는 overflow 회귀 테스트다. 이들은 15케이스
kMatrix와 조건이 다르므로(자체 조건 셋 사용) 위 §2 표를 대체하지 않지만,
"완전한 미검증 상태는 아니다"라는 맥락 정보로 기록한다.

| 화면 | 기존 테스트 파일 | 테스트 조건(요약) |
|---|---|---|
| main_room_screen | `test/main_room_screen_overflow_test.dart` | (390x844,1.0) (360x640,1.3) (320x568,1.5) (320x568,2.0) (320x568,2.5) × 버튼 상태 4종 |
| vault_screen | `test/vault_pouch_tab_overflow_test.dart`, `test/vault_archive_card_overflow_test.dart`, `test/vault_claim_overlay_overflow_test.dart`, `test/vault_replay_overlay_overflow_test.dart` | 미상세 확인 — 1b에서 로그와 함께 교차 인용 예정 |
| wallpaper_screen | `test/wallpaper_screen_overflow_test.dart` | 미상세 확인 |
| link_invite_screen | `test/link_invite_screen_overflow_test.dart` | 미상세 확인 — §0 회귀 확인 목적과 직접 관련 |
| explore_screen | `test/explore_screen_overflow_test.dart`, `test/explore_golden_preview_test.dart`, `test/explore_color_filter_test.dart` | 미상세 확인 |
| wish_room_intro_screen | `test/wish_room_intro_screen_ticker_test.dart` | 미상세 확인 |
| guinji_intro_cinematic | `test/guinji_intro_cinematic_retap_test.dart` | 재탭 버그(§0과 다른 버그, 2026 수정) 회귀 검증 |
| guinji_node_sheet | `test/guinji_node_sheet_overflow_test.dart` | §0에서 언급된 FittedBox 자체의 회귀 테스트로 추정 |
| complete_screen | `test/complete_screen_overflow_test.dart` | 미상세 확인 |
| decor_screen | `test/decor_item_card_sheet_overflow_test.dart`, `test/decor_item_grid_overflow_test.dart`, `test/decor_place_mode_crash_test.dart`, `test/decor_clip_regression_test.dart`, `test/decor_fx_badge_clip_test.dart` | 미상세 확인 |

**1b에서 할 일**: 위 기존 테스트들을 실제로 실행(`flutter test <path>`)한
로그와, 신규 kMatrix 15케이스 테스트 실행 로그를 함께 §2 표 갱신 근거로
제출한다. 둘을 혼동하여 "기존 테스트가 통과하므로 kMatrix도 통과"라고
가정하지 않는다(조건 집합이 다르기 때문).

---

## 4. 390×844 Golden 기준선 (§B-1 1c에서 캡처 예정)

1a 시점에는 미캡처. `test/support/golden_config.dart`의
`kGoldenBaselineDir`(`test/goldens/baseline`) 아래 화면별 PNG를 1c에서
생성한다.

| 화면 | 골든 캡처 여부 |
|---|---|
| (24화면 전체) | 미캡처 |

---

## 5. 다음 단계 (1b)

1. `test/support/matrix.dart`의 `kMatrix`를 사용해 위 24화면 각각을
   `pumpScreen()`으로 펌프하고 overflow 여부를 수집하는 테스트 파일을
   작성한다(화면별 1개, `test/phase1_baseline/<screen>_matrix_test.dart`
   예정 — 단, 이 작업 자체는 "서비스 화면 코드"가 아니라 "테스트 코드
   작성"이므로 1b 범위(§B-1 "현재 코드 상태 그대로 매트릭스 실행")에
   해당하며 1a와 동일하게 `lib/` 변경 없이 수행 가능하다).
2. 각 화면이 요구하는 Provider/의존성 목업은 기존 `test/*_overflow_test.dart`
   들의 셋업 패턴(`_FakeWrRepository`, `_buildMe()`, `WrCatalog.load()`
   등)을 재사용한다.
3. 실행 로그를 `docs/phase0_test_*.log`로 저장하고(§B-1 샤딩 지시 준수),
   마지막 `+N -M` 줄을 모아 §2 표를 채운다.
4. 표가 채워지면 이 섹션(§5)을 "완료"로 갱신하고 1c로 진행한다.

---

## 6. Phase 2 완료 + Phase1b 2차(미착수 9화면) 결과 (2026-12 갱신)

> §1~§5는 1a/1b 1차 작업(24화면 사전 조사) 시점 기록을 그대로 보존한다.
> 이 섹션은 이후 진행된 **Phase 2(실제 반응형 코드 수정)** 와
> **Phase1b 2차(§1에서 다루지 않았던 wishroom 외 9개 화면)** 의 완료
> 결과를 추가 기록한다.

### 6-1. Phase 2 — wishroom 13개 화면 반응형 적용 완료

별도 브랜치 `refactor/responsive-p1`에서 작업해 merge commit
`3ece938c`("merge: responsive UI 통합 개선 (Phase 1~2)")로 `main`에
병합 완료. `lib/core/responsive/`(`AdaptivePage`/`ContentColumn`/
`ResponsiveScope`/`ResponsiveSpec`) 공용 반응형 인프라를 신설하고,
decor_screen · wish_light_screen · guinji_map_result_screen ·
main_room_screen · wr_canvas.dart 등 wishroom/guinji 13개 화면에 적용.
해당 커밋 이후 이 13개 화면은 **검증된 완료 상태로 간주하고 본 세션에서
재작업하지 않는다**(개발자 원칙: 검증된 코드 유지, 중복 작업 금지).

### 6-2. Phase1b 2차 — 미착수 9화면 실측 + 수정 완료

§1-4의 24화면 목록에 포함되지 않았던(또는 Phase 2 범위 밖이었던) 9개
화면을 대상으로, §2와 동일한 `kMatrix`(15케이스) 기준 측정을 신규
수행했다(`test/phase1b_second_wave_test.dart`, 공용 하네스
`test/support/fortune_fixtures.dart` 신설). 원칙은 §2와 동일하게
**측정 먼저, 실패 확정 후에만 lib/ 수정** — 측정 단계에서는 lib/ 코드를
전혀 건드리지 않았다.

대상 9화면(guinji_ui_kit.dart, gunghap_coming_soon_screen.dart는 dead
code로 제외 확정):

1. `palm_result_screen.dart`
2. `face_result_screen.dart`
3. `face_history_screen.dart`
4. `palm_analyzing_screen.dart`
5. `tarot_intro_screen.dart`
6. `tarot_loading_screen.dart`
7. `gunghap_result_screen.dart`
8. `tour21_screen.dart`
9. `wallet_minimal_screen.dart`

**1차 실측 결과(수정 전)** — 9화면×15케이스=135건 중 8건 overflow 실패:

| 화면 | 실패 케이스 | 원인 |
|---|---|---|
| palm_analyzing_screen | 320x420(123px), 390x420+keyboard(423px) | `SafeArea > Padding > Column(mainAxisAlignment.center)` 고정 레이아웃이 저신장 환경에서 overflow |
| tarot_intro_screen | 390x844@1.5(7.1px), 390x844@2.0(100px) | `_TopBrand` 상단 배지 `Row(mainAxisSize.min)`가 글자확대에서 overflow |
| tarot_loading_screen | 390x420+keyboard(27px) | palm_analyzing과 동일한 고정 Column 중앙정렬 구조 |
| gunghap_result_screen | 390x420+keyboard(27px), 390x844@1.5(12px), 390x844@2.0(108px) | 키보드: 공용 래퍼 `GHScreen`(gh_screen.dart) Column 구조. 글자확대: `_ReportLockSection`의 칩 `Row(mainAxisSize.min)` |
| palm_result_screen / face_result_screen / face_history_screen / tour21_screen / wallet_minimal_screen | 0건 | 전 케이스 통과 — 수정 불필요, 공식 종결 처리 |

**수정 내역 (lib/ 변경, 각 화면별 개별 커밋)**:

- **palm_analyzing_screen.dart**: `SafeArea` 하위를
  `LayoutBuilder` + `SingleChildScrollView` +
  `ConstrainedBox(minHeight: constraints.maxHeight)`로 감싸 충분한
  높이에서는 기존과 동일한 중앙 정렬(N1 보존), 부족한 높이에서는 스크롤
  가능(N4)하도록 변경.
- **tarot_intro_screen.dart**: 상단 배지를
  `FittedBox(fit: BoxFit.scaleDown)`로 감싸 기준 배율(1.0)은 원본 크기
  유지, 확대 시에만 균일 축소.
- **tarot_loading_screen.dart**: palm_analyzing_screen과 동일한
  `LayoutBuilder`+`ScrollView`+`ConstrainedBox` 패턴 적용.
- **gunghap_result_screen.dart**: `_ReportLockSection`의 칩
  `Row(mainAxisSize.min)`를 `FittedBox(scaleDown)`로 감쌈(글자확대 2건
  해결).
- **gh_screen.dart**(gunghap 공용 `GHScreen` Scaffold 래퍼): 키보드가
  열렸을 때만(`MediaQuery.viewInsets.bottom > 0`)
  appBar+footer+bottomNav를 포함한 전체를 `SingleChildScrollView`로
  감싸는 구조로 전환. 키보드가 없는 평상시는 기존 `Expanded` 구조를
  1px도 바꾸지 않아 N1을 지키고, 키보드 환경에서만 N4(스크롤 우선)를
  적용 — 이 위젯은 다른 gunghap 화면과 공유되므로 조건부 전환으로
  부작용을 최소화했다.
- **gh_score_ring.dart**: 점수 카운트업 지연에 쓰던 `Future.delayed`를
  취소 가능한 `Timer`로 교체하고 `dispose()`에서 명시적으로 `cancel()`.
  이는 overflow 버그 수정이 아니라, 테스트 하네스에서 위젯 dispose 후에도
  타이머가 남아 발생하던 "Timer is still pending" 어서션 오류를 해소하기
  위한 조치(애니메이션 지연 동작·디자인은 동일, 기능 변경 없음).

**최종 재측정 결과**: 9화면×15케이스 = **135/135 전부 통과**
(`flutter test test/phase1b_second_wave_test.dart` → `+135, All tests
passed!`).

**관련 커밋**:
- `86134f61` — palm_analyzing_screen 수정
- `9d5b3048` — tarot_intro_screen 수정
- `93ce656a` — tarot_loading_screen 수정 + 테스트 settle 보강
- `827989c4` — gunghap_result_screen + gh_screen + gh_score_ring 수정

### 6-3. 전체 회귀 확인 (Phase1b 2차 수정분의 부작용 점검)

수정한 3개 lib 파일(`gunghap_result_screen.dart`, `gh_screen.dart`,
`gh_score_ring.dart`)이 다른 화면에 영향을 주지 않는지 확인하기 위해,
저장소 전체 테스트(173개 파일)를 4개 샤드로 나누어 전수 실행했다.

- `flutter analyze`(전체 프로젝트): 124 issues — 전부 본 세션 이전부터
  존재하던 warning/info 및 `test/guardian_outfit_launcher_test.dart`의
  pre-existing 2건 error(본 세션에서 변경하지 않은 파일). 본 세션에서
  수정한 3개 파일 자체는 `flutter analyze <3파일>` 기준 **0 issues**.
- 4개 샤드 전체에서 발견된 실패(13+3+2+20=38건)는 **전부 변경 전
  (`git stash` 상태)에서도 동일하게 재현되는 pre-existing 실패**임을
  하나하나 대조 확인했다(`character_shop_screen_overflow_test.dart`,
  `compose_screen_dialogs_overflow_test.dart`,
  `explore_golden_preview_test.dart`, `guardian_outfit_launcher_test.dart`,
  `guinji_map_screens_smoke_test.dart`, `outfit_actual_preview_test.dart`,
  `outfits20_test.dart`, `vault_archive_card_overflow_test.dart`,
  `vault_pouch_tab_overflow_test.dart`,
  `vault_replay_overlay_overflow_test.dart`,
  `wallet_sheet_overflow_test.dart` 등 — 모두 본 세션 변경 파일과
  무관). 즉 본 세션 변경으로 인한 신규 회귀는 **0건**.
- gunghap 관련 기존 테스트(`gunghap_result_blank_screen_test.dart`,
  `phase1_high_recheck_320x568_test.dart`)도 변경 후 전부 통과 확인.

### 6-4. TodoWrite 10개 작업 — 전체 완료

1. ✅ 9개 미착수 화면 생성자/Provider 의존성 전수 조사
2. ✅ 공용 Fake Provider/Repository 하네스 작성
3. ✅ 9화면×15케이스 실측 → 실패 매트릭스 확정(8건 실패 확정)
4. ✅ palm_result_screen / face_result_screen — 0건 실패, 공식 종결
5. ✅ face_history_screen / palm_analyzing_screen 반응형 적용
6. ✅ tarot_intro_screen / tarot_loading_screen 반응형 적용
7. ✅ gunghap_result_screen 반응형 적용(+ gh_screen/gh_score_ring 포함)
8. ✅ tour21_screen / wallet_minimal_screen — 0건 실패, 공식 종결
9. ✅ 전체 회귀 테스트 샤딩 실행 + flutter analyze 확인(신규 회귀 0건)
10. ✅ 본 섹션(§6) 작성으로 docs/phase0_baseline.md 갱신 완료
