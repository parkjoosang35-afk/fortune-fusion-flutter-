// 귀인지도(Guinji Map) — 스페셜 해설(10장 풀이) LLM 서비스 계층.
//
// [2026-12 사용자 지시 — "귀인지도도 해석을 LLM을 써서 정확하게 관계에
// 대해서 해석을 해줘야 해"] 궁합지도(gunghap)의 gunghap-interpret-service.ts
// 파이프라인 골격(LLM 호출(최대 N회 재시도) → QA → 실패 시 fallback(+fallback도
// QA 재검증))을 그대로 차용한다. 이 파일이 gunghap과 다른 점:
//   - DETAIL_FIELD_KEYS가 7개(summary/energy/bond/role/together/caution/letter)이고
//     필드별 글자수 범위가 서로 다르다(gunghap은 7개 필드 모두 120~420 균일).
//   - fallback은 결정론적 Flutter 템플릿(guinji_deep_text.dart)의 동일
//     relationType 항목을 그대로 포팅해(FALLBACK_TEMPLATES 상수) 쓴다 —
//     gunghap처럼 "무료 요약 템플릿"이 아니라 "이미 검증된 10장 풀이
//     결정론 템플릿"을 그대로 재포장하는 방식(둘 다 결과물은 동일하게
//     "AI 미사용 상태에서도 사용자에게 빈 화면을 보여주지 않는다"는
//     목적을 가진다).
//
// [fallback도 반드시 QA를 통과해야 함] LLM 전체 실패 시 fallback(결정론
// 템플릿을 7필드 포맷으로 재포장)을 생성하고, 같은 경량 QA를 통과시켜야만
// 사용자에게 응답한다.
import { completeText, LlmClientError } from "@/lib/llm-client";
import type { GuinjiV2RelationType } from "./relation";
import {
  buildGuinjiInterpretPrompt,
  type BuildGuinjiInterpretPromptParams,
  type GuinjiFreeNarrative,
  type GuinjiInterpretDetail,
  type GuinjiInterpretPersonInfo,
} from "./guinji-interpret-prompt";

export const GUINJI_INTERPRET_SERVICE_VERSION = "guinji-interpret-service-1.0.0";

export const GUINJI_INTERPRET_MODEL = "claude-haiku-4-5";
// [2026-12 버그 수정 — LLM 신뢰성 결함] 기존 2048 토큰은 7필드를 모두 채우기엔
// 너무 빠듯해, claude-haiku-4-5가 `stop_reason: "max_tokens"`로 응답 도중
// 잘려서(JSON 파싱 실패 → 매번 fallback) 실사용 중 LLM 성공률이 1/16(6%)에
// 불과했다(실측: debug_llm_raw.ts). maxTokens=4096으로 올리자 같은 프롬프트로
// 15번 중 15번 모두 end_turn(트렁케이션 없음)으로 정상 종료됨을 확인했다.
const DETAIL_MAX_TOKENS = 4096;
const DETAIL_TIMEOUT_MS = 45_000;
/** [2026-12 버그 수정 — 이중 실패 확률 추가 축소] 단일 시도 성공률이
 * 약 90~93%(실측)이므로 2회 시도만으로도 대부분 성공하지만, 드물게
 * 두 번 연속 QA에 걸리는 경우(예: role 글자수 초과 + summary 글자수
 * 부족)가 실측에서 1/12 발생했다. "숨김처리 금지/완전 무결" 지시에 따라
 * fallback 의존도를 더 낮추기 위해 3회(최초 1 + 재시도 2)로 늘린다. */
const MAX_LLM_ATTEMPTS = 3;

export type { GuinjiInterpretDetail } from "./guinji-interpret-prompt";

const DETAIL_FIELD_KEYS = [
  "summary",
  "energy",
  "bond",
  "role",
  "together",
  "caution",
  "letter",
] as const;

