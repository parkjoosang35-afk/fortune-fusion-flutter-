// [LLM 10장 풀이 실제 차별성 검증 — 2026-12] 동일한 relationType(HAP)
// 관계 2쌍을 생성해 해금한 뒤, LLM이 실제로 서로 다른 텍스트를
// 생성하는지(= 단순 템플릿 치환이 아니라 진짜 LLM 호출인지) 검증한다.
import { calculateSajuViaPython } from "./src/lib/saju-manseryeok-engine";

const BASE = "http://localhost:3000";
type Json = Record<string, unknown>;

async function post(path: string, body: Json, token?: string) {
  const res = await fetch(`${BASE}${path}`, {
    method: "POST",
    headers: { "Content-Type": "application/json", ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    body: JSON.stringify(body),
  });
  return { status: res.status, json: await res.json().catch(() => null) };
}

function assert(cond: boolean, msg: string) {
  if (!cond) { console.error(`❌ FAIL: ${msg}`); process.exitCode = 1; throw new Error(msg); }
  console.log(`✅ PASS: ${msg}`);
}

async function setupMap(tag: string) {
  const rid = Math.floor(Math.random() * 900000) + 100000;
  const email = `llm_cmp_${tag}_${rid}@fortunefusion.app`;
  const signup = await post("/api/public/auth/signup", {
    email, password: "TestPass123!", nickname: `LLM비교${tag}${rid}`,
    termsAgreed: true, privacyAgreed: true, age14Confirmed: true,
  });
  const token = (signup.json as Json).data ? ((signup.json as Json).data as Json).token as string : null;
  assert(!!token, `[${tag}] 회원가입 및 토큰 발급`);
  const ownerSaju = await calculateSajuViaPython({
    year: 1990, month: 5, day: 15, hour: 10, minute: 30, gender: "male", isLunar: false, timeUnknown: false,
  });
  const mapCreate = await post("/api/public/guinji/maps", { gender: "male", saju: ownerSaju.guinjiSajuInput }, token!);
  const mapId = ((mapCreate.json as Json).data as Json).mapId as string;
  assert(!!mapId, `[${tag}] 지도 생성 mapId=${mapId}`);
  return { token: token!, mapId };
}

async function addMemberAndUnlock(token: string, mapId: string, name: string, birthDate: string, gender: string) {
  const res = await post(`/api/public/guinji/maps/${mapId}/members/direct`, {
    name, gender, solarLunar: "solar", birthDate, birthTime: "14:30",
  }, token);
  const data = (res.json as Json).data as Json;
  const memberId = data.memberId as string;
  const relationship = data.relationship as Json;
  console.log(`   멤버 ${name}(${birthDate}) -> relationType=${relationship.relationType} score=${relationship.chemistryScore}`);
  const unlockRes = await post("/api/public/guinji/unlocks", { memberId, method: "ad" }, token);
  const unlockData = (unlockRes.json as Json).data as Json;
  return {
    relationType: relationship.relationType as string,
    llmSource: unlockData.llmSource as string,
    detail: unlockData.detail as Json,
  };
}

async function main() {
  console.log("\n=== [A] 첫 번째 지도/멤버 생성 ===");
  const a = await setupMap("a");
  const resultA = await addMemberAndUnlock(a.token, a.mapId, "가영", "1988-02-03", "female");

  console.log("\n=== [B] 두 번째 지도/멤버 생성 (다른 사용자, 같은 relationType 유도 시도) ===");
  const b = await setupMap("b");
  // 같은 HAP 타입이 나오도록 동일 생년월일 조합을 다시 사용(소유자 사주는 동일,
  // 멤버 생년월일도 동일 -> 수학적으로 동일 relationType 보장)
  const ownerSajuB = await calculateSajuViaPython({
    year: 1990, month: 5, day: 15, hour: 10, minute: 30, gender: "male", isLunar: false, timeUnknown: false,
  });
  // b의 owner는 setupMap에서 이미 같은 saju로 생성됐으므로 동일 멤버 생년월일 사용.
  const resultB = await addMemberAndUnlock(b.token, b.mapId, "나영", "1988-02-03", "female");

  console.log(`\n   A: relationType=${resultA.relationType} llmSource=${resultA.llmSource}`);
  console.log(`   B: relationType=${resultB.relationType} llmSource=${resultB.llmSource}`);

  assert(resultA.relationType === resultB.relationType, `동일 relationType 재현 확인 (A=${resultA.relationType}, B=${resultB.relationType})`);

  const fieldsToCompare = ["summary", "energy", "bond", "role", "together", "caution", "letter"];
  console.log("\n=== [C] 7개 필드 텍스트 비교 ===");
  let anyLlm = resultA.llmSource === "llm" || resultB.llmSource === "llm";
  for (const f of fieldsToCompare) {
    const textA = resultA.detail?.[f] as string | undefined;
    const textB = resultB.detail?.[f] as string | undefined;
    console.log(`   [${f}] A(${textA?.length ?? 0}자): ${textA?.slice(0, 60)}...`);
    console.log(`   [${f}] B(${textB?.length ?? 0}자): ${textB?.slice(0, 60)}...`);
    assert(typeof textA === "string" && textA.length > 0, `  [${f}] A 텍스트 존재`);
    assert(typeof textB === "string" && textB.length > 0, `  [${f}] B 텍스트 존재`);
  }
  // 이름이 다르게 들어가므로(가영 vs 나영) 텍스트 자체는 항상 달라야 정상 —
  // "동일한 템플릿을 이름만 바꿔치기"했는지 LLM이 실제로 다른 문장구조를
  // 만들었는지는 이름을 제외한 나머지 구조/문장이 서로 다른지로 판단한다.
  const summaryA = (resultA.detail?.summary as string ?? "").replace(/가영/g, "{name}");
  const summaryB = (resultB.detail?.summary as string ?? "").replace(/나영/g, "{name}");
  const identical = summaryA === summaryB;
  console.log(`\n   이름 치환 후 summary 완전 동일 여부: ${identical}`);
  if (resultA.llmSource === "llm" || resultB.llmSource === "llm") {
    assert(!identical, "적어도 한쪽이 llmSource=llm이면 이름 치환 후에도 텍스트가 달라야 함(순수 템플릿 치환이 아님)");
  } else {
    console.log("   (주의: 두 결과 모두 llmSource=template — LLM 호출이 QA 실패로 템플릿 폴백됨. 실제 LLM 차별성 검증은 이번 실행에서 미확인)");
  }

  console.log(`\n   anyLlm(이번 실행에서 llmSource=llm이 한 번이라도 나왔는가) = ${anyLlm}`);
  console.log("\n🎉 LLM 비교 테스트 완료");
}

main().catch((e) => { console.error("\n💥 테스트 실패:", e); process.exitCode = 1; });
