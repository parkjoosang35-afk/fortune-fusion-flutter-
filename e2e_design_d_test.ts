// [Design D E2E 검증 — 2026-12] 실제 HTTP API 호출로 "일일 해금 한도
// 사전 체크" 기능을 끝단까지 검증한다. 가짜/모킹 없음 — 모든 호출은
// 로컬 Next.js dev 서버(http://localhost:3000)의 실제 라우트를 때린다.
//
// 시나리오:
//   1. 신규 이메일 회원가입 (실제 POST /api/public/auth/signup)
//   2. 내 사주를 Python 엔진으로 실제 계산 (calculateSajuViaPython)
//   3. 귀인지도 생성 (POST /api/public/guinji/maps)
//   4. 지인 6명을 DIRECT로 등록 (POST /api/public/guinji/maps/{mapId}/members/direct)
//      — 각자 생년월일이 달라 서로 다른 실제 관계가 계산된다
//   5. GET /api/public/guinji/maps/me 호출 — unlockRemainingToday === 5 확인
//      (아직 한 번도 해금하지 않은 "오늘 첫 조회" 상태)
//   6. 5명을 차례로 "ad" 방식으로 해금 — 매번 remainingToday가 1씩 감소하는지 확인
//   7. GET /api/public/guinji/maps/me 재조회 — unlockRemainingToday === 0 확인
//   8. 6번째 멤버를 해금 시도 — 서버가 429 LIMIT_REACHED로 거부하는지 확인
//      (이게 바로 Design D가 막으려는 "광고 시청 낭비" 시나리오의 원인)
import { calculateSajuViaPython } from "./src/lib/saju-manseryeok-engine";

const BASE = "http://localhost:3000";

type Json = Record<string, unknown>;

async function post(path: string, body: Json, token?: string) {
  const res = await fetch(`${BASE}${path}`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
    },
    body: JSON.stringify(body),
  });
  const json = await res.json().catch(() => null);
  return { status: res.status, json };
}

async function get(path: string, token?: string) {
  const res = await fetch(`${BASE}${path}`, {
    headers: { ...(token ? { Authorization: `Bearer ${token}` } : {}) },
  });
  const json = await res.json().catch(() => null);
  return { status: res.status, json };
}

function assert(cond: boolean, msg: string) {
  if (!cond) {
    console.error(`❌ FAIL: ${msg}`);
    process.exitCode = 1;
    throw new Error(msg);
  }
  console.log(`✅ PASS: ${msg}`);
}

