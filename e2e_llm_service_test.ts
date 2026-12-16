import "dotenv/config";
import { generateGuinjiInterpret } from "./src/lib/guinji-v2/guinji-interpret-service";
import type { RuleTrace } from "./src/lib/guinji-v2/relation";

const cases: Array<{ label: string; relationType: any; relationTypeLabel: string; relationTypeDesc: string; grade: string; score: number; ruleTrace: any; reason: string; ownerName: string; memberName: string }> = [
  {
    label: "HAP",
    relationType: "HAP",
    relationTypeLabel: "같이빛나는사람",
    relationTypeDesc: "일지가 합을 이루는 인연",
    grade: "A",
    score: 85,
    ruleTrace: {
      S1_일간오행: { elementA: "금", elementB: "목", kind: "상극", direction: "out" },
      S2_일지관계: { kind: "육합", desc: "일지합" },
      S3_오행보완: { score: 15, supplyAtoB: true, supplyBtoA: false },
      S4_십성: { bIsToA: "식신", aIsToB: "정관" },
      S5_합충계수: { hap: 2, chung: 0, hyung: 0 },
    },
    reason: "일지가 육합을 이루어 마음이 잘 맞는 사이예요.",
    ownerName: "민수",
    memberName: "가영",
  },
  {
    label: "CHUNG",
    relationType: "CHUNG",
    relationTypeLabel: "부딪히지만성장",
    relationTypeDesc: "일지가 충돌하는 인연",
    grade: "C",
    score: 48,
    ruleTrace: {
      S1_일간오행: { elementA: "화", elementB: "수", kind: "상극", direction: "in" },
      S2_일지관계: { kind: "충", desc: "일지충" },
      S3_오행보완: { score: -5, supplyAtoB: false, supplyBtoA: false },
      S4_십성: { bIsToA: "편관", aIsToB: "상관" },
      S5_합충계수: { hap: 0, chung: 1, hyung: 0 },
    },
    reason: "일지가 충을 이루어 부딪히는 지점이 있지만 그만큼 서로를 자극하는 사이예요.",
    ownerName: "서연",
    memberName: "도윤",
  },
  {
    label: "SANG_SAENG",
    relationType: "SANG_SAENG",
    relationTypeLabel: "서로를키워주는사람",
    relationTypeDesc: "일간오행이 상생하는 인연",
    grade: "B",
    score: 76,
    ruleTrace: {
      S1_일간오행: { elementA: "목", elementB: "화", kind: "상생", direction: "out" },
      S2_일지관계: { kind: "무관", desc: "특별한 관계 없음" },
      S3_오행보완: { score: 10, supplyAtoB: true, supplyBtoA: true },
      S4_십성: { bIsToA: "식신", aIsToB: "정인" },
      S5_합충계수: { hap: 0, chung: 0, hyung: 0 },
    },
    reason: "일간 오행이 상생 관계라 서로에게 좋은 기운을 보태주는 사이예요.",
    ownerName: "지훈",
    memberName: "하은",
  },
];

async function runOne(c: typeof cases[number], idx: number) {
  const outcome = await generateGuinjiInterpret({
    relationType: c.relationType,
    relationTypeLabel: c.relationTypeLabel,
    relationTypeDesc: c.relationTypeDesc,
    grade: c.grade,
    chemistryScore: c.score,
    ruleTrace: c.ruleTrace as RuleTrace,
    freeNarrative: { reason: c.reason },
    owner: { name: c.ownerName, gender: "male" },
    member: { name: c.memberName, gender: "female" },
  });
  const lens = Object.entries(outcome.detail).map(([k, v]) => `${k}:${(v as string).length}`).join(", ");
  console.log(`[${c.label} #${idx}] source=${outcome.source} attemptLog=[${outcome.attemptLog.join(" -> ")}] fields=[${lens}]`);
  return outcome.source;
}

async function main() {
  let llmCount = 0, total = 0;
  for (const c of cases) {
    for (let i = 1; i <= 4; i++) {
      total++;
      const src = await runOne(c, i);
      if (src === "llm") llmCount++;
    }
  }
  console.log(`\n=== TOTAL: ${llmCount}/${total} used real LLM (${((llmCount/total)*100).toFixed(1)}%) ===`);
}
main().catch((e) => console.error("FATAL", e));
