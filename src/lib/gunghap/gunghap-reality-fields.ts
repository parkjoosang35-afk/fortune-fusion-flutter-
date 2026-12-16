// 궁합지도(Gunghap Map) — Stage 4 "서사 레이어 현실정보 반영" 화이트리스트.
//
// [절대 원칙 1 — 손님 마음대로] "현실정보는 손님이 넣어도 되고 안 넣어도
// 되고 자기 마음"(사용자 확정 지시). 이 모듈은 입력을 강제하지 않는다 —
// 이미 premium_saju 04 화면에서 자발적으로 "저장"을 켠 회원만
// UserProfile.reality*에 값이 존재하고, 그 값을 "있으면 반영, 없으면
// 그 분야는 그냥 현실정보 없이 생성"한다(saju-renewal Stage 3의
// topic-reality-fields.ts와 동일 철학 재사용).
//
// [절대 원칙 2 — 완전 반영, 단 모순 없이] saju-renewal처럼 "2개 필드만
// 좁게"가 아니라 5개 필드(결혼/자녀/직업/연애/관심분야) 전부를 반영
// 대상에 올린다. 다만 "이 상대와의 궁합"이라는 궁합지도 특유의 맥락
// 때문에, 모든 필드를 모든 분야에 붙이면 모순이 생길 수 있다(예: 현재
// 배우자가 있는 회원이 "썸 단계" 상대와의 연애 궁합을 보는 경우,
// "연애 중이시라면..."을 그대로 끼얹으면 상대가 배우자인지 썸인지
// 구분이 안 되는 혼란이 생긴다). 그래서 "이 분야에서 실제로 자연스럽게
// 녹아드는 필드"만 분야별로 가려 뽑는다 — 화이트리스트에 없는 조합은
// 절대 프롬프트에 노출되지 않는다.
//
// [절대 원칙 3 — 어뷰징 차단: "생성 시점 1회 스냅샷"] 이 모듈은 "지금
// 이 순간의 라이브 UserProfile"을 읽는 함수를 제공하지 않는다 — 오직
// "이미 떠낸 스냅샷(JSON 문자열)에서 분야별 엔트리를 뽑는" 순수 함수만
// 제공한다. 실제로 UserProfile을 읽는 것은 GunghapInvite/GunghapPairResult
// (DIRECT)를 "생성하는 바로 그 API 호출" 단 한 번뿐이며(invites/route.ts,
// direct/route.ts), 그 값은 ownerRealitySnapshotJson 컬럼에 영구히
// 박제된다. 이렇게 하면:
//   - 손님이 결제(100P) 전에 궁합을 "생성"하는 시점의 상황이 콘텐츠에
//     반영되고,
//   - 결제 후 회원이 프로필의 현실정보를 수십 번 고쳐도 이미 생성된
//     궁합 결과의 LLM 캐시(GunghapPairResult.llmDetailJson)가 무효화될
//     방법이 구조적으로 없다 — "프로필을 반복 수정 → 캐시 무효화 →
//     LLM 무료 재호출"을 유도할 수 있는 입구 자체가 없다(saju-renewal의
//     realityDigestHash 캐시-무효화 패턴을 궁합지도에는 의도적으로
//     이식하지 않는 이유).
import type { GunghapCategoryId } from "./gunghap-category-rules";

export type GunghapRealityFieldKey = "marriage" | "kids" | "job" | "love" | "interest";

/** [생성 시점에만 사용] 소유자 프로필에서 그대로 떠낸 원본 스냅샷 — 이
 * 시점 이후로는 절대 다시 조회하지 않는다. */
export interface GunghapOwnerRealitySnapshot {
  marriage?: string | null;
  kids?: string | null;
  job?: string | null;
  love?: string | null;
  interest?: string[] | null;
}

/**
 * [화이트리스트 — 분야별로 "모순 없이 자연스럽게 녹아드는" 필드만]
 *   - love(연애): love만. marriage는 일부러 뺀다 — "연애 궁합"을 보면서
 *     "기혼이신 상황"을 들이대면 이 상대가 배우자인지 다른 사람인지
 *     혼란을 준다. love 값 자체도 "지금 내 전반적 연애 상태"일 뿐 이
 *     상대와의 관계를 가리키는 게 아니므로, 프롬프트 쪽에서 반드시
 *     "상대=이 현실정보의 대상이라고 단정 금지"를 명시한다(아래
 *     gunghap-interpret-prompt.ts REALITY_CAUTION 참고).
 *   - marriage(결혼): marriage + interest(결혼) — 결혼 상태/결혼 관심이
 *     결혼 궁합 해석의 생활 맥락에 자연스럽다.
 *   - wealth(재물): job + interest(재물) — 직업 상태가 돈이 들어오고
 *     쌓이는 방식과 직접 연결.
 *   - business(사업): job + interest(사업) — 협업/추진력 맥락.
 *   - family(가족): marriage + kids + interest(가족) — 세대/가정 맥락.
 *   - intimacy/persona/friend: 반영 안 함 — 이 3개는 "타고난 기질·호흡"을
 *     보는 영역이라 "지금 내 현실 상황"을 끼워 넣으면 오히려 주제와
 *     무관해진다(억지로 채우지 않는다는 Stage 1/3 원칙 유지).
 */