async function main() {
  const rid = Math.floor(Math.random() * 900000) + 100000;
  const email = `design_d_test_${rid}@fortunefusion.app`;
  const nickname = `디자인D테스트${rid}`;
  const password = "TestPass123!";

  console.log(`\n=== [1] 회원가입: ${email} ===`);
  const signup = await post("/api/public/auth/signup", {
    email,
    password,
    nickname,
    termsAgreed: true,
    privacyAgreed: true,
    age14Confirmed: true,
  });
  assert(signup.status === 200, `회원가입 성공 (status=${signup.status})`);
  const signupData = signup.json as Json;
  assert((signupData.success as boolean) === true, "회원가입 success:true");
  const data = signupData.data as Json;
  const token = data.token as string;
  assert(typeof token === "string" && token.length > 10, "JWT 토큰 발급됨");

  console.log(`\n=== [2] 소유자(나) 사주 실제 계산 (Python 엔진) ===`);
  const ownerSajuResult = await calculateSajuViaPython({
    year: 1990,
    month: 5,
    day: 15,
    hour: 10,
    minute: 30,
    gender: "male",
    isLunar: false,
    timeUnknown: false,
  });
  console.log(
    `   일간: ${ownerSajuResult.dayMaster.kr}(${ownerSajuResult.dayMaster.element}) ` +
      `stems=${JSON.stringify(ownerSajuResult.guinjiSajuInput.stems)}`,
  );
  assert(
    typeof ownerSajuResult.guinjiSajuInput.dayStemHanja === "string" &&
      ownerSajuResult.guinjiSajuInput.dayStemHanja.length > 0,
    "소유자 사주 dayStemHanja 실제 계산됨(빈 값 아님)",
  );

  console.log(`\n=== [3] 귀인지도 생성 ===`);
  const mapCreate = await post(
    "/api/public/guinji/maps",
    { gender: "male", saju: ownerSajuResult.guinjiSajuInput },
    token,
  );
  assert(mapCreate.status === 201 || mapCreate.status === 200, `지도 생성 성공 (status=${mapCreate.status})`);
  const mapData = (mapCreate.json as Json).data as Json;
  const mapId = mapData.mapId as string;
  assert(typeof mapId === "string" && mapId.startsWith("gm_"), `mapId 발급됨: ${mapId}`);

  console.log(`\n=== [4] 지인 6명 DIRECT 등록 (서로 다른 생년월일) ===`);
  // 서로 다른 생년월일 6개 — 관계 판정이 member마다 달라질 수 있음을 보장.
  const birthDates = [
    "1988-02-03",
    "1992-07-19",
    "1995-11-28",
    "1985-01-10",
    "1999-09-05",
    "1979-12-25",
  ];
  const memberIds: string[] = [];
  const llmSources: string[] = [];
  for (let i = 0; i < birthDates.length; i++) {
    const name = `지인${i + 1}_${rid}`;
    const gender = i % 2 === 0 ? "female" : "male";
    const res = await post(
      `/api/public/guinji/maps/${mapId}/members/direct`,
      {
        name,
        gender,
        solarLunar: "solar",
        birthDate: birthDates[i],
        birthTime: "14:30",
      },
      token,
    );
    assert(
      res.status === 201 || res.status === 200,
      `멤버 ${i + 1}(${name}, ${birthDates[i]}) 등록 성공 (status=${res.status})`,
    );
    const resData = (res.json as Json).data as Json;
    const memberId = resData.memberId as string;
    const relationship = resData.relationship as Json;
    assert(typeof memberId === "string" && memberId.startsWith("m_"), `  memberId: ${memberId}`);
    console.log(
      `   -> relationType=${relationship.relationType} chemistryScore=${relationship.chemistryScore}`,
    );
    memberIds.push(memberId);
  }
  assert(new Set(memberIds).size === memberIds.length, "6개 memberId가 모두 고유함(중복 없음)");

  console.log(`\n=== [5] GET maps/me — 해금 전 unlockRemainingToday 확인 ===`);
  const mapsMe1 = await get("/api/public/guinji/maps/me", token);
  assert(mapsMe1.status === 200, `maps/me 조회 성공 (status=${mapsMe1.status})`);
  const mapsMe1Data = (mapsMe1.json as Json).data as Json;
  const map1 = mapsMe1Data.map as Json;
  const remaining0 = map1.unlockRemainingToday as number;
  console.log(`   unlockRemainingToday = ${remaining0}`);
  assert(
    remaining0 === 5,
    `아직 한 번도 해금 안 했으므로 unlockRemainingToday === 5 (실제: ${remaining0})`,
  );

  console.log(`\n=== [6] 5명 순차 해금(method=ad) — 매번 remainingToday 감소 확인 ===`);
  for (let i = 0; i < 5; i++) {
    const res = await post(
      "/api/public/guinji/unlocks",
      { memberId: memberIds[i], method: "ad" },
      token,
    );
    assert(res.status === 200, `멤버 ${i + 1} 해금 성공 (status=${res.status})`);
    const resData = (res.json as Json).data as Json;
    assert((resData.unlocked as boolean) === true, `  unlocked:true`);
    const remainingAfter = resData.remainingToday as number;
    const expected = 5 - (i + 1);
    assert(
      remainingAfter === expected,
      `  해금 응답 remainingToday === ${expected} (실제: ${remainingAfter})`,
    );
    const llmSource = resData.llmSource as string | undefined;
    llmSources.push(llmSource ?? "(없음)");
    console.log(
      `   llmSource=${llmSource ?? "(없음)"} detail.summary 존재=${
        resData.detail ? !!(resData.detail as Json).summary : false
      }`,
    );
  }
  console.log(`\n   >>> [LLM 신뢰성 수정 검증] llmSources = [${llmSources.join(", ")}]`);
  const llmCount = llmSources.filter((s) => s === "llm").length;
  console.log(`   >>> real LLM 성공 ${llmCount}/${llmSources.length}건`);

  console.log(`\n=== [7] GET maps/me 재조회 — 한도 소진 후 unlockRemainingToday === 0 확인 ===`);
  const mapsMe2 = await get("/api/public/guinji/maps/me", token);
  assert(mapsMe2.status === 200, `maps/me 재조회 성공 (status=${mapsMe2.status})`);
  const mapsMe2Data = (mapsMe2.json as Json).data as Json;
  const map2 = mapsMe2Data.map as Json;
  const remainingFinal = map2.unlockRemainingToday as number;
  console.log(`   unlockRemainingToday = ${remainingFinal}`);
  assert(
    remainingFinal === 0,
    `5회 모두 소진했으므로 unlockRemainingToday === 0 (실제: ${remainingFinal}) ` +
      `— 이 값이 바로 Flutter _SpecialLockedCard.dailyLimitReached를 true로 만드는 신호`,
  );

  console.log(`\n=== [8] 6번째 멤버 해금 시도 — 서버가 429 LIMIT_REACHED로 거부해야 함 ===`);
  const sixth = await post(
    "/api/public/guinji/unlocks",
    { memberId: memberIds[5], method: "ad" },
    token,
  );
  console.log(`   status=${sixth.status} body=${JSON.stringify(sixth.json)}`);
  assert(sixth.status === 429, `6번째 해금 시도는 429로 거부됨 (실제: ${sixth.status})`);
  const sixthData = sixth.json as Json;
  assert(
    sixthData.code === "LIMIT_REACHED",
    `에러 코드 LIMIT_REACHED 확인 (실제: ${sixthData.code})`,
  );
  console.log(
    `\n   >>> 이것이 바로 Design D가 막으려는 상황: 사용자가 6번째 멤버의 광고를\n` +
      `       끝까지 시청한 '후'에 서버가 거부하면 광고 시청이 완전히 낭비된다.\n` +
      `       Design D는 [7]의 unlockRemainingToday===0을 클라이언트가 미리 읽어\n` +
      `       _SpecialLockedCard.dailyLimitReached=true로 광고 재생 자체를 막는다.`,
  );

  console.log("\n🎉 모든 Design D E2E 검증 통과");
  console.log(`   (테스트 계정: ${email} / mapId=${mapId})`);
}

main().catch((e) => {
  console.error("\n💥 테스트 실패:", e);
  process.exitCode = 1;
});
