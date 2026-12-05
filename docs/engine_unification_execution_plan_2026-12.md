# 사주 엔진 통일 — 실행 계획 보고서 (v2 정정판)

작성일: 2026-12
선행 문서: `docs/engine_unification_report_2026-12.md`(엔진 개수·기능별 매핑 1차), `docs/saju_engine_cross_validation_and_compatibility_design_report.md`(정책 차이 최초 규명)
작성 배경: 사장님 확인 — "엔진이 2개라서 사실 기반 사주 계산이 틀리게 나오는 것 같다. 정통사주 엔진 하나로 통일해서 모든 메뉴(정통사주/귀인지도/궁합지도/오늘의운세/추후 프리미엄 정통사주)의 사주가 정확하게 나오게 하고 싶다." → "하나의 정통사주 엔진으로 계산하고, 필요한 건 붙인다"는 방향에 **진행 승인**.

**[v2 정정 공지]** v1 작성 이후 admin_web/Flutter 코드를 더 깊이 조사한 결과, v1의 핵심 전제 중 두 가지가 틀렸음이 확인되어 이 문서를 전면 재작성한다.
- (틀림) "귀인지도는 69종 콘텐츠를 보여주는 기능이다" → (정정) 69종 UI는 2026-10-05에 이미 완전히 삭제됐고, 귀인지도/궁합지도는 69종과 무관한 **"관계/상성 판별"** 기능이다.
- (틀림) "사주 계산 엔진은 2개(Dart/Python)다" → (정정) 실제로는 **3개**(Dart `ManseryeokCoreEngine`, admin_web TS `saju-manseryeok-engine.ts`, Python `saju_calculator.py`)이며, 앞의 둘은 이미 **100% 알고리즘이 일치함이 검증**되어 있다. 진짜 불일치는 (Dart+TS 그룹) vs Python 사이에서만 발생한다.

---

## 0. 한 줄 결론 (v2 정정 + 0단계 검증 완료로 갱신)

**가능하다. 그리고 0단계 선행 검증 결과, 당초 우려했던 것보다 작업 난이도는 오히려 낮다.**

귀인지도/궁합지도는 "69종 리포트를 보여주는 콘텐츠 기능"이 아니라 "두 사람의 사주를 각각 계산한 뒤 그 관계(상성)를 판별하는 기능"이다. 이 기능은 두 개의 레이어로 나뉜다:

- **레이어 A(사주 계산)** — 생년월일시로 4주(년월일시 간지)+오행+신살을 뽑는 부분. 여기에 엔진이 3개 있고, 이 중 Python만 정책이 다르다. **Python 통일의 대상은 바로 이 레이어뿐이다.**
- **레이어 C(관계 판정/해석)** — 레이어 A의 결과 두 사람 것을 받아 "이 두 사람은 어떤 관계 유형인가/궁합 등급이 어떤가"를 판정하는 부분. **§4-0 검증 결과, 실제 운영 중인 로직(귀인지도 V2·궁합지도 8분야 판정)이 필요로 하는 입력은 "4주 8글자"뿐이며, 이는 Python facts에도 그대로 들어 있다. 따라서 레이어 C 코드는 단 한 줄도 바꿀 필요가 없다** — 레이어 A의 출력 포맷(`GuinjiSajuInput`)만 "어디서 계산됐는지"가 Dart/TS에서 Python으로 바뀔 뿐이다.

또한 귀인지도/궁합지도에는 **"B안 비대칭 신뢰 모델"**이라는 설계 원칙이 전체에 깔려 있다: 로그인한 "본인"의 사주는 클라이언트(Dart)가 계산한 값을 서버가 그대로 신뢰하고, "상대방"(지인/게스트)의 사주만 서버(TS)가 재계산한다. Python으로 완전히 통일하려면 **이 B안 모델을 유지할지 깰지**를 먼저 결정해야 하며, 이 결정에 따라 작업 범위가 달라진다(§3, §4 참고) — 다만 레이어 C가 영향받지 않는다는 것이 확인됐으므로, 어느 경로를 택하든 **"사주 계산이 일어나는 지점(5~7곳)에서 Dart/TS 로직을 Python 호출로 바꿔치기"하는 비교적 국소적인 작업**으로 범위가 좁혀졌다.

---

## 1. 실측 비교 — "사주가 틀리게 나온다"는 사실은 여전히 유효

같은 생년월일시를 Python 엔진(`calculate_saju()`)과 Dart 엔진(`lunar` 패키지, 앱 기본 설정)에 각각 직접 실행해 비교했다.

| 표본 | 입력 | Dart(귀인지도 등, 당일 자시) | Python(정통사주 리뉴얼, 익일 자시) | 결과 |
|---|---|---|---|---|
| 1 | 1990-05-15 14:30 | 경오/신사/경진/계미 | 경오/신사/경진/계미 | 일치 |
| 2 | 1990-05-15 23:30 | 경오/신사/**경진**/정해 | 경오/신사/**신사**/정해 | **일주 불일치** |
| 3 | 1990-05-15 00:30 | 경오/신사/경진/병자 | 경오/신사/경진/병자 | 일치(이 표본은 날짜 경계 영향 없음) |

**발견 1 — 자시 정책 차이로 일주가 바뀜**: 23시~01시(자시) 출생자는 Dart(당일 유지)와 Python(익일 전환) 중 어느 엔진을 쓰느냐에 따라 **일주(日柱, 사주의 "나 자신"에 해당하는 핵심 글자)가 통째로 바뀐다.** 일주가 바뀌면 그 뒤의 십신·신강신약·용신 판정 전체가 달라진다. 영향 범위는 하루 24시간 중 자시 2시간 구간(1/12 ≈ 8.3%) 전체이며, 자시 당일 출생자 전원이 대상이다.

