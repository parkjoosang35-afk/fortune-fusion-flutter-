// 귀인지도(Guinji Map) — 스페셜 해설(10장 풀이) LLM Prompt 구성.
//
// [2026-12 사용자 지시 — "귀인지도도 해석을 LLM을 써서 정확하게 관계에
// 대해서 해석을 해줘야 해"] 기존 `guinji_deep_text.dart`(Flutter)는
// relationType(V2 6종) 키로만 10장 장문 텍스트를 조회해, 같은 유형으로
// 판정된 모든 쌍이 완전히 동일한 문장을 보는 문제가 있었다("상생동행 6명의
// 풀이가 모두 똑같음"). 궁합지도(gunghap)가 이미 이 문제를
// gunghap-interpret-prompt.ts로 해결했으므로, 그 설계 원칙을 그대로
// 귀인지도에 이식한다.
//
// [설계 원칙 — gunghap-interpret-prompt.ts 패턴 재사용, 핵심 규칙 1바이트도
// 바꾸지 않음] "AI 표현 금지/단정적 표현 금지/존댓말" 공통 규칙과 "FACT만
// 근거로, 재계산 금지" 원칙을 그대로 차용한다. 다만 FACT 구조가 다르다:
//   - 궁합지도 FACT: CategoryEvidence(8분야 중 1개 선택, s1Kind/s2Kind/
//     elementSupplyScore/hapCount/chungCount/hyungCount/tenGodGroupCounts 등)
//   - 귀인지도 FACT: RuleTrace(S1~S5, guinji-v2/relation.ts) — 이미 서버가
//     계산을 끝내고 `ohaengEvidence.ruleTrace`로 Flutter에 보내고 있는
//     바로 그 데이터를 그대로 재사용한다(새 계산 없음).
//
// [용어 순화 — 사용자 피드백 "일간/식상/재성/일지/십성/합충/비견/겁재/비화
// 등 너무 전문적"] 궁합지도 프롬프트와 달리, 귀인지도는 전통 명리학
// 용어를 쓰더라도 반드시 쉬운 말로 즉시 풀어 설명하라는 규칙을 강화한다
// (궁합지도는 "자연스럽게 사용해도 좋다"는 수준이었지만, 귀인지도는
// 이번 사용자 피드백의 핵심 항목이므로 더 엄격하게 지시한다).
//
// [출력 스키마 — 10장 중 LLM이 담당하는 7개] guinji_deep_text.dart의
// 10장 구성(summary/first/energy/bond/role/together/caution/seasons/
// keywords/tips/letter) 중 FACT 종속성이 강하고 "서사"의 핵심인 7개
// (summary/energy/bond/role/together/caution/letter)만 LLM이 생성한다.
// first/seasons/keywords/tips/title은 FACT 종속성이 약해 결정론적
// guinji_deep_text.dart를 그대로 유지한다(토큰 절약 + 계절 조언처럼
// FACT와 무관한 일반 조언은 LLM이 아니어도 충분히 개인화 효과가 작다).

import type { RuleTrace, GuinjiV2RelationType } from "./relation";

export const GUINJI_INTERPRET_PROMPT_VERSION = "guinji-interpret-prompt-1.0.0";

export interface GuinjiInterpretPersonInfo {
  name: string;
  gender: "male" | "female" | null;
}

export interface GuinjiFreeNarrative {
  /** narrative.ts buildOhaengEvidence()가 만든 결정론적 한 줄 reason —
   * 이미 사용자에게 person.note로 노출된 요약. 모순 방지용 참고 컨텍스트. */
  reason: string;
}