export const GUNGHAP_REALITY_WHITELIST: Record<GunghapCategoryId, GunghapRealityFieldKey[]> = {
  love: ["love"],
  marriage: ["marriage", "interest"],
  intimacy: [],
  persona: [],
  wealth: ["job", "interest"],
  business: ["job", "interest"],
  friend: [],
  family: ["marriage", "kids", "interest"],
};

/** 관심분야(interest) 다중 선택 중, 이 분야 이름과 직접 연관된 것만
 * 골라내기 위한 매핑 — "재물"을 신경 쓴다고 체크한 회원이 '사업' 분야
 * 해석에까지 그 관심사가 섞여 들어가 주제가 흐려지는 것을 막는다. */
const INTEREST_RELEVANCE: Partial<Record<GunghapCategoryId, string[]>> = {
  marriage: ["결혼", "가족"],
  wealth: ["재물"],
  business: ["사업", "직업"],
  family: ["가족", "건강"],
};

const FIELD_LABEL: Record<GunghapRealityFieldKey, string> = {
  marriage: "결혼 상태",
  kids: "자녀 여부",
  job: "직업 상태",
  love: "연애 상태",
  interest: "관심 분야",
};

export function getRealityFieldsForCategory(categoryId: GunghapCategoryId): GunghapRealityFieldKey[] {
  return GUNGHAP_REALITY_WHITELIST[categoryId] ?? [];
}

/**
 * [생성 시점 1회 호출 — invites/route.ts, direct/route.ts 전용] 로그인
 * 소유자의 UserProfile.reality* 5개 필드를 받아, 값이 하나라도 있으면
 * JSON 문자열로 직렬화해 반환한다(없으면 null — 저장 컬럼 자체를 비워
 * "이 궁합은 현실정보 없이 생성됨"을 명확히 남긴다). realityInterest는
 * DB에 JSON 배열 문자열로 저장되어 있으므로 user-auth.ts toUserDto()와
 * 동일한 try/catch 안전 파싱 패턴을 쓴다.
 */
export function buildOwnerRealitySnapshotJson(profile: {
  realityMarriage?: string | null;
  realityKids?: string | null;
  realityJob?: string | null;
  realityLove?: string | null;
  realityInterest?: string | null;
} | null | undefined): string | null {
  if (!profile) return null;
  let interest: string[] = [];
  if (profile.realityInterest) {
    try {
      const parsed = JSON.parse(profile.realityInterest);
      if (Array.isArray(parsed)) {
        interest = parsed.filter((v): v is string => typeof v === "string" && v.trim() !== "");
      }
    } catch {
      interest = [];
    }
  }
  const snapshot: GunghapOwnerRealitySnapshot = {
    marriage: profile.realityMarriage?.trim() || null,
    kids: profile.realityKids?.trim() || null,
    job: profile.realityJob?.trim() || null,
    love: profile.realityLove?.trim() || null,
    interest: interest.length > 0 ? interest : null,
  };
  const hasAny =
    snapshot.marriage || snapshot.kids || snapshot.job || snapshot.love || (snapshot.interest?.length ?? 0) > 0;
  if (!hasAny) return null;
  return JSON.stringify(snapshot);
}

/**
 * [생성 완료 후 — gunghap-detail-generation.ts 전용] 박제된 스냅샷
 * JSON과 이번에 실제로 해석할 분야(categoryId)를 받아, 그 분야의
 * 화이트리스트를 통과한 엔트리만 "라벨: 값" 목록으로 뽑는다. 스냅샷이
 * 없거나(파싱 실패 포함) 화이트리스트가 비었거나 값이 전부 없으면 빈
 * 배열을 반환한다 — 호출부는 빈 배열이면 프롬프트에 현실정보 섹션
 * 자체를 추가하지 않는다(기존 동작과 100% 동일하게 유지).
 */
export function buildGunghapRealityDigestEntries(
  snapshotJson: string | null | undefined,
  categoryId: GunghapCategoryId,
): Array<{ label: string; value: string }> {
  if (!snapshotJson) return [];
  let snapshot: GunghapOwnerRealitySnapshot;
  try {
    snapshot = JSON.parse(snapshotJson) as GunghapOwnerRealitySnapshot;
  } catch {
    return [];
  }
  const allowed = getRealityFieldsForCategory(categoryId);
  const entries: Array<{ label: string; value: string }> = [];
  for (const field of allowed) {
    if (field === "interest") {
      const interest = snapshot.interest?.filter((v) => typeof v === "string" && v.trim() !== "") ?? [];
      const relevant = INTEREST_RELEVANCE[categoryId];
      const filtered = relevant ? interest.filter((v) => relevant.includes(v)) : interest;
      if (filtered.length > 0) {
        entries.push({ label: FIELD_LABEL.interest, value: filtered.join(", ") });
      }
      continue;
    }
    const raw = snapshot[field];
    if (typeof raw === "string" && raw.trim() !== "") {
      entries.push({ label: FIELD_LABEL[field], value: raw.trim() });
    }
  }
  return entries;
}
