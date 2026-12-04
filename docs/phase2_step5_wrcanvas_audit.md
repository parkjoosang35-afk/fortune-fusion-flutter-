# Phase 2 STEP 5 — WrCanvasScaler 호출부 판정표 (main_room 제외 8개)

커밋 687343e5(STEP4 완료 상태) 기준, `lib/` 코드는 1줄도 바꾸지 않고
소스 조사만으로 작성한 판정표다. main_room_screen은 런북 지시대로
예외(방 연출 유지)로 두고 이 문서에서 다루지 않는다.

조사 방법: `grep -rln "WrCanvasScaler("`로 9개 파일 전수 확인 후 각
호출부 앞뒤 컨텍스트를 직접 읽었다(라인 번호는 687343e5 기준).

## 핵심 선행 발견 (판정에 영향을 주는 사실)

**`decor_screen.dart`의 overflow Column(249행)과 `wish_light_screen.dart`의
overflow Column(147행)은 둘 다 `WrCanvasScaler`의 "내부"가 아니라 "외부"
(형제 또는 상위 구조)에 위치한다.**

- `decor_screen.dart`: 249행 `return Column(...)`이 화면 바디 전체를 감싸는
  최상위 Column이고, 그 자식 중 하나(`GestureDetector > AnimatedContainer
  > ... > WrCanvasScaler(legacyFitWidth:true)`, 277행)로 WrCanvasScaler가
  더 뒤에(하위에) 등장한다. 즉 overflow는 WrCanvasScaler를 포함하는
  "상위" Column에서 발생한다.
- `wish_light_screen.dart`: WrCanvasScaler(100행)는 `Stack`의 자식이고,
  147행 overflow Column(`if (_ph>=3) Container>SafeArea>Padding>Column`)은
  그 **Stack 안에서 WrCanvasScaler와 형제** 관계다.

**판정에 대한 함의**: STEP5에서 WrCanvasScaler(또는 FixedAspectCanvas로
교체)만 손보는 공통 변경으로는 이 두 overflow가 자동으로 해결되지
않을 가능성이 높다. 해결하려면 WrCanvasScaler 바깥(화면 바디/Stack
레벨)에 스크롤 책임을 얹는 별도 조치가 필요하다 — 이는 "WrCanvasScaler
호출부 판정"의 범위를 넘어서는 작업이라 이번 문서에서는 사실만 기록하고
수정하지 않는다(런북 금지사항).

## 판정표

