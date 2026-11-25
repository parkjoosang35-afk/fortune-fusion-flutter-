// [귀인지도 회원가입 및 통합 사주 프로필 시스템 — PART 3-2/3] HTTP 레벨
// 통합 테스트 — 실제 실행 중인 Next.js 서버에 PATCH /api/public/auth/profile을
// 호출해 다음을 확인한다:
//  1) 최초 입력은 쿼터를 소비하지 않는다(sajuRev/profileVersion 증가 없음)
//  2) 사주 영향 필드 수정은 sajuRev/profileVersion을 1씩 올린다
//  3) 사주와 무관한 필드(닉네임)만 수정하면 sajuRev/profileVersion이
//     그대로 유지된다
//  4) 설정한 한도(SystemSetting saju_birth_edit_limit_30d)를 넘는 수정은
//     429 SAJU_EDIT_LIMIT_EXCEEDED로 거부되고, DB 상태도 그대로 유지된다
// scripts/dev-test-birth-date-validator-http.ts와 동일 패턴(server-only
// 우회, JWT 재서명)을 따른다.
import "dotenv/config";
import { prisma } from "../src/lib/db";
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

const BASE_URL = process.env.TEST_BASE_URL ?? "http://localhost:3100";
const ENDPOINT = `${BASE_URL}/api/public/auth/profile`;
const TEST_EMAIL = "saju-abuse-guard-test@example.com";
const LIMIT_SETTING_KEY = "saju_birth_edit_limit_30d";

let pass = 0;
let fail = 0;

async function ensureTestUser() {
  // 매 실행마다 프로필/설정을 초기 상태로 되돌려 테스트 반복 실행이
  // 가능하게 한다(이전 실행의 쿼터 소비 상태가 남아있으면 안 됨).
  await prisma.userProfile.deleteMany({ where: { user: { email: TEST_EMAIL } } });
  const user = await prisma.user.upsert({
    where: { email: TEST_EMAIL },
    update: {},
    create: {
      email: TEST_EMAIL,
      nickname: `saju_guard_tester_${Date.now()}`,
      passwordHash: "test-only-hash",
      status: "active",
    },
  });
  // 테스트 한도를 2회로 고정해 반복 PATCH만으로 초과 케이스를 빠르게 재현.
  await prisma.systemSetting.upsert({
    where: { key: LIMIT_SETTING_KEY },
    update: { value: JSON.stringify(2), status: "active" },
    create: { key: LIMIT_SETTING_KEY, value: JSON.stringify(2), status: "active" },
  });
  return user;
}

async function patchProfile(token: string, body: Record<string, unknown>) {
  const res = await fetch(ENDPOINT, {
    method: "PATCH",
    headers: { "Content-Type": "application/json", Authorization: `Bearer ${token}` },
    body: JSON.stringify(body),
  });
  const json = await res.json();
  return { status: res.status, json };
}

function check(label: string, cond: boolean, detail?: unknown) {
  if (cond) {
    console.log(`✅ ${label}`);
    pass++;
  } else {
    console.error(`❌ ${label}`, detail ?? "");
    fail++;
  }
}

async function main() {
  console.log(`=== HTTP 통합 테스트: 사주 수정 어뷰징 가드 / profileVersion / sajuRev ===\n`);

  const user = await ensureTestUser();
  const token = await signUserToken({ userId: user.id, nickname: user.nickname });

  // 1) 최초 입력 — 쿼터 소비 없음
  const r1 = await patchProfile(token, {
    birth_date: "1990-01-01",
    is_lunar: false,
    gender: "female",
  });
  check("최초 입력 → 200 성공", r1.status === 200, r1.json);
  let profile = await prisma.userProfile.findUnique({ where: { userId: user.id } });
  check(
    "최초 입력은 sajuRev=1, profileVersion=1 유지(쿼터 미소비)",
    profile?.sajuRev === 1 && profile?.profileVersion === 1,
    profile
  );
  check("최초 입력 후 birthEditCount30d=0", profile?.birthEditCount30d === 0, profile);

  // 2) 사주 영향 필드 수정(1회차) — sajuRev/profileVersion 1 증가, 쿼터 1 소비
  const r2 = await patchProfile(token, { birth_date: "1990-01-02" });
  check("1차 수정 → 200 성공", r2.status === 200, r2.json);
  profile = await prisma.userProfile.findUnique({ where: { userId: user.id } });
  check(
    "1차 수정 후 sajuRev=2, profileVersion=2",
    profile?.sajuRev === 2 && profile?.profileVersion === 2,
    profile
  );
  check("1차 수정 후 birthEditCount30d=1", profile?.birthEditCount30d === 1, profile);

  // 3) 사주와 무관한 필드(닉네임)만 수정 — sajuRev/profileVersion 변화 없음
  const r3 = await patchProfile(token, { nickname: `${user.nickname}_renamed` });
  check("닉네임만 수정 → 200 성공", r3.status === 200, r3.json);
  profile = await prisma.userProfile.findUnique({ where: { userId: user.id } });
  check(
    "닉네임만 수정 시 sajuRev/profileVersion 그대로(변화 없음)",
    profile?.sajuRev === 2 && profile?.profileVersion === 2,
    profile
  );
  check(
    "닉네임만 수정 시 birthEditCount30d 그대로(쿼터 미소비)",
    profile?.birthEditCount30d === 1,
    profile
  );

  // 4) 사주 영향 필드 수정(2회차, 설정 한도 2에 도달) — 아직 허용
  const r4 = await patchProfile(token, { birth_date: "1990-01-03" });
  check("2차 수정(한도 도달) → 200 성공", r4.status === 200, r4.json);
  profile = await prisma.userProfile.findUnique({ where: { userId: user.id } });
  check("2차 수정 후 birthEditCount30d=2", profile?.birthEditCount30d === 2, profile);

  // 5) 사주 영향 필드 수정(3회차, 한도 초과) — 429로 거부되고 DB는 그대로
  const r5 = await patchProfile(token, { birth_date: "1990-01-04" });
  check(
    "3차 수정(한도 초과) → 429 SAJU_EDIT_LIMIT_EXCEEDED",
    r5.status === 429 && r5.json.reason === "SAJU_EDIT_LIMIT_EXCEEDED",
    r5.json
  );
  const afterReject = await prisma.userProfile.findUnique({ where: { userId: user.id } });
  check(
    "거부 후에도 기존 값(1990-01-03) 그대로 유지, sajuRev/count 변화 없음",
    afterReject?.birthDate === "1990-01-03" &&
      afterReject?.sajuRev === 3 &&
      afterReject?.birthEditCount30d === 2,
    afterReject
  );

  console.log(`\n=== 결과: ${pass}개 통과 / ${fail}개 실패 ===`);
  if (fail > 0) {
    console.error("❌ 일부 통합 테스트 실패");
    process.exitCode = 1;
  } else {
    console.log("✅ 사주 수정 어뷰징 가드 / profileVersion / sajuRev 통합 테스트 전체 통과");
  }

  // 테스트 후 정리: 한도 설정을 비활성화해 다른 테스트/실제 운영에 영향 없게 함.
  await prisma.systemSetting.updateMany({
    where: { key: LIMIT_SETTING_KEY },
    data: { status: "inactive" },
  });
  await prisma.$disconnect();
}

main().catch((e) => {
  console.error("스크립트 실행 중 오류:", e);
  process.exit(1);
});
