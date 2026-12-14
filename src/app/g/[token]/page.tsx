// 귀인지도 초대 링크 — 공개 웹 랜딩페이지.
//
// [2026-12, 진짜 1:1 포팅 — 전체교체 2차 정정, 사용자 격노 반영]
// 이전(Phase 1) 버전은 핸드오프 패키지(`guinji_invite_nextjs`)를 "참고
// 자료"로만 취급해 기존 GM 네이비 테마 + `GuinjiInviteInteractive` 컴포넌트로
// 독자적인 디자인을 새로 짰다. 사용자가 "구인지도 디자인 개발 핸드오픈
// 줫는데 왜 준대로 안해? 디자인이 완전히 틀리잔아"라고 명시적으로 지적한
// 뒤 README.md를 다시 확인한 결과 "이 폴더의 코드로 통째로 교체합니다.
// 디자인은 손대지 않습니다."가 명시된 지시였음을 확인했다. 이 파일은
// 핸드오프의 `app/g/[token]/page.jsx`를 1:1로 옮기고, 데이터 연결부만
// 실제 admin_web 계약(`gi-load-invite.ts`의 loadInviteFromDb, Prisma 직접조회)
// 으로 교체한 것이다.
//
// [인증 없이 접근 가능] 이 페이지는 (admin) 그룹 밖에 위치하며, 로그인
// 여부와 무관하게 열람 가능해야 한다(카톡에서 링크를 연 사람은 아직 로그인
// 상태를 알 수 없음). `loadInviteFromDb()`는 `/profile`+`/relation-summary`
// 라우트와 동일한 Prisma 조회 로직을 서버 컴포넌트 안에서 직접 수행한다
// (gi-load-invite.ts 상단 주석 참고 — 서버 컴포넌트에서 자기 자신을 절대
// URL로 fetch하면 이 샌드박스 환경에서 실패하므로, 기존 `loadInvite()`와
// 동일하게 Prisma 직접조회 패턴을 따른다). 기존
// `GET /api/public/guinji/g/[token]`(requireUser 강제)은 쓰지 않는다.
//
// [OG 카드 캐시버스팅 — Phase 1에서 넘어온 기존 로직 보존] Flutter
// `buildGuinjiInviteLink()`가 공유 링크에 `?v={shareCode}`를 붙여 보낸다.
// 핸드오프 원본의 `generateMetadata()`는 이 캐시버스팅 구조를 모른 채
// 고정 OG 라우트(`/api/og/invite?token=`, 이 프로젝트에 존재하지 않음)를
// 쓰므로, 기존 admin_web의 실제 OG 라우트(`/api/public/og/guinji/[token]
// [/shareCode].png`)와 2단 캐시버스팅 로직은 그대로 가져온다 — 이 부분은
// "디자인"이 아니라 SNS 크롤러용 메타데이터 배선이라 README의 "디자인은
// 손대지 않습니다"와 무관하다.
import type { Metadata } from "next";
import InviteFlow from "./gi-invite-flow";
import { loadInviteFromDb } from "./gi-load-invite";

export const dynamic = "force-dynamic";

type PageProps = {
  params: Promise<{ token: string }>;
  searchParams: Promise<{ v?: string }>;
};

export async function generateMetadata({ params, searchParams }: PageProps): Promise<Metadata> {
  const { token } = await params;
  const { v: shareCode } = await searchParams;
  const invite = await loadInviteFromDb(token);
  const baseUrl = process.env.PUBLIC_BASE_URL ?? "http://localhost:3000";
  const ogImageUrl = shareCode
    ? `${baseUrl}/api/public/og/guinji/${token}/${shareCode}.png`
    : `${baseUrl}/api/public/og/guinji/${token}.png`;

  const title =
    invite.status === "ok"
      ? `${invite.host.name}님이 초대한 귀인 지도`
      : "귀인지도 · 귀인지도";
  const description = "생일만 넣으면, 내가 이 사람에게 어떤 사람인지 나와요.";

  return {
    title,
    description,
    openGraph: {
      title,
      description,
      images: [{ url: ogImageUrl, width: 1200, height: 630 }],
      type: "website",
    },
    twitter: {
      card: "summary_large_image",
      title,
      description,
      images: [ogImageUrl],
    },
  };
}

export const viewport = {
  themeColor: "#18213f",
  width: "device-width",
  initialScale: 1,
  viewportFit: "cover",
};

export default async function GuinjiInviteLandingPage({ params }: PageProps) {
  const { token } = await params;
  const invite = await loadInviteFromDb(token);
  return <InviteFlow token={token} invite={invite} />;
}