| # | 화면(파일) | 호출 라인 | 모드/파라미터 | 여백 허용 여부 | 스크롤 책임 | 비고 |
|---|---|---|---|---|---|---|
| 1 | `complete_screen.dart` | 276 | 기본(파라미터 없음), `SizedBox(width:390,height:844)` 자식 | 허용 가능 — 완료 연출은 중앙 정렬된 단일 카드형 화면이라 좌우/상하 여백이 생겨도 디자인 손상 없음 | WrCanvasScaler 내부 캔버스는 손대지 않음. 이미 WrCanvasScaler **밖**의 `_BottomCard`/`_SealedBody`에서 발생한 overflow 2건은 과거 세션에 `Wrap`+`SingleChildScrollView`로 개별 해결됨(`complete_screen_overflow_test.dart` 참고) — STEP5 공통 변경 대상 아님 |
| 2 | `wish_light_screen.dart` | 100 | 기본(파라미터 없음), `Stack(clipBehavior:none)` 자식(애니메이션 글자·버스트·꽃잎비·인장 스탬프) | **허용 불가** — 연출 애니메이션(글자 확대/버스트 파티클)의 좌표가 캔버스 기준 절대 위치라, fit:contain 전환 시 여백이 생기면 연출 중심축이 틀어질 위험 있음(미검증, 보수적으로 "불가"로 분류) | **WrCanvasScaler 밖**(147행 Column, Stack 형제) — 여기는 일반 텍스트/버튼 콘텐츠이므로 글자·버튼 축소 없이 스크롤로 해결해야 함(사용자 원칙 4번) | 공통 변경 일괄 적용 금지 대상: WrCanvasScaler 자체(연출)는 건드리지 않고, 147행 Column만 별도로 스크롤 가능하게 하는 것이 맞는 방향으로 보임(단, 이번 턴 수정 금지) |
| 3 | `decor_screen.dart` (미리보기) | 277 | **`legacyFitWidth:true`** — 폭 기준 스케일, 의도된 확대 연출(뷰파인더) | **공통 변경 금지 대상** — `legacyFitWidth`는 다른 호출부와 다른 전용 모드이며, 조작 버튼/글자가 함께 축소될 위험이 가장 큰 호출부. 사용자 원칙 2번("조작 버튼이나 글자가 함께 축소되는 호출부에는 일괄 적용 금지")에 정확히 해당 | 해당 없음(이 호출부 자체는 overflow 없음) | **일괄 적용 절대 금지**. STEP5 공통 변경에서 제외해야 함 |
| 4 | `decor_screen.dart` (아이템 카드 시트) | 2039 | 기본(파라미터 없음), `RoomScene(...)` 자식 | 허용 가능 — RoomScene은 배경 연출이라 여백 생겨도 무방할 것으로 추정(미검증) | 해당 없음 | 249행 overflow Column과는 별개 호출부(다른 트리 위치) |
| 5 | `other_room_screen.dart` | 166, 170 | 166: `Positioned.fill(child:WrCanvasScaler(RoomScene))`, 170: `SafeArea(child:WrCanvasScaler(Stack))`(`!_peek`일 때만) | 허용 가능 — 타인 방 보기 화면, 중앙 정렬 레이아웃 | 기존 전용 테스트(`other_room_screen_sheets_overflow_test.dart`)가 하단 시트 3종을 `Flexible+SingleChildScrollView`/`ConstrainedBox+SingleChildScrollView`로 이미 스크롤 책임을 WrCanvasScaler 밖에 두고 있음(기존 수정 패턴과 일치) | 이미 올바른 패턴 적용된 사례로 참고 가능 |
| 6 | `wish_room_intro_screen.dart` | 777 | 기본(파라미터 없음), 콘텐츠는 y=724(bottom:120)까지만 사용 | 허용 가능 — 인트로 연출은 중앙 캐릭터 중심이라 여백에 민감하지 않을 것으로 추정 | 해당 없음(현재 overflow 보고 없음, Ticker 크래시만 과거 수정됨) | — |
| 7 | `link_invite_screen.dart` | 55 | 기본(파라미터 없음), `Stack(...)` 자식 | 허용 가능 — 이미 WrCanvasScaler로 전환 완료된 화면 | **이미 해결됨**: 과거 세션에 `Scaffold(body:Stack)` → `Scaffold(body:WrCanvasScaler(Stack))`로 전환, `tester.getRect()` Rect 비교로 4개 조건 전부 overlap=false 확인 완료(`link_invite_screen_overflow_test.dart`) | **재측정 시 주의**: 이 화면은 `Stack+Positioned` 겹침이라 `RenderFlex overflowed` 예외로 안 잡힘 — 반드시 `tester.getRect()` 비교 방식 사용해야 함. 일반 RenderFlex overflow 측정 방식(exception 캡처)으로는 이 화면의 회귀를 놓칠 수 있음 |
| 8 | `vault_screen.dart` | 346 | `Positioned.fill(child:WrCanvasScaler(RoomScene))` | 허용 가능 — 배경 연출 | 하위 카드 3개(`vault_archive_card`, `vault_claim_overlay`, `vault_pouch_tab`)는 기존 전용 테스트가 **390×844 베이스라인에서도 실패 중**(`docs/phase1_high10_recheck.md` 비고 2) — 반응형/WrCanvasScaler와 무관한 기존 결함이므로 STEP5 범위 아님 | — |
| 9 | `wallpaper_screen.dart` | 359, 635, 826/827 | 359(RepaintBoundary 안), 635, 826/827(frozen 여부 3항 분기) 총 4곳 | 허용 가능 — 배경화면 미리보기/적용 연출, 중앙 정렬 | 기존 `WPWebInstallGuide`(WrCanvasScaler 밖 Column) overflow는 과거 세션에 `SingleChildScrollView`로 이미 해결(`wallpaper_screen_overflow_test.dart`) | 이미 올바른 패턴 적용된 사례 |

## 요약 — STEP5 설계에 반영할 결론

1. **공통 변경 일괄 적용 금지 1건 확정**: `decor_screen.dart:277`
   (`legacyFitWidth:true` 미리보기 뷰파인더)는 WrCanvasScaler를
   FixedAspectCanvas로 바꾸는 공통 작업에서 반드시 제외해야 한다.
2. **WrCanvasScaler 교체만으로 해결 안 되는 overflow 2건 확정**:
   `decor_screen.dart:249`, `wish_light_screen.dart:147` — 둘 다
   WrCanvasScaler 외부의 일반 Column이므로, 공통 변경(WrCanvasScaler
   내부 로직)과는 별개로 "이 Column 자체를 스크롤 가능하게 만드는"
   조치가 필요하다. 이미 `complete_screen`/`other_room_screen`/
   `wallpaper_screen`에서 검증된 패턴(`SingleChildScrollView` 또는
   `Wrap`)을 재사용할 후보지만, **이번 턴에는 수정하지 않는다**(런북
   금지사항 — 공통 변경과 개별 수정을 섞지 않음).
3. **이미 해결된 화면**: `link_invite_screen`(WrCanvasScaler로 전환
   완료), `other_room_screen`/`wallpaper_screen`(WrCanvasScaler 밖
   Column을 스크롤 래핑 완료) — 이 3곳은 STEP5 공통 변경과 무관하게
   현재 패턴을 유지한다.
4. **반응형과 무관한 기존 결함**: `vault_screen`의 하위 카드 3종
   (`vault_archive_card`/`vault_claim_overlay`/`vault_pouch_tab`)은
   390×844 베이스라인에서도 실패 중인 pre-existing 버그 — STEP5
   범위에서 제외.

## 이 문서가 다루지 않은 것 (명시적 미완료)

- 390×844/textScale 1.0 기준 12개 화면 골든 캡처 — **미착수**
  (다음 섹션 "미완료 작업" 참고).
- STEP5 실제 코드 수정(FixedAspectCanvas 신규 작성 또는 wr_canvas.dart
  교체) — **의도적으로 미착수**(기준선 확보가 선행 조건).
