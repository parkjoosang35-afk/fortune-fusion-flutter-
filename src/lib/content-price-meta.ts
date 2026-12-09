// 콘텐츠 이용료(복주머니) 메타데이터 — "관리자에서 모든 유료 콘텐츠 가격을
// 한 화면에서 바꿀 수 있게 해달라"는 사용자 요구에 따라 신설.
//
// [설계] 실제 가격 "값"은 기존 point_policies 테이블(PointPolicy, source_type
// 단위)에 그대로 저장한다 — 새 테이블을 만들지 않는다(절대원칙: 모든 지급/차감은
// PointPolicy 등록, 기존 메커니즘 재사용). 이 파일은 그중 "사용자가 결제하듯
// 소비하는 콘텐츠성 유료 기능"만 골라 한글 라벨/설명/카테고리를 붙이는
// 화이트리스트 메타데이터다 — PointPolicyRow(모든 정책을 source_type 텍스트로만
// 보여주는 범용 화면)와 달리, 여기 등록된 항목만 "콘텐츠 이용료" 섹션에
// 한글 이름으로 노출되고 금액만 바로 수정할 수 있다.
//
// [신규 콘텐츠 추가 방법] 새 유료 기능을 추가할 때는:
//   1) 이 배열에 항목 하나 추가(sourceType/label/description/group)
//   2) point_policies 테이블에 해당 sourceType으로 레코드 생성(최초 1회,
//      시드 스크립트 또는 관리자 화면에서 "정책 추가"로 직접 등록)
//   3) 실제 차감 로직에서 하드코딩된 숫자 대신 반드시
//      `tx.pointPolicy.findUnique({ where: { sourceType } })`로 동적 조회할 것
//      (gunghap/unlocks, guinji/unlocks 참고 패턴 — 하드코딩 금지)
// 코드 재배포 없이 가격을 바꾸려면 이 세 단계가 전부 지켜져야 한다.
export interface ContentPriceMeta {
  sourceType: string;
  label: string;
  description: string;
  group: "ai_fortune" | "map" | "matching" | "premium";
  /** 이 정책이 아직 point_policies에 없을 때 화면에 보여줄 안내용 기본값(실제 차감 로직의 fallback과 반드시 일치시킬 것). */
  defaultAmount: number;
  defaultDailyLimit: number | null;
}

export const CONTENT_PRICE_META: ContentPriceMeta[] = [
  {
    sourceType: "ai_saju_request",
    label: "사주 상세보기(AI)",
    description: "1일 무료 횟수를 초과해 사주 상세 해석을 다시 볼 때 차감되는 복주머니.",
    group: "ai_fortune",
    defaultAmount: 100,
    defaultDailyLimit: 1,
  },
  {
    sourceType: "ai_daily_request",
    label: "오늘의 운세 상세(AI)",
    description: "1일 무료 횟수를 초과해 오늘의 운세 상세 해석을 다시 볼 때 차감되는 복주머니.",
    group: "ai_fortune",
    defaultAmount: 30,
    defaultDailyLimit: 1,
  },
  {
    sourceType: "ai_tarot_request",
    label: "타로 상세보기(AI)",
    description: "1일 무료 횟수를 초과해 타로 상세 해석을 다시 볼 때 차감되는 복주머니.",
    group: "ai_fortune",
    defaultAmount: 80,
    defaultDailyLimit: 1,
  },
  {
    sourceType: "ai_face_request",
    label: "관상 분석(AI)",
    description: "1일 무료 횟수를 초과해 관상 분석을 다시 볼 때 차감되는 복주머니.",
    group: "ai_fortune",
    defaultAmount: 150,
    defaultDailyLimit: 1,
  },
  {
    sourceType: "ai_palm_request",
    label: "손금 분석(AI)",
    description: "1일 무료 횟수를 초과해 손금 분석을 다시 볼 때 차감되는 복주머니.",
    group: "ai_fortune",
    defaultAmount: 150,
    defaultDailyLimit: 1,
  },
  {
    sourceType: "ai_consultation_message",
    label: "AI 상담 메시지",
    description: "1일 무료 횟수를 초과해 AI 상담 메시지를 보낼 때 건당 차감되는 복주머니.",
    group: "ai_fortune",
    defaultAmount: 10,
    defaultDailyLimit: 10,
  },
  {
    sourceType: "guinji_unlock_special",
    label: "귀인지도 — 스페셜 해설 해금",
    description: "귀인지도에서 특정 관계의 스페셜 해설을 복주머니로 해금할 때 차감되는 금액.",
    group: "map",
    defaultAmount: 50,
    defaultDailyLimit: 5,
  },
  {
    sourceType: "gunghap_detail_unlock",
    label: "궁합지도 — 상세 보고서 해금",
    description: "궁합지도에서 상세 보고서를 복주머니로 해금할 때 차감되는 금액.",
    group: "map",
    defaultAmount: 100,
    defaultDailyLimit: null,
  },
  {
    sourceType: "matching_like",
    label: "운명의 동행 — 관심표시(좋아요)",
    description: "매칭 상대에게 관심표시(좋아요)를 보낼 때 차감되는 복주머니.",
    group: "matching",
    defaultAmount: 20,
    defaultDailyLimit: null,
  },
  {
    sourceType: "premium_saju_v3",
    label: "귀인지도 정통종합사주 (50p 리포트)",
    description:
      "신규 프리미엄 유료 사주 기능 — 50페이지 PDF 리포트 생성 비용. 가격 확정 전 임시값(990)이며, 여기서 언제든 변경 가능(앱 재배포 불필요).",
    group: "premium",
    defaultAmount: 990,
    defaultDailyLimit: null,
  },
];

export function findContentPriceMeta(sourceType: string): ContentPriceMeta | undefined {
  return CONTENT_PRICE_META.find((m) => m.sourceType === sourceType);
}

export const CONTENT_PRICE_GROUP_LABEL: Record<ContentPriceMeta["group"], string> = {
  ai_fortune: "AI 운세 콘텐츠",
  map: "지도형 콘텐츠(귀인지도/궁합지도)",
  matching: "매칭(운명의 동행)",
  premium: "프리미엄 신규 기능",
};
