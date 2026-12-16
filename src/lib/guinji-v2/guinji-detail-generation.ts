// 귀인지도(Guinji Map) — 스페셜 해설(10장 풀이) LLM 생성/캐시 공용 모듈.
//
// [2026-12 사용자 지시 — "귀인지도도 해석을 LLM을 써서 정확하게 관계에
// 대해서 해석을 해줘야 해"] 궁합지도(gunghap)의
// gunghap-detail-generation.ts 패턴(캐시 확인 → 없으면 in-flight 중복
// 제거된 생성 → DB 캐시 저장)을 그대로 이식한다.
//
// [절대 원칙 — 과금과 생성을 분리] 이 모듈은 "10장 풀이 중 LLM 담당 7개
// 필드를 만들고 GuinjiRelationship.llmDetailJson에 캐시하는 일"만 한다.
// 포인트/광고/프리패스 차감·환불(결제 관련 로직)은 전혀 알지 못한다 —
// 그 책임은 호출부(unlocks/route.ts)에 그대로 남는다.
//
// [캐시 — GuinjiRelationship.llmDetailJson, 최초 1회만 생성] 같은 관계가
// 다시 조회될 때(재해금 없이 재열람하는 경우 등)는 LLM을 다시 호출하지
// 않고 캐시된 콘텐츠를 그대로 돌려준다. 단, 멤버 정보(생년월일/성별 등)가
// PATCH로 수정되면 호출부가 이 캐시를 null로 리셋하므로, 다음 조회 때
// 자동으로 재생성된다.
import { prisma } from "@/lib/db";
import type { GuinjiV2RelationResult } from "./relation";
import { RELATION_TYPES } from "./relation";
import { buildOhaengEvidence } from "./narrative";
import {
  generateGuinjiInterpret,
  GUINJI_INTERPRET_MODEL,
  type GuinjiInterpretDetail,
} from "./guinji-interpret-service";

/** 생성에 필요한 최소 컬럼만 받는다 — 호출부(unlocks/route.ts)가 서로
 * 다른 Prisma include 모양을 넘겨도 되도록 느슨한 구조 타입으로 받는다. */
export interface GuinjiRelationshipForDetail {
  id: number;
  relationType: string;
  chemistryScore: number;
  ohaengEvidence: string; // JSON: GuinjiOhaengEvidence
  llmDetailJson: string | null;
  llmSource: string | null;
}

export interface GuinjiMemberInfoForDetail {
  name: string;
  gender: string | null;
}

export interface GuinjiOwnerInfoForDetail {
  name: string;
  gender: string | null;
}

export interface GuinjiDetailResolveOutcome {
  detail: GuinjiInterpretDetail;
  llmSource: "llm" | "template";
  /** 이번 호출에서 실제로 새로 생성했는지(true) 혹은 기존 캐시를 그대로
   * 반환했는지(false) — 과금측(unlocks/route.ts)의 환불 판단에 사용. */
  generatedJustNow: boolean;
}

/**
 * [동시 요청 시 중복 LLM 호출 방지 - 프로세스 내 in-flight 중복 제거]
 * 같은 relationshipId에 대해 거의 동시에 여러 해금 요청이 들어와도 LLM을
 * 중복 호출하지 않도록, 생성 작업을 프로세스 내 Map으로 공유한다.
 */
const inFlightGeneration = new Map<
  number,
  Promise<{ detail: GuinjiInterpretDetail; llmSource: "llm" | "template" }>
>();

/**
 * [공용 진입점] 캐시가 있으면 그대로 반환하고, 없으면 생성 후 캐시에
 * 저장한다. unlocks/route.ts가 해금 직후 이 함수를 호출한다.
 */
export async function resolveGuinjiDetail(
  relationship: GuinjiRelationshipForDetail,
  owner: GuinjiOwnerInfoForDetail,
  member: GuinjiMemberInfoForDetail,
): Promise<GuinjiDetailResolveOutcome> {
  if (relationship.llmDetailJson) {
    try {
      const detail = JSON.parse(relationship.llmDetailJson) as GuinjiInterpretDetail;
      const llmSource = (relationship.llmSource as "llm" | "template") ?? "template";
      return { detail, llmSource, generatedJustNow: false };
    } catch {
      // 캐시 파싱 실패 시 아래로 흘려보내 재생성한다(방어적 처리).
    }
  }

  let generation = inFlightGeneration.get(relationship.id);
  if (!generation) {
    generation = (async () => {
      try {
        return await generateAndCacheDetail(relationship, owner, member);
      } finally {
        inFlightGeneration.delete(relationship.id);
      }
    })();
    inFlightGeneration.set(relationship.id, generation);
  }
  const generated = await generation;
  return { ...generated, generatedJustNow: true };
}

/**
 * [LLM 생성 + 캐시 저장 본체] — 반드시 `resolveGuinjiDetail()`을 통해서만
 * 호출해야 한다(in-flight 중복 제거 보장 목적).
 */
async function generateAndCacheDetail(
  relationship: GuinjiRelationshipForDetail,
  owner: GuinjiOwnerInfoForDetail,
  member: GuinjiMemberInfoForDetail,
): Promise<{ detail: GuinjiInterpretDetail; llmSource: "llm" | "template" }> {
  const evidence = JSON.parse(relationship.ohaengEvidence) as ReturnType<
    typeof buildOhaengEvidence
  >;
  const relationType = relationship.relationType as GuinjiV2RelationResult["relationType"];
  const relationMeta = RELATION_TYPES[relationType];

  const ownerGender = owner.gender === "male" || owner.gender === "female" ? owner.gender : null;
  const memberGender =
    member.gender === "male" || member.gender === "female" ? member.gender : null;

  const interpretOutcome = await generateGuinjiInterpret({
    relationType,
    relationTypeLabel: relationMeta?.label ?? evidence.relationTypeLabel,
    relationTypeDesc: relationMeta?.desc ?? "",
    grade: evidence.grade,
    chemistryScore: relationship.chemistryScore,
    ruleTrace: evidence.ruleTrace,
    freeNarrative: { reason: evidence.reason },
    owner: { name: owner.name, gender: ownerGender },
    member: { name: member.name, gender: memberGender },
  });

  await prisma.aiRequestLog
    .create({
      data: {
        domain: "guinji",
        requestRefId: relationship.id,
        aiModel: GUINJI_INTERPRET_MODEL,
        status: interpretOutcome.source === "llm" ? "success" : "failed",
      },
    })
    .catch((e) => console.error("[guinji/detail] AiRequestLog 적재 실패:", e));

  await prisma.guinjiRelationship.update({
    where: { id: relationship.id },
    data: {
      llmDetailJson: JSON.stringify(interpretOutcome.detail),
      llmSource: interpretOutcome.source,
      llmModel: GUINJI_INTERPRET_MODEL,
      llmGeneratedAt: new Date(),
    },
  });

  console.log(
    `[guinji/detail] 해석 생성 완료 relationshipId=${relationship.id} relationType=${relationType} ` +
      `source=${interpretOutcome.source} attemptLog=${JSON.stringify(interpretOutcome.attemptLog)}`,
  );

  return { detail: interpretOutcome.detail, llmSource: interpretOutcome.source };
}

/** 응답 직렬화용 — unlocks/route.ts가 Flutter에 내려줄 필드 집합. */
export function serializeGuinjiDetail(detail: GuinjiInterpretDetail) {
  return {
    summary: detail.summary,
    energy: detail.energy,
    bond: detail.bond,
    role: detail.role,
    together: detail.together,
    caution: detail.caution,
    letter: detail.letter,
  };
}