**발견 2 — 진태양시 보정 유무**: Python은 서울 경도(126.98°) 기준 모든 입력에 "-32분" 보정을 적용한다(`policy.true_solar_warnings`로 매 응답에 명시). Dart 엔진에는 이 보정 로직 자체가 없다. 시진 경계(2시간 간격, 하루 12곳) 부근 ±32분 안에 태어난 사람은 이 보정 하나만으로 시주가 바뀔 수 있다.

**[v2 추가] 발견 3 — admin_web TS 포팅본은 Dart와 100% 일치, Python과만 다름**: 귀인지도/궁합지도의 "상대방" 사주를 서버에서 계산하는 `saju-manseryeok-engine.ts`는 Dart `ManseryeokCoreEngine`/`SajuEngine`을 그대로 TypeScript로 이식한 것이며, 파일 자체 주석에 교차검증 이력이 남아 있다:
  - 2026-09, Dart와 TS 양쪽에 1972-02-13 02:00을 직접 실행해 년/월/일/시주 전부 일치 확인.
  - 2026-09, 신살 종류가 레거시 1차 이식본과 달라 "검증 부실"이었음을 자인하고 신살 15종 이상으로 재이식(`SinsalEngine`+`RelationshipsEngine` 이식).
  - 2026-09, 1988-09-17 09:00 케이스를 외부 사이트(unseon.com)와 대조해 3주 전부 일치 확인, 자시 경계 시각 직접 테스트로 패키지 기본 sect=2(야자시도 당일)가 프로젝트 정책과 일치함을 확인.

  즉 **"엔진이 2개라 사주가 다르게 나온다"는 사장님의 우려는 정확히는 "(Dart+TS 그룹) vs Python" 사이에서만 벌어지는 일**이며, Dart와 TS끼리는 이미 서로 어긋나지 않는다. 바꿔 말하면 **귀인지도/궁합지도 내부(소유자 vs 상대방)에서는 사주가 서로 다르게 나올 위험이 없고**, 문제는 **귀인지도/궁합지도 전체 vs 정통사주/오늘의운세(Python) 사이**에서만 발생한다.

→ 사장님이 말씀하신 "사람들에게 사주가 틀리게 나올 수 있다"는 우려는 추측이 아니라, **코드 실행으로 재현되는 사실**이며, 정확한 대립 구도는 "Dart·TS(귀인지도/궁합지도)" vs "Python(정통사주/오늘의운세)"이다.

---

## 2. 왜 지금 이렇게 됐는가 (구조 확인 — v2 전면 재정정)

### 2-1. 메뉴별 실제 구조 (정정)

- **정통사주 리뉴얼(29종 topic 선정)**: Flutter → admin_web(중계 서버) → Python `saju_calculator.py`(`/saju/v3/facts`) 호출. 자시 정책 `traditional`=익일 자시, 진태양시 적용. `topic-engine.ts`가 LLM 없이 순수함수로 29종 중 보여줄 topic을 선정.
- **오늘의 운세**: Flutter `fortune_period_repository.dart` → admin_web `fortune-period/engine-adapter.ts` → Python `/fortune/today/mudang`(AI 무당체 해석) 구조로 **이미 완전히 전환되어 운영 중**. 이번 통일 작업 대상 아님.
- **귀인지도(Guinji)·궁합지도(Gunghap) — [v2: 완전히 다시 파악]**: "69종 콘텐츠를 보여주는 기능"이 **아니다**. 소유자가 지인/파트너를 등록하면 "이 사람과 나는 어떤 관계 유형인가"(귀인지도: 천을귀인/오른팔/인연 등 12라벨 또는 V2 6종 체계, 궁합지도: 분야별 등급+서술)를 보여주는 **"관계 판별" 기능**이다. 그 계산은 두 레이어로 구성된다:
  - 레이어 A(사주 계산): 소유자 본인 = Dart `ManseryeokCoreEngine`(클라이언트, `JeontongReportBuilder.buildProfileAndSajuResultViaPhase1to4()` 경유). 상대방(지인/게스트) = admin_web TS `saju-manseryeok-engine.ts`의 `calculateSaju()`(서버).
  - 레이어 C(관계 판정): 귀인지도는 `guinji-relation-judger.ts`(레거시 V1, 12라벨, 희신/용신 기반 PRD §5.3 점수 산식) 또는 `guinji-v2/judge.ts`(`judgeGuinjiRelationV2`, 현재 실사용). 궁합지도는 `gunghap-compute-helper.ts`의 `computeGunghapResult()`(FACT→등급→서술 3단계: `gunghap-relation-fact.ts` → `gunghap-category-rules.ts` → `gunghap-narrative.ts`).

### 2-2. "69종"의 진짜 정체 (v2 신규 확인)

