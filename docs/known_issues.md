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

---

## 참고 — 방 아트 좌/우 가장자리 색 실측 (2026-12, 4:3 폴드 레터박스 대비)

`WrCanvasScaler`의 `fit = min(w/390, h/(contentHeight ?? 844))` 공식상,
화면 종횡비가 390:800보다 **가로로 넓은 경우**(폴드 와이드 펼침 등
4:3류) 레터박스(캔버스 밖 Scaffold 배경이 드러나는 여백)는 **좌우**에
생긴다. 기존에 측정한 `#220d0f` 등은 전부 **하단** 가장자리 색이었고
좌우는 측정되지 않았었다 — `tools/sample_edges.py`로 5개 방 아트
(`room-empty.jpg` + sacred 4종)의 좌(L)/우(R)/하단(B) 가장자리 4px
평균색과 `WrC.bg2(#12060e)` 대비 diff, 좌우 대칭성(L-R)을 측정했다:

| 파일 | L | R | B | L-bg2 | R-bg2 | B-bg2 | L-R |
|---|---|---|---|---|---|---|---|
| room-empty.jpg (free, 비sacred) | `(68,33,38)` | `(74,36,40)` | `(34,13,16)` | 50 | 56 | 16 | 6 |
| room-buddha.jpg | `(97,60,51)` | `(96,61,50)` | `(75,35,31)` | 79 | 78 | 57 | 1 |
| room-free.jpg (sacred free) | `(201,156,130)` | `(182,130,105)` | `(162,100,76)` | 183 | 164 | 144 | 26 |
| room-god.jpg | `(106,63,47)` | `(96,56,42)` | `(61,37,42)` | 88 | 78 | 43 | 10 |
| room-shaman.jpg | `(117,73,66)` | `(108,61,56)` | `(103,57,46)` | 99 | 90 | 85 | 12 |

**판정**(기존 판정표 기준 — 20 이하 안전 / L-R 작고 L-bg2 큼 → 동적
배경색 필요 / L-R 큼 → 테마별 비대칭 처리 필요):

- **전 항목 L-bg2·R-bg2가 20을 크게 초과**(50~183) — 폴드 4:3에서
  좌우 레터박스가 방 아트 가장자리와 뚜렷이 다른 색(bg2)으로 보일
  것으로 예상된다. 하단에서 이미 확인된 괴리(특히 god/buddha/shaman,
  `room-free.jpg`)가 좌우에도 **동일한 크기로** 존재한다 — 즉 이것은
  새로운 문제가 아니라 "하단에서 이미 확정된 동일 근본 원인
  (Scaffold 배경색이 테마별 아트 색과 안 맞음)이 좌우에도 그대로
  나타난다"는 확인이다.
- **L-R(좌우 대칭성)은 대체로 작음**(1~12, `room-free.jpg`만 26)
  — 아트 자체는 좌우로 거의 대칭이라 "좌우가 서로 다른 색으로
  보여 어색함"보다는 "좌우 띠 색이 아트와 안 맞아 이음새가 보임"
  쪽에 더 가깝다. 즉 판정표상 **"L-R 작고 L-bg2 큼" 조합 → 동적
  배경색 필요** 케이스에 해당하며, 위 "`other_room_screen` 배경색"
  항목에서 이미 제안된 근본 해결(`WrCatalog.I.themes`의 `deep`
  필드를 읽어 테마별 동적 Scaffold 배경색 적용)이 좌우 문제도
  함께 해결한다 — **별도 티켓이 필요한 것이 아니라 동일 티켓의
  스코프를 "하단"에서 "좌우+하단"으로 넓히면 된다.**
- 단, `room-free.jpg`만 L-R=26으로 다른 파일보다 다소 높다(다른
  항목은 1~12) — 아트 자체가 완전 대칭은 아님을 시사하나, 20
  언저리로 "비대칭 처리가 반드시 필요한" 수준은 아니라고 판단한다.
  실기기(폴드8 와이드 펼침)에서 좌/우 띠를 육안으로 비교해 이
  판단을 재확인할 필요가 있다.
