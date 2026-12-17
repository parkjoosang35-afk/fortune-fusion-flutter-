// 일반 회원(Flutter 앱) 인증 유틸 — 관리자 세션(src/lib/session.ts, HttpOnly Cookie)과는
// 별도 체계다. Flutter 모바일 앱은 쿠키가 아닌 Bearer 토큰(JWT)을 SharedPreferences에
// 저장해 매 요청 Authorization 헤더로 전달하는 방식이 적합하다(03단계/06단계 §4.1 대응).
//
// [설계결정 - 로드맵④] 정공법(실제 서버 검증) 구축. 리프레시 토큰 없이 access token만
// 발급하고 만료(30일) 시 재로그인을 유도한다(03§9.2 과설계 방지 원칙, MVP 범위).
import "server-only";
import bcrypt from "bcryptjs";
import { SignJWT, jwtVerify } from "jose";

const USER_TOKEN_EXPIRES = "30d";

const secretKey = process.env.SESSION_SECRET;
if (!secretKey) {
  throw new Error("SESSION_SECRET 환경변수가 설정되지 않았습니다.");
}
const encodedKey = new TextEncoder().encode(secretKey);

export interface UserTokenPayload {
  userId: number;
  nickname: string;
  [key: string]: unknown;
}

export async function hashPassword(plain: string): Promise<string> {
  return bcrypt.hash(plain, 10);
}

export async function verifyPassword(
  plain: string,
  hash: string
): Promise<boolean> {
  return bcrypt.compare(plain, hash);
}

export async function signUserToken(payload: UserTokenPayload): Promise<string> {
  return new SignJWT(payload)
    .setProtectedHeader({ alg: "HS256" })
    .setIssuedAt()
    .setExpirationTime(USER_TOKEN_EXPIRES)
    .sign(encodedKey);
}

export async function verifyUserToken(
  token: string | undefined | null
): Promise<UserTokenPayload | null> {
  if (!token) return null;
  try {
    const { payload } = await jwtVerify(token, encodedKey, {
      algorithms: ["HS256"],
    });
    return payload as UserTokenPayload;
  } catch {
    return null;
  }
}

/** `Authorization: Bearer <token>` 헤더에서 유저를 인증한다. 실패 시 null. */
export async function authenticateRequest(
  request: Request
): Promise<UserTokenPayload | null> {
  const header = request.headers.get("authorization") ?? request.headers.get("Authorization");
  if (!header || !header.startsWith("Bearer ")) return null;
  const token = header.slice("Bearer ".length).trim();
  return verifyUserToken(token);
}

/**
 * UserModel(Flutter) DTO 변환 — users + user_profiles(1:1) + user_grades(마스터) 매핑
 *
 * [귀인지도 2단계 - 회원/운세 프로필 통합] isLeapMonth(윤달)/birthTimeUnknown
 * (출생시간 모름 여부) 필드를 추가 노출한다. 계산엔진(ManseryeokCoreEngine)이
 * 이미 지원하는 필드만 연결했으며, DTO 변환 로직 외에는 어떤 계산도 수행하지
 * 않는다.
 *
 * [태어난 곳(birthPlace) 필드 삭제 — 2026-12] Python saju_engine이 진태양시
 * 보정을 longitude=126.98(서울 고정값) 하드코딩으로만 적용하고 API 스키마에
 * birth_place가 없어 실제 계산에 전혀 반영되지 않았다(확인 완료) — 사용자
 * 요청으로 완전히 제거한다.
 */