- "정통사주 69종"이라는 이름의 **UI 자체는 2026-10-05, 커밋 `82243473`으로 완전히 삭제**됐다(화면 5개, `jeontong_design/` 디렉토리 전체, `domain/interpretation/` 디렉토리 전체 삭제). 당시 `app_router.dart`는 관련 라우트를 전부 신규 "정통사주 리뉴얼"(`saju_renewal`) 화면으로 redirect 처리했다.
- 69종 UI 삭제 후에도 **계산 엔진·공유 값 객체 레이어만 보존**됐다: `jeontong_eighty_matrix.dart`(카탈로그 타입, legacy redirect용), `jeontong_eighty_report_builder.dart`(귀인지도가 실사용하는 `buildProfileAndSajuResultViaPhase1to4()` 보유), `manseryeok/` 폴더 전체.
- `jeontong_eighty_report_builder.dart` 자체 주석: "이 파일에 남은 유일한 멤버 `buildProfileAndSajuResultViaPhase1to4`는 **69종과 무관하게** 귀인지도(guinji) 기능이 실사용하는 순수 계산 함수다."
- 결론: **귀인지도는 "69종 중 하나를 보여주는" 것이 아니라, 69종 UI가 쓰던 "사주 계산 함수"를 재활용해서 전혀 다른 기능(관계 판별)을 만든 것**이다. v1에서 "`/saju/v3/categories69`로 귀인지도를 연동한다"고 적었던 계획은 **대상 자체가 잘못 짚인 것**이었다. 귀인지도/궁합지도에 필요한 것은 "69종 콘텐츠 API"가 아니라 "사주 원국(4주+오행+신살) 계산 API"다.
- (참고) Python `category69.py`가 왜 69종을 갖고 있는지는 — 과거(삭제된) jeontong_eighty UI가 한때 이를 참고했을 가능성이 있으나 확인되지 않았고, 현재 Flutter 어디에서도 이 69종 콘텐츠를 직접 쓰는 곳은 없다. **`/saju/v3/categories69`는 이번 통일 작업과 무관한 엔드포인트로 재분류한다.**

### 2-3. "B안 비대칭 신뢰 모델" (v2 신규 확인 — 핵심 설계 변수)

귀인지도/궁합지도의 모든 생성/참여 API에 공통으로 적용되는 원칙으로, 여러 라우트 파일 주석에 "B안"이라는 이름으로 명시돼 있다:

- 로그인한 **"본인"**(지도 소유자/초대자)의 사주 = **클라이언트(Dart `ManseryeokCoreEngine`)가 계산한 값을 서버가 그대로 신뢰**(재계산 안 함). 예: `GuinjiMap.ownerSajuParsed`, 궁합지도 초대의 `saju` 필드.
- **"상대방"**(지인/게스트/파트너, 로그인 당사자가 아닌 사람)의 사주 = **반드시 서버(`saju-manseryeok-engine.ts`의 `calculateSaju()`)가 재계산**(클라이언트가 보낸 값 신뢰 안 함).

`calculateSaju()` 호출처(= 서버가 "상대방" 사주를 재계산하는 지점)는 현재 5곳으로 확인됨:
1. `guinji/maps/[mapId]/members/direct/route.ts` (소유자가 지인을 직접 입력)
2. `guinji/g/[token]/join/route.ts` (게스트 비로그인 참여)
3. `guinji/g/[token]/preview/route.ts` (게스트 미리보기, 내용 상세 미확인)
4. `gunghap/g/[token]/join/route.ts` (게스트 비로그인 참여)
5. `gunghap/direct/route.ts` (로그인 사용자가 상대방을 직접 입력)

**이 B안 모델이 Python 통일의 가장 큰 변수다**: 단순히 "API 하나 추가"로 끝나지 않고, "클라이언트 계산 신뢰"를 계속 쓸지, 아니면 서버가 모든 사주를 Python으로 재계산하도록 구조를 바꿀지 결정해야 한다(§3-2, §4 참고).

### 2-4. "3개 엔진 연결"(궁합지도)의 정확한 의미 (v2 정정)

v1에서 막연히 "궁합지도 엔진 교체"라고 적었던 `gunghap-compute-helper.ts`의 `computeGunghapResult()`는 **사주 계산 엔진이 3개 연결된 것이 아니라**, 이미 계산된 두 사람의 사주(레이어 A 출력)를 입력받아 다음 3단계를 거치는 **해석 파이프라인**이다:
1. `gunghap-relation-fact.ts` — FACT(두 사주를 비교한 객관적 사실 추출)
2. `gunghap-category-rules.ts` — 등급 산정(FACT를 분야별 등급으로 변환)
3. `gunghap-narrative.ts` — 서술 생성(등급을 사람이 읽을 문장으로)

이 파일 자체 주석: "[절대 원칙 — 계산 엔진 자체는 변경하지 않음] 이 파일은 기존 함수들을 '호출하는 순서'만 캡슐화할 뿐." → **이 3단계는 사주 계산이 아니므로, Python 통일의 직접 대상이 아닐 가능성이 높다.** 레이어 A(사주 계산)만 Python으로 바뀌면 이 3단계는 입력값만 바뀔 뿐 로직 변경이 불필요할 수 있다(단, 입력 포맷·희신/용신 등 필요 필드가 Python 출력에도 있는지는 검증 필요 — §4-0 참고).

### 2-5. 과거 실패 사례 — 반드시 피해야 할 함정 (변경 없음)

- 2026-10, Flutter에서 Python API(`/saju/v3/*`)를 직접 호출하려던 `saju_v3_api.dart`가 "admin_web에 대응 라우트가 없어 100% 404 확정"이라는 이유로 **통째로 삭제**된 이력이 있다(커밋 `fd8d11ff`).
- 반면 지금 운영 중인 "정통사주 리뉴얼"/"오늘의 운세"는 **Flutter → admin_web(중계 API) → Python** 구조로 정상 동작한다.
- **교훈: Flutter가 Python을 직접 호출하면 안 된다. 반드시 admin_web에 먼저 중계 API를 만들고 나서 Flutter를 연결해야 한다.**

