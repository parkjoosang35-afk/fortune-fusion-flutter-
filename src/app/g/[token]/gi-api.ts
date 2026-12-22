// [2026-12, 진짜 1:1 포팅 — guinji_invite_nextjs/lib/api.js]
//
// README §4 "API 연결 — lib/api.js만 수정": 화면 코드는 건드리지 않고 이
// 파일의 매핑 부분만 실제 admin_web 엔드포인트에 맞춘다. 핸드오프 원본은
// `GET /g/{token}` + `/profile` + `/relation-summary` 3개 호출을
// getInvite() 안에서 병렬로 묶지만, admin_web의 실제 `GET /api/public/
// guinji/g/[token]`은 requireUser()로 로그인을 강제하는 라우트라 이
// 익명 랜딩에서는 호출할 수 없다(page.tsx 상단 주석 참고). 따라서
// 로그인 불필요한 `/profile`(ownerName+characterType)과
// `/relation-summary`(counts)만 호출하고, "토큰 자체가 유효한가"는 그 두
// 응답의 404로 판정한다 — 핸드오프의 함수 시그니처·반환 모양은 그대로
// 유지한다(컴포넌트는 이 파일만 보고 동작).
//
// [appLink/storeLink — 실제 값으로 교체] 핸드오프 원본은 데모용 placeholder
// (`sintong://g/{token}`, PLAY_PACKAGE 환경변수)였다. 실제 앱은
// AndroidManifest.xml에 `guinjido://g/{token}`(scheme=guinjido, host=g)
// 커스텀 딥링크를 등록해 두었고, Play 스토어 링크는 기존 `/r/[id]` 공유
// 랜딩(`shared-result-view.tsx`)이 이미 쓰고 있는
// `com.guinjido.app`(AndroidManifest 주석상 Play Console 등록 패키지명,
// applicationId=com.fortunefusion.fortune과는 별개 — 변경 이력 없음)를
// 그대로 재사용한다.
export interface GiInvite {
  // [Plan B — 1회용 초대 토큰, 2026-12] "used"는 신규 상태: 이 초대
  // 티켓으로 이미 누군가(보통 받는 사람 본인)가 참여를 완료해 잠긴
  // 상태를 뜻한다("expired"=링크 자체가 만료/중단/존재하지 않음과 구분).
  status: "ok" | "expired" | "used";
  host: { name: string; gender?: "M" | "F" | null; birthYear?: number | null };
  counts: Record<string, number>;
  total: number;
}

export interface GiJoinResult {
  relationType: string;
  chemistryScore: number;
  grade?: string;
  reasons?: [string, string][] | null;
  // [Plan B — 복주머니 리퍼럴 보상] 참여가 "새로" 완료된 경우에만 값이
  // 있다. "내 지도 만들기" 버튼 URL에 ?ic={claimToken}으로 실어 보내면,
  // 48시간 이내 설치+회원가입 시 1000 복주머니가 지급된다.
  claimToken?: string | null;
}

import { gradeOf } from "./gi-types";

// [서버-클라이언트 양쪽 호출 문제 해결] 핸드오프 원본 page.jsx는 서버
// 컴포넌트 안에서 getInvite(token)을 직접 await한다. 상대경로 fetch()는
// 브라우저(클라이언트)에서는 현재 origin으로 자동 해석되지만, Next.js 서버
// 컴포넌트/Node 런타임에는 암묵적 base가 없어 상대경로 fetch가 실패한다.
// 기존 page.tsx의 generateMetadata()가 OG 이미지 URL을 만들 때 이미 쓰고
// 있는 `process.env.PUBLIC_BASE_URL ?? "http://localhost:3000"` 패턴을
// 그대로 재사용해, 서버에서 호출될 때만 절대 URL을 붙인다(브라우저에서
// 호출될 때는 빈 문자열이라 기존처럼 상대경로로 동작 — 두 경우 모두 지원).
const BASE = typeof window === "undefined" ? (process.env.PUBLIC_BASE_URL ?? "http://localhost:3000") : "";
const API = `${BASE}/api/public/guinji`;

