// 궁합지도 공유 링크 OG(Open Graph) 이미지 — 공용 서빙 헬퍼.
//
// [궁합지도 초대장 OG + 공유 개발] 귀인지도
// `api/public/og/guinji/_shared.ts`(결정 매모 D1/D2/D6)와 동일한 패턴을
// 그대로 재사용한다 — 두 라우트가 이 헬퍼를 공유한다:
//   - `[token]/route.ts`      : 구버전 링크(캐시버스팅 코드 없는 링크) 호환용.
//   - `[token]/[shareCode]/route.ts` : 신규 링크(Flutter
//     `buildGunghapInviteLink()`가 `?v=`로 만든 캐시버스팅 코드가 여기서는
//     **경로 세그먼트**로 들어온다. 귀인지도와 동일한 2단 캐시버스팅 원칙).
import { NextResponse } from "next/server";
import { readFile } from "fs/promises";
import path from "path";
import { prisma } from "@/lib/db";
import type { GunghapCategoryId } from "@/lib/gunghap/gunghap-category-rules";

export const OG_IMAGE_PATH = path.join(
  process.cwd(),
  "public",
  "gunghap",
  "og-gunghap-1200x630.png"
);
export const OG_CORS_HEADERS = { "Access-Control-Allow-Origin": "*" };

/**
 * 정적 OG 이미지를 읽어 응답으로 반환한다(구버전 링크 호환, 또는 동적 생성
 * 실패 시 폴백). 응답 자체는 항상 동일 이미지.
 */
export async function serveStaticGunghapOgImage(): Promise<NextResponse> {
  try {
    const imageBuffer = await readFile(OG_IMAGE_PATH);
    return new NextResponse(imageBuffer as unknown as BodyInit, {
      status: 200,
      headers: {
        ...OG_CORS_HEADERS,
        "Content-Type": "image/png",
        "Cache-Control": "public, max-age=3600, immutable",
      },
    });
  } catch (e) {
    console.error("[og/gunghap] 이미지 서빙 실패:", e);
    return NextResponse.json(
      { success: false, error: "OG 이미지를 불러오지 못했습니다." },
      { status: 500, headers: OG_CORS_HEADERS }
    );
  }
}

/** [화이트리스트 원칙 — D2 조건 1] token으로 조회해 동적 카드에 흘려보낼
 * 수 있는 값은 이 두 필드뿐이다. 다른 필드(사주 파싱 결과·생년월일 등)는
 * 이 함수가 절대 반환하지 않는다.
 *
 * 지도가 없거나 만료/중단됐어도 null을 반환할 뿐 예외를 던지지 않는다
 * (호출부가 null이면 정적 PNG 폴백으로 자연스럽게 이어지도록 — 귀인지도
 * `findGuinjiMapOwnerNickname`과 동일 패턴).
 */
export async function findGunghapInviteOwnerInfo(
  token: string
): Promise<{ ownerName: string; majorId: GunghapCategoryId | null } | null> {
  try {
    const invite = await prisma.gunghapInvite.findUnique({
      where: { token },
      select: {
        deletedAt: true,
        status: true,
        ownerName: true,
        majorId: true,
        owner: { select: { nickname: true } },
      },
    });
    if (!invite || invite.deletedAt != null || invite.status !== "active") return null;
    return {
      ownerName: invite.ownerName ?? invite.owner.nickname,
      majorId: (invite.majorId as GunghapCategoryId | null) ?? null,
    };
  } catch (e) {
    console.error("[og/gunghap] 초대 정보 조회 실패:", e);
    return null;
  }
}

export function ogCorsOptionsResponse(): NextResponse {
  return new NextResponse(null, {
    status: 200,
    headers: {
      "Access-Control-Allow-Origin": "*",
      "Access-Control-Allow-Methods": "GET, OPTIONS",
      "Access-Control-Allow-Headers": "Content-Type, Authorization",
    },
  });
}