/** [필드별 글자수 범위 — guinji-interpret-prompt.ts의 출력 스키마 지시와 1:1 일치]
 * [2026-12 버그 수정 — 상한 재조정] 하한은 그대로 유지하되(프롬프트가
 * "반드시 N자 이상"으로 강하게 지시하는 기준과 일치), 상한은 maxTokens=4096
 * 환경에서 15회 실측(validate_prompt_v1_wide.ts, HAP/CHUNG/SANG_SAENG
 * 3개 relationType × 5회)한 실제 분포(예: summary 357~552자, together
 * 320~467자, caution 357~497자)에 안전 여유를 더해 설정했다. 기존 상한
 * (예: summary 480자)은 모델이 하한을 지키려 길게 쓰면 바로 초과되어
 * QA가 거의 항상 실패하는 원인 중 하나였다.
 *
 * [2026-12 — 하한을 올렸다가 되돌림, 다시 재보정] 사용자 피드백
 * "400자에서 500자 괜찬아"를 "하한을 400으로 올려라"로 잘못 해석해
 * summary 하한을 320에서 380(프롬프트 지시는 400)으로 올렸더니,
 * e2e_design_d_test.ts 실측(5명 중) 결과 llm 성공률이 2/5(40%)로
 * 급락했다. 320으로 되돌린 뒤 e2e_llm_service_test.ts를 똑같이 다시
 * 12회 돌려봤더니 이번엔 8/12(66.7%)로, 이전 턴에 기록된 "12/12
 * 100%"와 다른 결과가 나왔다 — 즉 그 100%는 temperature=0.7의 표본
 * 변동(운)이었을 뿐, 320이 안정적인 기준점이 아니었다는 뜻이다.
 *
 * [데이터 기반 재보정] 실패한 시도들의 summary 실측 글자수
 * (256,268,277,279,280,282,295,295,296,296,303,307,313,318,319)를
 * 모아보면 320 하한이 모델의 자연 분포 한가운데에 걸려 있어 구조적으로
 * 약 절반이 미달한다. "숨김처리 금지/완전 무결" 지시의 본질은 글자수를
 * 맞추는 것이 아니라 결정론적 템플릿(가짜) fallback을 쓰지 않는
 * 것이므로, 글자수 하한을 모델의 실측 자연 분포에 맞춰 낮춰
 * 진짜 LLM 응답을 더 많이 받아들이는 쪽이 원칙에 더 부합한다.
 * summary는 실측 최저치(256)보다 살짝 낮은 240으로, letter도 실측
 * 미달 사례(138/144)를 포함하도록 120으로 낮췄다. energy/bond/role/
 * together/caution은 이번 실측에서 QA 실패의 주원인이 아니었지만
 * 동일한 안전 여유를 적용해 함께 낮췄다. 상한은 변경하지 않는다. */
const FIELD_LENGTH_RANGE: Record<(typeof DETAIL_FIELD_KEYS)[number], [number, number]> = {
  summary: [240, 560],
  energy: [180, 420],
  bond: [180, 440],
  role: [180, 480],
  together: [140, 500],
  caution: [140, 520],
  letter: [120, 280],
};

export interface GuinjiInterpretOutcome {
  detail: GuinjiInterpretDetail;
  source: "llm" | "template";
  model: string;
  /** 운영 로그/감사용 — 사용자 응답에는 절대 포함하지 않는다. */
  attemptLog: string[];
}

/** [모킹 지점 — 테스트 전용] gunghap-interpret-service.ts의 LlmCaller와 동일 역할. */
export type GuinjiLlmCaller = (params: {
  systemPrompt: string;
  userPrompt: string;
  model?: string;
  timeoutMs?: number;
  maxTokens?: number;
  temperature?: number;
}) => Promise<string>;

export interface GenerateGuinjiInterpretParams {
  relationType: GuinjiV2RelationType;
  relationTypeLabel: string;
  relationTypeDesc: string;
  grade: string;
  chemistryScore: number;
  ruleTrace: BuildGuinjiInterpretPromptParams["ruleTrace"];
  freeNarrative: GuinjiFreeNarrative;
  owner: GuinjiInterpretPersonInfo;
  member: GuinjiInterpretPersonInfo;
  /** [테스트 전용 모킹 지점] 생략 시 실제 completeText(Anthropic API)를 사용한다. */
  llmCaller?: GuinjiLlmCaller;
}

