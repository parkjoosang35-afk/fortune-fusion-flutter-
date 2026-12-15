// [정통사주 리뉴얼 v1.0 — STEP 4] POST /v1/saju/interpret
//
// [핵심 파이프라인 — 2025 진행 승인 지시 STEP4 §4 고정]
//   사용자 인증 → 출생정보/profile 확인 → SajuFactsCache 조회 → FACT 확보 →
//   요청 Topic 검증 → Topic 조건 검증 → Scene 검증 → Prompt Template 조회 →
//   FACT+Topic 기반 Prompt 구성 → LLM 호출 → 응답 QA 검증 → 필요시 fallback →
//   ExposureHistory 기록 → 사용자 응답
//
// [LLM이 사주를 계산하지 않음 — §5] 이 라우트가 LLM에 넘기는 입력은 오직 이미
// 계산된 facts(SajuFactsCache 경유) + 선택된 topic + evidence뿐이다. 생년월일을
// 그대로 LLM에 넘겨 재판단시키지 않는다(interpret-prompt.ts buildFactDigest 참고).
//
// [서버 재검증 — §2·§3] 사용자가 POST한 topic_id를 그대로 믿지 않는다. 다음 세
// 단계를 전부 통과해야만 해석을 진행한다:
//   1) validateTopicForInterpret(topic-engine.ts) — 카탈로그 존재/릴리즈phase/
//      evidence평가자/현재 FACT로 조건 실제 충족 여부
//   2) getTopicScene(topic-contract-adapter.ts) — scene 미확정(PERSONALITY_001 등)
//      이면 무조건 거부
//   요청 본문의 evidence_fact_keys(topics/select가 내려준 값)는 "참고"로만 받고,
//   실제 판단은 항상 이 두 검증 함수가 서버에서 다시 계산한 결과를 쓴다 — 클라이언트
//   선언을 신뢰하지 않는다(§3 "Topic Select API에서 한 번 추천됐다는 사실만 믿지
//   말고 Interpret API에서도 서버 측 재검증").
//
// [캐시/멱등성 — §16·§17 + docs/05 "09 순환에서는 재계산 금지" + docs/07 E-13]
// TopicInterpretResult(userId, topicId, mode, birthKey unique)에 이미 QA를 통과한
// 결과가 있으면 LLM을 다시 호출하지 않고 그 결과를 그대로 반환한다. 이 경로에서는
// ExposureHistory도 다시 기록하지 않는다(최초 1회만 "본 것"으로 기록되면 충분).
//
// [ExposureHistory 기록 시점 — §16] "정상적으로 완성되어 사용자에게 노출된 해석"
// 일 때만 기록한다. LLM이 실패해도 fallback으로 정상 응답을 사용자에게 보여준
// 경우는 "이야기를 본 것"이 맞으므로 기록한다. 반면 아래 이유로 사용자에게 아예
// 결과를 돌려주지 못하는 경우(요청 자체가 거부됨)는 기록하지 않는다.
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import { requireUser, unauthorizedResponse } from "../../wishes/_shared";
import {
  getSajuFacts,
  SajuEngineClientError,
  type SajuBirthInput,
} from "@/lib/saju-renewal/saju-engine-client";
import { validateTopicForInterpret } from "@/lib/saju-renewal/topic-engine";
import { applyBirthTimeUnknownGuard } from "@/lib/saju-renewal/saju-facts-time-guard";
import { getTopicScene, SCENE_UNRESOLVED_TOPIC_IDS } from "@/lib/saju-renewal/topic-contract-adapter";
import { TOPIC_CATALOG_SEED } from "@/lib/saju-renewal/topic-catalog-data";
import type { PromptTopicInfo } from "@/lib/saju-renewal/interpret-prompt";
import { generateInterpretResult, InterpretUnavailableError } from "@/lib/saju-renewal/interpret-service";
import { computeRealityDigestHash, type TopicRealityInput } from "@/lib/saju-renewal/topic-reality-fields";
import {
  findResultAccessTransaction,
  completeResultAccess,
  failAndRefundResultAccess,
} from "@/lib/result-access-service";

export const dynamic = "force-dynamic";

const CORS_HEADERS = { "Access-Control-Allow-Origin": "*" };

class InterpretError extends Error {
  code: string;
  constructor(code: string, message: string) {
    super(message);
    this.code = code;
  }
}

