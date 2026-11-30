// 궁합지도 공유 링크 OG(Open Graph) 이미지 서빙 API — 구버전(캐시버스팅
// 코드 없는) 링크 호환용.
//
// [궁합지도 초대장 OG + 공유 개발] `GET /api/public/og/gunghap/{token}.png`.
// 귀인지도 `api/public/og/guinji/[token]/route.ts`와 동일한 목적:
// `?v=` 캐시버스팅 코드가 아직 이미지 **경로**에 반영되기 전(과거 또는
// 폴백 상황)의 링크를 위해 유지한다. 신규로 생성되는 링크는 모두
// `../[token]/[shareCode]/route.ts`(경로에 캐시버스팅 코드 포함) 쪽을 쓴다.
//
// [URL 형태] 파일 확장자(.png)가 경로 세그먼트에 포함되므로({token}.png 전체가
// 하나의 동적 세그먼트로 매칭됨), 라우트 핸들러 내부에서 ".png" 접미사를 제거해
// 순수 토큰 문자열을 얻는다(현재는 토큰값 자체를 쓰지 않고 항상 정적 이미지만
// 반환 — 추후 필요 시 귀인지도처럼 존재 여부 로깅 조회를 추가할 수 있다).
//
// [만료/미존재 토큰 처리] SNS 크롤러가 OG 이미지를 미리 가져갈 때 404를
// 반환하면 링크 미리보기 자체가 깨지는 사례가 있어, 존재하지 않거나 만료된
// 토큰이어도 동일한 폴백 이미지를 200으로 반환한다.
import { serveStaticGunghapOgImage, ogCorsOptionsResponse } from "../_shared";

export const dynamic = "force-dynamic";

export async function GET() {
  return serveStaticGunghapOgImage();
}

export async function OPTIONS() {
  return ogCorsOptionsResponse();
}