---

## 3. standing rule과의 관계, 그리고 새로 떠오른 설계 쟁점

### 3-1. standing rule 재확인 (변경 없음)

- 기존 원칙: "정통사주 엔진과 야자시 정책은 절대 변경 금지(`saju_calculator.py`)".
- 이번 작업의 방향: **Python 엔진의 계산 로직(야자시 정책 포함)은 한 글자도 바꾸지 않는다.** 대신 Python 엔진을 "유일한 계산처"로 승격시키고, Dart/TS가 하던 자체 계산을 걷어내 Python 결과를 가져다 쓰도록 바꾼다.
- 즉 이번 계획은 **"금지된 파일을 수정하는 것"이 아니라 "그 파일의 결과를 더 많은 메뉴가 신뢰하도록 연결을 넓히는 것"**이다. standing rule의 문언(Python 파일 수정 금지)과 취지(검증된 계산 로직 보호) 양쪽에 부합한다. 사장님이 이 해석과 진행 방향을 명시적으로 승인함.

### 3-2. [v2 신규] B안 유지 여부 — 가장 중요한 미결 설계 쟁점

Python으로 "사주 계산"을 통일하려면 두 가지 경로가 있다:

**경로 ①: B안을 유지하면서 통일** — "본인" 사주는 여전히 클라이언트가 계산해서 서버에 보내되, 그 계산을 Dart `ManseryeokCoreEngine`이 아니라 **클라이언트가 admin_web 경유로 Python facts를 호출해서 받은 값**으로 바꾼다. "상대방" 사주는 서버가 재계산하되, 그 계산을 TS `saju-manseryeok-engine.ts`가 아니라 **서버가 Python facts를 호출**하도록 바꾼다. → **API 계약(요청/응답 필드)은 거의 그대로 유지**되고, "값을 어디서 가져오느냐"만 Python으로 바뀐다. 변경 범위가 상대적으로 작다.

**경로 ②: B안을 깨고 통일** — "본인/상대방" 구분 없이, 서버가 모든 사주를 Python으로 통일 계산하도록 구조 자체를 바꾼다(클라이언트가 계산한 값은 더 이상 신뢰하지 않음). → 신뢰 모델이 바뀌므로 API 계약, 요청 바디, 테스트 케이스, 악용 방지 로직(현재 "본인 사주는 클라이언트 신뢰"로 트래픽을 줄이던 설계)까지 전부 재검토 필요. 변경 범위가 크다.

**이 문서는 경로 ①(B안 유지 + 값의 출처만 Python으로 교체)을 기본안으로 제안**한다. 이유:
- B안 자체는 "계산 엔진 선택" 문제와 무관한 별개의 신뢰/보안 설계이므로 건드릴 이유가 없다.
- 경로 ①은 기존 API 계약을 거의 보존해 회귀 위험이 작다.
- 단, 경로 ①이 성립하려면 "클라이언트가 Python facts를 호출할 방법"이 필요하다 — 이는 곧 **Flutter(또는 admin_web이 대신)가 레이어 A 계산 시점에 Python facts를 호출하는 새 중계 API**가 필요하다는 뜻이며, §4에서 구체화한다.

**사장님 확인 필요**: 경로 ①(기본안)으로 진행해도 되는지, 아니면 경로 ②(B안 폐기, 서버 항상 재계산)를 원하는지 — 작업 착수 전 확정 필요.

---

## 4. 실행 계획 — 단계별 (v2 재설계)

### 0단계(선행 검증, 완료 — 2026-12): Python facts ↔ 귀인지도/궁합지도 입력 포맷 호환성 확인

**결론: 호환성 매우 높음. 당초 우려(희신/용신/신살까지 다 맞춰야 할 것 같다)보다 훨씬 간단하다.**

실제 코드를 끝까지 추적한 결과, 다음 사실이 확인됐다:

1. **귀인지도 레거시 판정 로직(V1, `guinji-relation-judger.ts`의 `judgeGuinjiRelation()`)은 이미 죽은 코드다.** admin_web 전수 검색 결과, 모든 라우트(`maps/route.ts`, `maps/[mapId]/members/route.ts`, `members/direct/route.ts`, `g/[token]/join·preview·profile/route.ts`, `gunghap/invites·direct·g/[token]/join/route.ts`)는 이 파일에서 **타입(`GuinjiSajuInput`)과 검증 함수(`isValidGuinjiSajuInput`)만** import할 뿐, 실제 관계 판정은 전부 **V2(`guinji-v2/judge.ts`의 `judgeGuinjiRelationV2()`)**를 호출한다. 즉 희신/용신 기반 PRD §5.3 점수 산식(V1)은 현재 **실사용되지 않는다** — "레이어 C가 희신/용신을 꼭 필요로 한다"는 §2-3·§4-0 초안의 우려는 **V1 기준이었고, 실제 운영 중인 V2에는 해당하지 않는다.**

2. **실사용 중인 V2(`guinji-v2/`)가 필요로 하는 사주 입력은 매우 단순하다.** `guinji-v2/adapter.ts`의 `guinjiSajuInputToV2()`는 `GuinjiSajuInput`을 받아 V2의 `PersonInput`(`{name, pillars: {year, month, day, hour}}`, 각 기둥은 "갑자" 같은 한글 2글자 문자열)으로 변환하는데, 이때 **`fiveElementsCount`와 `sinsalIds`는 명시적으로 버려진다**(어댑터 자체 주석: "V2 엔진이 사용하지 않는다 — pillars에서 직접 오행을 재계산한다", 20개 골든 벡터 회귀 테스트로 결과 불변 확인됨). 즉 V2가 실제로 필요로 하는 것은 **"4주(년월일시)의 천간+지지, 8글자뿐"**이다.

