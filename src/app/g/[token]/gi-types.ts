// [2026-12, 진짜 1:1 포팅 — guinji_invite_nextjs/lib/types.js]
//
// [배경 — 사용자 격노 정정] 이전 작업(Phase 1)에서는 이 핸드오프 패키지를
// "참고 자료"로만 취급해 값(mark/color 등)만 골라 기존 relation-meta.ts/
// guinji-gm-theme.ts에 흩어 넣었다. 사용자가 "디자인이 완전히 틀리잖아"라고
// 명시적으로 지적한 뒤 README.md를 다시 확인한 결과 "이 폴더의 코드로
// 통째로 교체 · 디자인은 손대지 않습니다"가 명시된 지시였음을 확인했다.
// 이 파일은 `lib/types.js`를 번역(JS→TS)만 하고 **값은 전혀 바꾸지 않은**
// 1:1 포팅이다 — 기존 relation-meta.ts/guinji-gm-theme.ts와 우연히 겹치는
// 값(mark·color·label)이 있어도 이 파일을 다시 베이스로 쓴다(핸드오프
// 자체가 단일 소스).
//
// [재사용] bandOf/charFace/CHAR_BASE는 핸드오프의 같은 lib/types.js에서
// 이미 1:1 포팅되어 있는 `./char-face.ts`를 그대로 가져다 쓴다(중복 정의
// 금지). gradeOf의 컷오프(90/75/60/45)도 `./relation-narrative.ts`의
// 기존 포팅과 완전히 동일한 값이라 중복 정의하지 않고 여기서 새로 선언한다
// (이 파일이 핸드오프 UI 컴포넌트들의 단일 참조처가 되도록).
import type { GuinjiV2RelationType } from "@/lib/guinji-v2/relation";

export const TYPE_ORDER: GuinjiV2RelationType[] = [
  "CHEON_GWII",
  "SANG_SAENG",
  "HAP",
  "BI_HWA",
  "SANG_GEUK",
  "CHUNG",
];

export interface GiTypeMeta {
  label: string;
  short: string;
  mark: string;
  cat: "boost" | "path" | "care";
  color: string;
  dash: string | null;
  angle: number;
  desc: string;
}

export const TYPES: Record<GuinjiV2RelationType, GiTypeMeta> = {
  CHEON_GWII: {
    label: "천생귀인", short: "귀인", mark: "귀", cat: "boost", color: "#f5cf6a", dash: null, angle: -90,
    desc: "타고난 인연으로 서로를 살리고 크게 이끌어 주는 관계",
  },
  SANG_SAENG: {
    label: "상생동행", short: "상생", mark: "상", cat: "boost", color: "#6fd3a0", dash: null, angle: -30,
    desc: "한쪽이 다른 쪽을 살리고 키워주는 상생의 관계",
  },
  HAP: {
    label: "인연합", short: "인연", mark: "인", cat: "path", color: "#f08aa6", dash: null, angle: 30,
    desc: "일지가 합을 이루어 자연스럽게 끌리고 정이 깊어지는 관계",
  },
  BI_HWA: {
    label: "동류동반", short: "동반", mark: "동", cat: "path", color: "#8dbfd6", dash: null, angle: 90,
    desc: "같은 오행으로 결이 비슷해 편안하게 동행하는 관계",
  },
  SANG_GEUK: {
    label: "상극조율", short: "조율", mark: "조", cat: "care", color: "#b59cf0", dash: "5 4", angle: 150,
    desc: "서로 극하는 기운으로 긴장과 조율이 공존하는 관계",
  },
  CHUNG: {
    label: "충돌극복", short: "극복", mark: "극", cat: "care", color: "#ef7a55", dash: "1.1 3.9", angle: 210,
    desc: "일지가 충하여 부딪히지만 그만큼 성장을 만드는 관계",
  },
};

