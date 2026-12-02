// 귀인지도 V2 엔진 — raw chemistryScore(S6_점수.score) 실측 분포 산출용
// 몬테카를로 시뮬레이션 스크립트.
//
// [목적] 등급 컷오프를 "표시구간(50~98) 기준 실제 분포에 맞춰" 재설계하기
// 위해, 무작위 사주 쌍 N건에 대해 `computeRelation()`을 그대로 호출해
// raw score(0~100, S1~S6 파이프라인 원본)의 분포(백분위수)를 뽑는다.
//
// [절대 원칙] `guinji-v2/relation.ts`(S1~S6 엔진)는 단 1바이트도 수정하지
// 않는다. 이 스크립트는 엔진을 "호출"만 할 뿐 로직을 변경하지 않는다.
//
// 실행: npx tsx scripts/dev-sim-guinji-score-distribution.ts [N]

import { computeRelation } from "../src/lib/guinji-v2/relation";
import { STEMS, BRANCHES } from "../src/lib/guinji-v2/constants";
import type { PersonInput } from "../src/lib/guinji-v2/saju";

function randPick<T>(arr: readonly T[]): T {
  return arr[Math.floor(Math.random() * arr.length)];
}

function randPillar(): string {
  return randPick(STEMS) + randPick(BRANCHES);
}

function randPerson(name: string): PersonInput {
  return {
    name,
    pillars: {
      year: randPillar(),
      month: randPillar(),
      day: randPillar(),
      hour: randPillar(),
    },
  };
}

function percentile(sorted: number[], p: number): number {
  const idx = (p / 100) * (sorted.length - 1);
  const lo = Math.floor(idx);
  const hi = Math.ceil(idx);
  if (lo === hi) return sorted[lo];
  const frac = idx - lo;
  return sorted[lo] * (1 - frac) + sorted[hi] * frac;
}

async function main() {
  const N = Number(process.argv[2] ?? 40000);
  const scores: number[] = [];

  for (let i = 0; i < N; i++) {
    const a = randPerson("A");
    const b = randPerson("B");
    const result = await computeRelation(a, b);
    scores.push(result.ruleTrace.S6_점수.score);
  }

  scores.sort((x, y) => x - y);

  console.log(`\n=== 귀인지도 raw score 분포 (N=${N}) ===`);
  console.log(`min=${scores[0]}  max=${scores[scores.length - 1]}  mean=${(
    scores.reduce((s, v) => s + v, 0) / scores.length
  ).toFixed(2)}`);

  const ps = [1, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55, 60, 65, 70, 75, 80, 85, 90, 92, 95, 96, 97, 98, 99, 100];
  console.log("\n백분위수(percentile) → raw score:");
  for (const p of ps) {
    console.log(`  p${p}: ${percentile(scores, p).toFixed(2)}`);
  }

  // ---- 17단계(S + A4 + B4 + C4 + D4) 컷오프 설계 ----
  // 비율: S 8% / A 25%(4등분 6.25%씩) / B 30%(4등분 7.5%씩) /
  //       C 22%(4등분 5.5%씩) / D 15%(4등분 3.75%씩)  (합계 100%)
  const DISPLAY_LO = 50;
  const DISPLAY_HI = 98;
  const toDisplay = (raw: number) => DISPLAY_LO + (raw / 100) * (DISPLAY_HI - DISPLAY_LO);

  const tiers: Array<{ code: string; label: string; cumFromTop: number }> = [
    { code: "S", label: "최상(S)", cumFromTop: 8 },
    { code: "A4", label: "A+++", cumFromTop: 8 + 6.25 },
    { code: "A3", label: "A++", cumFromTop: 8 + 12.5 },
    { code: "A2", label: "A+", cumFromTop: 8 + 18.75 },
    { code: "A1", label: "A", cumFromTop: 8 + 25 },
    { code: "B4", label: "B+++", cumFromTop: 8 + 25 + 7.5 },
    { code: "B3", label: "B++", cumFromTop: 8 + 25 + 15 },
    { code: "B2", label: "B+", cumFromTop: 8 + 25 + 22.5 },
    { code: "B1", label: "B", cumFromTop: 8 + 25 + 30 },
    { code: "C4", label: "C+++", cumFromTop: 8 + 25 + 30 + 5.5 },
    { code: "C3", label: "C++", cumFromTop: 8 + 25 + 30 + 11 },
    { code: "C2", label: "C+", cumFromTop: 8 + 25 + 30 + 16.5 },
    { code: "C1", label: "C", cumFromTop: 8 + 25 + 30 + 22 },
    { code: "D4", label: "D+++", cumFromTop: 8 + 25 + 30 + 22 + 3.75 },
    { code: "D3", label: "D++", cumFromTop: 8 + 25 + 30 + 22 + 7.5 },
    { code: "D2", label: "D+", cumFromTop: 8 + 25 + 30 + 22 + 11.25 },
    { code: "D1", label: "D", cumFromTop: 100 },
  ];

  console.log("\n=== 17단계(S+A4+B4+C4+D4) 컷오프 설계 (표시구간 50~98) ===");
  console.log("code  label  cumFromTop%  percentile(from bottom)  raw_cutoff  display_cutoff");
  for (const t of tiers) {
    const pFromBottom = 100 - t.cumFromTop;
    const raw = pFromBottom <= 0 ? 0 : percentile(scores, pFromBottom);
    const disp = toDisplay(raw);
    console.log(
      `  ${t.code.padEnd(4)} ${t.label.padEnd(6)} top${t.cumFromTop.toFixed(2).padStart(6)}%   p${pFromBottom
        .toFixed(2)
        .padStart(6)}   raw>=${raw.toFixed(2).padStart(6)}   disp>=${disp.toFixed(2).padStart(6)}`,
    );
  }

  // 현재(구) GRADES 컷오프(raw 기준: 85/70/55/40/0)로 분류했을 때 비율
  const oldCutoffs: Array<[number, string]> = [
    [85, "최상(S)"],
    [70, "상(A)"],
    [55, "중상(B)"],
    [40, "중(C)"],
    [0, "중하(D)"],
  ];
  console.log("\n[참고] 기존 raw 컷오프(85/70/55/40/0) 기준 분류 비율:");
  for (const [cut, label] of oldCutoffs) {
    const count = scores.filter((s) => s >= cut && oldCutoffs.every(([c2]) => c2 <= cut || s < c2)).length;
    console.log(`  ${label} (raw>=${cut}): ${((count / N) * 100).toFixed(1)}%`);
  }

  // 히스토그램 (raw 0~100, 5점 단위)
  console.log("\n히스토그램(5점 단위):");
  const buckets = new Array(21).fill(0);
  for (const s of scores) {
    const idx = Math.min(20, Math.floor(s / 5));
    buckets[idx]++;
  }
  for (let i = 0; i < buckets.length; i++) {
    const lo = i * 5;
    const hi = lo + 5;
    const pct = (buckets[i] / N) * 100;
    const bar = "#".repeat(Math.round(pct));
    console.log(`  [${String(lo).padStart(3)}-${String(hi).padStart(3)}) ${pct.toFixed(1).padStart(5)}% ${bar}`);
  }
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