3. **궁합지도(Gunghap)의 레이어 C(`gunghap-relation-fact.ts`→`gunghap-category-rules.ts`→`gunghap-narrative.ts`)도 전부 `guinji-v2/saju.ts`의 `PersonInput`/`NormalizedPerson`(동일한 "4주 8글자") 위에서만 동작한다.** 전수 검색 결과 이 3개 파일 어디에도 `yongsin`/`heesin`/`sinsal` 필드를 쓰는 코드가 없다(`gunghap-interpret-service.ts`의 주석도 "gunghap-relation-fact.ts에 sinsal 필드 자체가 없음"이라고 명시). 오행 카운트·십성·지지관계(합충형파해)는 전부 `guinji-v2/constants.ts`·`saju.ts`가 "4주 8글자"만으로 그때그때 재계산한다.

4. **Python `/saju/v3/facts`(`calculate_saju()`)는 이 "4주 8글자"를 당연히 갖고 있다** — `pillars.{year,month,day,hour}.{gan,zhi}` 필드(천간/지지 한자 1글자씩)가 정확히 이 형태다. 한자→한글 변환표(`GAN_KR`/`ZHI_KR`)도 Python과 TS(`guinji-v2/constants.ts`의 `STEMS`/`BRANCHES`) 양쪽이 동일한 10간·12지 체계(갑을병정무기경신임계 / 자축인묘진사오미신유술해)를 쓰므로 변환에 모호함이 없다.

5. **(보너스) `fiveElementsCount`/`sinsalIds`도 스키마 검증(`isValidGuinjiSajuInput`)·DB 저장을 위해 어차피 채워야 하는데, 이것도 Python facts에 전부 있다.** Python 응답의 `five_elements_count`(키: 목/화/토/금/수, TS와 동일한 한글 키)와 `sinsal`(예: `"天乙貴人(천을귀인)"`)을 그대로 쓰면 된다 — `sinsal`은 괄호 앞부분만 잘라내면(`split('(')[0]`, 이미 Dart `sinsal_engine.dart`가 쓰는 변환과 동일) `sinsalIds` 포맷(`天乙貴人`)과 정확히 일치한다. 따라서 **`GuinjiSajuInput` 전체 필드(5개)를 Python facts만으로 빠짐없이 채울 수 있다** — V2가 실제로 쓰든 안 쓰든 스키마 계약을 100% 만족시킬 수 있다는 뜻이다.

6. **gender(성별)는 사주 계산 결과가 아니라 별도 입력값**이다(궁합지도 해석 프롬프트가 참조하는 성별은 사용자가 입력 폼에서 보낸 값이지, 계산 엔진 출력이 아님) — Python `calculate_saju()`도 gender를 입력 파라미터로만 받으므로 기존 흐름과 차이가 없다.

**결론: 0단계 검증 통과. Python facts → `GuinjiSajuInput` 변환 어댑터 하나만 만들면(admin_web TS 함수, Python 계산 자체는 무수정) 귀인지도·궁합지도 양쪽 모두 레이어 A를 Python으로 교체할 수 있다. 레이어 C(V2 관계판정/궁합 8분야 판정) 코드는 단 한 줄도 바꿀 필요가 없다 — 입력이 여전히 `GuinjiSajuInput`/`PersonInput` 포맷으로 들어오기만 하면 되기 때문이다.** (참고: V1 `guinji-relation-judger.ts`는 죽은 코드이지만 삭제 여부는 이번 통일 작업 범위가 아니므로 §7 레거시 정리 단계로 미룬다.)

### 1단계: admin_web에 "Python facts → GuinjiSajuInput 변환 함수" 신설 — **완료** (admin_web 커밋 `05376230`, 브랜치 `fix/security-audit-20261019`)
- 목적: 귀인지도/궁합지도가 "본인/상대방 사주(레이어 A)"를 구할 때 Dart `ManseryeokCoreEngine`/TS `saju-manseryeok-engine.ts`의 자체 계산 대신 Python `calculate_saju()` 결과를 가져다 쓰도록 변환 함수 제공.
- 신설 함수: `src/lib/saju-manseryeok-engine.ts`에 `calculateSajuViaPython(opts: CalculateSajuViaPythonOptions): Promise<GuinjiSajuInput>` 추가(기존 `calculateSaju()`/`guinjiSajuInputFromManseryeok()`는 그대로 유지, **나란히 추가** — 교체는 2단계에서 호출부 5곳과 함께 진행). 내부에서 `getSajuFacts()`(Python `/saju/v3/facts` 호출, 캐시 포함)를 호출한 뒤 다음 매핑으로 `GuinjiSajuInput`을 조립한다:
  - `dayStemHanja` ← `facts.pillars.day.gan`
  - `stems.{year,month,day,hour}` ← `facts.pillars.{y,m,d,h}.gan`
  - `branches.{year,month,day,hour}` ← `facts.pillars.{y,m,d,h}.zhi`
  - `fiveElementsCount` ← `facts.five_elements_count`(키 체계 동일, 변환 불필요)
  - `sinsalIds` ← `facts.sinsal.map(s => s.split('(')[0])`(괄호 앞 한자만 추출 — Dart `sinsal_engine.dart`와 동일한 변환)