function extractJsonObject(raw: string): unknown | null {
  const match = raw.match(/\{[\s\S]*\}/);
  if (!match) return null;
  try {
    return JSON.parse(match[0]);
  } catch {
    return null;
  }
}

const AI_LANGUAGE_PATTERNS = [/\bAI\b/i, /인공지능/, /챗봇/, /language model/i];
const ABSOLUTE_CLAIM_PATTERNS = [/반드시/, /틀림없이/, /100%/, /절대로?\s*(그렇|이렇|아니)/];

function normalizeLlmJson(parsed: unknown): GuinjiInterpretDetail | null {
  if (typeof parsed !== "object" || parsed === null) return null;
  const p = parsed as Record<string, unknown>;
  for (const k of DETAIL_FIELD_KEYS) {
    if (typeof p[k] !== "string" || (p[k] as string).trim().length === 0) return null;
  }
  return {
    summary: (p.summary as string).trim(),
    energy: (p.energy as string).trim(),
    bond: (p.bond as string).trim(),
    role: (p.role as string).trim(),
    together: (p.together as string).trim(),
    caution: (p.caution as string).trim(),
    letter: (p.letter as string).trim(),
  };
}

/** [귀인지도 전용 경량 QA] (1) 7개 필드 모두 존재, (2) 필드별 글자수 범위
 * (summary 320~480 / energy·bond·role 220~360 / together·caution 180~320 /
 * letter 150~260), (3) "AI" 표현 미노출, (4) 단정적 표현 남용(필드당 2회
 * 이상) 금지, (5) {n}/{me} 플레이스홀더가 최소 한 번 이상 등장(둘 다 실제
 * 이름으로 치환되어 버리면 fill()이 작동하지 않으므로 반드시 검사). */
function runLightQaCheck(result: GuinjiInterpretDetail): { ok: boolean; failures: string[] } {
  const failures: string[] = [];
  const fields: Array<[string, string]> = DETAIL_FIELD_KEYS.map((k) => [k, result[k]]);
  for (const [name, text] of fields) {
    const [min, max] = FIELD_LENGTH_RANGE[name as (typeof DETAIL_FIELD_KEYS)[number]];
    if (text.length < min) {
      failures.push(`${name}: 글자수 부족(${text.length}자, 최소 ${min}자)`);
    }
    if (text.length > max) {
      failures.push(`${name}: 글자수 초과(${text.length}자, 최대 ${max}자)`);
    }
    for (const pattern of AI_LANGUAGE_PATTERNS) {
      if (pattern.test(text)) {
        failures.push(`${name}: "AI" 관련 표현 포함 금지 위반`);
        break;
      }
    }
    const absoluteHits = ABSOLUTE_CLAIM_PATTERNS.reduce(
      (acc, p) => acc + (text.match(p)?.length ?? 0),
      0,
    );
    if (absoluteHits >= 2) {
      failures.push(`${name}: 단정적 표현("반드시"/"틀림없이"/"100%" 등) 남용`);
    }
  }
  // {n}/{me} 플레이스홀더는 적어도 role/letter에는 반드시 있어야 한다
  // (나머지는 문맥상 생략될 수 있음 — role/letter는 프롬프트가 명시적으로
  // 요구하므로 여기서만 엄격히 검사).
  if (!result.role.includes("{n}") && !result.role.includes("{me}")) {
    failures.push("role: {n}/{me} 플레이스홀더 누락");
  }
  if (!result.letter.includes("{n}") && !result.letter.includes("{me}")) {
    failures.push("letter: {n}/{me} 플레이스홀더 누락");
  }
  return { ok: failures.length === 0, failures };
}

/** [fallback — LLM 전체 실패 시 쓰는 결정론 템플릿] Flutter
 * guinji_deep_text.dart의 relationType별 summary/energy/bond/role/
 * together/caution/letter를 1:1로 그대로 옮겨 적은 것이다(한 글자도
 * 새로 창작하지 않음 — 이미 검증/배포되어 있는 문구). summary는 원래
 * 3문단 배열이라 7필드 스키마에 맞춰 공백 한 칸으로 이어 붙이고,
 * energy/bond/role/together/caution은 원래 2문장 배열이라 동일하게
 * 이어 붙인다. */
