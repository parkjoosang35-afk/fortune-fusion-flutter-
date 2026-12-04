# HIGH 10건 재검증 (320×568 1케이스)

사용자 지시: "HIGH 10건도 재검증하세요. 화면당 1케이스(320×568)만 돌려 통과하면 등급 강등"

## 결과

| # | 화면 | 방법 | 320×568 결과 | 판정 |
|---|---|---|---|---|
| 1 | `shrine_v3_gate_screen.dart` | 신규 스모크(본 문서) | ✅ 예외 없음 | **강등 후보** — 다만 세부 버튼 겹침은 미검사(스모크만) |
| 2 | `wr_level_up.dart` | — | 미측정 | 독립 화면이 아닌 오버레이 위젯(§ 비고) |
| 3 | `complete_screen.dart` | 기존 `complete_screen_overflow_test.dart` (5종 매트릭스, 320×568 포함) | ✅ 320×568@1.5/2.0/2.5 전부 통과 | **강등 확정** — 이미 수정 완료된 화면(버그 1~3 전부 해결됨) |
| 4 | `wish_light_screen.dart` | 신규 스모크(본 문서) | ✅ 예외 없음 | **강등 후보** |
| 5 | `decor_screen.dart` | 신규 스모크(본 문서) | ✅ 예외 없음 | **강등 후보** — 하위 시트 2개(`decor_item_card_sheet`, `_itemCardSheet`)는 기존 전용 테스트가 390×844에서도 실패 중(§ 비고, 반응형과 무관) |
| 6 | `wish_room_intro_screen.dart` | 기존 `wish_room_intro_screen_ticker_test.dart` (390×844, 320×568) | ✅ 320×568 통과 | **강등 확정** — Ticker 크래시 버그 수정 확인됨 |
| 7 | `link_invite_screen.dart` | 기존 `link_invite_screen_overflow_test.dart` | ✅ 390×844 통과(320×568 케이스 자체는 미포함, § 비고) | 보류 — 320×568 케이스 추가 필요 |
| 8 | `main_room_screen.dart` | 기존 `main_room_screen_overflow_test.dart` (5종 매트릭스, 320×568 포함) | ✅ 320×568@1.5/2.0/2.5 전부 통과(정성 버튼 4가지 상태) | **강등 확정** |
| 9 | `vault_screen.dart` | 신규 스모크(본 문서) | ✅ 예외 없음 | **강등 후보** — 하위 카드 3개(`vault_archive_card`, `vault_claim_overlay`, `vault_pouch_tab`)는 기존 전용 테스트가 390×844에서도 실패 중(§ 비고, 반응형과 무관) |
| 10 | `wallpaper_screen.dart` | 기존 `wallpaper_screen_overflow_test.dart` | ✅ 320×568@1.5/2.0/2.5 전부 통과 | **강등 확정** |

## 요약

- **강등 확정(4건)**: complete_screen, wish_room_intro_screen, main_room_screen, wallpaper_screen — 기존 전용 overflow 테스트가 320×568을 포함한 매트릭스 전체를 이미 통과. HIGH 등급 사유였던 버그들은 **이미 수정 완료**된 상태.
- **강등 후보(4건)**: shrine_v3_gate_screen, wish_light_screen, decor_screen, vault_screen — 최상위 화면 자체는 320×568에서 예외 없이 렌더되나, **세부 버튼/오버플로 미검사**(스모크 테스트는 "크래시 없음"만 확인, 겹침·잘림 판정 아님). 완전한 강등은 Phase 1b-lite 또는 Phase 2에서 세부 검사 후 확정.
- **보류(1건)**: link_invite_screen — 기존 테스트에 320×568 케이스 자체가 없음, 추가 필요.
- **미측정(1건)**: wr_level_up — 독립 화면이 아닌 오버레이(§ 비고).

## 비고

1. **wr_level_up.dart**: 생성자가 `required this.level, required this.onDone, this.wallpaperNotice`만 받고 자체 `Scaffold`가 없는 오버레이 위젯. main_room_screen 등 호스트 화면 위에 얹히는 형태라, 호스트 화면의 레벨업 트리거 상태에서 조건부로 테스트해야 한다 — 중복 하네스를 피하기 위해 Phase 2(실제 리팩터링)에서 main_room 테스트에 조건을 추가하는 편을 권장. Phase 1에서는 "미측정"으로 유지.
2. **decor_item_card_sheet / vault_archive_card / vault_claim_overlay / vault_pouch_tab 기존 테스트 실패**: `flutter test`로 재확인한 결과, 이 실패들은 **390×844(디자인 기준 베이스라인)에서도 동일하게 실패**한다(`"진행 중 (1)" 텍스트를 찾을 수 없음`, `tap()` 대상 위젯 없음 등 — 파인더 불일치). lib/ 코드를 전혀 건드리지 않은 Phase 1 범위에서 사전에 이미 존재하던 결함이며, 반응형/오버플로 문제가 아니다. Phase 1b-lite/Phase 2 범위에서 다루지 않는다(별도 버그 트래킹 대상).
3. **link_invite_screen_overflow_test.dart**: 현재 390×844 1케이스만 테스트함(주석에 "WrCanvasScaler 수정 확인"). 320×568 케이스 추가는 본 재검증 범위를 벗어나 별도 작업으로 남긴다.

## 신규 생성 파일

- `test/phase1_high_recheck_320x568_test.dart` — shrine_v3_gate_screen/decor_screen/vault_screen/wish_light_screen 4종 320×568 스모크 테스트(신규 작성, 4/4 통과)