- 기존 `src/lib/saju-renewal/saju-engine-client.ts`의 `computeBirthKey()` / `getSajuFacts()`(캐시 포함) / `correctHourForEngineTrueSolarBias()` 함수를 그대로 import해서 재사용했다(새 계산 로직 작성 없음).
- **기존 saju-renewal 경로, Python 엔진 파일, 레이어 C(관계 판정: `guinji-v2/*`, `gunghap-*`) 파일은 건드리지 않았다** — 0단계 검증으로 이 파일들은 `GuinjiSajuInput` 포맷만 그대로 받으면 되는 것이 확인됐으므로 무변경.
- **검증 완료(2026-12)**: `npx tsc --noEmit`(프로젝트 전체) 에러 0건. 샌드박스에 Python 엔진(uvicorn)을 임시로 띄워 `calculateSajuViaPython()`을 실제 실행해 4가지 케이스를 확인했다 — ①정상 케이스(1990-05-15 14:30 양력 남) 결과가 Python `calculate_saju()` 직접 실행 결과와 완전히 일치, `isValidGuinjiSajuInput()` true. ②`timeUnknown=true`(시간 미상) 정상 동작. ③12지신 정각 선택(자시 23:00, 진태양시 보정 교정 경로) — 반환된 시지가 정확히 "子"로 교정 로직이 올바르게 작동함을 확인. ④음력 입력 정상 동작. 테스트용 임시 스크립트·uvicorn 프로세스는 검증 후 정리 완료.

### 2단계: 서버측 "상대방" 계산 경로(B안의 TS 쪽) 교체 — **완료** (admin_web 로컬 커밋 `06467991` + `3a802737`, 브랜치 `fix/security-audit-20261019`)
- `calculateSaju()`(`saju-manseryeok-engine.ts`) 호출처 5곳을 전부 `calculateSajuViaPython()` 호출로 교체 완료:
  1. `guinji/maps/[mapId]/members/direct/route.ts`
  2. `guinji/g/[token]/join/route.ts`
  3. `guinji/g/[token]/preview/route.ts`
  4. `gunghap/g/[token]/join/route.ts`
  5. `gunghap/direct/route.ts`
- **반환 타입 확장**: 교체 작업 중 4개 호출처가 `GuinjiSajuInput` 외에 `dayMaster.{kr,element}`/`timeUnknown`도 응답 JSON에 노출하고 있음을 발견 → `calculateSajuViaPython()` 반환 타입을 `SajuViaPythonResult`(`{guinjiSajuInput, dayMaster:{kr,element}, timeUnknown}`)로 확장. `dayMaster`는 Python facts의 `day_master.{kr,element}`에서 가져옴(fallback: `GAN_KR[dGan]`), `timeUnknown`은 입력값 그대로 전달.
- **트랜잭션 재구성**: `members/direct/route.ts`는 유일하게 전체 로직(조회+계산+판정+DB쓰기)을 하나의 `prisma.$transaction()` 안에 두고 있어, Python HTTP 호출(최대 15초)이 Prisma 기본 트랜잭션 타임아웃(약 5초)을 초과할 위험 식별 → 계산을 트랜잭션 밖으로 이동(다른 4개 라우트가 이미 쓰던 패턴과 동일하게 통일), DB 쓰기(idempotent 중복체크+생성)만 트랜잭션 안에 유지.
- 레이어 C(관계 판정) 호출부는 전혀 수정하지 않음(4주 8글자 입력 포맷 불변, 0단계 검증대로).
- **검증 완료(2026-12)**: `NODE_OPTIONS="--max-old-space-size=4096" npx tsc --noEmit` 전체 통과(에러 0건). 샌드박스에 Python 엔진(uvicorn)+admin_web dev 서버를 띄워 QA 테스트 계정으로 5개 엔드포인트 전부 curl 엔드투엔드 테스트 성공:
  - `members/direct`: 오행분포 `{목:0,화:2,토:2,금:3,수:1}`(1990-05-15 14:30) Python 직접 실행과 일치, V2 판정(`SANG_GEUK`/70점) 정상.
  - `preview`: `dayMasterKr:"계"`/`dayMasterElement:"수"`(1995-08-20 09:00 여) 정상.
  - `guinji join`: `dayMasterKr:"무"`/`dayMasterElement:"토"`(1998-03-12 10:20 여) 정상.
  - `gunghap join`: member 필드 dayMaster가 Python 계산값과 일치, 8개 분야 등급 정상 산출.
  - `gunghap direct`: 상대(1992-07-07 05:15 여) day_master `갑/목`, 오행 `{목:2,화:3,토:0,금:2,수:1}`을 Python 엔진에 직접 질의해 응답값과 완전히 일치함을 재확인.
- admin_web 로컬 커밋만 완료(push/배포는 standing rule에 따라 수행하지 않음).