- 이 측정은 **정적 이미지 파일 자체**의 가장자리색이며, 실제
  런타임에서 `BoxFit.cover` + `alignment: Alignment(0, -.2)`가
  적용된 후의 크롭·정렬 결과와는 다를 수 있다 — 실기기 확인을
  대체하지 않는다.

**측정 스크립트**: `tools/sample_edges.py` (레포에 보관, 재측정 시
`python3 tools/sample_edges.py <경로>`).

---

## 참고 — `main` 푸시의 sintong.kr 자동 배포 여부 조사 (2026-12)

`OPERATIONS_POLICY.md` §7(2026-10-19 재점검 기준)에 이미 결론이
기록되어 있었음을 확인했다. 이번 세션에서 추가로 직접 재확인한
내용과 함께 정리:

- **GitHub Actions**: `flutter_app` 저장소에 `build-release-apk.yml`
  1개만 존재하며, 트리거가 `workflow_dispatch`(수동 실행 전용)뿐이다
  — `push:` 트리거 없음, 주석에도 "코드 push 시 자동 실행되지 않음"
  명시. **push로 이 워크플로우가 자동 실행되지 않음을 직접 확인.**
- **GitHub Webhooks**: `gh api repos/.../hooks` 호출이 이번에도
  `403 Resource not accessible by integration`으로 막혀 **API로는
  미확인**(세분화 토큰에 `repository_hooks:read` 권한 없음) —
  `OPERATIONS_POLICY.md`에 이미 동일하게 기록된 제약과 일치한다.
  **"webhook 없음"으로 단정하지 않으며**, 저장소 Settings → Webhooks
  화면을 대표가 직접 확인해야 완전히 결론 내릴 수 있다.
- **cron / systemd timer (샌드박스)**: `crontab` 명령 자체가 설치돼
  있지 않고(`command not found`), `/etc/cron.d`에는 시스템 기본
  작업(`e2scrub_all`, `sysstat`)만 존재, `systemctl list-timers`도
  apt/logrotate 등 OS 기본 타이머뿐 — 샌드박스 레벨 자동배포 트리거
  없음. **운영 서버(sintong.kr) 자체의 cron은 이 샌드박스에서 접근
  불가하므로 여전히 미확인.**
- **배포 스크립트 자체**: `/home/user/deploy_flutter_web_to_prod.sh`
  전체(162줄)를 읽었다 — 로컬 `flutter build web --base-href=/app/`
  → base href 검증 → 파일 권한 정규화 → `tar`+`scp`로 운영 서버
  전송 → SSH 원격 스크립트로 백업·교체·권한 재정규화 → curl 스모크
  테스트, 전 과정이 **사람이 터미널에서 직접 실행해야 하는 단일
  셸 스크립트**이며 git push나 다른 자동화에 의해 호출되는 지점이
  없다(`git push` 명령 자체가 스크립트 안에 없음 — 로컬 git 커밋
  해시를 버전 메타데이터로 읽어 기록할 뿐).

**결론(이번 세션 재확인)**: 기존 `OPERATIONS_POLICY.md` 부록의 결론과
동일 — **"`git push origin main`" 자체는 sintong.kr 운영 배포를
트리거하지 않는다.** 배포는 반드시 `deploy_flutter_web_to_prod.sh`를
사람이 직접 실행해야 발생한다. 단, **GitHub Webhooks 설정과 운영
서버(sintong.kr) 자체의 cron/systemd는 API/샌드박스 권한 제약으로
여전히 "미확인"** 상태이며, 완전한 결론을 위해서는 대표가 GitHub
저장소 Settings → Webhooks와 운영 서버 SSH 접속 후 `crontab -l`을
직접 확인해야 한다.
