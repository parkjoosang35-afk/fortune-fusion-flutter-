// [2026-12, "귀인지도 초대장도 앱 메인 디자인 그대로" — 사용자 명시 지시]
// "귀인지도도 궁합지도랑 똑같이 메인에 있는 디자인을 갓다 쓰고 초대장
// 기능을 만들어줘" 요청에 따라, Flutter 실제 메인 화면
// (`lib/features/guinji/presentation/guinji_map_result_screen.dart`)이
// 쓰는 색상 토큰 `GmColors`(`lib/features/guinji/theme/guinji_map_theme.dart`,
// "심야의 신전 — Midnight Temple" v5 디자인 핸드오프)를 1:1 그대로
// 웹(TypeScript 상수)으로 옮긴다.
//
// [기존 `/g/[token]` 웹 랜딩과의 차이] 기존 웹 랜딩(`page.tsx` 등)은
// 2026-09에 이식된 구버전 "아이보리+로즈골드"(#0A0716/#F5CF6A 단일 톤)
// 팔레트를 쓰고 있었는데, 그 이후 앱 메인 화면은 v5 핸드오프로 전면
// 교체되어 네이비 배경(#111C33) + 카카오 옐로 Primary 버튼(#FEE500)
// 조합으로 바뀌어 있었다 — 즉 초대장(웹)과 메인(앱)이 서로 다른 색을
// 쓰는 상태였다. 이 파일은 그 간극을 메워 "실제 메인과 완전히 같은
// 색"으로 초대장을 다시 그리기 위한 단일 소스다.
//
// [값 변경 금지] 아래 값은 전부 Flutter `GmColors`/`GmText` 상수를 그대로
// 옮긴 것이다 — 임의로 색을 더하거나 바꾸지 않는다(1:1 이식 원칙).
export const GM = {
  bgTop: "#111C33",
  bgBottom: "#111C33",
  bg: "#111C33",
  card: "#1C1230",
  sheet: "#170E29",
  fg: "#F8F2E6",
  onFg: "#1A0D2E",
  muted: "rgba(232,220,200,0.62)",
  dim: "rgba(232,220,200,0.40)",
  line: "rgba(255,235,200,0.14)",
  hair: "rgba(255,235,200,0.08)",
  gold: "#F5CF6A",
  goldTop: "#FCE7B0",
  goldShadow: "rgba(245,207,106,0.35)",
  danger: "#EF7A55",
  red: "#C94A3B",
  // ── SPEC §2 — 모든 Primary CTA는 카카오 옐로 단색 ──
  primary: "#FEE500",
  onPrimary: "#191600",
  primaryShadow: "rgba(254,229,0,0.28)",
  disabledBg: "rgba(255,235,200,0.08)",
} as const;

export const SERIF_GM = "'Noto Serif KR', serif";

/** 관계유형 6종 색상 — `guinji_type_spec.dart`의 `guinjiTypes[].color`와
 * 완전히 동일(이미 `relation-meta.ts`의 `RELATION_COLOR`와 같은 값이지만,
 * 이 파일에서도 독립적으로 참조할 수 있도록 재노출한다). */
export const GM_TYPE_COLOR: Record<string, string> = {
  CHEON_GWII: "#F5CF6A",
  HAP: "#F08AA6",
  SANG_SAENG: "#6FD3A0",
  BI_HWA: "#8DBFD6",
  SANG_GEUK: "#B59CF0",
  CHUNG: "#EF7A55",
};

/** `guinji_type_spec.dart`의 `guinjiTypeOrder`(지도 배치 각도 기준 순서 —
 * CHEON_GWII → SANG_SAENG → HAP → BI_HWA → SANG_GEUK → CHUNG)와 동일.
 * `relation-meta.ts`의 `GUINJI_V2_RELATION_TYPE_ORDER`(CHEON_GWII → HAP →
 * SANG_SAENG → SANG_GEUK → BI_HWA → CHUNG, 집계/범례용 순서)와는 다른
 * 순서이므로 혼용하지 않는다 — 지도 배치에는 반드시 이 순서를 쓴다.
 */
export const GM_TYPE_ORDER = [
  "CHEON_GWII",
  "SANG_SAENG",
  "HAP",
  "BI_HWA",
  "SANG_GEUK",
  "CHUNG",
] as const;
