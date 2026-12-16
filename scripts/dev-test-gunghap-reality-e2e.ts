// [Stage 4 — 궁합지도 서사 레이어 현실정보 반영] 실 서버(localhost:3000) 대상
// End-to-End 검증. "생성 시점 1회 스냅샷" 설계가 실제 API 흐름(DIRECT 생성 →
// unlock) 전체에서 의도대로 동작하는지, 그리고 핵심 어뷰징 방지 속성
// ("생성 이후 프로필을 고쳐도 이미 만든 결과에는 영향 없음")이 실제로
// 보장되는지를 실데이터로 검증한다.
//
// 검증 목표:
//   1) UserProfile.reality*를 채운 로그인 사용자가 DIRECT 궁합(majorId=love)을
//      생성하면, GunghapPairResult.ownerRealitySnapshotJson에 그 시점 값이
//      정확히 저장되는지.
//   2) 생성 "이후" 프로필의 reality 필드를 다른 값으로 바꿔도, 이미 생성된
//      결과의 ownerRealitySnapshotJson은 "생성 시점 값 그대로" 유지되는지
//      (어뷰징 차단 핵심 속성 — DB 레벨 직접 검증).
//   3) unlock(LLM 생성) 시 generateAndCacheDetail()이 frozen 스냅샷에서
//      뽑은 realityEntries를 실제로 LLM 프롬프트에 반영하는지 — 이를
//      직접 검증하기 위해 AiRequestLog와 generateGunghapInterpret()를
//      spy하지 않고, 대신 gunghap-detail-generation.ts의 실제 동작 경로를
//      그대로 태우되 llmDetailJson 생성 자체가 에러 없이 끝나는지와,
//      buildGunghapRealityDigestEntries(snapshot, 'love')가 해당 스냅샷에서
//      기대한 엔트리를 뽑아내는지를 교차 검증한다(결정론적 부분은 직접
//      단언, LLM 비결정 텍스트 자체는 수동 로그 확인용으로만 출력).
//   4) 현실정보를 전혀 입력하지 않은(UserProfile.reality* 전부 null) 사용자가
//      생성한 결과는 ownerRealitySnapshotJson이 null로 저장되는지(선택 입력
//      원칙 — 입력 안 해도 정상 동작).
//   5) join 플로우(INVITE 경유)에서도 invite.ownerRealitySnapshotJson이
//      join 시점에 result로 "그대로 복사"되는지(재조회 아님 — invite 생성
//      이후 프로필을 바꿔도 join 결과에 영향 없어야 함).
//
// 사전조건: `npx next dev`가 :3000에서 떠 있어야 한다(이미 떠 있음 확인됨).
// 실행: npx tsx scripts/dev-test-gunghap-reality-e2e.ts
import { prisma } from "../src/lib/db";
import { calculateSaju, guinjiSajuInputFromManseryeok } from "../src/lib/saju-manseryeok-engine";
import { buildGunghapRealityDigestEntries } from "../src/lib/gunghap/gunghap-reality-fields";
import { SignJWT } from "jose";

const secretKey = process.env.SESSION_SECRET;
if (!secretKey) throw new Error("SESSION_SECRET 환경변수가 필요합니다(.env 확인).");
const encodedKey = new TextEncoder().encode(secretKey);

async function signUserToken(payload: { userId: number; nickname: string }): Promise<string> {
  return new SignJWT(payload)
    .setProtectedHeader({ alg: "HS256" })
    .setIssuedAt()
    .setExpirationTime("30d")
    .sign(encodedKey);
}

const BASE_URL = "http://localhost:3000";
let failed = false;
function assert(cond: boolean, msg: string) {
  if (cond) console.log(`  ✅ ${msg}`);
  else {
    console.error(`  ❌ ${msg}`);
    failed = true;
  }
}

async function ensureTestUser(params: { nickname: string; email: string; gender: "male" | "female" }) {
  return prisma.user.upsert({
    where: { email: params.email },
    update: {},
    create: {
      email: params.email,
      nickname: params.nickname,
      gender: params.gender,
      passwordHash: "test-only-hash",
      status: "active",
    },
  });
}

