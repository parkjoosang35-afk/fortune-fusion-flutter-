// 궁합지도(Gunghap Map) — 분야별 "상세 보고서"(LLM 해석) 생성/캐시 공용 모듈.
//
// [2026-12 "게스트도 상세 보고서를 무료로 본다" 설계 반영] 기존에는 이
// 생성 로직이 `results/[resultId]/unlock/route.ts`(소유자 전용, 100
// 복주머니 결제 후 호출) 안에 비공개 함수로만 있었다. 이번 변경으로
// `g/[token]/join/route.ts`(게스트, 무료, 비로그인)도 **정확히 같은
// 생성 파이프라인**을 타야 하므로, 두 라우트가 공유할 수 있도록 이
// 파일로 분리한다.
//
// [절대 원칙 — 과금과 생성을 분리] 이 모듈은 "상세 텍스트를 만들고
// 캐시에 저장하는 일"만 한다. 복주머니 차감/환불(결제 관련 로직)은
// 전혀 알지 못한다 — 그 책임은 호출부(unlock/route.ts)에 그대로 남아
// 있다. 덕분에 게스트의 무료 열람(join)이 이 모듈을 호출해도 "결제"라는
// 개념 자체가 끼어들 여지가 없다(새 결제 수단을 발명할 필요가 없음).
//
// [캐시 — GunghapPairResult.llmDetailJson, 최초 1회만 생성] 게스트가
// join 시점에 먼저 생성해 캐시해 두면, 이후 소유자가 앱에서 100
// 복주머니로 "잠금해제"를 눌러도 이 모듈을 다시 호출하지 않고(비용 없는
// 캐시 히트) 동일한 콘텐츠를 그대로 돌려준다 — "똑같은 상세 보고서를
// 양쪽(게스트/소유자)이 보게 된다"는 요구사항을 자연스럽게 만족한다.
import { prisma } from "@/lib/db";
import type { GunghapCategoryId } from "./gunghap-category-rules";
import { gradeCategory } from "./gunghap-category-rules";
import type { GunghapFactResult } from "./gunghap-relation-fact";
import { categoryLabel } from "./gunghap-narrative";
import { buildFreeNarrative7 } from "./gunghap-sub-narrative";
import { generateGunghapInterpret, GUNGHAP_INTERPRET_MODEL } from "./gunghap-interpret-service";
import { buildGunghapRealityDigestEntries } from "./gunghap-reality-fields";

// [2026-11 유료 보고서 7단계 확대] 기존 4필드(레거시, majorId=null 8개
// 분야 전체)는 그대로 유지되고, 주제 선택(majorId 있음) 경로만 새 3개
// 필드(communicationStyle/growthPotential/cautionPoint)가 채워진다 —
// 선택적 필드로 두어 레거시 데이터(이 3필드 없음)와 타입 호환성을 유지한다.
export interface StoredCategoryResult {
  categoryId: GunghapCategoryId;
  grade: string;
  gradeCode: string;
  relationshipFeature: string;
  strength: string;
  conflictRisk: string;
  communicationStyle?: string;
  growthPotential?: string;
  cautionPoint?: string;
  improvement: string;
}

const ALLOWED_CATEGORY_IDS: GunghapCategoryId[] = [
  "love", "marriage", "intimacy", "persona", "wealth", "business", "friend", "family",
];

export function isKnownGunghapCategoryId(majorId: string | null | undefined): majorId is GunghapCategoryId {
  return majorId != null && (ALLOWED_CATEGORY_IDS as string[]).includes(majorId);
}

/** 생성에 필요한 최소 컬럼만 받는다 — join(생성 직후)/unlock(조회 후)
 * 양쪽에서 서로 다른 Prisma 조회 모양을 그대로 넘겨도 되도록 느슨한
 * 구조 타입으로 받는다. */
export interface GunghapPairResultForDetail {
  id: number;
  majorId: string | null;
  subName: string | null;
  guestName: string;
  guestGender: string;
  factTrace: string;
  categoryResults: string;
  llmDetailJson: string | null;
  llmSource: string | null;
  /** [Stage 4] 이 결과가 생성되던 순간에 얼려 둔 소유자 현실정보
   * 스냅샷(JSON 문자열, 없으면 null) — 반드시 이 저장된 값만 참조하고
   * 절대 UserProfile을 다시 조회하지 않는다(어뷰징 차단 원칙,
   * gunghap-reality-fields.ts 파일 상단 주석 참고). */
  ownerRealitySnapshotJson?: string | null;
}

