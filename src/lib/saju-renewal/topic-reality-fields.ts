// [정통사주 리뉴얼 — Stage 3 "현실정보 보조 입력 + FACT 다이제스트 통합"]
//
// [배경] 정통종합사주(dowanyeo_v2, premium_saju)는 이미 결혼상태/자녀여부/
// 직업상태/연애상태/관심분야 5개 "현실정보"를 섹션별 화이트리스트
// (dowanyeo_sections.py의 uses_input)로 선별 적용하고 있다. 이 파일은
// 정통사주(29종 topic, saju-renewal) 쪽에 동일한 원칙을 그대로 이식한다 —
// "이 주제는 이 현실정보가 있으면 이야기의 결을 더 맞출 수 있다"는 주제만
// 화이트리스트에 올리고, 그 외 주제는 현실정보를 절대 보지 않는다.
//
// [왜 전체 주제에 다 붙이지 않는가 — interpret-prompt.ts buildFactDigest()
// 주석과 동일한 원칙] "전체 facts를 다 넘기면 다른 영역까지 참고해 Topic
// 집중도가 흐트러진다"는 경고가 facts에도 적용되듯, 현실정보도 아무
// 주제에나 붙이면 (a) 불필요한 환각 위험 증가, (b) QA의
// UNGROUNDED_FACT_PATTERNS(예: "당신은 이미 결혼...")와 충돌할 위험이
// 커진다. 그래서 "이 현실정보가 실제로 이 주제의 해석 방향에 영향을 줄
// 수 있는 주제"만 최소한으로 선별한다.
//
// [UserProfile.reality* 재사용 — 새 저장소를 만들지 않음] 이 5개 필드는
// 이미 Stage 2에서 UserProfile에 추가되어 premium_saju(정통종합사주) 04
// 화면이 저장/복원하고 있다. 스키마 레벨에서는 "한 회원의 현재 상황"일
// 뿐 특정 기능 전용이 아니므로, saju-renewal(정통사주)도 동일한 컬럼을
// 그대로 읽어 쓴다 — 중복 저장소/중복 입력 화면을 만들지 않는다
// (Flutter 쪽도 같은 AuthProvider.updateProfile(realitySave: ...) 계약을
// 재사용한다).
import crypto from "crypto";

export type RealityFieldKey = "marriage" | "kids" | "job" | "love" | "interest";

export interface TopicRealityInput {
  marriage?: string | null;
  kids?: string | null;
  job?: string | null;
  love?: string | null;
  interest?: string[] | null;
}

/**
 * [화이트리스트 — dowanyeo_sections.py uses_input과 동일한 설계 원칙]
 * 각 topicId가 실제로 참고할 수 있는 현실정보 필드만 나열한다. 여기에
 * 없는 topicId는 interpret-prompt.ts가 현실정보 섹션 자체를 프롬프트에
 * 추가하지 않는다(화이트리스트 없음 = 기존 동작과 100% 동일).
 */
export const TOPIC_REALITY_FIELDS: Record<string, RealityFieldKey[]> = {
  // ── 재물 ── 직업 상태(직장인/사업자/프리랜서/무직/은퇴)가 "돈이 들어오고
  // 쌓이는 방식"의 해석 결을 맞추는 데 직접적으로 관련된다.
  MONEY_002: ["job"],
  MONEY_003: ["job"],
  MONEY_005: ["job"],
  // ── 재능·직업 ── 조직 안/밖 강점, 직업 방향 전환 시기 역시 현재 직업
  // 상태를 알면 더 구체적으로 이야기할 수 있다.
  TALENT_002: ["job"],
  TALENT_003: ["job"],
  TALENT_005: ["job"],
  // ── 관계·귀인 ── "귀인", "인간관계 거리"는 지금 직업/연애 맥락에 따라
  // 체감되는 관계망이 다르다.
  RELATION_002: ["job"],
  RELATION_004: ["job", "love"],
  // ── 연애·인연 ── 연애 상태가 가장 직접적으로 관련된 영역.
  LOVE_001: ["love"],
  LOVE_002: ["love"],
  LOVE_003: ["love"],
  LOVE_004: ["marriage", "love"],
  LOVE_005: ["love", "marriage"],
};

export function getRealityFieldsForTopic(topicId: string): RealityFieldKey[] {
  return TOPIC_REALITY_FIELDS[topicId] ?? [];
}

export function isTopicRealityAware(topicId: string): boolean {
  return getRealityFieldsForTopic(topicId).length > 0;
}

/** 라벨 매핑 — 프롬프트/해시 양쪽에서 동일하게 쓰기 위해 한 곳에 고정한다. */
const FIELD_LABEL: Record<RealityFieldKey, string> = {
  marriage: "결혼 상태",
  kids: "자녀 여부",
  job: "직업 상태",
  love: "연애 상태",
  interest: "관심 분야",
};

/**
 * [다이제스트 — 화이트리스트 필드 중 실제로 값이 있는 것만] 이 주제가
 * 허용한 필드 목록을 기준으로, 사용자가 실제로 입력/저장해 둔 값만 뽑아
 * "필드명: 값" 형태의 순서 고정 배열로 만든다. 값이 하나도 없으면 빈
 * 배열(= 이 주제에서도 현실정보 섹션을 프롬프트에 추가하지 않음).
 */
export function buildRealityDigestEntries(
  topicId: string,
  reality: TopicRealityInput
): Array<{ field: RealityFieldKey; label: string; value: string }> {
  const allowed = getRealityFieldsForTopic(topicId);
  const entries: Array<{ field: RealityFieldKey; label: string; value: string }> = [];
  for (const field of allowed) {
    if (field === "interest") {
      const interest = reality.interest?.filter((v) => typeof v === "string" && v.trim() !== "");
      if (interest && interest.length > 0) {
        entries.push({ field, label: FIELD_LABEL.interest, value: interest.join(", ") });
      }
      continue;
    }
    const raw = reality[field];
    if (typeof raw === "string" && raw.trim() !== "") {
      entries.push({ field, label: FIELD_LABEL[field], value: raw.trim() });
    }
  }
  return entries;
}

/**
 * [캐시 안전장치 — TopicInterpretResult.realityDigestHash] 이 주제가 실제로
 *사용하는 현실정보 subset만 직렬화해 해시한다(토픽마다 "허용된 필드"만
 * 보므로, 이 토픽과 무관한 필드가 바뀌어도 해시가 변하지 않아 불필요한
 * 재생성을 유발하지 않는다). 값이 전혀 없으면(엔트리 0개) null을 반환해
 * "이 토픽에 현실정보 영향 없음"을 캐시 레코드에도 명확히 남긴다 —
 * null과 null은 항상 동일하다고 판정되므로(캐시 히트 유지), 현실정보를
 * 한 번도 입력하지 않은 회원(절대다수)은 기존 캐시 동작과 100% 동일하다.
 */
export function computeRealityDigestHash(
  topicId: string,
  reality: TopicRealityInput
): string | null {
  const entries = buildRealityDigestEntries(topicId, reality);
  if (entries.length === 0) return null;
  const raw = entries.map((e) => `${e.field}=${e.value}`).join("|");
  return crypto.createHash("sha256").update(raw).digest("hex");
}