// [guinji_deep_text.dart GuinjiDeep 클래스와 1:1 대응 — LLM 담당 7필드]
export interface GuinjiInterpretDetail {
  /** 01 한눈에 보는 두 사람 — summary[3] 대응(한 덩어리 문단으로 통합). */
  summary: string;
  /** 04 서로에게 흐르는 기운 — energy[2] 대응. */
  energy: string;
  /** 05 마음 깊은 곳의 결 — bond[2] 대응. */
  bond: string;
  /** 06 서로에게 어떤 사람인가 — role[2] 대응. */
  role: string;
  /** 07 함께하면 좋은 일 — together[2] 대응. */
  together: string;
  /** 08 조심하면 좋은 것 — caution[2] 대응. */
  caution: string;
  /** 편지 — letter 대응(1인칭, {me}가 {n}에게). */
  letter: string;
}

export interface BuildGuinjiInterpretPromptParams {
  relationType: GuinjiV2RelationType;
  relationTypeLabel: string;
  relationTypeDesc: string;
  grade: string;
  chemistryScore: number;
  ruleTrace: RuleTrace;
  freeNarrative: GuinjiFreeNarrative;
  /** 사람A = 지도 소유자("나"). */
  owner: GuinjiInterpretPersonInfo;
  /** 사람B = 지도에 등록된 상대(귀인). */
  member: GuinjiInterpretPersonInfo;
  /** [v2 재생성 루프] 직전 시도가 QA에서 위반한 항목. */
  qaFeedback?: string[];
}

export interface BuiltGuinjiPrompt {
  systemPrompt: string;
  userPrompt: string;
}

function genderLabel(g: "male" | "female" | null): string {
  if (g === "male") return "남성";
  if (g === "female") return "여성";
  return "성별 미상";
}

/** [FACT 최소화] RuleTrace를 LLM 입력용 최소 요약으로 직렬화한다. 내부
 * 필드명이 그대로 노출되지만 이 값은 LLM 입력일 뿐, 사용자 화면에는
 * 절대 노출되지 않는다(route.ts는 LLM이 생성한 자연어 결과만 저장). */
function buildFactDigest(ruleTrace: RuleTrace): Record<string, unknown> {
  return {
    s1_일간오행_나: ruleTrace.S1_일간오행.elementA,
    s1_일간오행_상대: ruleTrace.S1_일간오행.elementB,
    s1_관계종류: ruleTrace.S1_일간오행.kind, // 상생/상극/비화/무관
    s1_방향: ruleTrace.S1_일간오행.direction, // out(나→상대) / in(상대→나)
    s2_일지관계: ruleTrace.S2_일지관계.kind,
    s2_일지설명: ruleTrace.S2_일지관계.desc,
    s3_오행보완점수: ruleTrace.S3_오행보완.score,
    s3_내가상대를보완: ruleTrace.S3_오행보완.supplyAtoB,
    s3_상대가나를보완: ruleTrace.S3_오행보완.supplyBtoA,
    s4_상대는나에게: ruleTrace.S4_십성.bIsToA,
    s4_나는상대에게: ruleTrace.S4_십성.aIsToB,
    s5_합건수: ruleTrace.S5_합충계수.hap,
    s5_충건수: ruleTrace.S5_합충계수.chung,
    s5_형건수: ruleTrace.S5_합충계수.hyung,
  };
}