export async function getInvite(token: string): Promise<GiInvite> {
  const opt: RequestInit = { cache: "no-store" };
  const [profileRes, summaryRes] = await Promise.all([
    fetch(`${API}/g/${token}/profile`, opt),
    fetch(`${API}/g/${token}/relation-summary`, opt),
  ]);
  if (!profileRes.ok || !summaryRes.ok) return { status: "expired", host: { name: "" }, counts: {}, total: 0 };

  const profileJson = await profileRes.json();
  const summaryJson = await summaryRes.json();
  if (!profileJson.success || !summaryJson.success) return { status: "expired", host: { name: "" }, counts: {}, total: 0 };

  // [2026-12, 중앙 얼굴 성별 반영 — 사용자 지시: "중앙 얼굴이 항상
  // 여성으로 고정되는 문제까지 함께 수정 / 초대한 사람에 성별로 가는게
  // 맞는거지"] /profile 라우트가 이제 ownerGender("male"|"female"|null)를
  // 추가로 내려준다(profile/route.ts "화이트리스트 원칙 4번" 참고).
  // birthYear는 여전히 절대 내려주지 않는다 — charFace()는 연령대
  // 밴드(bandOf) 계산에 birthYear가 필요한데, 호스트 쪽은 이 값이 항상
  // null이라 성별만 반영되고 연령대는 중립(20대) 밴드로 고정된다. 이는
  // "성별만 공개, 생년월일은 비공개" 원칙과 일치하는 의도된 동작이다.
  const hostGender: "M" | "F" | null =
    profileJson.data?.ownerGender === "male" ? "M" : profileJson.data?.ownerGender === "female" ? "F" : null;

  const counts: Record<string, number> = summaryJson.data?.counts || {};
  const total: number = summaryJson.data?.total ?? Object.values(counts).reduce((a: number, b) => a + (Number(b) || 0), 0);

  return {
    status: "ok",
    host: { name: profileJson.data?.ownerName || "", gender: hostGender, birthYear: null },
    counts,
    total,
  };
}

export interface JoinFormInput {
  name: string;
  gender: "M" | "F" | "";
  year: number;
  month: number;
  day: number;
  calendar: "solar" | "lunar" | "leap";
  hour: number | null;
  minute: number | null;
  timeUnknown: boolean;
  agree: boolean;
}

export async function joinInvite(token: string, form: JoinFormInput): Promise<GiJoinResult> {
  // [필드명 매핑 — 여기만 실제 계약에 맞춤] 핸드오프 폼 모양
  // {name,gender:'F'|'M',year,month,day,calendar,hour,minute,timeUnknown,agree}
  // → 실제 POST /api/public/guinji/g/{token}/join 바디
  // {name,birthDate,calendarType,birthTime,gender:'male'|'female',agreePolicy,agreeAge14}.
  const birthDate = `${String(form.year).padStart(4, "0")}-${String(form.month).padStart(2, "0")}-${String(form.day).padStart(2, "0")}`;
  const body = {
    name: form.name,
    birthDate,
    calendarType: form.calendar === "solar" ? "solar" : "lunar",
    birthTime: form.timeUnknown || form.hour == null || form.minute == null
      ? null
      : `${String(form.hour).padStart(2, "0")}:${String(form.minute).padStart(2, "0")}`,
    gender: form.gender === "M" ? "male" : "female",
    agreePolicy: form.agree,
    agreeAge14: form.agree,
  };

  const res = await fetch(`${API}/g/${token}/join`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(body),
  });

  if (res.status === 410 || res.status === 404) {
    throw Object.assign(new Error("expired"), { code: "expired" });
  }
  if (!res.ok) throw new Error("join_failed");

  const json = await res.json();
  if (!json.success) throw new Error(json.error || "join_failed");

  // [등급 비노출 원칙과의 접점] 실제 서버 응답에는 grade 필드가 없다
  // (join/route.ts는 relationType·chemistryScore·ohaengEvidence만 반환).
  // 핸드오프의 gradeOf(score)로 여기서 계산해 채워 넣는다 — ScoreRing이
  // 원점수를 그대로 그리는 문제는 parts.tsx 포팅 쪽에서 별도로 플래그한다.
  const score: number = json.data.chemistryScore;
  return {
    relationType: json.data.relationType,
    chemistryScore: score,
    grade: gradeOf(score),
    reasons: null, // 실제 서버는 [[step,text]] 형태의 reasons를 내려주지 않음 → REASONS[code] 기본 문구로 폴백
    // [Plan B — 복주머니 리퍼럴 보상] 참여가 새로 완료된 경우에만 값이
    // 있다(idempotent 재사용/발급 실패 시 null).
    claimToken: json.data.claimToken ?? null,
  };
}

/** 실제 앱 커스텀 딥링크 — AndroidManifest.xml `scheme=guinjido host=g` */
export const appLink = (token: string) => `guinjido://g/${token}`;
/** 실제 Play 스토어 링크 — `/r/[id]` 공유 랜딩이 쓰는 것과 동일 패키지명 */
export const storeLink = (_token: string) => `https://play.google.com/store/apps/details?id=com.guinjido.app`;