### 3단계: 클라이언트측 "본인" 계산 경로(B안의 Dart 쪽) 교체 — **완료** (Flutter, 로컬 커밋 `bd65dc2a`/`d9371e19`/`5997f6d1`/`3462c15c`/`7b30defb`)
- 사장님 최종 확정 지시("정통사주에 쓰는 통일 엔진은 귀인지도 전체에, 사주 계산이 필요한 모든 곳에, 앞으로 신설되는 사주 계산 기능에도 전부 적용") — **"공용 단일 진입점" 아키텍처로 설계·구현 완료.**
- 설계 원칙: Python에서는 **"4주 간지(진태양시 보정 반영) + 대운 9개(절기 보정 반영)"만** 가져오고, 나머지(오행/지장간/십신/십이운성/합충형파해/신살/신강신약/용신/세운/월운)는 기존 검증된 Dart 순수 함수 엔진을 "입력을 Python이 준 Pillar 4개로 바꿔서" 그대로 재사용 — "엔진 재구현"이 아니라 "입력 공급처만 교체"(standing rule대로 Python `saju_calculator.py`/`saju_facts.py` 자체는 완전히 무수정).
- 공용 게이트웨이 신설: `JeontongPythonEngineGateway`/`DefaultJeontongPythonEngineGateway`(admin_web `POST /api/public/saju-renewal/engine/pillars` 호출, `fetchFromProfile()`/`fetchFromInput()` 2종) — `DoorEngineGateway` 패턴을 그대로 복제해 테스트에서 Fake 주입이 가능하도록 설계.
- 교체 완료 지점(8곳 + 신규 전역 공용화):
  1. `door_engine_gateway.dart`(오늘의 운세) — await 적용 + 테스트 복구 (Task 8)
  2. `guinji_provider.dart` 3곳 — await 적용 (Task 9, 커밋 `bd65dc2a`)
  3. `gunghap_provider.dart` 2곳 — await 적용 (Task 10, 커밋 `bd65dc2a`)
  4. `shrine_v3_rec_screen.dart` — 동기→비동기 전환 (Task 11, 커밋 `d9371e19`)
  5. `saju_visual_adapter.dart`에 `buildViaPythonEngine()` 비동기 헬퍼 신설 (Task 12-1, 커밋 `d9371e19`)
  6. `saju_renewal_provider.dart`의 `visualProfileFor()`/`_computeVisualProfile()` 비동기 전환 + pending Future 캐싱(동시 진입 시 중복 네트워크 호출 방지) (Task 12a, 커밋 `5997f6d1`)
  7. 정통사주 리뉴얼 4개 화면(`calculating_screen.dart`/`analysis_complete_screen.dart`/`story_preview_screen.dart`/`story_detail_screen.dart`) `initState()` 비동기 전환 (Task 12b, 커밋 `5997f6d1`)
  8. 실시간 입력 미리보기 3개 화면 — `birth_info_minimal_screen.dart`(마이페이지, Task 12d 1/3, 커밋 `3462c15c`), `birth_input_screen.dart`(정통사주 리뉴얼 생년월일 입력, Task 12d 2/3)와 `saju_input_screen.dart`(기간별 운세 사주정보 입력, Task 12d 3/3)는 **토큰 기반 경쟁 상태 방지 패턴** 신규 도입(입력값이 빠르게 연속으로 바뀌어도 느린 응답이 빠른 응답을 덮어쓰지 않도록 매 호출마다 토큰 발급·불일치 시 응답 폐기) — 둘 다 Task 12d, 커밋 `7b30defb`.
- **검증 완료**: 각 단계마다 `flutter analyze`(전부 No issues found) → `flutter build web --release` → preview 재기동 → 관련 회귀 테스트(총 50여 건, `saju_renewal_visual_profile_cache_test.dart` 8/8 포함 — 동일 출생정보 동시 진입 시 네트워크 1회만 호출되는 것까지 검증) 전부 통과를 거쳐 커밋.
- (참고) "상대방" 계산(2단계, 서버측)은 B안 비대칭 신뢰 모델의 "서버가 재계산" 경로였고, 이번 3단계는 "본인" 계산(클라이언트가 계산해 서버가 신뢰하는 값) 경로였다 — 이로써 B안의 양쪽 경로(본인=클라이언트/상대방=서버) 모두 Python 통일 완료.

### 4단계: 항목별 계산값 1:1 정밀 대조 (전환 전 필수 검증)
- 자시 구간(하루 1/12)과 시진 경계 ±32분 구간을 중심으로 Python 전환 전/후 레이어 A 출력값을 폭넓게(수백~수천 건) 대조.
- 레이어 C(관계 판정) 결과가 입력 변경 후에도 동일한 포맷/범위로 나오는지 회귀 테스트.

### 5단계: 전환 순서 — 리스크 낮은 것부터
0. ~~오늘의 운세~~ — 이미 전환 완료, 작업 대상 아님.
0. ~~정통사주 리뉴얼~~ — 이미 Python 기준, 작업 대상 아님.
1. 귀인지도 "상대방" 계산(2단계, 서버측 — 영향 범위가 서버 코드로 한정되어 리스크 작음)
2. 궁합지도 "상대방" 계산(2단계, 서버측)
3. (결정 후) 귀인지도/궁합지도 "본인" 계산(3단계, 클라이언트측 — Dart 코드 변경 포함, 영향 범위 큼)

각 단계마다: 코드 교체 → `flutter analyze` → 빌드/프리뷰 → 표본 회귀 테스트(교체 전/후 결과 비교) → 커밋.

### 6단계: 오프라인 보관함(캐싱) — 선택 사항, 전환 이후 착수
- 사장님 확인: "새 계산은 인터넷 필요, 이전에 본 결과만 보관함에서 재조회 가능"하는 형태로 합의됨.
- 구현 지점: `JeontongHistoryStore`(현재는 제목/부제만 메모리 저장, 영속화 없음)를 확장하거나 신규 로컬 저장소(Hive) 도입.

