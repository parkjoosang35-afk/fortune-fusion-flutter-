// [2026-12 "프리패스/복주머니 해금도 막힌다" 버그 실재현+수정검증 E2E]
// 사용자 리포트: SPECIAL 해금 카드가 "오늘 광고 횟수는 다 썼지만 프리패스/
// 복주머니로는 계속 열 수 있어요"라고 안내하는데, 실제로 프리패스/복주머니
// 버튼을 눌러도 "오늘의 해금 횟수를 모두 사용했어요"(429 LIMIT_REACHED)로
// 거부되는 문제. 실제 HTTP 호출로 로컬 dev 서버(포트 3001)를 때려 재현하고,
// 수정 후 같은 시나리오에서 프리패스/복주머니가 정상 동작하는지 검증한다.
// 가짜/모킹 없음 — 모든 호출은 실제 라우트.
import { calculateSajuViaPython } from "./src/lib/saju-manseryeok-engine";

const BASE = "http://localhost:3001";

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
  const email = `guinji_limit_fix_${rid}@fortunefusion.app`;
  const nickname = `한도수정검증${rid}`;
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

  console.log(`\n=== [3] 귀인지도 생성 ===`);
  const mapCreate = await post(
    "/api/public/guinji/maps",
    { gender: "male", saju: ownerSajuResult.guinjiSajuInput },
    token,
  );
  assert(mapCreate.status === 201 || mapCreate.status === 200, `지도 생성 성공 (status=${mapCreate.status})`);
  const mapData = (mapCreate.json as Json).data as Json;
  const mapId = mapData.mapId as string;

  console.log(`\n=== [4] 지인 7명 DIRECT 등록 (5명=광고소진용, 2명=프리패스/복주머니 검증용) ===`);
  const birthDates = [
    "1988-02-03",
    "1992-07-19",
    "1995-11-28",
    "1985-01-10",
    "1999-09-05",
    "1979-12-25",
    "1983-06-14",
  ];
  const memberIds: string[] = [];
  for (let i = 0; i < birthDates.length; i++) {
    const name = `지인${i + 1}_${rid}`;
    const gender = i % 2 === 0 ? "female" : "male";
    const res = await post(
      `/api/public/guinji/maps/${mapId}/members/direct`,
      { name, gender, solarLunar: "solar", birthDate: birthDates[i], birthTime: "14:30" },
      token,
    );
    assert(res.status === 201 || res.status === 200, `멤버 ${i + 1}(${name}) 등록 성공 (status=${res.status})`);
    const resData = (res.json as Json).data as Json;
    memberIds.push(resData.memberId as string);
  }

  console.log(`\n=== [5] GET maps/me — 해금 전 unlockRemainingToday === 5 확인 ===`);
  const mapsMe1 = await get("/api/public/guinji/maps/me", token);
  const map1 = ((mapsMe1.json as Json).data as Json).map as Json;
  assert((map1.unlockRemainingToday as number) === 5, `unlockRemainingToday === 5 (실제: ${map1.unlockRemainingToday})`);

  console.log(`\n=== [6] 5명을 method=ad로 순차 해금 — 오늘 광고 한도 소진 ===`);
  for (let i = 0; i < 5; i++) {
    const res = await post("/api/public/guinji/unlocks", { memberId: memberIds[i], method: "ad" }, token);
    assert(res.status === 200, `광고 해금 ${i + 1}/5 성공 (status=${res.status})`);
  }

  console.log(`\n=== [7] GET maps/me — 광고 한도 소진 후 unlockRemainingToday === 0 확인 ===`);
  const mapsMe2 = await get("/api/public/guinji/maps/me", token);
  const map2 = ((mapsMe2.json as Json).data as Json).map as Json;
  assert((map2.unlockRemainingToday as number) === 0, `unlockRemainingToday === 0 (실제: ${map2.unlockRemainingToday})`);

  console.log(`\n=== [8] (한도 소진 상태에서) 6번째 멤버 method=ad 해금 — 여전히 429로 거부되어야 함(광고는 계속 막혀야 정상) ===`);
  const adAfterLimit = await post("/api/public/guinji/unlocks", { memberId: memberIds[5], method: "ad" }, token);
  assert(adAfterLimit.status === 429, `method=ad는 한도 소진 후 429 (실제: ${adAfterLimit.status})`);
  assert((adAfterLimit.json as Json).code === "LIMIT_REACHED", "에러 코드 LIMIT_REACHED 확인");

  console.log(`\n=== [9] *** 버그 재현/수정 핵심 *** 6번째 멤버를 method=freepass로 해금 — 성공해야 함(기존 버그: 429로 거부됨) ===`);
  const freepassAfterLimit = await post("/api/public/guinji/unlocks", { memberId: memberIds[5], method: "freepass" }, token);
  console.log(`   status=${freepassAfterLimit.status} body=${JSON.stringify(freepassAfterLimit.json)}`);
  assert(
    freepassAfterLimit.status === 200,
    `*** 광고 한도 소진 후에도 method=freepass는 200 성공해야 함 (실제: ${freepassAfterLimit.status}) ***`,
  );
  assert(((freepassAfterLimit.json as Json).data as Json).unlocked === true, "freepass 해금 unlocked:true");

  console.log(`\n=== [10] *** 버그 재현/수정 핵심 *** 7번째 멤버를 method=point(복주머니)로 해금 — 성공해야 함(기존 버그: 429로 거부됨) ===`);
  const pointAfterLimit = await post("/api/public/guinji/unlocks", { memberId: memberIds[6], method: "point" }, token);
  console.log(`   status=${pointAfterLimit.status} body=${JSON.stringify(pointAfterLimit.json)}`);
  assert(
    pointAfterLimit.status === 200,
    `*** 광고 한도 소진 후에도 method=point(복주머니)는 200 성공해야 함 (실제: ${pointAfterLimit.status}) ***`,
  );
  assert(((pointAfterLimit.json as Json).data as Json).unlocked === true, "point 해금 unlocked:true");

  console.log(`\n=== [11] GET maps/me — 프리패스/복주머니 해금 후에도 unlockRemainingToday === 0 유지(광고 한도만 집계) 확인 ===`);
  const mapsMe3 = await get("/api/public/guinji/maps/me", token);
  const map3 = ((mapsMe3.json as Json).data as Json).map as Json;
  assert(
    (map3.unlockRemainingToday as number) === 0,
    `프리패스/복주머니 사용은 광고 한도에 영향 없어야 함: unlockRemainingToday === 0 (실제: ${map3.unlockRemainingToday})`,
  );

  console.log("\n🎉 모든 검증 통과 — 프리패스/복주머니는 광고 일일한도와 무관하게 정상 동작, 광고만 한도 적용됨");
  console.log(`   (테스트 계정: ${email} / mapId=${mapId})`);
}

main().catch((e) => {
  console.error("\n💥 테스트 실패:", e);
  process.exitCode = 1;
});
