"use client";

// [2026-09, 웹 하단바 신설 — 사용자 명시 지시 "웹이니까 귀인지도 하단바를
// 넣어주고"] 이 초대 랜딩 페이지는 웹(브라우저)에서 열리지만, 실제로는
// `https://sintong.kr/app/`에 배포된 Flutter Web 귀인지도 앱과 같은
// 도메인 아래 있다. 화면 맨 아래 귀인지도 브랜드 하단 내비게이션 바를
// 고정해, 게스트가 이 랜딩페이지 안에서도 귀인지도 앱 전체를 자연스럽게
// 느끼고 다른 탭으로 곧장 넘어갈 수 있게 한다.
//
// [2026-12, "Midnight Navy" 재교정 — 사용자 영상 리포트 "밑에 하단바는
// 첨부한것 잘봐"] 이 컴포넌트는 과거 "심야의 신전" Variant A(#0E0A14
// 어두운 보라/검정 톤 + 손으로 그린 인라인 SVG 아이콘)를 쓰고 있었으나,
// 앱 쪽 진짜 소스(`lib/core/widgets/midnight_bottom_nav.dart`)는 이미
// "Midnight Navy" 2차 리디자인(#162544 보정 남색 + Champagne Gold
// #EBD58E/#D4AF37)으로 교체된 지 오래다. 사용자가 보낸 실제 화면 녹화
// 영상도 이 톤과 일치한다 — 웹 쪽이 구버전 색을 들고 있던 것이 버그였다.
// 아래 색상·타이포·아이콘 path는 전부 `midnight_bottom_nav.dart`의
// `MidnightNavTokens`/`kMidnightNavTabs`/`assets/icons/bottom_nav/
// ic_nav_*.svg` 원본에서 1:1로 가져왔다(Flutter 파일 자체는 건드리지
// 않는다는 원칙에 따라 값만 이 쪽에 복제).
//
// [라벨 — "신당부적" → "도완녀부적"] 앱 git 이력에
// `c15eaaaf feat(shrine-nav): 하단바 '신당부적' 라벨을 '도완녀부적'으로
// 변경`이 존재한다(명시적 의도 변경 커밋) — 현재 `kMidnightNavTabs`의
// 2번째 탭 라벨은 "도완녀부적"이 맞다. 웹 쪽이 구 라벨("신당부적")을
// 그대로 쓰고 있던 것도 함께 바로잡는다.
//
// [활성 탭] 이 랜딩페이지 자체는 앱의 특정 탭에 속하지 않지만(별도
// 초대 랜딩), 사용자가 공유해 준 실제 화면 녹화에서 하단바의 "홈" 탭이
// 항상 골드로 활성 표시되어 있었다 — 게스트가 가장 먼저 체감하는 하단바
// 모습과 시각적으로 일치시키기 위해 "홈" 탭을 기본 활성 상태로 둔다.
import { SINTONG_WEB_URLS } from "./sintong-web-urls";

// [Midnight Navy 디자인 토큰 — midnight_bottom_nav.dart `MidnightNavTokens`
// 1:1 복제] 색조(hue)는 네이비, 명도를 밝혀 "검정"이 아니라 눈에 띄는
// "남색"으로 보이도록 보정된 값(사용자 승인 버전) 그대로 사용한다.
const NAV = {
  bgBottom: "#162544",
  inactive: "rgba(245,245,240,0.55)",
  active: "#EBD58E",
  glow: "#D4AF37",
  line: "rgba(212,175,55,0.14)",
};

// [아이콘 — assets/icons/bottom_nav/ic_nav_{key}_{default|active}.svg 원본
// path 그대로] Flutter 쪽은 default/active를 완전히 다른 파일(단순 opacity
// 50%가 아니라 실제로 다른 SVG)로 교체하지만, 두 파일의 path 자체는
// 동일하고 color만 다르므로(F5F5F0 default / EBD58E active), 웹에서는
// 동일 path + currentColor + 비활성 시 50% opacity로 시각적으로 동일하게
// 재현한다(아이콘 1쌍만 유지해 코드 중복을 줄임 — 결과는 픽셀 동일).
const NAV_ITEMS: {
  key: string;
  label: string;
  href: string;
  icon: React.ReactNode;
}[] = [
  {
    key: "home",
    label: "홈",
    href: SINTONG_WEB_URLS.home,
    icon: (
      <svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.9" strokeLinejoin="round">
        <path d="M3 10.5 12 3l9 7.5" />
        <path d="M5.5 9v11h13V9" />
        <path d="M10 20v-5.5h4V20" />
      </svg>
    ),
  },
  {
    key: "shrine",
    label: "도완녀부적",
    href: SINTONG_WEB_URLS.shrine,
    icon: (
      <svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.9" strokeLinejoin="round">
        <path d="M12 2.8 19.5 6v5.5c0 4.6-3.2 8.4-7.5 9.7-4.3-1.3-7.5-5.1-7.5-9.7V6Z" />
        <path d="M12 7.5v9M9 10h6M9.5 13.5h5" />
      </svg>
    ),
  },
  {
    key: "pouch",
    label: "복주머니",
    href: SINTONG_WEB_URLS.pouch,
    icon: (
      <svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.9" strokeLinejoin="round" strokeLinecap="round">
        <path d="M9 6.5h6M10 3.5h4l-1 3h-2Z" />
        <path d="M9 6.5C5.5 9 4 12.5 4.5 15.8 5 19 8 21 12 21s7-2 7.5-5.2C20 12.5 18.5 9 15 6.5" />
        <path d="M10 14.5h4M12 12.5v5" />
      </svg>
    ),
  },
  {
    key: "my",
    label: "마이",
    href: SINTONG_WEB_URLS.home,
    icon: (
      <svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.9">
        <circle cx="12" cy="8.5" r="4" />
        <path d="M4.5 20.5c1-3.8 4-5.8 7.5-5.8s6.5 2 7.5 5.8" strokeLinecap="round" />
      </svg>
    ),
  },
];

export function SintongBottomNavBar({ activeKey = "home" }: { activeKey?: string }) {
  return (
    <nav
      className="fixed inset-x-0 bottom-0 z-40 backdrop-blur-[14px]"
      style={{
        paddingBottom: "env(safe-area-inset-bottom, 0px)",
        backgroundImage: `linear-gradient(180deg, ${NAV.bgBottom}00 0%, ${NAV.bgBottom}F0 30%, ${NAV.bgBottom}F0 100%)`,
        borderTop: `1px solid ${NAV.line}`,
      }}
      aria-label="귀인지도 하단 내비게이션"
    >
      <div className="mx-auto flex w-full max-w-[440px] items-stretch justify-between px-[18px] pt-3">
        {NAV_ITEMS.map((item) => {
          const active = item.key === activeKey;
          return (
            <a
              key={item.key}
              href={item.href}
              className="flex min-h-[54px] flex-1 flex-col items-center gap-[5px] transition-transform active:scale-[0.96]"
              style={{ color: active ? NAV.active : NAV.inactive }}
            >
              <span style={{ opacity: active ? 1 : 0.5 }}>{item.icon}</span>
              <span
                className="text-center text-[11px] leading-none"
                style={{
                  letterSpacing: "-0.11px",
                  fontWeight: active ? 700 : 600,
                }}
              >
                {item.label}
              </span>
              <span
                className="block h-1 w-1 rounded-full"
                style={{
                  backgroundColor: active ? NAV.active : "transparent",
                  boxShadow: active ? `0 0 8px ${NAV.glow}` : "none",
                }}
              />
            </a>
          );
        })}
      </div>
    </nav>
  );
}