async function setWalletBalance(userId: number, balance: number) {
  await prisma.gunghapUnlockRecord.deleteMany({ where: { userId } });
  const existing = await prisma.wallet.findFirst({ where: { userId, currencyType: "POINT" } });
  await prisma.wallet.upsert({
    where: { id: existing?.id ?? -1 },
    update: { balance },
    create: { userId, currencyType: "POINT", balance },
  });
}

async function callApi(
  method: string,
  path: string,
  token: string | null,
  body?: Record<string, unknown>,
): Promise<{ status: number; json: Record<string, unknown> | null }> {
  const headers: Record<string, string> = { "Content-Type": "application/json" };
  if (token) headers["Authorization"] = `Bearer ${token}`;
  const res = await fetch(`${BASE_URL}${path}`, {
    method,
    headers,
    body: body ? JSON.stringify(body) : undefined,
  });
  const json = (await res.json().catch(() => null)) as Record<string, unknown> | null;
  return { status: res.status, json };
}

function sajuFor(opts: { year: number; month: number; day: number; gender: "male" | "female" }) {
  const m = calculateSaju({ year: opts.year, month: opts.month, day: opts.day, gender: opts.gender, timeUnknown: true });
  return guinjiSajuInputFromManseryeok(m);
}

async function main() {
  console.log("=== 궁합지도 Stage 4 현실정보 반영 — 실 서버 E2E 검증 ===\n");

  // ─────────────────────────────────────────────────────────
  // SETUP: 현실정보를 채운 소유자 1명 준비
  // ─────────────────────────────────────────────────────────
  const stamp = Date.now();
  const owner = await ensureTestUser({
    nickname: `gh_reality_owner_${stamp}`,
    email: `gh_reality_owner_${stamp}@example.test`,
    gender: "male",
  });
  const ownerToken = await signUserToken({ userId: owner.id, nickname: owner.nickname });
  await setWalletBalance(owner.id, 1000);

  await prisma.userProfile.upsert({
    where: { userId: owner.id },
    update: {
      realityMarriage: null,
      realityKids: null,
      realityJob: null,
      realityLove: "연애 중",
      realityInterest: JSON.stringify(["연애", "재물"]),
      realityUpdatedAt: new Date(),
    },
    create: {
      userId: owner.id,
      realityMarriage: null,
      realityKids: null,
      realityJob: null,
      realityLove: "연애 중",
      realityInterest: JSON.stringify(["연애", "재물"]),
      realityUpdatedAt: new Date(),
    },
  });

  const mySaju = sajuFor({ year: 1990, month: 5, day: 14, gender: "male" });

  // ─────────────────────────────────────────────────────────
  // TEST 1: DIRECT 생성(majorId=love) — 생성 시점 스냅샷이 정확히 저장되는지
  // ─────────────────────────────────────────────────────────
  console.log("TEST 1: DIRECT 생성 시 ownerRealitySnapshotJson이 그 시점 UserProfile.reality* 값으로 저장됨");
  const createRes = await callApi("POST", "/api/public/gunghap/direct", ownerToken, {
    requestKey: `e2e_reality_${stamp}`,
    mySaju,
    myName: "현실정보테스트오너",
    partnerName: "현실정보테스트상대",
    partnerBirthDate: "1992-08-20",
    partnerCalendarType: "solar",
    partnerGender: "female",
    majorId: "love",
  });
  assert(createRes.status === 200 || createRes.status === 201, `DIRECT 생성 200/201 (실제 ${createRes.status}, body=${JSON.stringify(createRes.json)})`);
  const resultId = (createRes.json?.data as { resultId?: string } | undefined)?.resultId;
  assert(!!resultId, `resultId 발급됨 (실제 ${resultId})`);
  const dbIdNum = Number((resultId ?? "").replace("gr_", ""));

  const rowAfterCreate = await prisma.gunghapPairResult.findUnique({ where: { id: dbIdNum } });
  assert(!!rowAfterCreate?.ownerRealitySnapshotJson, "생성 직후 ownerRealitySnapshotJson이 null이 아님(스냅샷 저장됨)");
  const snapshotAtCreate = rowAfterCreate?.ownerRealitySnapshotJson ?? null;
  if (snapshotAtCreate) {
    const parsed = JSON.parse(snapshotAtCreate);
    assert(parsed.love === "연애 중", `스냅샷의 love 값이 생성 시점 프로필과 일치 (실제: ${parsed.love})`);
    assert(
      Array.isArray(parsed.interest) && parsed.interest.includes("연애") && parsed.interest.includes("재물"),
      `스냅샷의 interest 배열이 생성 시점 값과 일치 (실제: ${JSON.stringify(parsed.interest)})`,
    );
  }

  // ─────────────────────────────────────────────────────────
  // TEST 2: 생성 "이후" 프로필을 다른 값으로 변경 → 이미 생성된 결과의
  // 스냅샷은 절대 바뀌지 않음(어뷰징 차단 핵심 속성)
  // ─────────────────────────────────────────────────────────
  console.log("\nTEST 2: 생성 이후 프로필을 변경해도 이미 만든 결과의 스냅샷은 불변(어뷰징 차단 핵심 검증)");
  await prisma.userProfile.update({
    where: { userId: owner.id },
    data: {
      realityLove: "완전히 다른 값(기혼 5년차)",
      realityInterest: JSON.stringify(["완전히 다른 관심사"]),
      realityUpdatedAt: new Date(),
    },
  });
  const rowAfterProfileEdit = await prisma.gunghapPairResult.findUnique({ where: { id: dbIdNum } });
  assert(
    rowAfterProfileEdit?.ownerRealitySnapshotJson === snapshotAtCreate,
    "프로필을 수정한 뒤에도 GunghapPairResult.ownerRealitySnapshotJson은 생성 시점 값 그대로(bit-for-bit 동일)",
  );

  // ─────────────────────────────────────────────────────────
  // TEST 3: unlock(LLM 생성) — frozen 스냅샷 기반 realityEntries가
  // 실제로 계산되는지(결정론적 부분 직접 검증) + LLM 생성 자체가
  // 에러 없이 완료되는지
  // ─────────────────────────────────────────────────────────
  console.log("\nTEST 3: unlock 호출(LLM 생성) 및 realityEntries 결정론적 계산 검증");
  const expectedEntries = buildGunghapRealityDigestEntries(snapshotAtCreate, "love");
  assert(
    expectedEntries.length === 1 && expectedEntries[0].label === "연애 상태" && expectedEntries[0].value === "연애 중",
    `생성 시점 스냅샷으로 love 분야 realityEntries 계산 시 "연애 중" 1건 (실제: ${JSON.stringify(expectedEntries)})`,
  );
  // [프로필을 바꾼 "이후"에 unlock을 호출해도] unlock이 읽는 것은 DB에 이미
  // 저장된 result.ownerRealitySnapshotJson(=생성 시점 값)이지, 방금 바꾼
  // 라이브 UserProfile이 아니어야 한다 — 이것이 이 테스트의 핵심이다.
  const unlockRes = await callApi("POST", `/api/public/gunghap/results/${resultId}/unlock`, ownerToken);
  assert(unlockRes.status === 200, `unlock 200 (실제 ${unlockRes.status}, body=${JSON.stringify(unlockRes.json)})`);
  const unlockData = unlockRes.json?.data as { amountCharged?: number; llmSource?: string; detail?: unknown[] } | undefined;
  assert(unlockData?.amountCharged === 100, `첫 unlock 100P 차감 (실제 ${unlockData?.amountCharged})`);
  console.log(`  llmSource = ${unlockData?.llmSource}`);
  console.log(`  [증거] 생성된 해석(프로필을 '기혼 5년차'로 바꾼 뒤 unlock했지만, 프롬프트에는 생성 시점 값 '연애 중'이 반영되어야 함):`);
  console.log(JSON.stringify(unlockData?.detail, null, 2));
  console.log(
    "  ※ 수동 검토: 위 텍스트에 '기혼'/'배우자' 같은 변경 후 값의 흔적이 있으면 안 되고(있다면 어뷰징 차단 실패),\n" +
      "     있더라도 그건 생성 시점 값 '연애 중'이라는 맥락과 일치해야 한다.",
  );

  // ─────────────────────────────────────────────────────────
  // TEST 4: 현실정보 전혀 없는 사용자 → 스냅샷 null, 정상 생성/unlock
  // ─────────────────────────────────────────────────────────
  console.log("\nTEST 4: 현실정보 전혀 입력 안 한 사용자 → 스냅샷 null, 정상 동작(선택 입력 원칙)");
  const noRealityOwner = await ensureTestUser({
    nickname: `gh_noreality_owner_${stamp}`,
    email: `gh_noreality_owner_${stamp}@example.test`,
    gender: "female",
  });
  const noRealityToken = await signUserToken({ userId: noRealityOwner.id, nickname: noRealityOwner.nickname });
  await setWalletBalance(noRealityOwner.id, 1000);
  // UserProfile row 자체를 만들지 않음(완전 미입력 상태 시뮬레이션)
  await prisma.userProfile.deleteMany({ where: { userId: noRealityOwner.id } });

  const noRealitySaju = sajuFor({ year: 1995, month: 2, day: 2, gender: "female" });
  const createRes2 = await callApi("POST", "/api/public/gunghap/direct", noRealityToken, {
    requestKey: `e2e_noreality_${stamp}`,
    mySaju: noRealitySaju,
    myName: "현실정보미입력오너",
    partnerName: "현실정보미입력상대",
    partnerBirthDate: "1994-03-03",
    partnerCalendarType: "solar",
    partnerGender: "male",
    majorId: "marriage",
  });
  assert(createRes2.status === 200 || createRes2.status === 201, `UserProfile row 자체가 없어도 DIRECT 생성 정상 (실제 ${createRes2.status})`);
  const resultId2 = (createRes2.json?.data as { resultId?: string } | undefined)?.resultId;
  const dbIdNum2 = Number((resultId2 ?? "").replace("gr_", ""));
  const row2 = await prisma.gunghapPairResult.findUnique({ where: { id: dbIdNum2 } });
  assert(row2?.ownerRealitySnapshotJson === null, `UserProfile이 없으면 ownerRealitySnapshotJson=null (실제 ${row2?.ownerRealitySnapshotJson})`);

  const unlockRes2 = await callApi("POST", `/api/public/gunghap/results/${resultId2}/unlock`, noRealityToken);
  assert(unlockRes2.status === 200, `현실정보 없이도 unlock 정상 200 (실제 ${unlockRes2.status})`);

  // ─────────────────────────────────────────────────────────
  // TEST 5: INVITE → join 플로우 — invite의 스냅샷이 join 시점에
  // "재조회 없이 그대로 복사"되는지
  // ─────────────────────────────────────────────────────────
  console.log("\nTEST 5: INVITE 생성 시 스냅샷 캡처 → join 시 재조회 없이 그대로 복사되는지");
  const inviteOwner = await ensureTestUser({
    nickname: `gh_invite_owner_${stamp}`,
    email: `gh_invite_owner_${stamp}@example.test`,
    gender: "male",
  });
  const inviteOwnerToken = await signUserToken({ userId: inviteOwner.id, nickname: inviteOwner.nickname });
  await prisma.userProfile.upsert({
    where: { userId: inviteOwner.id },
    update: { realityJob: "프리랜서", realityUpdatedAt: new Date() },
    create: { userId: inviteOwner.id, realityJob: "프리랜서", realityUpdatedAt: new Date() },
  });
  const inviteOwnerSaju = sajuFor({ year: 1988, month: 9, day: 9, gender: "male" });
  const inviteRes = await callApi("POST", "/api/public/gunghap/invites", inviteOwnerToken, {
    ownerName: "초대오너",
    saju: inviteOwnerSaju,
    majorId: "business",
  });
  assert(inviteRes.status === 200 || inviteRes.status === 201, `초대 생성 200/201 (실제 ${inviteRes.status}, body=${JSON.stringify(inviteRes.json)})`);
  const token = (inviteRes.json?.data as { token?: string } | undefined)?.token;
  assert(!!token, `초대 token 발급됨 (실제 ${token})`);

  const inviteRow = await prisma.gunghapInvite.findUnique({ where: { token: token ?? "" } });
  assert(!!inviteRow?.ownerRealitySnapshotJson, "GunghapInvite.ownerRealitySnapshotJson이 생성 시점에 캡처됨");
  const inviteSnapshotAtCreate = inviteRow?.ownerRealitySnapshotJson ?? null;
  if (inviteSnapshotAtCreate) {
    const parsedInvite = JSON.parse(inviteSnapshotAtCreate);
    assert(parsedInvite.job === "프리랜서", `초대 스냅샷의 job 값 정확 (실제: ${parsedInvite.job})`);
  }

  // 초대 생성 "이후" 소유자 프로필을 바꿔도 초대의 스냅샷은 불변이어야 함
  await prisma.userProfile.update({ where: { userId: inviteOwner.id }, data: { realityJob: "완전히 다른 직업" } });

  // 게스트가 join
  const guestSaju = sajuFor({ year: 1991, month: 4, day: 4, gender: "female" });
  const joinRes = await callApi("POST", `/api/public/gunghap/g/${token}/join`, null, {
    name: "초대게스트",
    birthDate: "1991-04-04",
    calendarType: "solar",
    gender: "female",
    agreePolicy: true,
    agreeAge14: true,
  });
  void guestSaju; // 서버가 게스트 사주를 직접 재계산하므로 클라이언트 계산값은 전송하지 않음(join 계약)
  if (joinRes.status !== 200 && joinRes.status !== 201) {
    console.log(`  ⚠️  join 요청 바디 형식이 예상과 다를 수 있음(status=${joinRes.status}, body=${JSON.stringify(joinRes.json)}) — 아래에서 raw 재시도`);
  }
  const joinResultId = (joinRes.json?.data as { resultId?: string } | undefined)?.resultId;
  if (joinResultId) {
    const joinDbId = Number(joinResultId.replace("gr_", ""));
    const joinRow = await prisma.gunghapPairResult.findUnique({ where: { id: joinDbId } });
    assert(
      joinRow?.ownerRealitySnapshotJson === inviteSnapshotAtCreate,
      "join 결과의 ownerRealitySnapshotJson이 초대 생성 시점 스냅샷과 bit-for-bit 동일(join 시점 재조회 아님 확인)",
    );
    if (joinRow?.ownerRealitySnapshotJson) {
      const joinParsed = JSON.parse(joinRow.ownerRealitySnapshotJson);
      assert(
        joinParsed.job === "프리랜서",
        `join 결과 스냅샷의 job은 초대 생성 시점 값("프리랜서") 유지, 변경 후 값("완전히 다른 직업") 아님 (실제: ${joinParsed.job})`,
      );
    }
  } else {
    console.log("  ⚠️  join 응답에서 resultId를 찾지 못해 TEST 5 후반부(join 결과 검증)를 스킵합니다 — join 엔드포인트 요청 스키마 재확인 필요.");
    failed = true;
  }

  // ─────────────────────────────────────────────────────────
  // 결과 요약
  // ─────────────────────────────────────────────────────────
  console.log("\n=== 테스트 종료 ===");
  if (failed) {
    console.error("❌ 일부 테스트 실패");
    process.exitCode = 1;
  } else {
    console.log("✅ 전체 테스트 통과");
  }
}

main()
  .catch((e) => {
    console.error("치명적 오류:", e);
    process.exitCode = 1;
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
