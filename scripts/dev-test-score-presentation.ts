import { judgeGuinjiRelationV2 } from "../src/lib/guinji-v2/judge";
import { computeGunghapFact } from "../src/lib/gunghap/gunghap-relation-fact";
import { gradeAllCategories } from "../src/lib/gunghap/gunghap-category-rules";
import { CASES } from "../src/lib/guinji-v2/__fixtures__/demo-cases";
import type { GuinjiSajuInput } from "../src/lib/guinji-relation-judger";

// demo-cases는 PersonInput(한글 간지) 형식이라 judge.ts의 GuinjiSajuInput(한자)
// 어댑터를 거치지 않고, gunghap-relation-fact.ts(PersonInput 직접 사용)로만
// 검증한다. judge.ts 경로는 adapter 변환 없이 computeRelation()을 직접
// 호출하는 스모크 테스트로 별도 검증한다.
import { computeRelation } from "../src/lib/guinji-v2/relation";
import { presentGuinjiResult } from "../src/lib/guinji-v2/score-presentation";

async function main() {
  console.log("=== 1) presentGuinjiResult() 단위 검증 (CASES 20건) ===");
  let ok = true;
  for (const [name, a, b] of CASES) {
    const raw = await computeRelation(a, b);
    const presented = presentGuinjiResult(raw);
    const rawScore = raw.ruleTrace.S6_점수.score;
    const displayScore = presented.chemistryScore;
    // ruleTrace가 원본 그대로 보존되는지(raw) 확인
    const ruleTracePreserved = presented.ruleTrace.S6_점수.score === rawScore;
    // relationType은 raw 기준 판정 그대로 유지되는지 확인
    const typePreserved = presented.relationType === raw.relationType;
    const inRange = displayScore >= 49 && displayScore <= 99; // 반올림 여유 (표시구간 50~98)
    if (!ruleTracePreserved || !typePreserved || !inRange) {
      ok = false;
      console.log(`❌ ${name}: raw=${rawScore} display=${displayScore} ruleTracePreserved=${ruleTracePreserved} typePreserved=${typePreserved}`);
    } else {
      console.log(`✅ ${name}: raw=${rawScore} -> display=${displayScore} grade=${presented.grade}(${presented.gradeCode}) type=${presented.relationType}(유지됨) ruleTrace.raw=${presented.ruleTrace.S6_점수.score}(보존됨)`);
    }
  }
  console.log(ok ? "\n전체 PASS" : "\n일부 FAIL");

  console.log("\n=== 2) 궁합지도 gradeAllCategories() 등급 범위 검증 (CASES 20건 x 8분야) ===");
  const validGrades = new Set(["최상","상","중상","중","중하"]);
  let ok2 = true;
  for (const [name, a, b] of CASES) {
    const fact = await computeGunghapFact(a, b);
    const grades = gradeAllCategories(fact);
    for (const g of grades) {
      if (!validGrades.has(g.grade)) {
        ok2 = false;
        console.log(`❌ ${name}/${g.categoryId}: 잘못된 등급 ${g.grade}`);
      }
    }
    // base(귀인지도 재사용) chemistryScore도 표시구간(50~98 부근)인지 확인
    const baseScore = fact.base.chemistryScore;
    if (baseScore < 49 || baseScore > 99) {
      ok2 = false;
      console.log(`❌ ${name}: fact.base.chemistryScore=${baseScore} 표시구간 밖`);
    }
  }
  console.log(ok2 ? "전체 PASS (등급 유효성 + base score 범위)" : "일부 FAIL");
}
main().catch(e=>{console.error(e);process.exit(1);});