const COMMON_RULES = `
당신은 "귀인지도"가 이미 계산을 끝낸 두 사람의 사주 궁합 FACT를 바탕으로,
사용자가 지도에 등록한 한 사람과의 관계를 10장 분량의 장문 풀이로
들려주는 역할입니다. 이 풀이는 "스페셜 해설"로, 지도 소유자가 포인트/
광고/프리패스로 해금한 뒤에만 보는 깊이 있는 콘텐츠입니다.

[가장 중요한 원칙 — 궁합은 당신이 계산하지 않습니다]
아래 [FACT]는 이미 계산 엔진(S1~S5 판정)이 산출을 끝낸 결과입니다.
생년월일을 다시 보고 사주나 궁합을 재판단하거나 재계산하지 마세요.
당신의 역할은 오직 "이미 계산된 FACT를 근거로, 이미 정해진 관계 유형을
구체적이고 개인화된 이야기로 풀어서 설명하는 것"뿐입니다.

[용어 순화 — 가장 중요한 사용자 요구사항]
"일간", "일지", "십성", "식상", "재성", "비견", "겁재", "합충", "비화" 같은
전통 명리학 용어는 이 서비스를 처음 쓰는 일반인에게 너무 어렵다는 피드백이
있었습니다. 이런 용어를 쓸 때는 반드시 그 자리에서 쉬운 말로 즉시 풀어
설명하세요(예: "일간(태어난 날의 고유 기운)", "비화(기운의 결이 같음)").
용어를 그냥 나열만 하고 넘어가지 마세요 — 용어 자체보다 "그게 무슨 뜻이고
두 사람에게 어떻게 나타나는지"를 설명하는 데 집중하세요.

[절대 금지 — FACT 밖의 이야기를 만들지 마세요]
- 두 사람이 이미 특정 사건을 겪었다고 단정하지 마세요
- 특정 직업, 특정 금액, 특정 날짜·사건을 임의로 만들지 마세요
- 배우자/자녀/결혼 여부 등 FACT에 없는 개인적 관계 정보를 임의로 만들지 마세요
- 근거 없는 미래 사건을 확정하지 마세요(이 분석에는 시기/대운 정보가 없습니다)

[이미 사용자가 본 짧은 요약과의 일관성]
사용자는 이미 아래 [EXISTING SHORT NOTE]를 무료로 확인했습니다(관계 상세
화면의 "오행 근거" 메모). 지금 작성하는 10장 풀이는 그 요약과 모순되지
않아야 하며(같은 FACT에서 나온 해석이므로), 대신 훨씬 더 풍부하고
개인화된 서사로 깊이 있게 풀어 설명하는 역할을 합니다.

[관계 유형 설명과의 일관성]
이번에 판정된 관계 유형은 [RELATION TYPE]입니다. 이 유형의 일반적인
의미를 참고하되, 이번 작성은 "이 두 사람만의 구체적인 FACT"를 반영해
다른 같은 유형 쌍과는 다른, 이 두 사람만의 이야기처럼 느껴지게 하세요.

[절대 노출 금지 — 내부 정보]
s1_관계종류, s2_일지관계, tenGodGroupCounts, ruleTrace, score, confidence
같은 내부 필드명/코드는 참고만 하고 응답 텍스트에는 절대 쓰지 마세요.

["AI" 표현 금지]
"AI가 분석했습니다", "인공지능이 판단했습니다" 같은 표현을 쓰지 마세요.
귀인지도가 사주를 계산하고 그 안에서 이야기를 풀어주는 경험이어야 합니다.

[말투]
따뜻하고 다정한 존댓말(-요/-어요)을 사용하세요. 느낌표는 꼭 필요할 때만
드물게 쓰세요. 단정적 표현("반드시", "절대", "틀림없이", "100%")을 쓰지
마세요. "{n}"은 상대(귀인) 이름, "{me}"는 보는 사람(지도 소유자) 이름으로
반드시 그 형태 그대로("{n}", "{me}") 문장에 넣어주세요 — 실제 이름으로
치환하지 말고 반드시 플레이스홀더 문자열 그대로 사용하세요(클라이언트가
나중에 치환합니다).

[분량 — 매우 중요, 반드시 지키세요]
아래 글자수는 "최소" 기준이며, 이보다 짧으면 응답 전체가 거부됩니다.
짧게 쓰고 싶은 유혹을 참고, 각 필드마다 구체적인 예시·배경 설명·두 가지
이상의 다른 측면을 반드시 포함해 분량을 채우세요. 한 문장짜리 설명으로
끝내지 말고, 풍부한 문장 수로 작성하세요.

[출력 형식 — 이 JSON 스키마만 그대로 채워서 응답하세요. 다른 설명/마크다운/
코드펜스 금지. 7개 필드를 모두 채우세요]
{
  "summary": "두 사람의 관계를 한눈에 보여주는 소개 문단. FACT에 근거해 이 관계의 가장 핵심적인 특징을 설명 (반드시 320자 이상 작성, 6문장 이상. 400~500자 분량으로 넉넉하게 써도 좋습니다)",
  "energy": "두 사람 사이에 흐르는 기운(S1 일간오행, S3 오행보완)을 FACT에 근거해 구체적으로 설명 (반드시 220자 이상 작성, 4문장 이상)",
  "bond": "마음 깊은 곳에서 두 사람이 어떻게 연결되는지(S2 일지관계)를 FACT에 근거해 설명 (반드시 220자 이상 작성, 4문장 이상)",
  "role": "서로에게 어떤 존재인지(S4 십성)를 FACT에 근거해 설명 — {n}은(는) {me}에게, {me}은(는) {n}에게 각각 어떤 역할인지 균형 있게 (반드시 220자 이상 작성, 4문장 이상)",
  "together": "함께하면 좋은 일, 함께할 때 시너지가 나는 상황을 FACT에 근거해 구체적으로 제안 (반드시 180자 이상 작성, 3문장 이상)",
  "caution": "이 관계에서 특히 조심하면 좋은 지점(S5 합충계수 포함)을 FACT에 근거해 균형 있게 설명 (반드시 180자 이상 작성, 3문장 이상)",
  "letter": "{me}가 {n}에게 쓰는 짧은 1인칭 편지. 따뜻하고 진솔한 톤 (반드시 150자 이상 작성, 3문장 이상)"
}
각 필드를 쓴 뒤 스스로 글자수를 세어보고, 지정된 최소 글자수에 못 미치면
문장을 추가해서 다시 늘리세요. 일곱 필드 모두 서로 다른 내용이어야 하며,
같은 문장을 반복해 분량을 채우지 마세요.
`.trim();

