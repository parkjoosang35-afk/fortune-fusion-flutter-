// [멤버 정보 수정 E2E 검증 — 2026-12] 실제 HTTP API 호출로
// `PATCH /guinji/maps/{mapId}/members/{memberId}`를 끝단까지 검증한다.
// 가짜/모킹 없음 — 모든 호출은 로컬 Next.js dev 서버(http://localhost:3000)의
// 실제 라우트를 때리고, 실제 Prisma DB에 실제 레코드를 만든다.
//
// 시나리오:
//   1. 신규 이메일 회원가입
//   2. 내 사주를 Python 엔진으로 실제 계산, 귀인지도 생성
//   3. 지인 1명을 DIRECT로 등록(생년월일 A) — 관계유형/점수 기록
//   4. 그 멤버를 광고 방식으로 해금 — llmSource/llmDetail 캐시가 생기는지 확인
//   5. PATCH로 "이름만" 수정 — 관계유형/점수/해금상태/LLM 캐시가 그대로
//      유지되는지 확인(재계산 트리거 없음 검증)
//   6. PATCH로 "생년월일"을 완전히 다른 값(B)으로 수정 — 서버가
//      (a) recalculated:true를 반환하고 (b) 관계유형/점수가 실제로
//      달라지며(또는 최소한 재계산이 실행됐으며) (c) GET maps/me에서
//      llmDetail이 사라졌는지(캐시 무효화) 확인
//   7. 해금 기록(unlock)은 여전히 유지되는지(= member.unlocked:true
//      그대로) 확인 — "이미 지불한 해금은 재해금 비용 없이 보존" 원칙 검증
//   8. 캐시가 비워진 상태에서 다시 해금 API를 부르면 새 FACT(바뀐
//      생년월일)로 llmDetail이 재생성되는지 확인
//   9. 존재하지 않는 멤버/다른 사람 지도에 대한 PATCH가 404/403으로
//      거부되는지 확인(권한/소유자 검증)
//  10. 잘못된 입력(없는 날짜, 잘못된 성별)이 400으로 거부되는지 확인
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

