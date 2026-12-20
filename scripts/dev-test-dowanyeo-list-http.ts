// [정통종합사주 "13 나의 사주 보관함" 다건화 검증] GET /dowanyeo-report/list
// 로컬 dev.db에 이미 존재하는 사용자(id=1, star_traveler@example.com)의
// DowanyeoReportJob 3건(failed/success/success)을 대상으로, 신규 라우트가
// 본인 소유 전체 이력을 createdAt desc로 올바르게 반환하는지 HTTP 레벨로
// 검증한다. scripts/dev-test-saju-abuse-guard-http.ts와 동일 패턴
// (server-only 우회, JWT 재서명).
import "dotenv/config";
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

const BASE_URL = process.env.TEST_BASE_URL ?? "http://localhost:3001";
const ENDPOINT = `${BASE_URL}/api/public/premium-saju/dowanyeo-report/list`;

let pass = 0;
let fail = 0;
function check(name: string, cond: boolean, detail?: unknown) {
  if (cond) {
    pass++;
    console.log(`✅ ${name}`);
  } else {
    fail++;
    console.log(`❌ ${name}`, detail ?? "");
  }
}

async function main() {
  // 1) 인증 없이 호출 → 401 LOGIN_REQUIRED
  const resNoAuth = await fetch(ENDPOINT);
  const jsonNoAuth = await resNoAuth.json();
  check("인증 없으면 401 LOGIN_REQUIRED", resNoAuth.status === 401 && jsonNoAuth.code === "LOGIN_REQUIRED", jsonNoAuth);

  // 2) 실제 Job 3건을 가진 user id=1로 인증 → 3건 전체, createdAt desc
  const token = await signUserToken({ userId: 1, nickname: "별빛나그네" });
  const res = await fetch(ENDPOINT, { headers: { Authorization: `Bearer ${token}` } });
  const json = await res.json();
  check("200 success:true", res.status === 200 && json.success === true, json);
  const jobs = json.data?.jobs as Array<{ jobId: number; status: string; createdAt: string }> | undefined;
  check("jobs 배열, 길이 3", Array.isArray(jobs) && jobs.length === 3, jobs);
  if (jobs && jobs.length === 3) {
    check(
      "createdAt 내림차순 정렬",
      new Date(jobs[0].createdAt).getTime() >= new Date(jobs[1].createdAt).getTime() &&
        new Date(jobs[1].createdAt).getTime() >= new Date(jobs[2].createdAt).getTime(),
      jobs
    );
    const statuses = jobs.map((j) => j.status).sort();
    check("status 구성 = [failed, success, success]", JSON.stringify(statuses) === JSON.stringify(["failed", "success", "success"]), statuses);
    check("result/resultJson 필드가 목록에 없음(용량 절약)", !("result" in jobs[0]) && !("resultJson" in jobs[0]), jobs[0]);
  }

  // 3) Job이 전혀 없는 사용자(id=2) → 빈 배열(에러 아님)
  const token2 = await signUserToken({ userId: 2, nickname: "행운의사슴" });
  const res2 = await fetch(ENDPOINT, { headers: { Authorization: `Bearer ${token2}` } });
  const json2 = await res2.json();
  check("Job 없는 사용자도 200 + 빈 배열", res2.status === 200 && Array.isArray(json2.data?.jobs) && json2.data.jobs.length === 0, json2);

  console.log(`\n=== 결과: ${pass} PASS / ${fail} FAIL ===`);
  if (fail > 0) process.exit(1);
}

main().catch((e) => {
  console.error("테스트 실행 중 예외:", e);
  process.exit(1);
});
