// 귀인지도 초대 링크 — 공개 웹 랜딩페이지.
// [Phase A — 딥링크 버그수정] Flutter 앱이 지금까지 공유 메시지에 박아
// 넣던 `sintong.app/g/{token}`은 실존하지 않는(미등록) 도메인이었다. 그
// 결과 카톡 등에서 이 링크를 열면 카카오톡 인앱 브라우저가 DNS 조회부터
// 실패해 "해당 페이지를 찾을 수 없습니다" 404를 표시했다(2026-08 실사용자
// 리포트로 발견). 이 페이지는 실제로 살아있는 admin_web 서버
// (`EnvConfig.adminApiBaseUrl`) 아래 `/g/{token}` 경로에 신설되어, 최소한
// "정상적으로 열리는 페이지"를 보장한다.
//
// [인증 없이 접근 가능] 이 페이지는 (admin) 그룹 밖에 위치하며, 로그인
// 여부와 무관하게 열람 가능해야 한다(카톡에서 링크를 연 사람은 아직 로그인
// 상태를 알 수 없음). 기존 `GET /api/public/guinji/g/[token]` API는
// `requireUser`로 로그인을 강제하므로 이 페이지에서 재사용할 수 없어,
// 서버 컴포넌트에서 Prisma로 직접 "존재 여부/만료 여부/소유자 닉네임"만
// 조회한다(로그인이 필요한 관계 판정 자체는 `GuinjiInviteInteractive`가
// `/api/public/guinji/g/{token}/join`로 별도 수행 — 이 함수는 그 로직을
// 대체하지 않는다).
//
// [2026-12, "전체교체" — 사용자 확정 4항목 + 후속 질의 2건("1.응"/"한글로
// 바꿔") 반영] 기존에는 이 페이지가 zip 프로토타입(nextjs_guiindo)에서
// 이식한 "히어로 섹션(큰 이미지+그라디언트 타이틀) + 오늘 사주 미리보기
// 카드 + GuinjiInviteInteractive + ServiceGrid(다른 서비스 4칸)" 4단
// 구조였다. 참고용으로 전달받은 새 패키지(`guinji_invite_nextjs`)의
// `InviteFlow.jsx`처럼 "단일 플로우 하나로 전체를 엮는" 구조로 합치기로
// 확정되어(Q1 "응"), 히어로 섹션과 "오늘 사주 미리보기" 카드, ServiceGrid를
// 모두 제거했다 — `GuinjiInviteInteractive`(내부에 3단계 상태 기계
// invite/form/result를 갖춘 단일 컴포넌트)가 이 페이지의 사실상 전체
// 본문이 된다. `loadInvite()`의 Prisma 직접조회(인증 회피), `
// generateMetadata()`의 OG 카드 캐시버스팅 구조는 전혀 손대지 않았다
// (디자인 레이어만 재구성).
import type { Metadata } from "next";
import { prisma } from "@/lib/db";
import { GuinjiInviteInteractive } from "./guinji-invite-interactive";
import { type RelationCount } from "./relation-network-graph";
import { GUINJI_RELATION_TYPES } from "./relation-meta";
import { GUINJI_V2_RELATION_TYPE_ORDER } from "@/lib/guinji-v2/relation";
import { SintongBottomNavBar } from "./sintong-bottom-nav-bar";
import { MakeMyMapButton } from "./make-my-map-button";
import { GM, SERIF_GM, GM_TYPE_COLOR } from "./guinji-gm-theme";

export const dynamic = "force-dynamic";

type PageProps = {
  params: Promise<{ token: string }>;
  searchParams: Promise<{ v?: string }>;
};