async function patch(path: string, body: Json, token?: string) {
  const res = await fetch(`${BASE}${path}`, {
    method: "PATCH",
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

async function signupAndLogin(label: string): Promise<{ token: string; email: string }> {
  const rid = Math.floor(Math.random() * 900000) + 100000;
  const email = `member_edit_test_${label}_${rid}@fortunefusion.app`;
  const nickname = `수정테스트${label}${rid}`;
  const password = "TestPass123!";
  const signup = await post("/api/public/auth/signup", {
    email,
    password,
    nickname,
    termsAgreed: true,
    privacyAgreed: true,
    age14Confirmed: true,
  });
  assert(signup.status === 200, `[${label}] 회원가입 성공 (status=${signup.status})`);
  const data = (signup.json as Json).data as Json;
  const token = data.token as string;
  assert(typeof token === "string" && token.length > 10, `[${label}] JWT 토큰 발급됨`);
  return { token, email };
}

async function main() {
  console.log("\n=== [1] 회원가입 + 귀인지도 생성(사용자 A) ===");
  const a = await signupAndLogin("a");

  const ownerSaju = await calculateSajuViaPython({
    year: 1990,
    month: 5,
    day: 15,
    hour: 10,
    minute: 30,
    gender: "male",
    isLunar: false,
    timeUnknown: false,
  });
  const mapCreate = await post(
    "/api/public/guinji/maps",
    { gender: "male", saju: ownerSaju.guinjiSajuInput },
    a.token,
  );
  assert(mapCreate.status === 200 || mapCreate.status === 201, `지도 생성 성공 (status=${mapCreate.status})`);
  const mapId = ((mapCreate.json as Json).data as Json).mapId as string;
  assert(typeof mapId === "string" && mapId.startsWith("gm_"), `mapId 발급됨: ${mapId}`);

  console.log("\n=== [2] 지인 1명 DIRECT 등록(생년월일 A=1988-02-03) ===");
  const addRes = await post(
    `/api/public/guinji/maps/${mapId}/members/direct`,
    {
      name: "원래이름",
      gender: "female",
      solarLunar: "solar",
      birthDate: "1988-02-03",
      birthTime: "14:30",
    },
    a.token,
  );
  assert(addRes.status === 200 || addRes.status === 201, `멤버 등록 성공 (status=${addRes.status})`);
  const addData = (addRes.json as Json).data as Json;
  const memberId = addData.memberId as string;
  assert(typeof memberId === "string" && memberId.startsWith("m_"), `memberId 발급됨: ${memberId}`);
  const relBefore = addData.relationship as Json;
  const relationTypeBefore = relBefore.relationType as string;
  const scoreBefore = relBefore.chemistryScore as number;
  console.log(`   등록 직후: relationType=${relationTypeBefore} chemistryScore=${scoreBefore}`);

  console.log("\n=== [3] 광고 방식으로 해금 — llmDetail 캐시 생성 확인 ===");
  const unlockRes = await post(
    "/api/public/guinji/unlocks",
    { memberId, method: "ad" },
    a.token,
  );
  assert(unlockRes.status === 200, `해금 성공 (status=${unlockRes.status})`);
  const unlockData = (unlockRes.json as Json).data as Json;
  assert((unlockData.unlocked as boolean) === true, "unlocked:true");
  const llmSourceBefore = unlockData.llmSource as string | undefined;
  console.log(`   llmSource=${llmSourceBefore}`);

  console.log("\n=== [4] GET maps/me — 해금 전/수정 전 상태 스냅샷 ===");
  const meBefore = await get("/api/public/guinji/maps/me", a.token);
  assert(meBefore.status === 200, `maps/me 조회 성공 (status=${meBefore.status})`);
  const meBeforeData = (meBefore.json as Json).data as Json;
  const relsBefore = meBeforeData.relationships as Json[];
  const relBeforeRow = relsBefore.find((r) => r.memberId === memberId);
  assert(!!relBeforeRow, "수정 전 relationships에 해당 멤버 row 존재");
  const llmDetailBefore = relBeforeRow!.llmDetail as Json | null | undefined;
  assert(
    llmDetailBefore != null && typeof (llmDetailBefore as Json).summary === "string",
    "수정 전: llmDetail 캐시가 실제로 존재함(summary 필드 포함)",
  );

  console.log("\n=== [5] PATCH로 '이름만' 수정 — 재계산 트리거 없어야 함 ===");
  const patchNameOnly = await patch(
    `/api/public/guinji/maps/${mapId}/members/${memberId}`,
    { name: "새이름으로변경" },
    a.token,
  );
  assert(patchNameOnly.status === 200, `이름만 수정 성공 (status=${patchNameOnly.status})`);
  const patchNameData = (patchNameOnly.json as Json).data as Json;
  assert(patchNameData.name === "새이름으로변경", `응답 name이 즉시 반영됨: ${patchNameData.name}`);
  assert((patchNameData.recalculated as boolean) === false, "이름만 수정 시 recalculated:false(재계산 안 함)");
  const relAfterNameOnly = patchNameData.relationship as Json | null;
  assert(
    relAfterNameOnly !== null && relAfterNameOnly.relationType === relationTypeBefore,
    `이름만 수정 후 relationType 그대로 유지됨: ${relAfterNameOnly?.relationType}`,
  );
  assert(
    relAfterNameOnly !== null && relAfterNameOnly.chemistryScore === scoreBefore,
    `이름만 수정 후 chemistryScore 그대로 유지됨: ${relAfterNameOnly?.chemistryScore}`,
  );

  // 이름만 바꾼 뒤에도 llmDetail 캐시가 그대로 살아있는지 maps/me로 재확인.
  const meAfterNameOnly = await get("/api/public/guinji/maps/me", a.token);
  const meAfterNameOnlyData = (meAfterNameOnly.json as Json).data as Json;
  const relsAfterNameOnly = meAfterNameOnlyData.relationships as Json[];
  const relAfterNameOnlyRow = relsAfterNameOnly.find((r) => r.memberId === memberId);
  const llmDetailAfterNameOnly = relAfterNameOnlyRow!.llmDetail as Json | null | undefined;
  assert(
    llmDetailAfterNameOnly != null &&
      (llmDetailAfterNameOnly as Json).summary === (llmDetailBefore as Json).summary,
    "이름만 수정 후 llmDetail 캐시가 완전히 그대로 유지됨(summary 텍스트까지 동일)",
  );

  console.log("\n=== [6] PATCH로 '생년월일'을 다른 값(B=1999-09-05)으로 수정 — 재계산 트리거돼야 함 ===");
  const patchBirth = await patch(
    `/api/public/guinji/maps/${mapId}/members/${memberId}`,
    { birthDate: "1999-09-05" },
    a.token,
  );
  assert(patchBirth.status === 200, `생년월일 수정 성공 (status=${patchBirth.status})`);
  const patchBirthData = (patchBirth.json as Json).data as Json;
  assert((patchBirthData.recalculated as boolean) === true, "생년월일 수정 시 recalculated:true(재계산 함)");
  assert(patchBirthData.birthDate === "1999-09-05", `응답 birthDate가 새 값으로 반영됨: ${patchBirthData.birthDate}`);
  const relAfterBirth = patchBirthData.relationship as Json;
  console.log(
    `   재계산 후: relationType=${relAfterBirth.relationType} chemistryScore=${relAfterBirth.chemistryScore} ` +
      `(수정 전: relationType=${relationTypeBefore} chemistryScore=${scoreBefore})`,
  );
  // 생년월일이 완전히 다른 값으로 바뀌었으므로 서버가 실제로 새 사주를
  // 계산했다는 증거로 ohaengEvidence가 존재해야 한다(값 자체는 우연히
  // 같을 수도 있으므로 "재계산이 실행됐다"는 것은 recalculated:true +
  // ohaengEvidence 존재로 검증한다 — 타입이 어쩌다 같더라도 실패로
  // 치지 않는다, 결정론적 엔진이 실제로 다른 입력을 받았다는 사실 자체가
  // 핵심 검증 대상).
  assert(
    relAfterBirth.ohaengEvidence != null && typeof relAfterBirth.ohaengEvidence === "object",
    "재계산된 관계에 ohaengEvidence(실제 엔진 산출물)가 포함됨",
  );

  console.log("\n=== [7] GET maps/me — LLM 캐시가 무효화(null)됐는지 확인 ===");
  const meAfterBirth = await get("/api/public/guinji/maps/me", a.token);
  assert(meAfterBirth.status === 200, `maps/me 재조회 성공 (status=${meAfterBirth.status})`);
  const meAfterBirthData = (meAfterBirth.json as Json).data as Json;
  const membersAfterBirth = meAfterBirthData.members as Json[];
  const memberAfterBirthRow = membersAfterBirth.find((m) => m.memberId === memberId);
  assert(!!memberAfterBirthRow, "수정 후 members 목록에 해당 멤버 row 존재");
  assert(memberAfterBirthRow!.birthDate === "1999-09-05", "members 목록의 birthDate도 새 값으로 갱신됨");
  assert(
    (memberAfterBirthRow!.unlocked as boolean) === true,
    "생년월일이 바뀌어도 unlocked:true 그대로 유지됨(= 해금 기록 보존, 재결제 요구 안 함)",
  );

  const relsAfterBirth = meAfterBirthData.relationships as Json[];
  const relAfterBirthRow = relsAfterBirth.find((r) => r.memberId === memberId);
  assert(!!relAfterBirthRow, "수정 후 relationships에 해당 멤버 row 존재");
  const llmDetailAfterBirth = relAfterBirthRow!.llmDetail as Json | null | undefined;
  assert(
    llmDetailAfterBirth == null,
    `생년월일 수정 후 llmDetail 캐시가 null로 무효화됨(실제: ${JSON.stringify(llmDetailAfterBirth)})`,
  );
  const llmSourceAfterBirth = relAfterBirthRow!.llmSource as string | null | undefined;
  assert(
    llmSourceAfterBirth == null,
    `생년월일 수정 후 llmSource도 null로 무효화됨(실제: ${llmSourceAfterBirth})`,
  );

  console.log("\n=== [8] 재해금 시도 — 이미 unlocked:true이므로 결제 없이 새 FACT로 llmDetail 재생성 확인 ===");
  const reUnlock = await post(
    "/api/public/guinji/unlocks",
    { memberId, method: "ad" },
    a.token,
  );
  console.log(`   재해금 응답 status=${reUnlock.status}`);
  assert(reUnlock.status === 200, `재해금(또는 재조회) 호출 성공 (status=${reUnlock.status})`);
  const reUnlockData = (reUnlock.json as Json).data as Json;
  const llmSourceReUnlock = reUnlockData.llmSource as string | undefined;
  console.log(`   재해금 llmSource=${llmSourceReUnlock}`);
  assert(
    reUnlockData.detail != null && typeof (reUnlockData.detail as Json).summary === "string",
    "재해금 응답에 새 10장 풀이(detail.summary)가 실제로 생성됨",
  );
  // 새로 생성된 텍스트는 이전 캐시(1988년생 기준)와 달라야 정상이다 —
  // 완전히 다른 생년월일(1999년생)로 바뀌었으므로 FACT 자체가 다르다.
  const newSummary = (reUnlockData.detail as Json).summary as string;
  const oldSummary = (llmDetailBefore as Json).summary as string;
  assert(
    newSummary !== oldSummary,
    "재생성된 summary 텍스트가 수정 전 캐시 텍스트와 다름(새 FACT로 재생성됐다는 증거)",
  );

  console.log("\n=== [9] 권한/존재성 검증 — 다른 사용자가 A의 멤버를 PATCH 시도하면 403 ===");
  const b = await signupAndLogin("b");
  const patchByOther = await patch(
    `/api/public/guinji/maps/${mapId}/members/${memberId}`,
    { name: "해킹시도" },
    b.token,
  );
  assert(patchByOther.status === 403, `타인의 PATCH 시도는 403으로 거부됨 (실제: ${patchByOther.status})`);

  console.log("\n=== [9-b] 존재하지 않는 memberId에 대한 PATCH는 404 ===");
  const patchNotFound = await patch(
    `/api/public/guinji/maps/${mapId}/members/m_999999999`,
    { name: "유령멤버" },
    a.token,
  );
  assert(patchNotFound.status === 404, `존재하지 않는 멤버 PATCH는 404 (실제: ${patchNotFound.status})`);

  console.log("\n=== [10] 입력값 검증 — 잘못된 성별/존재하지 않는 날짜는 400 ===");
  const patchBadGender = await patch(
    `/api/public/guinji/maps/${mapId}/members/${memberId}`,
    { gender: "robot" },
    a.token,
  );
  assert(patchBadGender.status === 400, `잘못된 성별 값은 400으로 거부됨 (실제: ${patchBadGender.status})`);

  const patchBadDate = await patch(
    `/api/public/guinji/maps/${mapId}/members/${memberId}`,
    { birthDate: "2023-02-30" }, // 2월 30일은 존재하지 않음
    a.token,
  );
  assert(patchBadDate.status === 400, `존재하지 않는 날짜(2/30)는 400으로 거부됨 (실제: ${patchBadDate.status})`);

  console.log("\n🎉 모든 멤버 정보 수정 E2E 검증 통과");
  console.log(`   (테스트 계정: ${a.email} / mapId=${mapId} / memberId=${memberId})`);
}

main().catch((e) => {
  console.error("\n💥 테스트 실패:", e);
  process.exitCode = 1;
});
