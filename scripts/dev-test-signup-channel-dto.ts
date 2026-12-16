// [마이페이지 — 가입 경로 표시] toUserDto()에 signupChannel 필드를 추가한
// 변경 검증. Flutter 쪽(UserModel.signupChannel/signupChannelLabel,
// settings_screen_v3.dart "가입 방법" 행)은 이미 구현되어 있었으나, 서버
// toUserDto()가 이 필드를 응답에 전혀 포함하지 않아 항상 기본값("app")으로만
// 보이던 갭을 메운 변경이다. /signup(app), /me(kakao/google 시드 계정) 3개
// 경로 모두에서 signup_channel이 실제 DB 값대로 내려오는지 실 서버로 확인한다.
//
// 실행: npx tsx scripts/dev-test-signup-channel-dto.ts
import { prisma } from "../src/lib/db";
import { SignJWT } from "jose";

const secretKey = process.env.SESSION_SECRET;
if (!secretKey) throw new Error("SESSION_SECRET 환경변수가 필요합니다(.env 확인).");
const encodedKey = new TextEncoder().encode(secretKey);

async function signUserToken(userId: number, nickname: string): Promise<string> {
  return new SignJWT({ userId, nickname })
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

async function main() {
  console.log("=== signup_channel DTO 반영 검증 ===\n");
  const stamp = Date.now();

  // ── TEST 1: 이메일(app) 가입 — /signup 응답에 signup_channel="app" ──
  console.log("TEST 1: 이메일 가입(/signup) 응답에 signup_channel='app'");
  const signupRes = await fetch(`${BASE_URL}/api/public/auth/signup`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      email: `sc_dto_app_${stamp}@example.test`,
      password: "testpass123",
      nickname: `가입경로DTO앱${stamp}`,
      termsAgreed: true,
      privacyAgreed: true,
      age14Confirmed: true,
    }),
  });
  const signupJson = (await signupRes.json()) as { data?: { user?: { signup_channel?: string } } };
  assert(signupRes.status === 200, `/signup 200 (실제 ${signupRes.status})`);
  assert(
    signupJson.data?.user?.signup_channel === "app",
    `signup_channel === "app" (실제: ${signupJson.data?.user?.signup_channel})`,
  );

  // ── TEST 2/3: kakao/google 시드 계정 — /me 응답에 각 provider 값 ──
  console.log("\nTEST 2/3: kakao/google 가입 계정의 /me 응답 signup_channel 일치");
  const kakaoUser = await prisma.user.create({
    data: {
      email: `sc_dto_kakao_${stamp}@example.test`,
      nickname: `가입경로DTO카카오${stamp}`,
      kakaoId: `kakao_dto_${stamp}`,
      signupChannel: "kakao",
      status: "active",
    },
  });
  const googleUser = await prisma.user.create({
    data: {
      email: `sc_dto_google_${stamp}@example.test`,
      nickname: `가입경로DTO구글${stamp}`,
      googleId: `google_dto_${stamp}`,
      signupChannel: "google",
      status: "active",
    },
  });

  for (const [label, user] of [
    ["kakao", kakaoUser],
    ["google", googleUser],
  ] as const) {
    const token = await signUserToken(user.id, user.nickname);
    const res = await fetch(`${BASE_URL}/api/public/auth/me`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    const json = (await res.json()) as { data?: { user?: { signup_channel?: string } } };
    assert(res.status === 200, `[${label}] /me 200 (실제 ${res.status})`);
    assert(
      json.data?.user?.signup_channel === label,
      `[${label}] signup_channel === "${label}" (실제: ${json.data?.user?.signup_channel})`,
    );
  }

  // ── TEST 4: 레거시/알 수 없는 signupChannel 값도 원본 그대로 통과 ──
  // (Flutter UserModel.signupChannelLabel이 "기타"로 방어적 표기하므로,
  // 서버는 가공 없이 원본값을 그대로 내려주기만 하면 된다.)
  console.log("\nTEST 4: 알 수 없는 signupChannel(레거시 'internal_check') 값도 원본 그대로 통과");
  const legacyUser = await prisma.user.create({
    data: {
      email: `sc_dto_legacy_${stamp}@example.test`,
      nickname: `가입경로DTO레거시${stamp}`,
      signupChannel: "internal_check",
      status: "active",
    },
  });
  const legacyToken = await signUserToken(legacyUser.id, legacyUser.nickname);
  const legacyRes = await fetch(`${BASE_URL}/api/public/auth/me`, {
    headers: { Authorization: `Bearer ${legacyToken}` },
  });
  const legacyJson = (await legacyRes.json()) as { data?: { user?: { signup_channel?: string } } };
  assert(
    legacyJson.data?.user?.signup_channel === "internal_check",
    `알 수 없는 값도 원본 그대로 통과(가공 없음) (실제: ${legacyJson.data?.user?.signup_channel})`,
  );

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
