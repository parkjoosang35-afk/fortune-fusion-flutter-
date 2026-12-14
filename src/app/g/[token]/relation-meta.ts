// 관계 유형(V2 6종) 메타데이터 — 웹 미리보기 결과 표시용.
//
// [2026-10-13 통합 — 12종→V2 6종 전환] 기존 12라벨 체계(JORYEOK/
// JAGEUKJE 등)를 완전히 대체한다. 관계유형 자체의 단일 소스는
// `@/lib/guinji-v2/relation`(GuinjiV2RelationType, RELATION_TYPES,
// GUINJI_V2_RELATION_TYPE_ORDER)이며, 이 파일은 그 6종에 대응하는
// "웹 랜딩 전용" 표시값(hanja·subtitle·color)만 보강해 제공한다.
// label/description은 엔진(RELATION_TYPES)과 100% 동일한 문구를
// 그대로 재사용한다(새 문구를 만들지 않음).
//
// [2026-12 정정 — 한자→한글 전환] Flutter `guinji_type_spec.dart`는
// 이미 "한문 아이콘을 사람들이 무슨 뜻인지 모른다"는 사용자 피드백으로
// hanja 필드를 레거시 취급하고 Material 아이콘으로 바꿨다. 웹은
// 아이콘 대신 "귀·상·인·동·조·극" 단일 한글 표식으로 맞춘다(디자인
// 검토 후 사용자 확정: "2.한글"). 필드명은 기존 소비처 영향을 최소화
// 하기 위해 `hanja`를 그대로 쓰되, 값은 한글 1글자다(한자 아님).
import { RELATION_TYPES, GUINJI_V2_RELATION_TYPE_ORDER, type GuinjiV2RelationType } from "@/lib/guinji-v2/relation";

export interface GuinjiRelationTypeMeta {
  label: string;
  /** 단일 한글 표식(귀/상/인/동/조/극) — 한자 아님. 필드명은 하위호환용. */
  hanja: string;
  subtitle: string;
  description: string;
}

const HANJA: Record<GuinjiV2RelationType, string> = {
  CHEON_GWII: "귀",
  HAP: "인",
  SANG_SAENG: "상",
  BI_HWA: "동",
  SANG_GEUK: "조",
  CHUNG: "극",
};

// [subtitle] Flutter GuinjiTypeSpec.short(짧은 이름)를 그대로 가져온다 —
// 결과 카드 한 줄 요약("OOO님과 당신은 {subtitle}의 결이에요")에 쓰인다.
const SUBTITLE: Record<GuinjiV2RelationType, string> = {
  CHEON_GWII: "귀인",
  HAP: "인연",
  SANG_SAENG: "상생",
  BI_HWA: "동반",
  SANG_GEUK: "조율",
  CHUNG: "극복",
};

export const GUINJI_RELATION_TYPES: Record<GuinjiV2RelationType, GuinjiRelationTypeMeta> =
  Object.fromEntries(
    GUINJI_V2_RELATION_TYPE_ORDER.map((key) => [
      key,
      {
        label: RELATION_TYPES[key].label,
        hanja: HANJA[key],
        subtitle: SUBTITLE[key],
        description: RELATION_TYPES[key].desc,
      },
    ]),
  ) as Record<GuinjiV2RelationType, GuinjiRelationTypeMeta>;