export function toUserDto(user: {
  id: number;
  nickname: string;
  email: string | null;
  gender: string | null;
  grade: { code: string } | null;
  welcomeGiftClaimed?: boolean;
  // [마이페이지 — 가입 경로 표시] users.signupChannel("app"=이메일 가입,
  // "kakao"=카카오, "google"=구글). 레거시 내부 점검용 값("internal_check" 등)
  // 이 섞여 있을 수 있어, 클라이언트는 이 값을 그대로 매핑 테이블에 없으면
  // "기타"로 표기하는 방어적 처리를 한다(Flutter UserModel.signupChannelLabel).
  // 선택(optional) — 과거 일부 호출부가 narrowing select를 썼더라도 타입
  // 오류 없이 통과하고, 그 경우에도 아래에서 안전한 기본값("app")으로 폴백한다.
  signupChannel?: string;
  profile: {
    realName: string | null;
    birthDate: string | null;
    birthTime: string | null;
    isLunar: boolean;
    isLeapMonth: boolean;
    birthTimeUnknown: boolean;
    // [정통종합사주 04 현실정보 "저장" 토글 — Stage 2] 전부 선택값,
    // 저장 안 함 상태면 전부 null(realityUpdatedAt도 null).
    realityMarriage?: string | null;
    realityKids?: string | null;
    realityJob?: string | null;
    realityLove?: string | null;
    realityInterest?: string | null;
    realityUpdatedAt?: Date | null;
  } | null;
}) {
  // reality_interest는 DB에 JSON 배열 문자열로 저장되어 있다 — 파싱
  // 실패(손상/구버전 데이터)는 조용히 빈 배열로 폴백해 클라이언트가
  // 깨진 값으로 크래시하지 않게 한다(§Firebase 데이터 타입 안전 캐스팅과
  // 동일한 방어 패턴).
  let realityInterest: string[] = [];
  const rawInterest = user.profile?.realityInterest;
  if (rawInterest) {
    try {
      const parsed = JSON.parse(rawInterest);
      if (Array.isArray(parsed)) {
        realityInterest = parsed.filter((v): v is string => typeof v === "string");
      }
    } catch {
      realityInterest = [];
    }
  }
  return {
    id: String(user.id),
    nickname: user.nickname,
    email: user.email,
    // [신당 U12 — 실명 필드] 신당 부적에 새길 실명. 미입력 회원은 null —
    // 신당 ConnectScreen이 이 값을 보고 "실명 등록 필요" 안내로 분기한다.
    real_name: user.profile?.realName ?? null,
    birth_date: user.profile?.birthDate ?? null,
    birth_time: user.profile?.birthTime ?? null,
    is_lunar: user.profile?.isLunar ?? false,
    is_leap_month: user.profile?.isLeapMonth ?? false,
    birth_time_unknown: user.profile?.birthTimeUnknown ?? false,
    // [정통종합사주 04 현실정보 "저장" 토글 — Stage 2] 전부 null이면
    // "저장 안 함" — Flutter 04 화면이 이 값으로 입력창 초기값을 채운다.
    reality_marriage: user.profile?.realityMarriage ?? null,
    reality_kids: user.profile?.realityKids ?? null,
    reality_job: user.profile?.realityJob ?? null,
    reality_love: user.profile?.realityLove ?? null,
    reality_interest: realityInterest,
    reality_updated_at: user.profile?.realityUpdatedAt?.toISOString() ?? null,
    gender: user.gender,
    grade: user.grade?.code ?? "bronze",
    // [Phase C - 웰컴 리워드 팝업 1회성 노출] 서버 필드 기준 판별용.
    welcome_gift_claimed: user.welcomeGiftClaimed ?? false,
    // [마이페이지 — 가입 경로 표시] Flutter UserModel.fromJson이 이 키를
    // 못 찾으면 'app'으로 폴백하므로, undefined(호출부가 select로 이 필드를
    // 빼고 조회한 극히 드문 경우)여도 안전하게 'app'으로 채운다.
    signup_channel: user.signupChannel ?? "app",
  };
}

/**
 * Prisma P2002(unique 제약 위반) 에러에서 어떤 필드가 중복인지 추출한다.
 * 이 프로젝트는 SQLite + driver adapter(better-sqlite3)를 사용하므로 표준 `meta.target`이
 * 아니라 `meta.driverAdapterError.cause.constraint.fields`에 필드명이 담긴다.
 */
export function extractUniqueConstraintFields(e: {
  meta?: Record<string, unknown>;
}): string[] {
  const meta = e.meta as
    | {
        target?: string[];
        driverAdapterError?: { cause?: { constraint?: { fields?: string[] } } };
      }
    | undefined;
  if (meta?.target) return meta.target;
  const fields = meta?.driverAdapterError?.cause?.constraint?.fields;
  return fields ?? [];
}

export function clientIp(request: Request): string {
  const forwarded = request.headers.get("x-forwarded-for");
  if (forwarded) return forwarded.split(",")[0].trim();
  return "sandbox-dev";
}