const ERROR_STATUS: Record<string, number> = {
  INVALID_REQUEST_BODY: 400,
  PROFILE_ID_REQUIRED: 400,
  PROFILE_ID_MISMATCH: 400,
  TOPIC_ID_REQUIRED: 400,
  INVALID_MODE: 400,
  BIRTH_INFO_REQUIRED: 400,
  // [v2.0 §6.4 입력 검증(원인 D) — TK-6] 성별이 없으면 대운(大運) 순행/역행 방향이
  // 결정되지 않는다(§6.1 "연간 음양 + 성별 조합"). PDF §9 T4가 요구하는 "전 주제
  // 해석 생성 차단, 상태값 반환(오류 아님)"을 BIRTH_INFO_REQUIRED와 동일한 400 +
  // reason 코드 패턴으로 구현한다 — 클라이언트는 이 reason을 보고 "성별 입력"
  // 화면으로 유도하면 된다(추정 금지 원칙 — R-D).
  GENDER_REQUIRED: 400,
  FACT_ENGINE_UNAVAILABLE: 503,
  TOPIC_NOT_FOUND: 404,
  TOPIC_NOT_RELEASED: 404,
  TOPIC_SCENE_UNRESOLVED: 404,
  TOPIC_CONDITION_NOT_SATISFIED: 409,
  EVIDENCE_EVALUATOR_MISSING: 500,
  // [재수정 #6 "471자 fallback을 정상 detail로 반환하는 것은 금지"] fallback까지
  // QA에 실패하면(이론상 고정 템플릿 설계로는 발생하지 않아야 함) 503으로 명확히
  // 응답한다 — 품질 미달 결과를 "정상"으로 위장해 사용자에게 보여주지 않는다.
  INTERPRET_UNAVAILABLE: 503,
  // [버그 수정 — 결과보기 결제 게이트 우회 방어, 2026-10-07] mode="detail"인데
  // 유효한 결과보기 거래(transaction_id)가 없으면 거부한다. 이 콘텐츠는
  // §8 공통 ResultAccessService(quote/begin)를 쓰지만, 기존에는 이 route.ts가
  // begin()이 만든 transaction을 전혀 검증하지 않아 Access Gate를 완전히
  // 건너뛰고 detail을 직접 호출해도 결제 없이 전체 해석이 그대로 반환되는
  // 치명적 결제 우회 취약점이 있었다 — 아래 네 코드가 그 방어다.
  TRANSACTION_ID_REQUIRED: 400,
  TRANSACTION_NOT_FOUND: 404,
  TRANSACTION_OWNER_MISMATCH: 400,
  TRANSACTION_NOT_PENDING: 409,
  // [보안 수정 2026-10-19 — 전수검수 feat/saju-audit 762efc9 반영] 거래가 이
  // (contentType="saju_renewal", contentId=topicId) 조합에 대해 begin된 것인지
  // 확인하지 않으면, 임의의 pending 거래 1건으로 다른 사주 토픽의 유료 detail을
  // 열람하는 결제 우회가 가능하다(검증 전 실제 코드 경로로 재현 확인).
  TRANSACTION_CONTENT_MISMATCH: 400,
};

const ERROR_MESSAGE: Record<string, string> = {
  INVALID_REQUEST_BODY: "요청 본문이 올바르지 않습니다.",
  PROFILE_ID_REQUIRED: "profile_id는 필수입니다.",
  PROFILE_ID_MISMATCH: "profile_id가 로그인 사용자와 일치하지 않습니다.",
  TOPIC_ID_REQUIRED: "topic_id는 필수입니다.",
  INVALID_MODE: "mode는 'summary' 또는 'detail'이어야 합니다.",
  BIRTH_INFO_REQUIRED: "출생정보가 등록되어 있지 않습니다. 프로필을 먼저 입력해주세요.",
  // [v2.0 §6.4 R-D 원문] "성별을 입력해 주세요" 상태로 반환 — 추정 금지.
  GENDER_REQUIRED: "성별을 입력해 주세요. 성별 정보가 있어야 정확한 대운 방향을 계산할 수 있습니다.",
  FACT_ENGINE_UNAVAILABLE: "사주 계산 결과를 가져오는 중 오류가 발생했습니다. 잠시 후 다시 시도해주세요.",
  // [§11 사용자 내부 정보 노출 금지] 거부 사유를 사용자에게 보일 때도 topic_id/
  // 내부 코드를 직접 언급하지 않는다 — 공통 안내 문구만 노출한다.
  TOPIC_NOT_FOUND: "요청한 이야기를 찾을 수 없습니다. 처음부터 다시 시도해주세요.",
  TOPIC_NOT_RELEASED: "아직 준비 중인 이야기입니다. 다른 이야기를 선택해주세요.",
  TOPIC_SCENE_UNRESOLVED: "아직 준비 중인 이야기입니다. 다른 이야기를 선택해주세요.",
  TOPIC_CONDITION_NOT_SATISFIED: "지금 사주에서는 이 이야기를 열어볼 수 없습니다. 다른 이야기를 선택해주세요.",
  EVIDENCE_EVALUATOR_MISSING: "이야기를 분석하는 중 오류가 발생했습니다.",
  INTERPRET_UNAVAILABLE: "지금은 이야기를 준비하지 못했습니다. 잠시 후 다시 시도해주세요.",
  // [§11 내부 정보 비노출] transaction/결제 관련 문구도 내부 코드를 언급하지
  // 않고 공통 안내만 노출한다.
  TRANSACTION_ID_REQUIRED: "결과보기 권한 확인이 필요합니다. 처음부터 다시 시도해주세요.",
  TRANSACTION_NOT_FOUND: "결과보기 권한 확인이 필요합니다. 처음부터 다시 시도해주세요.",
  TRANSACTION_OWNER_MISMATCH: "잘못된 요청입니다.",
  TRANSACTION_NOT_PENDING: "이미 처리된 요청입니다. 처음부터 다시 시도해주세요.",
  TRANSACTION_CONTENT_MISMATCH: "이 거래로는 해당 결과를 열람할 수 없습니다.",
};