// [Phase A-2 — 카톡 공유 바이럴 개선, OG 미리보기 카드] 지금까지 이
// 페이지에 오픈그래프 메타태그가 전혀 없어, 카톡/문자 등에 링크를
// 붙여넣어도 그냥 파란 텍스트 링크로만 보였다(2026-08 실사용자 리포트로
// 발견 — "이미지가 예쁘게 나와야 한다"). 이미 신설되어 있던 정적 OG
// 이미지 라우트(`/api/public/og/guinji/[token].png`, M8 확정: 동적 생성
// 아님·고정 PNG)를 여기 연결해, 카카오톡 등 SNS 크롤러가 og:title/
// og:description/og:image를 읽어 카드 미리보기를 만들 수 있게 한다.
//
// [결정 매모 D1/D6 — 2026-08-31, 카톡 OG 캐시버스팅] Flutter
// `buildGuinjiInviteLink()`가 공유 링크에 `?v={shareCode}`를 붙여 보낸다.
// 이 값을 그대로 버리지 않고 OG 이미지 URL의 **경로**에 심어
// (`/og/guinji/{token}/{shareCode}.png`) 내보낸다 — 쿼리스트링 변경만으론
// 카톡이 캐시를 갱신하지 않는 경우에도, 이미지 경로 자체가 매번 달라지므로
// 새로 크롤링하게 만드는 것이 목적(2단 캐시버스팅). `v`가 없는 구버전
// 링크(이미 퍼진 링크 호환)는 캐시버스팅 세그먼트 없는 기존 라우트로 그대로
// 간다.
export async function generateMetadata({ params, searchParams }: PageProps): Promise<Metadata> {
  const { token } = await params;
  const { v: shareCode } = await searchParams;
  const invite = await loadInvite(token);
  const baseUrl = process.env.PUBLIC_BASE_URL ?? "http://localhost:3000";
  const ogImageUrl = shareCode
    ? `${baseUrl}/api/public/og/guinji/${token}/${shareCode}.png`
    : `${baseUrl}/api/public/og/guinji/${token}.png`;

  const title =
    invite.state === "ok"
      ? `${invite.ownerName}님이 초대한 귀인 지도`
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

async function loadInvite(token: string) {
  try {
    const map = await prisma.guinjiMap.findUnique({
      where: { token },
      include: {
        owner: { select: { nickname: true } },
        // [2026-11 멤버 삭제 기능] 소유자가 삭제(소프트 삭제)한 멤버의
        // 관계는 랜딩페이지 집계 그래프에서도 제외해야 한다 — member의
        // status를 조인해 활성 멤버만 카운트한다(join/route.ts와 동일 원칙).
        relationships: {
          where: { member: { status: "active" } },
          select: { relationType: true },
        },
      },
    });

    if (!map || map.deletedAt != null || map.status !== "active") {
      return { state: "not_found" as const };
    }

    // [귀인지도 초대링크 재발급 v1.1 — 2026 Phase] 만료 판정 제거(isGuinjiInviteExpired는
    // 삭제하지 않고 미사용으로 보존). 이 익명 웹 랜딩은 session이 없어 "이미 참여한
    // 사용자"를 판정할 수 없으므로(ALREADY_JOINED 분기 제외 — 대안 2 채택,
    // 사용자 승인 2026-xx), 상태는 ACTIVE/REVOKED/NOT_FOUND 3분기만 판정한다.
    if (map.inviteStatus === "revoked") {
      return { state: "revoked" as const, ownerName: map.owner.nickname };
    }

    // [비식별 원칙] 멤버 개별 정보는 절대 넘기지 않고, 관계유형별 집계
    // 카운트만 만든다(GuinjiInviteInteractive에는 이 counts만 전달).
    const rawCounts: Record<string, number> = {};
    for (const t of GUINJI_V2_RELATION_TYPE_ORDER) rawCounts[t] = 0;
    for (const r of map.relationships) {
      if (rawCounts[r.relationType] != null) rawCounts[r.relationType] += 1;
    }
    const relationCounts: RelationCount[] = GUINJI_V2_RELATION_TYPE_ORDER.map((key) => ({
      key,
      label: GUINJI_RELATION_TYPES[key].label,
      hanja: GUINJI_RELATION_TYPES[key].hanja,
      color: RELATION_COLOR[key],
      count: rawCounts[key],
    }));

    return {
      state: "ok" as const,
      ownerName: map.owner.nickname,
      relationCounts,
    };
  } catch (e) {
    console.error("[GET /g/[token]] 조회 실패:", e);
    return { state: "error" as const };
  }
}

// [2026-10-13 통합 — 12종→V2 6종] Flutter `guinji_type_spec.dart`
// (guinjiTypes[].color)와 동일한 색상값. 브랜드 팔레트와는 별개로
// "관계 유형"을 구분하기 위한 색이며, 앱과 웹이 같은 색을 써야 하나의
// 디자인 언어로 보인다.
const RELATION_COLOR: Record<string, string> = GM_TYPE_COLOR;

const SERIF = SERIF_GM;

const HERO_STARS_BG =
  "radial-gradient(1px 1px at 20% 30%, rgba(245,207,106,.6) 50%, transparent 100%)," +
  "radial-gradient(1px 1px at 70% 20%, rgba(248,242,230,.4) 50%, transparent 100%)," +
  "radial-gradient(1.2px 1.2px at 40% 70%, rgba(245,207,106,.4) 50%, transparent 100%)," +
  "radial-gradient(1px 1px at 85% 60%, rgba(248,242,230,.4) 50%, transparent 100%)";

export default async function GuinjiInviteLandingPage({ params }: PageProps) {
  const { token } = await params;
  const invite = await loadInvite(token);

  return (
    <div className="min-h-screen pb-[76px]" style={{ background: GM.bg }}>
      {invite.state === "ok" && (
        <div className="mx-auto w-full max-w-[440px] px-4 pt-5 pb-8">
          {/* [전체교체 — Q1 "응"] 기존 히어로 섹션과 "오늘 사주 미리보기"
              카드, ServiceGrid는 제거되고 `GuinjiInviteInteractive` 단일
              컴포넌트(내부 invite/form/result 3단 상태 기계)로 합쳐졌다.
              제출하면 그 자리에서 관계·등급이 나오고 지도가 새로고침
              없이 갱신된다(웹 완결 경험). 앱 전환은 결과 화면의 "내 지도
              만들기" 버튼을 사용자가 직접 눌렀을 때만 일어난다. */}
          <GuinjiInviteInteractive token={token} ownerName={invite.ownerName} initialCounts={invite.relationCounts} />
        </div>
      )}

      {invite.state === "revoked" && (
        <div className="relative mx-auto w-full max-w-[440px] px-4 py-8">
          <div
            className="pointer-events-none absolute inset-x-0 top-0 h-56 opacity-70"
            style={{ backgroundImage: HERO_STARS_BG }}
            aria-hidden
          />
          <div className="relative mb-5 flex items-center justify-center gap-1.5">
            <span className="flex h-6 w-6 items-center justify-center rounded-full" style={{ background: GM.primary }}>
              <span className="text-[10px] font-bold leading-none" style={{ color: GM.onPrimary }}>신</span>
            </span>
            <span style={{ fontFamily: SERIF, color: GM.fg }} className="text-[13px] font-bold">
              귀인지도
            </span>
          </div>
          {/* [v1.1 §7-2, E1 변형] 재요청 버튼을 넣지 않는다 — 주인의 중단
              결정을 시스템이 무력화하면 안 된다. 버튼은 "나도 내 귀인 지도
              만들기" 1개뿐이다(재요청 없음). */}
          <div className="relative rounded-3xl p-8 text-center" style={{ border: `1px solid ${GM.line}`, background: GM.card, boxShadow: `0 4px 20px -8px ${GM.goldShadow}` }}>
            <h1 style={{ fontFamily: SERIF, color: GM.fg }} className="mb-4 text-xl font-bold">
              {invite.ownerName}님이 이 링크를 닫았어요
            </h1>
            <p className="mb-2 text-sm leading-relaxed" style={{ color: GM.muted }}>
              이 초대 링크는 더 이상 사용할 수 없어요.
              <br />
              그래도 괜찮아요 — 나만의 귀인 지도는
              <br />
              언제든 만들 수 있어요.
            </p>
            <MakeMyMapButton />
          </div>
        </div>
      )}

      {(invite.state === "not_found" || invite.state === "error") && (
        <div className="relative mx-auto w-full max-w-[440px] px-4 py-8">
          <div
            className="pointer-events-none absolute inset-x-0 top-0 h-56 opacity-70"
            style={{ backgroundImage: HERO_STARS_BG }}
            aria-hidden
          />
          <div className="relative mb-5 flex items-center justify-center gap-1.5">
            <span className="flex h-6 w-6 items-center justify-center rounded-full" style={{ background: GM.primary }}>
              <span className="text-[10px] font-bold leading-none" style={{ color: GM.onPrimary }}>신</span>
            </span>
            <span style={{ fontFamily: SERIF, color: GM.fg }} className="text-[13px] font-bold">
              귀인지도
            </span>
          </div>
          {/* [v1.1 §7-3, E5 그대로] 재발급된 옛 토큰도 이 화면으로 흡수된다
              (별도 안내 없음 — 별칭 테이블 없는 Phase 1의 한계, Phase 2
              과제로 남김). */}
          <div className="relative rounded-3xl p-8 text-center" style={{ border: `1px solid ${GM.line}`, background: GM.card, boxShadow: `0 4px 20px -8px ${GM.goldShadow}` }}>
            <h1 style={{ fontFamily: SERIF, color: GM.fg }} className="mb-4 text-xl font-bold">
              링크를 찾을 수 없어요
            </h1>
            <p className="mb-2 text-sm leading-relaxed" style={{ color: GM.muted }}>
              주소가 잘못되었거나, 지도가
              <br />
              삭제되었을 수 있어요.
              <br />
              링크를 다시 확인해 주세요.
            </p>
            <MakeMyMapButton />
          </div>
        </div>
      )}

      {/* 브랜드 푸터 */}
      <footer className="mx-auto w-full max-w-[440px] px-5 pt-5 pb-8 text-center" style={{ borderTop: `1px solid ${GM.line}` }}>
        <p className="text-[10px]" style={{ color: GM.dim }}>© 2026 Sintongbangtong. All rights reserved.</p>
      </footer>

      {/* [2026-09, 웹 하단바 신설 — 사용자 명시 지시 "웹이니까 귀인지도 하단바를
          넣어주고"] 이 페이지는 웹(브라우저)에서 열리지만, 귀인지도 앱의
          정체성을 그대로 느낄 수 있도록 화면 하단에 고정된 귀인지도 브랜드
          내비게이션 바를 추가한다. 각 탭은 앱 설치 없이 곧바로
          `https://sintong.kr/app/` 웹 버전의 해당 화면으로 이동한다. */}
      <SintongBottomNavBar />
    </div>
  );
}