export interface GunghapDetailResolveOutcome {
  llmDetailList: StoredCategoryResult[];
  llmSource: "llm" | "template";
  /** 이번 호출에서 실제로 새로 생성했는지(true) 혹은 기존 캐시를 그대로
   * 반환했는지(false) — 과금측(unlock)의 환불 판단에 사용될 수 있다. */
  generatedJustNow: boolean;
}

/**
 * [동시 요청 시 중복 LLM 호출 방지 - 프로세스 내 in-flight 중복 제거]
 * 같은 resultId에 대해 거의 동시에 여러 요청(게스트의 join + 소유자의
 * unlock이 겹치는 극단적 경우 포함)이 들어와도 LLM을 중복 호출하지 않도록,
 * 생성 작업을 프로세스 내 Map으로 공유한다.
 */
const inFlightGeneration = new Map<number, Promise<{ llmDetailList: StoredCategoryResult[]; llmSource: "llm" | "template" }>>();

/**
 * [공용 진입점] 캐시가 있으면 그대로 반환하고, 없으면 생성 후 캐시에
 * 저장한다. join(무료, 게스트)·unlock(유료, 소유자) 양쪽에서 동일하게
 * 호출한다 — "같은 결과물을 양쪽이 본다"는 요구사항의 핵심 구현체.
 */
export async function resolveGunghapDetail(
  result: GunghapPairResultForDetail,
  ownerId: number,
  ownerNameHint: string | null,
): Promise<GunghapDetailResolveOutcome> {
  if (result.llmDetailJson) {
    try {
      const parsed = JSON.parse(result.llmDetailJson);
      const llmDetailList: StoredCategoryResult[] = Array.isArray(parsed) ? parsed : [parsed];
      const llmSource = (result.llmSource as "llm" | "template") ?? "template";
      return { llmDetailList, llmSource, generatedJustNow: false };
    } catch {
      // 캐시 파싱 실패 시 아래로 흘려보내 재생성한다(방어적 처리).
    }
  }

  let generation = inFlightGeneration.get(result.id);
  if (!generation) {
    generation = (async () => {
      try {
        return await generateAndCacheDetail(result, ownerId, ownerNameHint);
      } finally {
        inFlightGeneration.delete(result.id);
      }
    })();
    inFlightGeneration.set(result.id, generation);
  }
  const generated = await generation;
  return { ...generated, generatedJustNow: true };
}

/**
 * [LLM 생성 + 캐시 저장 본체] — 반드시 `resolveGunghapDetail()`을 통해서만
 * 호출해야 한다(in-flight 중복 제거 보장 목적).
 */
