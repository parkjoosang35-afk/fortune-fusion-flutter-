// 궁합지도(Gunghap Map) 공개 API 공용 헬퍼.
//
// [귀인지도 궁합지도 개발 지시서 §6-2 "귀인지도 및 회원·복주머니 시스템과의
// 충돌 여부 확인" 통과 후 진행] 이 파일은 귀인지도 `guinji/_shared.ts`의
// 검증된 패턴(JWT Bearer 인증, CORS 헤더, 공개ID 인코딩, 토큰 발급)을
// "그대로 복사해 동일 로직으로 재사용"한다 — 기존 `guinji/_shared.ts`는
// 1바이트도 수정하지 않는다(개발 원칙 "기존 서비스 기능을 임의로 변경하지
// 않는다", 이번 단계 금지사항 "기존 귀인지도 API 수정").
//
// [토큰 추측 불가능성] `generateGunghapToken()`은 귀인지도와 동일하게
// `crypto.randomBytes(12)` → base64url(16자)을 사용한다. Node.js
// crypto.randomBytes는 CSPRNG(암호학적으로 안전한 난수 생성기)이므로
// 추측이 사실상 불가능하다(16자 base64url ≈ 96bit 엔트로피).
import { randomBytes } from "crypto";
import { NextResponse } from "next/server";
import { authenticateRequest } from "@/lib/user-auth";
import { prisma } from "@/lib/db";

/**
 * [관리자 가격설정 연동 — 2026-12 "콘텐츠 이용료 관리자 설정" 신설]
 * 궁합지도 상세 보고서 해금 비용을 더 이상 코드에 100으로 고정하지 않고,
 * 귀인지도 `guinji_unlock_special`과 동일한 패턴으로 PointPolicy에서
 * 동적 조회한다(관리자 `/reward/policies` "콘텐츠 이용료" 섹션에서 즉시
 * 변경 가능, 앱 재배포 불필요). 정책이 아직 없거나 조회에 실패하면 기존
 * 고정값(100)을 그대로 fallback으로 사용해 하위 호환을 보장한다.
 */
const GUNGHAP_UNLOCK_SOURCE_TYPE = "gunghap_detail_unlock";
const GUNGHAP_UNLOCK_FALLBACK_AMOUNT = 100;

export async function getGunghapUnlockAmount(): Promise<number> {
  const policy = await prisma.pointPolicy.findUnique({
    where: { sourceType: GUNGHAP_UNLOCK_SOURCE_TYPE },
  });
  if (!policy || policy.isActive === false) return GUNGHAP_UNLOCK_FALLBACK_AMOUNT;
  return policy.amount;
}

export const CORS_HEADERS = { "Access-Control-Allow-Origin": "*" };

export const CORS_HEADERS_WITH_AUTH = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type, Authorization",
};

/** `Authorization: Bearer <JWT>` 헤더로 로그인 사용자를 확정한다. */
export async function requireUser(
  request: Request,
): Promise<{ userId: number; nickname: string } | null> {
  const payload = await authenticateRequest(request);
  if (!payload) return null;
  return { userId: payload.userId, nickname: payload.nickname };
}

export function unauthorizedResponse() {
  return NextResponse.json(
    { success: false, error: "로그인이 필요합니다." },
    { status: 401, headers: CORS_HEADERS },
  );
}

/** Flutter 공개 ID 포맷 — 귀인지도 `gm_${id}`/`m_${id}` 패턴과 동일 원칙. */
export function toGunghapResultPublicId(dbId: number): string {
  return `gr_${dbId}`;
}

export function parseGunghapResultDbId(publicId: string): number | null {
  const match = /^gr_(\d+)$/.exec(publicId);
  if (!match) return null;
  return Number(match[1]);
}

/**
 * 궁합지도 초대 토큰 발급 — `crypto.randomBytes(12)` → base64url(16자).
 * 귀인지도 `generateGuinjiToken()`과 완전히 동일한 방식(추측 불가능한
 * CSPRNG 기반)이다. 별도 파일로 복제하는 이유는 "기존 귀인지도 파일 수정
 * 금지" 원칙 때문이며, 로직 자체의 차이는 없다.
 */
export function generateGunghapToken(): string {
  return randomBytes(12).toString("base64url");
}

/**
 * [Phase 3 — 궁합지도 통합 최종 개발 지시서] GunghapPairResult의 "소유자"를
 * INVITE/DIRECT 양쪽 경로에서 일관되게 판별한다.
 *
 * - INVITE 결과(기존, result_type='INVITE'): 초대 레코드의 ownerId가
 *   진짜 소유자다. ownerUserId 컬럼은 항상 null로 남는다(Phase 2에서
 *   의도적으로 설계 — "중복 저장 금지").
 * - DIRECT 결과(Phase 3 신규, result_type='DIRECT'): invite 레코드
 *   자체가 없으므로(inviteId=null), 결과에 직접 저장된 ownerUserId가
 *   소유자다.
 *
 * Phase 2에서 results/[resultId]/route.ts, results/[resultId]/unlock/
 * route.ts에 인라인으로 추가했던 `result.invite?.ownerId ?? result.
 * ownerUserId` 패턴을 Phase 3에서 신규 작성하는 my-results/direct/
 * delete 라우트에서도 동일하게 재사용하기 위해 공용 함수로 승격한다
 * (동일 판별 로직을 3곳에 또 복붙하지 않기 위함 — 로직 자체는 완전히
 * 동일, 중복 제거만 목적).
 */
export function resolveGunghapResultOwnerId(result: {
  ownerUserId: number | null;
  invite?: { ownerId: number } | null;
}): number | null {
  return result.invite?.ownerId ?? result.ownerUserId;
}

/** KST 기준 "오늘" 날짜 키 — 귀인지도 `todayKstDateKey()`와 동일 규칙. */
export function todayKstDateKey(): string {
  const now = new Date();
  const kstNow = new Date(now.getTime() + 9 * 60 * 60 * 1000);
  const y = kstNow.getUTCFullYear();
  const m = kstNow.getUTCMonth();
  const d = kstNow.getUTCDate();
  return `${y}-${String(m + 1).padStart(2, "0")}-${String(d).padStart(2, "0")}`;
}