interface RequestBody {
  profile_id?: unknown;
  topic_id?: unknown;
  mode?: unknown;
  evidence_fact_keys?: unknown;
  /** [버그 수정] mode="detail"일 때 Access Gate(ResultAccessProvider.begin())가
   * 발급한 transactionId. Flutter의 SajuResultAccessGateSheet가 begin() 성공
   * 응답(ResultAccessBeginResult.transactionId)을 그대로 돌려주므로, 이 값을
   * 받아 여기서 "pending" 상태인지/본인 소유인지 재검증한다(§3 서버 재검증 원칙
   * — Access Gate를 통과했다는 클라이언트 선언을 신뢰하지 않는다). 이미
   * 해제된(캐시 적중) topic을 재열람할 때는 생략 가능하다(게이트 재통과 요구
   * 금지, docs/03 §05 "해제됨 → 07 직행").
   */
  transaction_id?: unknown;
}

function validateBody(body: RequestBody, authenticatedUserId: number): {
  topicId: string;
  mode: "summary" | "detail";
  transactionId: string | null;
} {
  if (body.profile_id === undefined || body.profile_id === null) {
    throw new InterpretError("PROFILE_ID_REQUIRED", ERROR_MESSAGE.PROFILE_ID_REQUIRED);
  }
  if (String(body.profile_id) !== String(authenticatedUserId)) {
    throw new InterpretError("PROFILE_ID_MISMATCH", ERROR_MESSAGE.PROFILE_ID_MISMATCH);
  }
  if (typeof body.topic_id !== "string" || body.topic_id.trim().length === 0) {
    throw new InterpretError("TOPIC_ID_REQUIRED", ERROR_MESSAGE.TOPIC_ID_REQUIRED);
  }
  if (body.mode !== "summary" && body.mode !== "detail") {
    throw new InterpretError("INVALID_MODE", ERROR_MESSAGE.INVALID_MODE);
  }
  // evidence_fact_keys는 클라이언트가 topics/select에서 받은 값을 "참고"로 보내는
  // 필드일 뿐 서버 판단에 쓰지 않는다(§3 서버 재검증 원칙) — 형식만 가볍게 검증.
  if (body.evidence_fact_keys !== undefined && !Array.isArray(body.evidence_fact_keys)) {
    throw new InterpretError("INVALID_REQUEST_BODY", "evidence_fact_keys는 배열이어야 합니다.");
  }
  let transactionId: string | null = null;
  if (body.transaction_id !== undefined && body.transaction_id !== null) {
    if (typeof body.transaction_id !== "string" || body.transaction_id.trim().length === 0) {
      throw new InterpretError("INVALID_REQUEST_BODY", "transaction_id 형식이 올바르지 않습니다.");
    }
    transactionId = body.transaction_id.trim();
  }
  return { topicId: body.topic_id.trim(), mode: body.mode, transactionId };
}

function parseBirthDate(birthDate: string): { year: number; month: number; day: number } | null {
  const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(birthDate);
  if (!match) return null;
  return { year: Number(match[1]), month: Number(match[2]), day: Number(match[3]) };
}

