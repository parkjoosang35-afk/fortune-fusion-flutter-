# 귀인지도/궁합지도 점수 표시 보정 — 계약 및 근거 문서

- 작성일: 2026-11-14
- 대표 요청: "사주엔진의 사실을 기반으로 점수가 나오는 건 맞지만, 점수가 너무
  낮게 나오면 소비자가 싫어할 수 있다. 점수 하한선/상한선을 만들어서 그
  사이에서 나오게 해달라. 귀인지도·궁합지도 둘 다 적용, 등급 컷오프도 같이."
- 대표 확정값: 표시 구간 **60~98**, 적용 범위 **귀인지도 + 궁합지도**, 등급
  컷오프 재설계 포함.

## 1. 절대 원칙 — 엔진 자체는 수정하지 않음

- `src/lib/guinji-v2/relation.ts`(S1~S6 파이프라인, 20건 골든 벡터로 검증된
  핵심 엔진)는 이번 작업으로 **1바이트도 수정하지 않았다**(`git diff` 확인,
  골든 테스트 `scripts/verify-guinji-v2-golden.ts` 20/20 PASS 유지).
- 원본 raw 점수(0~100)는 `ruleTrace.S6_점수.score`에 그대로 보존된다 —
  표시 보정은 "사용자에게 보여주는 chemistryScore/grade/gradeCode"만
  재매핑하는 별도 레이어(`score-presentation.ts`)로 분리했다.
- `relationType`(관계유형 6종) 판정은 raw 점수 기준(`decideType()`)을 그대로
  따른다 — 표시 보정이 관계유형 판정 결과를 바꾸지 않는다.

## 2. 귀인지도 — 선형 변환

```
displayScore = 60 + (rawScore / 100) * (98 - 60)
```

- `src/lib/guinji-v2/score-presentation.ts`에 `toDisplayScore()`로 구현.
- `judge.ts`(5개 API 라우트의 단일 진입점)와 `gunghap-relation-fact.ts`
  (궁합지도가 귀인지도 엔진을 재사용하는 지점) 2곳에만 적용
  (`presentGuinjiResult()`).
- 신규 등급 컷오프(표시 점수 60~98 기준, `DISPLAY_GRADES`):
  최상 85 / 상 78 / 중상 74 / 중 70 / 중하 0.

### 근거 — 몬테카를로 실측(무작위 사주 4만 쌍)

| | raw(기존) | display(신규) |
|---|---|---|
| min | 0 | 60.0 |
| median | 47 | 77.9 |
| max | 89 | 93.8 |

구 컷오프(85/70/55/40/0, raw 기준) 적용 시 등급 분포: 중하 42.4% · 중 34.2%
· 중상 18.6% · 상 4.4% · 최상 0.3% — "중하"가 과반에 가까운 구조적 문제가
있었음.

신 컷오프(85/78/74/70/0, display 기준) 적용 시(N=20000 재시뮬레이션):
최상 8.3% · 상 41.1% · 중상 28.3% · 중 14.7% · 중하 7.7% — 고르게 분산됨.

골든 벡터 20건(C01~C20) 실측 예시: raw 14→display 65(중하), raw 52→display
80(상), raw 67→display 86(최상). 순서(상대 비교)는 그대로 유지된다.

## 3. 궁합지도 — 분야별 실측 백분위수 컷오프 (선형 변환 아님)

**중요 발견**: 궁합지도 8개 분야(연애/결혼/속궁합/성격/재물/사업/친구/가족)는
서로 다른 가중치 공식을 쓰기 때문에, 분야마다 "이론적으로 나올 수 있는 점수
범위" 자체가 다르다(예: 성격은 최대 raw ~70점, 속궁합은 최대 raw ~100점).
귀인지도와 동일한 단일 선형 변환을 적용하면 일부 분야가 영원히 "최상" 등급을
받을 수 없는 구조적 불공정이 생긴다.

**해결**: `categoryScore` 자체(공식, SCORERS)는 전혀 바꾸지 않고(원본 FACT
기반 계산 그대로, 화면에도 여전히 비노출), **분야별로 독립된 등급 컷오프**를
실측 분포(무작위 사주 4만 쌍 몬테카를로, `CategoryEvidence` 기준 p20/p45/p70
/p92 백분위수)로 새로 설정했다. `src/lib/gunghap/gunghap-category-rules.ts`의
`CATEGORY_GRADE_CUTOFFS` 참고.

