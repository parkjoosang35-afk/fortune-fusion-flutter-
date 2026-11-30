// 궁합지도 공유 링크 OG(Open Graph) 이미지 서빙 API — 신규(캐시버스팅 경로
// 포함) 링크용. 동적 카드(`buildOgPng`)를 실제로 렌더링한다.
//
// [궁합지도 초대장 OG + 공유 개발] `GET /api/public/og/gunghap/{token}/{shareCode}.png`.
// 귀인지도 `api/public/og/guinji/[token]/[shareCode]/route.ts`(결정 매모
// D1/D2/D6)와 완전히 동일한 구조/캐시 정책을 재사용한다.
//
// [2단 캐시버스팅] 카톡 등 SNS 크롤러의 OG 이미지 캐시 문제 대응 —
// `{shareCode}`가 매 공유 액션마다 달라지므로 이미지 URL 경로 자체가 항상
// 새 값이 되어, 카톡이 쿼리스트링을 무시하더라도 결국 새로 크롤링하게 된다.
//
// [동적 카드 — D2 조건] 초대 정보(닉네임+주제)를 조회해 [buildOgPng]로
// 카드를 그린다. 실패 시 **반드시** 정적 PNG로 폴백한다 — 카톡에 빈 카드가
// 노출되는 것을 절대 허용하지 않는다.
import { NextRequest, NextResponse } from "next/server";
import { readFile } from "fs/promises";
import {
  findGunghapInviteOwnerInfo,
  OG_IMAGE_PATH,
  OG_CORS_HEADERS,
  ogCorsOptionsResponse,
} from "../../_shared";
import { buildOgPng } from "../../buildOgPng";

export const dynamic = "force-dynamic";

/** [D2 조건 3] 빌더 timeout 2초 — 귀인지도와 동일한 함정표 대응. */
const BUILD_TIMEOUT_MS = 2000;

async function withTimeout<T>(promise: Promise<T>, ms: number): Promise<T> {
  let timer: ReturnType<typeof setTimeout>;
  const timeout = new Promise<never>((_, reject) => {
    timer = setTimeout(() => reject(new Error(`buildOgPng timeout after ${ms}ms`)), ms);
  });
  try {
    return await Promise.race([promise, timeout]);
  } finally {
    clearTimeout(timer!);
  }
}

async function serveStaticFallback(): Promise<NextResponse> {
  const imageBuffer = await readFile(OG_IMAGE_PATH);
  return new NextResponse(imageBuffer as unknown as BodyInit, {
    status: 200,
    headers: {
      ...OG_CORS_HEADERS,
      "Content-Type": "image/png",
      "Cache-Control": "public, max-age=3600, immutable",
    },
  });
}

export async function GET(
  request: NextRequest,
  { params }: { params: Promise<{ token: string; shareCode: string }> }
) {
  const { token } = await params;

  try {
    const ownerInfo = await findGunghapInviteOwnerInfo(token);
    // 초대가 없거나 중단/만료됐으면(조회 실패) 즉시 정적 폴백.
    if (!ownerInfo) {
      return await serveStaticFallback();
    }

    const imageResponse = await withTimeout(
      buildOgPng({ ownerName: ownerInfo.ownerName, majorId: ownerInfo.majorId }),
      BUILD_TIMEOUT_MS
    );
    const dynamicBuffer = Buffer.from(await imageResponse.arrayBuffer());
    return new NextResponse(dynamicBuffer as unknown as BodyInit, {
      status: 200,
      headers: {
        ...OG_CORS_HEADERS,
        "Content-Type": "image/png",
        "Cache-Control": "public, max-age=0, must-revalidate",
      },
    });
  } catch (e) {
    // [D2 조건 3 / 함정표] 동적 생성 실패 시 절대 빈 카드를 내보내지 않고
    // 정적 PNG로 즉시 폴백한다.
    console.error("[og/gunghap/[token]/[shareCode]] buildOgPng 실패, 정적 이미지로 폴백:", e);
    try {
      return await serveStaticFallback();
    } catch (fallbackError) {
      console.error("[og/gunghap/[token]/[shareCode]] 정적 폴백까지 실패:", fallbackError);
      return NextResponse.json(
        { success: false, error: "OG 이미지를 불러오지 못했습니다." },
        { status: 500, headers: OG_CORS_HEADERS }
      );
    }
  }
}

export async function OPTIONS() {
  return ogCorsOptionsResponse();
}
