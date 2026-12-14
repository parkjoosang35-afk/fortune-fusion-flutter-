"use client";

// [귀인지도 초대링크 재발급 v1.1 — 2026 Phase, §7-2/7-3] REVOKED/INVALID
// 화면 공용 CTA "나도 내 귀인 지도 만들기". `guinji-invite-interactive.tsx`의
// `goToSintongWeb()`와 동일한 원칙(앱 설치 요구 없이 웹 귀인지도 메인의
// 귀인지도 화면으로 즉시 이동)을 따른다 — 별도 딥링크/스토어 폴백 없음.
//
// [1000 복주머니 리퍼럴 보상 — 2026-12, Plan B] 참여가 "새로" 완료된
// 게스트는 g/[token]/join 응답에 claimToken을 받는다(gi-api.ts GiJoinResult).
// 이 버튼은 그 claimToken을 목적지 URL에 `?ic={claimToken}`으로 실어
// 보낸다 — Flutter Web 앱(`lib/app.dart`가 `usePathUrlStrategy()`를 쓰지
// 않아 해시 라우팅이므로, 쿼리스트링은 반드시 `#` 앞에 와야 브라우저가
// 올바르게 파싱한다: `.../app/?ic=TOKEN#/guinji`)이 로드 시 이 쿼리를
// 읽어 보류 중인 리퍼럴 보상으로 저장해 두고, 48시간 이내 회원가입을
// 완료하면 `POST /auth/signup`(또는 소셜로그인)에 `inviteClaimToken`으로
// 함께 보내 소비한다(`consumeInviteRewardClaim`, luck-pouch-engine.ts).
import { SINTONG_WEB_URLS } from "./sintong-web-urls";
import { track } from "./funnel";

/** base?a=b#frag 형태의 URL에 쿼리파라미터를 "해시 앞"에 안전하게 끼워 넣는다.
 * [공용 export] 귀인지도 결과 화면뿐 아니라 궁합지도 결과 화면
 * (`gh/[token]/gunghap-invite-interactive.tsx`)도 동일한 `?ic=` 규약을
 * 쓰므로, 중복 구현 대신 이 헬퍼를 그대로 가져다 쓴다. */
export function withClaimToken(url: string, claimToken?: string | null): string {
  if (!claimToken) return url;
  const hashIndex = url.indexOf("#");
  const base = hashIndex === -1 ? url : url.slice(0, hashIndex);
  const hash = hashIndex === -1 ? "" : url.slice(hashIndex);
  const sep = base.includes("?") ? "&" : "?";
  return `${base}${sep}ic=${encodeURIComponent(claimToken)}${hash}`;
}

export function MakeMyMapButton({ claimToken }: { claimToken?: string | null } = {}) {
  return (
    <button
      type="button"
      onClick={() => {
        track("app_cta_click"); // [귀인지도 v2 퍼널 ⑤] 설치/전환 CTA 클릭
        window.location.href = withClaimToken(SINTONG_WEB_URLS.guinji, claimToken);
      }}
      className="mt-5 w-full rounded-2xl px-4 py-3 text-[14px] font-semibold text-[#1A0D2E] shadow-[0_4px_16px_-4px_rgba(245,207,106,0.4)]"
      style={{ backgroundImage: "linear-gradient(135deg, #FADFA0, #F5CF6A)" }}
    >
      나도 내 귀인 지도 만들기
    </button>
  );
}