검증(N=20000 재시뮬레이션) 결과, 8개 분야 모두 다음 범위로 고르게 분산:
최상 8~12% · 상 20~29% · 중상 23~31% · 중 13~30% · 중하 15~19%.

궁합지도 응답의 `chemistryScore`(귀인지도 엔진 재사용값, `fact.base.chemistryScore`)
는 2절의 귀인지도 선형 변환이 동일하게 적용된다(60~98 구간).

## 4. 적용 지점 (ADD-only가 아니라 MODIFY — 영향 범위 명시)

| 파일 | 변경 내용 |
|---|---|
| `src/lib/guinji-v2/score-presentation.ts` | 신규 파일 — 변환 함수 전체 |
| `src/lib/guinji-v2/judge.ts` | `computeRelation()` 결과에 `presentGuinjiResult()` 적용 |
| `src/lib/gunghap/gunghap-relation-fact.ts` | 동일하게 `presentGuinjiResult()` 적용(궁합지도가 귀인지도 재사용하는 지점) |
| `src/lib/gunghap/gunghap-category-rules.ts` | `gradeOf()` → 분야별 `CATEGORY_GRADE_CUTOFFS` 사용으로 교체, `GRADES` import 제거 |
| `src/lib/guinji-v2/relation.ts` | **변경 없음**(diff 0) |

이 변경으로 영향받는 5개 귀인지도 API 라우트(members/route.ts,
members/direct/route.ts, g/[token]/join/route.ts, g/[token]/preview/route.ts,
maps/me/route.ts)와 궁합지도 API 라우트 전체(direct, g/[token]/join,
results/[resultId], results/[resultId]/unlock, my-results)는 코드 수정 없이
자동으로 새 표시 점수/등급을 받는다 — 전부 `judgeGuinjiRelationV2()` 또는
`computeGunghapFact()`를 거치기 때문.

## 5. Flutter(클라이언트) 측 — 수정 없음, 자동 반영

Flutter는 서버가 내려주는 `chemistryScore`/`grade`/`gradeCode`를 그대로
표시하는 구조(`guinji_person.dart`, `guinji_guest_result_screen.dart`,
`guinji_arrival_overlay.dart`, `guinji_relation_detail_screen.dart` 등)라서,
이번 서버 측 변경만으로 화면에 보이는 점수가 60~98 범위로 자동 상향된다.
Flutter 코드는 전혀 수정하지 않았다(이전 턴에서 발견한
`guinji_deep_result_screen.dart`의 `bars` 이중보정 폴백 공식은 이번 작업
범위 밖 — 별도 `ruleTrace` 작업 때 다룰 예정).

## 6. 검증

- `scripts/verify-guinji-v2-golden.ts`: 20/20 PASS (relation.ts 엔진 불변 확인)
- `scripts/verify-guinji-v2-adapter-golden.ts`: PASS=18 (기존과 동일, 영향 없음)
- `scripts/dev-test-score-presentation.ts`(신규 보존): `presentGuinjiResult()`
  단위 검증(ruleTrace 원본 보존 + relationType 유지 + 표시구간 범위) 20건
  전체 PASS, `gradeAllCategories()` 8분야 등급 유효성 + base score 범위
  20건×8분야 전체 PASS.
- `npx tsc --noEmit`: 에러 0
- `npm run build`: 성공(`✓ Compiled successfully`)

## 7. 추후 조정 시 참고

- 표시 구간(60~98)이나 귀인지도 컷오프(85/78/74/70)를 다시 조정하려면
  `score-presentation.ts`의 `DISPLAY_SCORE_RANGE`/`DISPLAY_GRADES`만 수정하면
  된다.
- 궁합지도 분야별 컷오프를 재조정하려면
  `gunghap-category-rules.ts`의 `CATEGORY_GRADE_CUTOFFS`를 수정하고,
  몬테카를로 재시뮬레이션으로 분포를 재확인할 것을 권장한다(스크립트
  패턴은 `scripts/dev-test-score-presentation.ts` 참고해 유사하게 작성 가능).
