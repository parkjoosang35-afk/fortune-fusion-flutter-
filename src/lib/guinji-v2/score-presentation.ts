// 귀인지도/궁합지도 — 점수 "표시용" 보정 레이어.
//
// [배경 — 대표 요청] "사주엔진의 사실을 기반으로 점수가 나오는 건 맞지만,
// 점수가 너무 낮게 나오면 소비자가 싫어할 수 있다. 점수 하한선/상한선을
// 만들어서 그 사이에서 나오게 해달라"는 요청에 대응한다.
//
// [절대 원칙 — 원본 계산 엔진은 건드리지 않는다]
// `guinji-v2/relation.ts`(S1~S6 파이프라인, 20건 골든 벡터로 검증된 핵심
// 엔진)는 이 작업으로 단 1바이트도 수정하지 않는다. `ruleTrace.S6_점수.score`
// (원본 raw 0~100)는 그대로 보존되어, 언제든 하한/상한 범위를 재조정하거나
// 감사·재계산이 가능하다. 이 파일은 "사용자에게 보여주는 숫자"만 재매핑하는
// 별도의 표시 레이어이며, 반드시 소비 지점(judge.ts, gunghap-relation-fact.ts)
// 에서만 선택적으로 적용한다.
//
// [왜 선형 변환인가] raw 점수의 상대적 순서(더 좋은 사주 조합 → 더 높은
// 점수)는 그대로 유지하면서, 값의 "체감 하한"만 끌어올린다 — 임의 난수나
// 사실과 무관한 가산점이 아니라, 이미 결정론적으로 계산된 raw 값을
// 사용자에게 보여주는 구간(DISPLAY_RANGE)으로 선형 사상(affine mapping)할
// 뿐이다.
//
// [대표 확정값 — 2026-11-14]
//   - 표시 구간: 60~98 (raw 0→60, raw 100→98)
//   - 귀인지도 등급 컷오프(표시 점수 기준): 최상85 / 상78 / 중상74 / 중70 / 중하0
//     (기존 85/70/55/40/0는 raw 기준이었고, 변경 전 raw 분포 몬테카를로
//     4만 건 실측 결과 "중하"가 과반(약 42%)을 차지하는 문제가 있었다.
//     신규 컷오프는 동일 몬테카를로 표본 기준 최상 8%·상 30%·중상 26%·
//     중 20%·중하 16%로 고르게 분산된다 — `scripts/dev-sim-score-distribution*.ts`
//     참고.)

import type { GuinjiV2RelationResult } from "./relation";

export const SCORE_PRESENTATION_VERSION = "score-presentation-1.0.0";

/** [대표 확정] 사용자에게 보여주는 점수의 하한/상한. */
export const DISPLAY_SCORE_RANGE = { lo: 60, hi: 98 } as const;

/** [대표 확정] 표시 점수(60~98 구간) 기준 등급 컷오프 — 귀인지도 전용. */
export const DISPLAY_GRADES: ReadonlyArray<[number, string, string]> = [
  [85, "최상", "S"],
  [78, "상", "A"],
  [74, "중상", "B"],
  [70, "중", "C"],
  [0, "중하", "D"],
];

/** raw(0~100, 엔진 원본) → display(60~98) 선형 변환. 순서 보존, 사실 왜곡 없음. */
export function toDisplayScore(raw: number): number {
  const clampedRaw = Math.max(0, Math.min(100, raw));
  const { lo, hi } = DISPLAY_SCORE_RANGE;
  const value = lo + (clampedRaw / 100) * (hi - lo);
  return Math.round(value * 10) / 10; // 소수 1자리 — 정수로 더 매끈하게 보이도록 반올림해 사용하는 쪽에서 Math.round 추가 가능
}

/** display 점수로 등급 판정(귀인지도 전용 컷오프). */
export function gradeOfDisplayScore(display: number): { grade: string; gradeCode: string } {
  const entry = DISPLAY_GRADES.find((g) => display >= g[0]) ?? DISPLAY_GRADES[DISPLAY_GRADES.length - 1];
  return { grade: entry[1], gradeCode: entry[2] };
}

/**
 * `computeRelation()`의 원본 결과(raw score/grade)를 받아, 사용자 노출용
 * `chemistryScore`/`grade`/`gradeCode`만 표시 점수 기준으로 교체한 새
 * 객체를 반환한다. `ruleTrace`는 그대로(raw 보존) 참조를 유지한다 —
 * 즉 `result.ruleTrace.S6_점수.score`에는 원본 raw가, `result.chemistryScore`
 * 에는 표시용 60~98 값이 공존한다(감사 추적 + 사용자 체감 양립).
 */
export function presentGuinjiResult(result: GuinjiV2RelationResult): GuinjiV2RelationResult {
  const rawScore = result.ruleTrace.S6_점수.score;
  const display = toDisplayScore(rawScore);
  const { grade, gradeCode } = gradeOfDisplayScore(display);
  return {
    ...result,
    chemistryScore: Math.round(display),
    grade,
    gradeCode,
    // ruleTrace는 그대로(raw 원본 보존) — 의도적으로 재할당하지 않음.
  };
}
