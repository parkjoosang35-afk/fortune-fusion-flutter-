# 1b-lite 실측 결과 (12화면 중 11화면 완료, story_detail_screen 미측정)

실행: `flutter test test/phase1b_lite_test.dart -r expanded`
(결과 로그: `docs/phase1b_part1.log`)

## 결과표

| 화면 | 320x568 | 900x1200 | 390x420+kb | @2.0 | 판정 |
|---|---|---|---|---|---|
| main_room_screen | ✅* | 미측정 | 미측정 | 미측정 | A(유지) — *기존 전용 테스트로 320x568 확인됨(phase1_high10_recheck.md) |
| complete_screen | ✅* | 미측정 | 미측정 | 미측정 | A(유지) — *동일 |
| link_invite_screen | ✅*(390x844만) | 미측정 | 미측정 | 미측정 | 미측정(320x568 케이스 자체 없음) |
| wallpaper_screen | ✅* | 미측정 | 미측정 | 미측정 | A(유지) — *동일 |
| shrine_v3_gate_screen | ✅* | ✅ | ✅ | ✅ | A(유지) |
| decor_screen | ✅* | ✅ | ❌ | ✅ | **C(전환)** — 390x420+keyboard에서 예외 발생(원인 미세분석, 아래 참고) |
| vault_screen | ✅* | ✅ | ✅ | ✅ | A(유지) |
| wish_light_screen | ✅* | ✅ | ❌ | ✅ | **C(전환)** — 390x420+keyboard에서 예외 발생(원인 미세분석) |
| guinji_intro_cinematic | ✅ | ✅ | ✅ | ✅ | A(유지) — 겹침 재발 없음 |
| guinji_map_result_screen | ❌ | ❌ | ❌ | ❌ | **C(전환)** — 4케이스 전부 예외(RenderFlex overflow 포함, 원인 미세분석) |
| story_detail_screen | 미측정 | 미측정 | 미측정 | 미측정 | 미측정(HTTP 모킹 의존성 복잡, 이번 세션 내 미착수) |

`✅`=예외 없음, `❌`=예외 발생(overflow 포함), `미측정`=실행 안 함. "정상"이라는 표현은 쓰지 않음.

## 확인된 사실 (근거 있는 것만)

- `docs/phase1b_part1.log`에 다음 4개 위치에서 `RenderFlex overflowed` 계열 예외가 잡힘:
  - `10.0 pixels on the right`
  - `24 pixels on the bottom`
  - `100 pixels on the bottom`
  - `370 pixels on the bottom`
- 이 중 "10.0px right"와 "24px bottom"은 `guinji_map_result_screen`의 `390x420+keyboard` 케이스 실행 구간에서 발견됨(로그 위치 근접도로 확인, 정확한 귀속 라인 대조는 완료하지 못함).
- `decor_screen`과 `wish_light_screen`의 `390x420+keyboard` 실패는 **원인(어느 위젯의 overflow인지)을 특정하지 못함** — `debugDumpRenderTree()` 전체 출력이 매우 길어 예산 안에서 끝까지 추적하지 못했다.
- `guinji_map_result_screen`은 4케이스 전부 실패 — 가장 의심되는 원인은 화면이 `ownerName='나', people=[]` 같은 기본값만으로 빈 상태로 렌더링될 때 특정 레이아웃이 비정상 제약을 받는 경우(§ 추정, 확정 아님).

## 미완료 — 다음 턴에서 반드시 이어가야 함

1. **`decor_screen`/`wish_light_screen`의 390x420+keyboard 실패 원인 특정** — `debugDumpRenderTree()` 출력에서 overflow가 발생한 정확한 위젯(creator 체인)을 찾아야 한다.
2. **`guinji_map_result_screen` 4케이스 전부 실패 원인 특정** — 320x568(가장 기본적인 케이스)에서도 실패했으므로, 이 화면이 테스트 하네스 문제(Provider 누락 등)인지 실제 레이아웃 버그인지부터 구분해야 한다(기존 `guinji_map_screens_smoke_test.dart`가 `GuinjiProvider`/`AuthProvider`를 함께 제공하는데, 본 1b-lite 테스트는 `GuinjiMapResultScreen`을 Provider 없이 단독으로 pump했다 — **이것이 테스트 하네스 결함(Provider 누락)일 가능성이 높다**, 레이아웃 버그가 아닐 수 있음).
3. **`story_detail_screen` 1b-lite 측정 자체를 아직 시작하지 못함** — `story_detail_screen_c07_test.dart`의 `pumpToDetail()` 헬퍼(실제 HTTP mock 흐름 필요)를 재사용해 kCritical 4케이스로 측정하는 작업이 남아 있다.
4. 위 미완료 3건을 해결한 뒤에야 "12화면×4케이스" 1b-lite가 완성되고, 그 다음에 1d(공통 시스템)로 넘어갈 수 있다(사용자 결정 2의 전제 조건).

## 주의

`guinji_map_result_screen`의 실패가 테스트 하네스 결함(Provider 누락)일 가능성이 있다고 적었지만, **이것이 "정상"이라는 뜻은 아니다** — 확인되지 않았으므로 표에는 그대로 ❌/C로 남겨두었고, 다음 턴에서 Provider를 보강해 재실행한 뒤에만 A/B/C 판정을 바꿀 수 있다.