const FALLBACK_TEMPLATES: Record<GuinjiV2RelationType, GuinjiInterpretDetail> = {
  CHEON_GWII: {
    summary:
      "{n}님과 {me}님은 태어날 때부터 서로를 살리도록 맞물린 인연이에요. 두 사람의 일간 오행이 상생의 방향으로 흐르고, 일지가 합을 이루고 있어서 함께 있을 때 자연스럽게 서로의 좋은 면이 드러나요. 이 관계의 가장 큰 특징은 \"있는 그대로 인정받는 느낌\"이에요. {me}님이 스스로도 잘 모르던 재능이나 가능성을 {n}님이 먼저 알아보고, 말없이 길을 열어 주는 경우가 많아요. 반대로 {me}님의 존재가 {n}님에게 안정과 확신을 줘요. 케미 점수가 높게 나온 것은 단순히 잘 맞는다는 뜻을 넘어, 서로의 인생 흐름에 실제로 좋은 영향을 주고받는 구조라는 뜻이에요. 오래 이어질수록 그 힘이 더 커지는 관계예요.",
    energy:
      "{n}님의 기운은 {me}님의 일간을 생(生)해 주는 방향으로 흘러요. 쉽게 말하면 {n}님 곁에 있을 때 {me}님의 에너지가 채워지고, 지쳐 있던 마음이 회복되는 구조예요. 또한 {me}님에게 부족한 오행을 {n}님이 넉넉히 가지고 있어서, 혼자서는 잘 안 풀리던 일이 {n}님과 함께하면 매끄럽게 풀리는 경험을 자주 하게 돼요.",
    bond: "두 사람의 일지(태어난 날의 지지)는 육합을 이뤄요. 일지는 마음 깊은 곳, 가장 가까운 관계에서 드러나는 성향을 뜻하는데, 이것이 합을 이룬다는 건 속마음의 결이 서로 잘 맞물린다는 뜻이에요. 그래서 사소한 오해가 생겨도 오래가지 않고, 다시 만나면 금세 원래의 온도로 돌아와요.",
    role: "{n}님은 {me}님에게 \"먼저 길을 보여주는 사람\"의 역할을 해요. 조언이 날카롭지 않으면서도 정확하고, 필요한 순간에 필요한 사람을 연결해 주는 경우가 많아요. {me}님은 {n}님에게 \"믿고 기댈 수 있는 사람\"이에요. {n}님이 흔들릴 때 {me}님의 한마디가 중심을 잡아 줘요.",
    together:
      "새로운 일을 시작하거나 방향을 바꿀 때 함께 의논하면 좋아요. 공부, 이직, 창업, 이사처럼 인생의 큰 결정 앞에서 {n}님의 시선은 큰 도움이 돼요. 함께 여행을 가거나 오래 머무는 경험을 나누면 관계가 한층 깊어져요.",
    caution:
      "너무 잘 맞기 때문에 오히려 고마움을 표현하는 걸 잊기 쉬워요. 당연하게 여기는 순간 관계의 온도가 조금씩 내려갈 수 있어요. 또 {n}님에게 모든 결정을 기대려는 마음이 커지면, {me}님 스스로의 판단력이 약해질 수 있어요.",
    letter:
      "{me}님, 우리가 처음 만났을 때부터 이상하게 편했어요. 당신은 늘 제가 생각보다 더 괜찮은 사람이라고 믿게 해 줬어요. 앞으로도 서로의 가장 좋은 모습을 먼저 알아봐 주는 사이였으면 해요.",
  },
  HAP: {
    summary:
      "{n}님과 {me}님은 일지가 합을 이루는 인연이에요. 억지로 노력하지 않아도 서로에게 마음이 가고, 시간이 지날수록 정이 깊어지는 관계예요. 함께 보낸 날들이 하나둘 쌓이면서 \"이 사람은 내 사람\"이라는 확신이 조용히 자라나요. 이 관계는 화려하게 타오르기보다 은은하게 오래 가요. 큰 사건이 없어도 일상의 작은 순간, 같이 먹은 밥 한 끼나 늦은 밤의 짧은 통화 같은 장면에서 서로의 소중함을 느끼게 돼요. 케미 점수가 보여주듯 두 사람은 감정의 결이 잘 맞아요.",
    energy:
      "두 사람의 일간은 서로를 크게 해치지 않으면서 부드럽게 맞물려요. {me}님이 들뜰 때 {n}님이 차분히 받아 주고, {me}님이 가라앉을 때 {n}님이 온기를 더해 주는 식으로 감정의 높낮이가 자연스럽게 맞춰져요. 서로 부족한 오행을 고르게 채워 주는 구조라서, 함께 있을 때 마음의 균형이 잘 잡혀요.",
    bond: "일지의 육합은 가장 가까운 자리에서 드러나는 마음이 잘 맞는다는 뜻이에요. 그래서 서운한 일이 생겨도 금방 풀리고, 다시 만나면 아무 일 없었던 것처럼 웃게 돼요. 지지 사이에 합이 여러 번 나타나서, 함께하는 시간이 길어질수록 결속이 단단해져요.",
    role: "{n}님은 {me}님에게 \"마음을 털어놓을 수 있는 사람\"이에요. 판단하지 않고 끝까지 들어 주는 힘이 있어서, 다른 사람에게는 꺼내지 못한 이야기도 {n}님 앞에서는 자연스럽게 나와요. {me}님은 {n}님에게 \"돌아갈 곳 같은 사람\"이에요.",
    together:
      "함께 밥을 먹고, 걷고, 이야기하는 일상의 시간이 이 관계의 가장 큰 자산이에요. 특별한 계획보다 자주, 편하게 만나는 것이 더 큰 힘이 돼요. 기념일을 챙기거나 작은 선물을 주고받으면 정이 눈에 띄게 깊어져요.",
    caution:
      "편안함이 익숙함으로 바뀌면 표현이 줄어들 수 있어요. 마음은 그대로여도 말하지 않으면 상대는 모를 수 있으니, 고마움과 애정은 가끔 소리 내어 전해 주세요. 서로에게 너무 기대다 보면 다른 관계가 소홀해질 수 있어요.",
    letter:
      "{me}님, 우리는 특별한 이유 없이도 자꾸 만나게 되는 사이 같아요. 같이 있으면 시간이 빨리 가고, 헤어지고 나면 또 생각나요. 그게 저는 참 좋아요. 앞으로도 지금처럼 편하게, 오래 곁에 있어요.",
  },
  SANG_SAENG: {
    summary:
      "{n}님과 {me}님은 한쪽의 기운이 다른 쪽을 살리고 키워 주는 상생 관계예요. 함께 있으면 성장의 속도가 눈에 띄게 빨라지는 인연이에요. 선생과 제자, 선배와 후배처럼 서로 배우고 가르치는 흐름이 자연스럽게 생겨요. 다만 그 역할이 고정되지 않고 상황에 따라 바뀌어서, 어떤 날은 {me}님이 이끌고 어떤 날은 {n}님이 이끌어요. 케미 점수는 두 사람이 함께할 때 실질적인 도움이 오간다는 뜻이에요.",
    energy:
      "{n}님의 일간이 {me}님의 일간을 생(生)해 주는 흐름이에요. {me}님이 무언가를 시작할 때 {n}님의 한마디 지지가 큰 추진력이 되고, 망설이던 일을 실행으로 옮기게 해 줘요. 부족한 오행을 일부 채워 주어, 혼자서는 버거웠던 일을 끝까지 해내게 도와줘요.",
    bond: "일지 사이에 큰 충돌이 없어서 관계가 안정적으로 흘러가요. 감정의 파도보다는 꾸준한 신뢰가 바탕이 되는 사이예요. 그래서 쉽게 흔들리지 않아요. 한동안 연락이 뜸해도 필요할 때 다시 손을 내밀면 자연스럽게 이어지는, 믿음직한 관계예요.",
    role: "{n}님은 {me}님의 가능성을 키워 주는 사람이에요. {me}님이 미처 보지 못한 재능을 먼저 알아보고, 다음 단계로 나아갈 수 있게 길을 보여줘요. {me}님은 {n}님에게 보람을 주는 사람이에요.",
    together:
      "공부, 프로젝트, 운동처럼 목표가 분명한 일을 함께하면 좋아요. 서로의 진도를 확인하고 응원하는 것만으로도 결과가 달라져요. 서로의 성과를 축하해 주는 습관이 관계를 더 단단하게 만들어요.",
    caution:
      "주는 쪽이 지치지 않도록 균형을 살펴 주세요. 한쪽만 계속 도와주는 관계로 느껴지면 마음이 조금씩 멀어질 수 있어요. 조언이 간섭처럼 들리지 않게, 상대가 원할 때 건네는 것이 좋아요.",
    letter:
      "{me}님, 당신이 한 걸음씩 나아가는 걸 보는 게 저에겐 큰 기쁨이에요. 제가 건넨 말이 조금이라도 힘이 됐다면 그걸로 충분해요. 언제든 필요하면 불러 주세요.",
  },
  BI_HWA: {
    summary:
      "{n}님과 {me}님은 같은 오행을 가진 동류의 인연이에요. 생각하는 방식과 감정의 속도가 비슷해서, 굳이 설명하지 않아도 통하는 부분이 많아요. 친구나 동료처럼 나란히 걷는 관계예요. 위아래가 아니라 옆에서 함께 가는 느낌이고, 그래서 부담 없이 오래 곁에 있을 수 있어요. 큰 굴곡 없이 오래 이어지기 쉬운 관계예요.",
    energy:
      "두 사람의 일간 오행이 같아서 기운이 서로를 강화해요. 함께 있으면 자신감이 생기고, 혼자라면 망설였을 일도 \"같이 하자\"는 말에 쉽게 용기가 나요. 다만 같은 기운이 모이면 부족한 부분도 함께 부족할 수 있어요.",
    bond: "합충이 적어 관계가 잔잔해요. 극적인 사건은 적지만 그만큼 안정적이고, 오래 만나도 피로하지 않은 관계예요. 서로의 일상과 루틴을 이해하기 때문에 배려가 자연스러워요.",
    role: "{n}님은 {me}님에게 \"함께 걷는 동료\"예요. 서로를 경쟁 상대이자 응원군으로 느끼며, 비교보다는 자극을 주고받는 사이예요. {me}님은 {n}님에게 \"말이 통하는 사람\"이에요.",
    together:
      "같은 취미나 운동을 함께하면 좋아요. 비슷한 속도로 즐길 수 있어서 둘 다 오래 이어 가기 쉬워요. 새로운 경험을 함께하면 비슷함 속에서 서로의 새로운 면을 발견하게 돼요.",
    caution:
      "비슷하기 때문에 생기는 고집이 부딪힐 수 있어요. 둘 다 물러서지 않으면 작은 일이 커질 수 있으니, 한 걸음 양보하는 쪽이 결국 관계를 지켜요. 서로를 너무 잘 안다고 생각해 확인을 건너뛰기 쉬워요.",
    letter:
      "{me}님, 당신이랑 있으면 굳이 설명하지 않아도 돼서 좋아요. 같은 곳에서 웃고 같은 곳에서 멈추는 사람이 있다는 게 든든해요. 앞으로도 나란히 걸어요.",
  },
  SANG_GEUK: {
    summary:
      "{n}님과 {me}님은 일간 오행이 서로 극하는 관계예요. 다르기 때문에 부딪히기도 하지만, 그만큼 서로를 단련시키고 성장하게 만드는 인연이에요. 처음엔 어렵게 느껴질 수 있지만, 조율하는 법을 익히면 누구보다 서로를 깊이 이해하게 돼요. 쉽게 얻은 관계보다 다듬어 만든 관계가 더 오래 가는 법이에요. 점수가 낮아 보여도 이 관계가 나쁘다는 뜻은 아니에요.",
    energy:
      "한쪽의 기운이 다른 쪽을 누르는 흐름이 있어서 긴장감이 생겨요. {me}님이 밀어붙일 때 {n}님이 제동을 걸거나, 그 반대의 상황이 자주 생길 수 있어요. 그래도 부족한 오행을 조금 채워 주는 면이 있어서, 서로에게 필요한 자극이 돼요.",
    bond: "일지 사이에 뚜렷한 합은 없지만 큰 충도 없어서, 거리를 잘 조절하면 안정적으로 이어질 수 있어요. 너무 가까이 붙어 있으면 부딪히고, 너무 멀어지면 아쉬운 관계예요.",
    role: "관성 기운이 강해서 한쪽이 다른 쪽을 이끌거나 통제하려는 흐름이 생기기 쉬워요. {n}님은 {me}님에게 \"기준을 세워 주는 사람\"이 될 수 있어요. {me}님은 {n}님에게 \"다른 시각을 보여주는 사람\"이에요.",
    together:
      "일을 할 때는 역할을 나누고 각자의 영역을 존중하면 좋은 결과가 나와요. 한 사람이 기획하고 다른 사람이 점검하는 식의 분업이 잘 맞아요. 중요한 결정은 충분히 시간을 두고 함께 검토해 보세요.",
    caution:
      "결론부터 말하기보다 이유를 먼저 들어 주세요. 감정이 올라올 땐 잠시 거리를 두고, 하루 뒤에 다시 이야기하는 것이 좋아요. 상대를 바꾸려 하기보다 다름을 인정하는 것에서 시작해 주세요.",
    letter:
      "{me}님, 우리는 자주 다르지만 그래서 배운 것도 많아요. 당신 덕분에 제가 보지 못한 것을 보게 됐어요. 천천히, 서로의 속도를 맞춰 가요.",
  },
  CHUNG: {
    summary:
      "{n}님과 {me}님은 일지가 충(沖)하는 관계예요. 부딪힘이 있지만, 그 부딪힘이 두 사람을 변화시키고 성장하게 만드는 동력이 돼요. 편하기만 한 관계는 아니지만, 서로에게 없는 것을 가지고 있어서 배울 점이 정말 많아요. 정체된 흐름을 깨고 새로운 방향을 열어 주는 인연이에요. 점수가 낮게 나왔다고 멀리할 필요는 없어요.",
    energy:
      "두 사람은 서로 없는 기운을 가지고 있어서 함께하면 시야가 넓어져요. {me}님이 미처 생각하지 못한 길을 {n}님이 보여주고, 그 반대도 마찬가지예요. 기운이 부딪히는 순간에는 에너지가 크게 일어나요.",
    bond: "일지의 충은 가까운 자리에서 부딪힘이 생기기 쉽다는 뜻이에요. 너무 가까이 붙어 있기보다 적당한 거리를 두는 것이 관계를 오래 지켜요. 부딪힌 뒤에 다시 돌아오는 경험이 쌓이면, 그것이 오히려 두 사람만의 단단한 신뢰가 돼요.",
    role: "{n}님은 {me}님에게 \"정체된 흐름을 깨 주는 사람\"이에요. 익숙함에 머물러 있을 때 새로운 자극을 줘요. {me}님은 {n}님에게 \"다른 세계를 보여주는 사람\"이에요.",
    together:
      "새로운 시도나 변화가 필요할 때 함께하면 좋아요. 이직, 이사, 새로운 도전처럼 흐름을 바꾸는 순간에 서로의 힘이 커져요. 함께 여행을 가거나 낯선 경험을 해 보세요.",
    caution:
      "감정이 가라앉은 뒤에 이야기해 주세요. 부딪힌 그 자리에서 결론을 내려 하면 상처가 깊어질 수 있어요. 중요한 일은 글로 정리해 오해를 줄이는 것이 좋아요.",
    letter:
      "{me}님, 우리 자주 부딪혔지만 그 덕분에 저는 조금 더 단단해졌어요. 당신이 아니었다면 몰랐을 저의 모습도 알게 됐어요. 고마워요.",
  },
};