### 7단계: 레거시 정리
- 전환이 끝난 경로의 Dart/TS 자체 계산 코드는 폐기하거나 오프라인 캐시 전용 폴백으로만 남긴다.
- "정통사주"라는 이름이 여러 레이어에 혼재되어 쓰이던 혼선 해소 — 문서/화면 문구 정리.

---

## 5. 다음 승인이 필요한 지점

- ~~§4-0단계(Python facts ↔ 귀인지도/궁합지도 입력 포맷 호환성 검증)~~ — **완료(2026-12). 호환성 확인됨, 레이어 C 무변경 가능.**
- ~~§3-2의 B안 유지(경로 ①, 기본안) vs B안 폐기(경로 ②)~~ — **경로① 확정(2026-12, "진행" 지시).** B안 비대칭 신뢰 모델은 그대로 유지하고, "상대방" 계산의 값 출처만 TS 자체계산 → Python으로 교체한다.
- ~~1단계(admin_web 중계 함수 신설)~~ — **완료(2026-12).** `calculateSajuViaPython()` 신설·검증·admin_web 로컬 커밋(`05376230`) 완료. 다음은 2단계(호출처 5곳 교체) 승인 대기.
- ~~2단계(서버측 상대방 계산 5곳 교체)~~ — **완료(2026-12).** 5개 엔드포인트 전부 코드 교체·타입체크·엔드투엔드 테스트 성공, admin_web 로컬 커밋(`06467991`+`3a802737`) 완료.
- ~~3단계(클라이언트 "본인" 계산 교체)~~ — **완료(2026-12, 사장님 최종 확정 지시 "진행"에 따라 착수·완료).** 공용 게이트웨이(`JeontongPythonEngineGateway`) 신설 + 8개 지점(귀인지도/궁합지도/오늘의운세/정통사주 리뉴얼 4화면/실시간 미리보기 3화면) 전부 교체, 매 단계 analyze/build/회귀테스트 통과 후 커밋 완료. B안 비대칭 모델의 "본인"·"상대방" 양쪽 경로 모두 Python 통일 완료.
- **[다음 승인 필요]** 4단계(항목별 계산값 1:1 정밀 대조, 전환 전/후 레이어 A 출력값을 자시 구간·시진 경계 중심으로 수백~수천 건 비교) 착수 여부 — 착수 시점과 표본 규모를 별도로 보고하고 승인받는다.
- 4단계 정밀 대조에서 상당한 규모의 차이가 추가로 발견될 경우, 전환 범위나 순서를 재조정할 수 있음 — 그 시점에 다시 보고.

---

## 6. 요약 (v2)

| 항목 | 상태 |
|---|---|
| 엔진이 2개라 사주가 다르게 나오는 문제 | **실측으로 확인됨** — 단, 정확히는 **엔진 3개**(Dart/TS/Python) 중 **Dart·TS는 이미 100% 일치**, Python만 정책이 다름 |
| 하나로 통일 가능 여부 | **가능, 또한 0단계 검증 완료로 난이도가 당초 예상보다 낮음 확인됨** — 레이어 C(관계판정/궁합판정)는 "4주 8글자"만 있으면 되므로 Python facts로 전부 채울 수 있고, 레이어 C 코드는 무변경 |
| 오늘의 운세 / 정통사주 리뉴얼 | 이미 Python 기준 — 작업 대상 아님 |
| 귀인지도/궁합지도의 정체 | **69종 콘텐츠 기능이 아니라 "관계/상성 판별" 기능** — 69종 UI는 2026-10-05 이미 삭제됨 |
| 남은 전환 대상 | 귀인지도·궁합지도의 **레이어 A(사주 계산)만** — 레이어 C(관계 판정 로직, 귀인지도 V2·궁합 8분야 판정)는 **검증 완료: 코드 변경 전혀 불필요** |
| 핵심 설계 쟁점(신규) | B안 비대칭 신뢰 모델(본인=클라이언트 신뢰/상대방=서버 재계산) 유지 여부 — **경로①(유지) 확정됨(2026-12)**, 3단계 완료로 양쪽 경로 모두 Python 통일 |
| standing rule 충돌 여부 | Python 파일 수정 없음 — 연결만 추가하는 구조로 충돌 회피 |
| 남은 작업 | ~~0단계 포맷 호환성 검증~~(완료) → ~~1단계 중계 함수 신설~~(완료, admin_web 커밋 `05376230`) → ~~2단계 서버측(상대방) 교체~~(완료, admin_web 커밋 `06467991`+`3a802737`) → ~~3단계 클라이언트측(본인) 교체~~(완료, Flutter 커밋 `bd65dc2a`/`d9371e19`/`5997f6d1`/`3462c15c`/`7b30defb`) → (승인 대기) 4단계 정밀 대조 → (선택)오프라인 보관함 → 레거시 정리 |
| 과거 실패 교훈 | Flutter→Python 직접 연결 금지, 반드시 admin_web 경유 |
| 사장님 최종 확정 지시(2026-12) | "통합 사주엔진계산이 귀인지도 전체에, 사주 계산이 필요한 모든 곳에, 앞으로 신설되는 사주 계산 기능에도 전부 적용돼야 한다" — **"공용 단일 진입점" 아키텍처로 설계·구현 완료(3단계).** `JeontongPythonEngineGateway` 공용 게이트웨이를 신설해 귀인지도/궁합지도/오늘의운세/정통사주 리뉴얼/실시간 미리보기 등 사주 계산이 필요한 8개 지점 전부가 이를 경유하도록 통일했으며, 향후 신설될 사주 계산 기능도 이 게이트웨이를 재사용하면 된다. |