async function generateAndCacheDetail(
  result: GunghapPairResultForDetail,
  ownerId: number,
  ownerNameHint: string | null,
): Promise<{ llmDetailList: StoredCategoryResult[]; llmSource: "llm" | "template" }> {
  const fact = JSON.parse(result.factTrace) as GunghapFactResult;
  const stored = JSON.parse(result.categoryResults) as StoredCategoryResult[];

  // [2026-11 궁합 주제 반영 지시서 — Section 4] 사용자가 1개 주제를 선택한
  // 결과(majorId 있음)만 실제 LLM 해석을 생성한다. majorId가 없는 레거시
  // 결과는 기존 동작(8분야 전체 결정론적 템플릿 그대로 반환)을 100% 유지한다.
  if (!isKnownGunghapCategoryId(result.majorId)) {
    const llmDetailList = stored;
    await prisma.gunghapPairResult.update({
      where: { id: result.id },
      data: {
        llmDetailJson: JSON.stringify(llmDetailList),
        llmSource: "template",
        llmModel: null,
        llmGeneratedAt: new Date(),
      },
    });
    return { llmDetailList, llmSource: "template" };
  }

  // ── 실제 LLM 호출(트랜잭션 밖) ──
  const targetCategoryId = result.majorId as GunghapCategoryId;
  const targetStored = stored.find((c) => c.categoryId === targetCategoryId) ?? stored[0];

  const gradeResult = gradeCategory(fact, targetCategoryId);

  const ownerUser = await prisma.user.findUnique({
    where: { id: ownerId },
    select: { gender: true, nickname: true },
  });
  const ownerName = ownerNameHint ?? ownerUser?.nickname ?? "나";
  const ownerGender =
    ownerUser?.gender === "male" || ownerUser?.gender === "female" ? ownerUser.gender : null;
  const guestGenderRaw = result.guestGender;
  const guestGender = guestGenderRaw === "male" || guestGenderRaw === "female" ? guestGenderRaw : null;

  const freeNarrative7 = buildFreeNarrative7(
    targetCategoryId,
    result.subName ?? null,
    gradeResult.evidence,
    {
      relationshipFeature: targetStored.relationshipFeature,
      strength: targetStored.strength,
      conflictRisk: targetStored.conflictRisk,
      improvement: targetStored.improvement,
    },
  );

  // [Stage 4 — 어뷰징 차단] 이 결과가 생성되던 "그 순간"에 얼려 둔
  // 스냅샷만 읽는다 — 지금 이 함수가 실행되는 시점의 라이브
  // UserProfile을 조회하는 코드는 절대 추가하지 않는다(생성 이후 프로필을
  // 고쳐도 이미 저장된 result.ownerRealitySnapshotJson은 그대로이므로,
  // 이 캐시가 재생성될 일이 없다 — 어뷰징 경로 자체가 존재하지 않음).
  const realityEntries = buildGunghapRealityDigestEntries(
    result.ownerRealitySnapshotJson,
    targetCategoryId,
  );

  const interpretOutcome = await generateGunghapInterpret({
    topic: {
      categoryId: targetCategoryId,
      categoryLabel: categoryLabel(targetCategoryId),
      subName: result.subName ?? null,
    },
    evidence: gradeResult.evidence,
    grade: gradeResult.grade,
    freeNarrative: freeNarrative7,
    owner: { name: ownerName, gender: ownerGender },
    guest: { name: result.guestName, gender: guestGender },
    relationTypeLabel: fact.base.relationTypeLabel,
    realityEntries,
  });

  const llmDetailEntry: StoredCategoryResult = {
    categoryId: targetCategoryId,
    grade: gradeResult.grade,
    gradeCode: gradeResult.gradeCode,
    relationshipFeature: interpretOutcome.detail.relationshipFeature,
    strength: interpretOutcome.detail.strength,
    conflictRisk: interpretOutcome.detail.conflictRisk,
    communicationStyle: interpretOutcome.detail.communicationStyle,
    growthPotential: interpretOutcome.detail.growthPotential,
    cautionPoint: interpretOutcome.detail.cautionPoint,
    improvement: interpretOutcome.detail.improvement,
  };
  const llmDetailList = [llmDetailEntry];

  await prisma.aiRequestLog
    .create({
      data: {
        domain: "gunghap",
        requestRefId: result.id,
        aiModel: GUNGHAP_INTERPRET_MODEL,
        status: interpretOutcome.source === "llm" ? "success" : "failed",
      },
    })
    .catch((e) => console.error("[gunghap/detail] AiRequestLog 적재 실패:", e));

  await prisma.gunghapPairResult.update({
    where: { id: result.id },
    data: {
      llmDetailJson: JSON.stringify(llmDetailList),
      llmSource: interpretOutcome.source,
      llmModel: GUNGHAP_INTERPRET_MODEL,
      llmGeneratedAt: new Date(),
    },
  });

  console.log(
    `[gunghap/detail] 해석 생성 완료 resultId=gr_${result.id} category=${targetCategoryId} ` +
      `source=${interpretOutcome.source} attemptLog=${JSON.stringify(interpretOutcome.attemptLog)}`,
  );

  return { llmDetailList, llmSource: interpretOutcome.source };
}

/** 응답 직렬화용 — 두 라우트(join/unlock)가 동일한 필드 집합을 내려주도록
 * 공용 매핑 함수로 둔다(필드 누락/순서 불일치 방지). */
export function serializeGunghapDetailList(list: StoredCategoryResult[]) {
  return list.map((c) => ({
    categoryId: c.categoryId,
    grade: c.grade,
    relationshipFeature: c.relationshipFeature,
    strength: c.strength,
    conflictRisk: c.conflictRisk,
    communicationStyle: c.communicationStyle,
    growthPotential: c.growthPotential,
    cautionPoint: c.cautionPoint,
    improvement: c.improvement,
  }));
}