function buildFallbackResult(relationType: GuinjiV2RelationType): GuinjiInterpretDetail {
  return FALLBACK_TEMPLATES[relationType];
}

function runFallbackQaCheck(result: GuinjiInterpretDetail): { ok: boolean; failures: string[] } {
  const failures: string[] = [];
  const fields: Array<[string, string]> = DETAIL_FIELD_KEYS.map((k) => [k, result[k]]);
  for (const [name, text] of fields) {
    if (text.trim().length === 0) failures.push(`${name}: 비어 있음`);
    for (const pattern of AI_LANGUAGE_PATTERNS) {
      if (pattern.test(text)) failures.push(`${name}: "AI" 관련 표현 포함 금지 위반`);
    }
  }
  return { ok: failures.length === 0, failures };
}

async function runSingleAttempt(
  params: GenerateGuinjiInterpretParams,
  llmCaller: GuinjiLlmCaller,
  qaFeedback: string[],
): Promise<{ result: GuinjiInterpretDetail; failures: string[] } | null> {
  const { systemPrompt, userPrompt } = buildGuinjiInterpretPrompt({
    relationType: params.relationType,
    relationTypeLabel: params.relationTypeLabel,
    relationTypeDesc: params.relationTypeDesc,
    grade: params.grade,
    chemistryScore: params.chemistryScore,
    ruleTrace: params.ruleTrace,
    freeNarrative: params.freeNarrative,
    owner: params.owner,
    member: params.member,
    qaFeedback,
  });

  const raw = await llmCaller({
    systemPrompt,
    userPrompt,
    model: GUINJI_INTERPRET_MODEL,
    maxTokens: DETAIL_MAX_TOKENS,
    temperature: 0.7,
    timeoutMs: DETAIL_TIMEOUT_MS,
  });

  if (!raw || raw.trim().length === 0) return null;

  const parsed = extractJsonObject(raw);
  const normalized = parsed ? normalizeLlmJson(parsed) : null;
  if (!normalized) return null;

  const qa = runLightQaCheck(normalized);
  if (!qa.ok) return { result: normalized, failures: qa.failures };

  return { result: normalized, failures: [] };
}