function parseBirthTime(
  birthTime: string | null | undefined,
  birthTimeUnknown: boolean
): { hour?: number; minute?: number } {
  if (birthTimeUnknown || !birthTime) return {};
  const match = /^(\d{1,2}):(\d{1,2})$/.exec(birthTime);
  if (!match) return {};
  const hour = Number(match[1]);
  const minute = Number(match[2]);
  if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return {};
  return { hour, minute };
}

function toEngineGender(gender: string | null | undefined): "male" | "female" | undefined {
  if (gender === "male" || gender === "female") return gender;
  return undefined;
}

export async function POST(request: NextRequest) {
  // [버그 수정] catch 블록(환불 처리)에서도 참조해야 하므로 try 바깥에 선언한다.
  let resultAccessTxn: { transactionId: string } | null = null;
  try {
    const auth = await requireUser(request);
    if (!auth) return unauthorizedResponse();
    const userId = auth.userId;

    let rawBody: RequestBody;
    try {
      rawBody = await request.json();
    } catch {
      throw new InterpretError("INVALID_REQUEST_BODY", ERROR_MESSAGE.INVALID_REQUEST_BODY);
    }

    const { topicId, mode, transactionId } = validateBody(rawBody, userId);

    // ── 출생정보/profile 확인 ──
    const user = await prisma.user.findUnique({ where: { id: userId }, include: { profile: true } });
    if (!user || !user.profile?.birthDate) {
      throw new InterpretError("BIRTH_INFO_REQUIRED", ERROR_MESSAGE.BIRTH_INFO_REQUIRED);
    }
    const parsedDate = parseBirthDate(user.profile.birthDate);
    if (!parsedDate) {
      throw new InterpretError("BIRTH_INFO_REQUIRED", ERROR_MESSAGE.BIRTH_INFO_REQUIRED);
    }
    const { hour, minute } = parseBirthTime(user.profile.birthTime, user.profile.birthTimeUnknown);
    // [v2.0 §6.4 TK-6 — 성별 필수 검증] 성별이 "male"/"female"로 명확히 설정되어
    // 있지 않으면(미입력 또는 "unspecified") 여기서 즉시 차단한다. 과거에는
    // toEngineGender()가 undefined를 반환해 saju-engine-client.ts/엔진이 기본값
    // "male"로 조용히 추정했는데, 이는 §6.1 "연간 음양+성별 조합"에 따라 대운
    // 순행/역행이 전면 반전될 수 있는 값을 사용자 동의 없이 추정하는 것이므로
    // §6.4 R-D("추정 금지")를 위반한다. 전 주제 해석 생성을 여기서 차단한다.
    const engineGender = toEngineGender(user.gender);
    if (!engineGender) {
      throw new InterpretError("GENDER_REQUIRED", ERROR_MESSAGE.GENDER_REQUIRED);
    }
    const birthInput: SajuBirthInput = {
      year: parsedDate.year,
      month: parsedDate.month,
      day: parsedDate.day,
      hour,
      minute,
      gender: engineGender,
      isLunar: user.profile.isLunar,
      isLeapMonth: user.profile.isLeapMonth,
    };

    // ── [정통사주 Stage 3 — 현실정보 보조 입력] ──
    // 정통종합사주(premium_saju) 04 화면이 이미 저장해 둔 UserProfile.reality*
    // 값을 그대로 재사용한다(새 저장소/새 입력화면 없음 — topic-reality-fields.ts
    // 주석 참고). reality_interest는 DB에 JSON 배열 문자열로 저장되어 있으므로
    // user-auth.ts toUserDto()와 동일한 try/catch 안전 파싱 패턴을 쓴다.
    let realityInterest: string[] = [];
    const rawRealityInterest = user.profile.realityInterest;
    if (rawRealityInterest) {
      try {
        const parsed = JSON.parse(rawRealityInterest);
        if (Array.isArray(parsed)) {
          realityInterest = parsed.filter((v): v is string => typeof v === "string");
        }
      } catch {
        realityInterest = [];
      }
    }
    const reality: TopicRealityInput = {
      marriage: user.profile.realityMarriage,
      kids: user.profile.realityKids,
      job: user.profile.realityJob,
      love: user.profile.realityLove,
      interest: realityInterest,
    };
    // topicId는 validateBody()에서 이미 확정됐으므로, 이 topic의 화이트리스트
    // (topic-reality-fields.ts)에 해당하는 값만 걸러 해시한다(화이트리스트 밖
    // 주제이거나 입력값이 하나도 없으면 null — 기존 캐시 동작과 100% 동일).
    const realityDigestHash = computeRealityDigestHash(topicId, reality);

    // ── SajuFactsCache 조회 → FACT 확보(§4 "FACT 확보") ──
    let facts;
    let birthKey: string;
    try {
      const result = await getSajuFacts(birthInput, { userId });
      facts = result.facts;
      birthKey = result.birthKey;
      // [귀인지도 AI 사주 해석 시진 적용 규칙 §6 "충돌 확인"] 사용자가 선택한
      // 시진과 엔진이 확정한 시주가 (중앙시각 교정 후에도) 다르면 조용히 넘어가지
      // 않고 운영 로그로 남긴다 — 해석 자체는 계속 진행한다(getSajuFacts()가 이미
      // 1차 로그를 남기므로, 여기서는 userId를 포함해 추적 가능하게 보강한다).
      if (result.hourPillarConflict) {
        console.warn(
          `[POST /api/public/saju-renewal/interpret] 시진 충돌 — userId=${userId} ` +
            `선택=${result.hourPillarConflict.selectedHour}시 기대=${result.hourPillarConflict.expectedZhiHanja} ` +
            `실제=${result.hourPillarConflict.actualZhiHanja} birthKey=${birthKey}`
        );
      }
    } catch (e) {
      if (e instanceof SajuEngineClientError) {
        console.error("[POST /api/public/saju-renewal/interpret] FACT 조회 실패:", e.message);
        throw new InterpretError("FACT_ENGINE_UNAVAILABLE", ERROR_MESSAGE.FACT_ENGINE_UNAVAILABLE);
      }
      throw e;
    }

    // [v2.0 §6.4 TK-6 — "출생시각 고지" / docs/03_화면명세.md line 104 서버측 계약]
    // "birth_time = null, time_unknown = true → 시주 미사용 주제로 자동 조정(서버)".
    // topics/select/route.ts와 동일한 이유로, 여기서도 시주를 "추정값"으로 LLM에게
    // 노출하지 않도록 정제한다(validateTopicForInterpret의 조건 재검증과 이후
    // buildInterpretPrompt()의 FACT 다이제스트 양쪽 모두 이 정제된 facts를 쓴다).
    facts = applyBirthTimeUnknownGuard(facts, user.profile.birthTimeUnknown);

    // ── [STEP4 §16 세션 캐시/재열람 — docs/05 "재호출 금지", docs/07 E-13] ──
    // 이미 이 (userId, topicId, mode, birthKey)로 QA를 통과해 저장된 결과가 있으면
    // LLM을 다시 호출하지 않고 그대로 반환한다. 재검증(§2·§3)은 "최초 1회" 수행하면
    // 충분하지만, 혹시 그 사이 Topic 자체가 비공개 전환된 경우를 대비해 캐시 적중
        // 시에도 최소한의 scene 재확인만 유지한다(가벼운 방어, 전체 조건 재평가는 생략).
    const cachedResult = await prisma.topicInterpretResult.findUnique({
      where: { userId_topicId_mode_birthKey: { userId, topicId, mode, birthKey } },
    });
    // [정통사주 Stage 3 — 현실정보 캐시 무효화] 캐시 적중이어도 그 결과가 생성될
    // 당시의 현실정보 다이제스트(realityDigestHash)와 지금 막 다시 계산한
    // 해시가 다르면, 그 사이 회원이 현실정보를 바꿨다는 뜻이다 — 옛 결과를 그대로
    // 반환하지 않고 캐시 미스로 간주해 아래로 흘려보내 재생성한다. 현실정보를
    // 쓰지 않는 주제이거나 한 번도 입력한 적 없는 회원은 항상 null===null이라
    // 기존 캐시 동작과 100% 동일하게 유지된다.
    const realityDigestMatches = cachedResult
      ? (cachedResult.realityDigestHash ?? null) === realityDigestHash
      : false;
    if (cachedResult && realityDigestMatches) {
      // [2차 버그 수정] 캐시 히트여도 transactionId가 전달되어 있다면(=사용자가
      // 방금 결제를 완료한 상태) 해당 거래를 확정 처리해야 한다. 그렇지 않으면
      // beginResultAccess()에서 이미 차감된 재화에 대응하는 거래 기록이 영원히
      // "pending" 상태로 고착되는 데이터 무결성 문제가 발생한다
      // (실제 DB 조회로 재현 확인됨: 캐시 히트였던 거래가 success/refunded로
      // 전이되지 않고 pending으로 영구 고착).
      if (mode === "detail" && transactionId) {
        const txn = await findResultAccessTransaction(transactionId);
        if (txn && txn.userId === userId && txn.status === "pending") {
          // [보안 수정 2026-10-19 ①] 캐시 히트 경로에도 콘텐츠 바인딩을
          // 검증한다 — 검증 없이는 다른 topic용으로 begin한 pending 거래를
          // 이 topic의 확정에 재사용할 수 있다.
          if (txn.contentType === "saju_renewal" && txn.contentId === topicId) {
            // [보안 수정 2026-10-19 ②] 이중 차감 방지 — 같은 (userId, saju_renewal,
            // topicId)에 이미 success 거래가 있으면 이 콘텐츠는 과거에 결제되어
            // 캐시로 무료 재열람 가능한 상태다. 새 거래를 확정(2차 차감)하지 말고
            // 환불로 종결한다(클라 타임아웃 후 재시도 시나리오 방어).
            const priorSuccess = await prisma.resultAccessTransaction.findFirst({
              where: {
                userId,
                contentType: "saju_renewal",
                contentId: topicId,
                status: "success",
                transactionId: { not: txn.transactionId },
              },
            });
            if (priorSuccess) {
              await failAndRefundResultAccess(txn.transactionId);
            } else {
              await completeResultAccess(txn.transactionId, null);
            }
          }
          // contentType/contentId가 일치하지 않으면 이 거래를 건드리지 않는다
          // (다른 topic 열람용으로 남겨두고, catch 블록도 거치지 않으므로 환불도
          // 하지 않는다 — 정상적인 별도 거래일 수 있으므로 섣불리 실패 처리하지
          // 않는다. 사용자는 캐시 결과를 그대로 받고, 그 거래는 자신의 본래
          // 목적지인 올바른 topicId 요청에서 정상 처리된다).
        }
      }
      return NextResponse.json(
        { success: true, data: JSON.parse(cachedResult.resultJson), cached: true },
        { headers: CORS_HEADERS }
      );
    }

    // ── [버그 수정 — 결과보기 결제 게이트 우회 방어] ──
    // mode="detail"이고 캐시가 없다면(=아직 한 번도 생성된 적 없는 최초 상세
    // 열람) 반드시 유효한 결과보기 거래(ResultAccessTransaction, status=
    // "pending", 본인 소유)가 있어야만 LLM을 호출할 수 있다. 이 검증이
    // 없으면 Access Gate(결제)를 완전히 건너뛰고 이 API를 직접 호출해도
    // 결제 없이 전체 상세 해석이 그대로 반환되는 치명적 결제 우회가
    // 가능했다(실제 curl 재현으로 확인됨). summary는 무료 미리보기이므로
    // 이 검증을 적용하지 않는다.
    if (mode === "detail") {
      if (!transactionId) {
        throw new InterpretError("TRANSACTION_ID_REQUIRED", ERROR_MESSAGE.TRANSACTION_ID_REQUIRED);
      }
      const txn = await findResultAccessTransaction(transactionId);
      if (!txn) {
        throw new InterpretError("TRANSACTION_NOT_FOUND", ERROR_MESSAGE.TRANSACTION_NOT_FOUND);
      }
      if (txn.userId !== userId) {
        throw new InterpretError("TRANSACTION_OWNER_MISMATCH", ERROR_MESSAGE.TRANSACTION_OWNER_MISMATCH);
      }
      if (txn.status !== "pending") {
        throw new InterpretError("TRANSACTION_NOT_PENDING", ERROR_MESSAGE.TRANSACTION_NOT_PENDING);
      }
      // [보안 수정 2026-10-19 ①] 비캐시 최초 생성 경로에도 동일 적용 — 거래가
      // 이 topic의 detail 열람용으로 발급된 것인지 확인한다. 검증이 없으면
      // Access Gate를 다른 topic으로 통과한 뒤 transaction_id만 바꿔 임의의
      // topic_id로 이 API를 직접 호출해도 결제 없이 전체 상세 해석이 그대로
      // 반환되는 결제 우회가 가능했다.
      if (txn.contentType !== "saju_renewal" || txn.contentId !== topicId) {
        throw new InterpretError("TRANSACTION_CONTENT_MISMATCH", ERROR_MESSAGE.TRANSACTION_CONTENT_MISMATCH);
      }
      resultAccessTxn = { transactionId: txn.transactionId };
    }

    // ── [STEP4 §2·§3·§4 "요청 Topic 검증" + "Topic 조건 검증"] ──
    // topics/select가 한 번 추천했다는 사실을 신뢰하지 않고, 지금 FACT로 다시
    // 전체 조건을 확인한다. 사용자가 topic_id를 직접 조작해도 이 단계에서 막힌다.
    const validation = validateTopicForInterpret(topicId, facts);
    if (!validation.valid) {
      const code =
        validation.reason === "TOPIC_NOT_FOUND"
          ? "TOPIC_NOT_FOUND"
          : validation.reason === "TOPIC_NOT_RELEASED"
            ? "TOPIC_NOT_RELEASED"
            : validation.reason === "EVIDENCE_EVALUATOR_MISSING"
              ? "EVIDENCE_EVALUATOR_MISSING"
              : "TOPIC_CONDITION_NOT_SATISFIED";
      throw new InterpretError(code, ERROR_MESSAGE[code]);
    }

    // ── [STEP4 §2·§3·§4 "Scene 검증"] ──
    // PERSONALITY_001처럼 scene이 디자인팀에 의해 아직 확정되지 않은 topic은, 조건을
    // 통과하더라도 반드시 거부한다(topic-engine.ts는 scene 개념을 모르므로 이 검증은
    // validateTopicForInterpret()의 책임이 아니라 이 route.ts가 별도로 수행해야 함).
    if (SCENE_UNRESOLVED_TOPIC_IDS.includes(topicId) || getTopicScene(topicId) === undefined) {
      throw new InterpretError("TOPIC_SCENE_UNRESOLVED", ERROR_MESSAGE.TOPIC_SCENE_UNRESOLVED);
    }

    const topicCatalogEntry = TOPIC_CATALOG_SEED.find((t) => t.topicId === topicId)!; // validation.valid이므로 반드시 존재
    const promptTopicInfo: PromptTopicInfo = {
      topicId: topicCatalogEntry.topicId,
      topicName: topicCatalogEntry.topicName,
      categoryGroup: topicCatalogEntry.categoryGroup,
      isTiming: topicCatalogEntry.isTiming,
    };

    // ── [STEP4 §4·§13 "Prompt Template 조회"] ──
    const template = await prisma.topicPromptTemplate.findFirst({
      where: { topicId, mode, status: "active" },
      orderBy: { version: "desc" },
    });

    // ── [STEP4 재수정 #7 "LLM Client → Interpret Service → Route" 계층 분리] ──
    // 기존에 이 자리에 있던 LLM 호출(최대 2회) + QA + fallback 인라인 로직을
    // interpret-service.ts의 generateInterpretResult()로 옮겼다(테스트가 llmCaller를
    // 주입해 timeout/빈응답/QA실패를 실제로 재현할 수 있게 하기 위함). fallback도
    // 동일 QA로 재검증하며, fallback마저 실패하면 InterpretUnavailableError를 던진다
    // (재수정 #6 "471자 fallback을 정상 detail로 반환하는 것은 금지" — catch 블록에서
    // 503으로 응답한다).
    const outcome = await generateInterpretResult({
      mode,
      topic: promptTopicInfo,
      facts,
      evidenceNotes: validation.evidenceNotes ?? [],
      template: template ? { systemPrompt: template.systemPrompt, fallbackJson: template.fallbackJson } : null,
      // [정통사주 Stage 3] interpret-prompt.ts의 buildRealitySection()이 이 topicId
      // 화이트리스트에 해당하는 값만 걸러 프롬프트에 반영한다(화이트리스트 밖
      // 주제는 reality를 넘겨도 프롬프트에 아무 영향을 주지 않는다).
      reality,
    });
    const finalResult = outcome.result;
    const source = outcome.source;
    // [§11 개발/관리자 로그에서만 source=llm/template 구분, 사용자 응답에는 노출 안 함]
    console.log(
      `[POST /api/public/saju-renewal/interpret] topic=${topicId} mode=${mode} source=${source} attemptLog=${JSON.stringify(outcome.attemptLog)}`
    );

    // ── [STEP4 §16·§17 "ExposureHistory 기록" + 멱등 캐시 저장] ──
    // 여기 도달했다는 것은 LLM 성공 또는 FACT 기반 fallback으로 "정상적으로 완성된
    // 결과"를 사용자에게 보여줄 수 있다는 뜻이다(§16 "LLM 실패/QA 실패 시에는
    // '정상적으로 본 이야기'로 기록하지 않는 것이 좋다" — fallback도 정상 완성된
    // 결과이므로 여기서는 기록 대상이다. 완전히 아무 결과도 못 만든 경우는 없다 —
    // fallback이 항상 최후 방어선으로 성공하도록 설계됨).
    // upsert + unique 제약으로 동시 중복 요청에도 안전하다(§17).
    await prisma.$transaction(async (tx) => {
      await tx.topicInterpretResult.upsert({
        where: { userId_topicId_mode_birthKey: { userId, topicId, mode, birthKey } },
        create: {
          userId,
          topicId,
          mode,
          birthKey,
          resultJson: JSON.stringify(finalResult),
          source,
          realityDigestHash,
        },
        update: { resultJson: JSON.stringify(finalResult), source, realityDigestHash },
      });
      // ExposureHistory는 "이 주제를 본 적 있는지"만 의미하므로 mode(summary/detail)
      // 구분 없이 topicId당 1건만 유지한다 — 이미 기록이 있으면 추가하지 않는다.
      // [보안 수정 2026-10-19 — 전수검수 feat/saju-audit 762efc9 반영 ③] 기존
      // findFirst+create 패턴은 동시 중복 요청 시 경쟁조건으로 중복 행이 생길 수
      // 있었다(schema.prisma @@unique([userId, topicId, birthKey])와 짝을 이루는
      // upsert로 교체 — 동시 요청에도 1건만 유지된다).
      await tx.topicExposureHistory.upsert({
        where: { userId_topicId_birthKey: { userId, topicId, birthKey } },
        create: { userId, topicId, birthKey },
        update: {},
      });
      // [보안 수정 2026-10-19 — 전수검수 feat/saju-audit 762efc9 반영 ④ 환불 누수
      // 제거] 거래 확정을 결과 저장과 같은 $transaction 안으로 원자적으로 묶는다.
      // 기존에는 저장 성공 후 $transaction 바깥에서 별도로 completeResultAccess()를
      // 호출했는데, 그 호출이 실패하면 "결과는 캐시에 저장됐지만 재화 거래는 영원히
      // pending으로 고착"되거나, catch 블록의 환불이 "결과는 이미 사용자에게
      // 노출됐는데 재화는 환불"되는 데이터 누수가 발생할 수 있었다. 원자적으로
      // 묶으면 저장 실패 시 확정도 함께 롤백되고, catch 환불은 캐시가 없는(롤백된)
      // 상태에서만 발생한다.
      if (resultAccessTxn) {
        await tx.resultAccessTransaction.updateMany({
          where: { transactionId: resultAccessTxn.transactionId, status: "pending" },
          data: { status: "success", fortuneRequestId: null },
        });
      }
    });

    return NextResponse.json(
      { success: true, data: finalResult, cached: false },
      { headers: CORS_HEADERS }
    );
  } catch (e) {
    // ── [버그 수정 — §8.6] LLM/QA 단계에서 실패해 detail을 끝내 만들지 못했다면
    // 이미 차감된 재화를 환불한다(실패 시 사용자가 돈만 잃는 것을 방지).
    if (resultAccessTxn) {
      try {
        await failAndRefundResultAccess(resultAccessTxn.transactionId);
      } catch (refundError) {
        console.error("[POST /api/public/saju-renewal/interpret] 환불 처리 실패:", refundError);
      }
    }
    if (e instanceof InterpretError) {
      return NextResponse.json(
        { success: false, error: ERROR_MESSAGE[e.code] ?? e.message, reason: e.code },
        { status: ERROR_STATUS[e.code] ?? 400, headers: CORS_HEADERS }
      );
    }
    if (e instanceof InterpretUnavailableError) {
      // [재수정 #6] fallback까지 QA 실패 — 품질 미달 결과를 정상으로 위장하지 않고
      // 503으로 명확히 응답한다. 상세 failureLog는 서버 로그에만 남긴다(§11).
      console.error("[POST /api/public/saju-renewal/interpret] fallback QA 실패:", e.failureLog);
      return NextResponse.json(
        { success: false, error: ERROR_MESSAGE.INTERPRET_UNAVAILABLE, reason: "INTERPRET_UNAVAILABLE" },
        { status: ERROR_STATUS.INTERPRET_UNAVAILABLE, headers: CORS_HEADERS }
      );
    }
    console.error("[POST /api/public/saju-renewal/interpret] 처리 중 오류:", e);
    return NextResponse.json(
      { success: false, error: "이야기를 불러오는 중 오류가 발생했습니다." },
      { status: 500, headers: CORS_HEADERS }
    );
  }
}

export async function OPTIONS() {
  return new NextResponse(null, {
    status: 200,
    headers: {
      "Access-Control-Allow-Origin": "*",
      "Access-Control-Allow-Methods": "POST, OPTIONS",
      "Access-Control-Allow-Headers": "Content-Type, Authorization",
    },
  });
}
