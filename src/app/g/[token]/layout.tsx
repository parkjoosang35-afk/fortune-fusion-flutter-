// [2026-12, 진짜 1:1 포팅 — 전체교체 2차 정정]
//
// [배경] 사용자가 "디자인이 완전히 틀리잖아"라고 명시적으로 지적한 뒤,
// 핸드오프 패키지(`guinji_invite_nextjs`) README의 "기존 admin_web에 루트
// layout이 이미 있으면 이 파일(app/layout.jsx)은 쓰지 말고, globals.css를
// /g 라우트에서만 import하세요" 지침에 따라 이 세그먼트 레이아웃을
// 재작성했다. 이전(Phase 1) 버전은 별도 핸드오프 패키지(`nextjs_guiindo`,
// 이번 것과는 다른 과거 참고자료)의 Noto Serif KR + Pretendard Variable
// jsdelivr `<link>` 태그 방식을 썼는데, 이번 핸드오프의 `gi-globals.css`는
// 자체 `@import url(...)`로 Gowun Batang·Noto Serif KR(600,900)·IBM Plex
// Mono·Pretendard(static, non-Variable)를 전부 포함하고 있어 더 이상
// 필요 없다 — 두 폰트 로딩 경로가 공존하면 중복 로드가 된다.
//
// [범위] 루트 `layout.tsx`(Geist 폰트, 관리자 대시보드 전역)는 손대지
// 않는다 — 이 파일은 `/g/[token]` 하위 트리에만 영향을 준다. CSS 클래스가
// 전부 `gi-` 접두사이고 전역 선택자(`html, body` 등)도 `.gi-root` 아래로
// 스코프했으므로(gi-globals.css 자체 주석 참고) admin_web의 다른 라우트와
// 충돌하지 않는다.
import "./gi-globals.css";

export default function GuinjiInviteLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return <>{children}</>;
}