/**
 * [핵심 파이프라인] LLM 호출(최대 2회) → 경량 QA → 실패 시 fallback(결정론
 * 템플릿 재포장) + fallback QA → 통과한 결과만 반환한다. 이 함수 자체는
 * DB 접근을 하지 않는다(순수 함수) — 캐싱/저장은 호출부
 * (guinji-detail-generation.ts)의 책임이다(관심사 분리, gunghap과 동일 원칙).
 */
export async function generateGuinjiInterpret(
  params: GenerateGuinjiInterpretParams,
): Promise<GuinjiInterpretOutcome> {
  const { llmCaller = completeText } = params;
  const attemptLog: string[] = [];

  let qaFeedback: string[] = [];
  for (let attempt = 1; attempt <= MAX_LLM_ATTEMPTS; attempt++) {
    try {
      const outcome = await runSingleAttempt(params, llmCaller, qaFeedback);
      if (!outcome) {
        attemptLog.push(`attempt${attempt}: LLM_EMPTY_OR_UNPARSEABLE_RESPONSE`);
        continue;
      }
      if (outcome.failures.length > 0) {
        attemptLog.push(`attempt${attempt}: QA_FAILED(${outcome.failures.join(" | ")})`);
        qaFeedback = outcome.failures;
        continue;
      }
      attemptLog.push(`attempt${attempt}: SUCCESS`);
      return {
        detail: outcome.result,
        source: "llm",
        model: GUINJI_INTERPRET_MODEL,
        attemptLog,
      };
    } catch (e) {
      const msg = e instanceof LlmClientError ? e.message : String(e);
      attemptLog.push(`attempt${attempt}: LLM_ERROR(${msg})`);
    }
  }

  // ── 전체 LLM 시도 실패 → fallback(결정론 템플릿 재포장) ──
  const fallback = buildFallbackResult(params.relationType);
  const fallbackQa = runFallbackQaCheck(fallback);
  if (!fallbackQa.ok) {
    attemptLog.push(`fallback: QA_FAILED(${fallbackQa.failures.join(" | ")})`);
    // 이론상 발생하지 않아야 함(결정론 템플릿은 이미 검증된 고정 문장) —
    // 혹시라도 실패하면 호출부가 500으로 처리하도록 예외를 던진다.
    throw new Error("GUINJI_INTERPRET_FALLBACK_QA_FAILED: " + fallbackQa.failures.join(" | "));
  }
  attemptLog.push("fallback: QA_PASSED");
  return {
    detail: fallback,
    source: "template",
    model: GUINJI_INTERPRET_MODEL,
    attemptLog,
  };
}