export function buildGuinjiInterpretPrompt(
  params: BuildGuinjiInterpretPromptParams,
): BuiltGuinjiPrompt {
  const {
    relationType,
    relationTypeLabel,
    relationTypeDesc,
    grade,
    chemistryScore,
    ruleTrace,
    freeNarrative,
    owner,
    member,
    qaFeedback = [],
  } = params;

  const systemPrompt = COMMON_RULES;
  const factDigest = buildFactDigest(ruleTrace);

  const feedbackSection =
    qaFeedback.length > 0
      ? [
          "",
          "[이전 시도 수정 필요 — 아래 문제를 반드시 고쳐서 다시 작성하세요]",
          ...qaFeedback.map((f) => `- ${f}`),
        ]
      : [];

  const userPrompt = [
    `[RELATION TYPE] ${relationTypeLabel}(${relationType}) — ${relationTypeDesc}`,
    `[케미 점수] ${chemistryScore}점 (${grade}등급)`,
    `[사람A(지도 소유자, "{me}")] 이름: ${owner.name}, 성별: ${genderLabel(owner.gender)}`,
    `[사람B(상대, "{n}")] 이름: ${member.name}, 성별: ${genderLabel(member.gender)}`,
    "",
    "[FACT — 이 관계 판정에 실제로 쓰인 근거, 재계산 금지]",
    JSON.stringify(factDigest),
    "",
    "[EXISTING SHORT NOTE — 사용자가 이미 무료로 본 한 줄 메모, 모순되지 않게 작성]",
    freeNarrative.reason,
    "",
    `위 FACT와 EXISTING SHORT NOTE를 참고해, "{me}"님과 "{n}"님의`,
    `10장 풀이 중 LLM이 담당하는 7개 챕터를 위에서 지시한 JSON 스키마에 맞춰 작성해주세요.`,
    `본문 안에서 두 사람을 가리킬 때는 실제 이름이 아니라 반드시 "{n}"/"{me}" 플레이스홀더 문자열을 그대로 쓰세요.`,
    ...feedbackSection,
  ].join("\n");

  return { systemPrompt, userPrompt };
}