export const CATEGORIES: { k: "boost" | "path" | "care"; label: string; types: GuinjiV2RelationType[] }[] = [
  { k: "boost", label: "귀인", types: ["CHEON_GWII", "SANG_SAENG"] },
  { k: "path", label: "인연", types: ["HAP", "BI_HWA"] },
  { k: "care", label: "조율", types: ["SANG_GEUK", "CHUNG"] },
];

export const TIPS: Record<GuinjiV2RelationType, string[]> = {
  CHEON_GWII: ["중요한 결정 앞에서 먼저 의견을 물어보세요", "고마운 마음을 말로 전하면 인연이 더 깊어져요"],
  SANG_SAENG: ["서로의 성장을 응원하는 말 한마디가 큰 힘이 돼요", "한쪽만 주는 관계가 되지 않게 균형을 살펴 주세요"],
  HAP: ["자주 연락하지 않아도 괜찮아요. 함께한 시간을 기억해 주세요", "작은 약속을 꾸준히 지켜 주세요"],
  BI_HWA: ["결이 비슷해 편안한 사이예요. 새로운 경험을 함께해 보세요", "비슷해서 생기는 고집은 한 걸음 양보해 주세요"],
  SANG_GEUK: ["의견이 다를 땐 결론보다 이유를 먼저 들어 주세요", "거리를 조금 두면 오히려 관계가 편해져요"],
  CHUNG: ["부딪힘은 성장의 신호예요. 감정이 가라앉은 뒤 이야기해 주세요", "서로의 다른 점을 장점으로 바라봐 주세요"],
};

/** 화면에 한자가 나오지 않게 (서버 문장에 섞여 와도 제거) */
export function noHanja(s: string | null | undefined): string {
  return String(s || "").replace(/\s*\([\u4e00-\u9fff]+\)/g, "").replace(/[\u4e00-\u9fff]/g, "");
}

// 서버 ruleTrace 문장이 없을 때만 쓰는 기본 근거
export const REASONS: Record<GuinjiV2RelationType, [string, string][]> = {
  CHEON_GWII: [["S1", "일간 오행이 서로를 살려주는 상생 관계예요"], ["S2", "일지가 육합을 이뤄 자연스럽게 끌려요"], ["S3", "내게 부족한 오행을 크게 채워줘요"]],
  SANG_SAENG: [["S1", "상대의 일간이 내 일간을 생해 줘요"], ["S4", "식상·재성 흐름이 자연스럽게 이어져요"], ["S3", "부족한 오행을 일부 채워줘요"]],
  HAP: [["S2", "일지가 육합을 이뤄 정이 쉽게 쌓여요"], ["S5", "지지 사이에 합이 두 번 나타나요"], ["S3", "서로 부족한 오행을 고르게 보완해요"]],
  BI_HWA: [["S1", "일간 오행이 같아 결이 비슷해요"], ["S4", "비견·겁재 기운으로 동료 같은 사이예요"], ["S5", "합충이 적어 관계가 잔잔해요"]],
  SANG_GEUK: [["S1", "일간 오행이 서로 극하는 관계예요"], ["S4", "관성 기운이 강해 긴장감이 생겨요"], ["S3", "그래도 부족한 오행을 조금 채워줘요"]],
  CHUNG: [["S2", "일지가 충해 부딪히기 쉬워요"], ["S5", "지지 사이에 충·형이 함께 나타나요"], ["S3", "서로 없는 기운을 가져 배울 점이 많아요"]],
};

export function typeOf(code: string | undefined | null): GiTypeMeta {
  return (code && TYPES[code as GuinjiV2RelationType]) || {
    label: "인연", short: "인연", mark: "연", cat: "path", color: "#aea6c0", dash: null, angle: 90, desc: "",
  };
}

export function gradeOf(score: number): "S" | "A" | "B" | "C" | "D" {
  if (score >= 90) return "S";
  if (score >= 75) return "A";
  if (score >= 60) return "B";
  if (score >= 45) return "C";
  return "D";
}
