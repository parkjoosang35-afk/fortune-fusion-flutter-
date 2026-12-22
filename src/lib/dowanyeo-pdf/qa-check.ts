// [도완녀 PDF 파이프라인 — TodoWrite #8] qa-check.ts
// ====================================================================
// [이 파일의 역할] render-pdf.ts(RenderPdfResult)가 수집한 "렌더링 직후
// 실측값"과 build-report-json.ts(ReportJson)가 조립한 "엔진 원본 데이터"를
// 대조해, 핸드오프 문서(design_handoff_dowannyeo_pdf/extracted/README.md)
// §2 절대 규칙·§4 자동 배치 규칙 8번·§7 QA 체크리스트가 명시한 합격
// 기준을 자동 판정한다. 이 파일은 PDF를 다시 렌더하지 않는다 — 순수
// 판정(검사)만 수행하는 게이트키퍼다.
//
// [발명 금지] 아래 각 검사 기준은 전부 README.md 원문에서 그대로 가져온
// 것이며 임의로 추가/완화하지 않았다(해당 절 번호를 각 검사 옆에 주석으로
// 남긴다). "인포그래픽 숫자가 엔진값과 일치"(§7) 검사는 README가 "자동
// 대조 스크립트"로 명시한 요구사항을 실제로 구현한 것 — 엔진이 실제로
// 계산한 연도/나이 숫자들이 렌더된 본문에 1:1로 나타나는지 텍스트
// 포함 여부로 대조한다(값이 비어 있으면 "없으면 숨김" 규칙에 따라 검사
// 대상에서 제외할 뿐, 통과로 조작하지 않는다).
//
// [불합격 시 동작 — README §6 step5 "실패 시 발급하지 않습니다"] 이 함수가
// passed:false를 반환하면 호출부(TodoWrite #9의 PDF 생성 API)는 반드시
// PDF를 고객에게 발급하지 않고 재시도/알림 경로로 보내야 한다. 이 파일
// 자체는 재시도를 수행하지 않는다(책임 분리).

import type { ReportJson } from "./build-report-json";
import type { RenderPdfResult } from "./render-pdf";

export interface QaCheckResult {
  passed: boolean;
  /** 불합격 사유 — 1개 이상이면 반드시 passed=false. README 절 번호를
   * 각 메시지 앞에 괄호로 표기해 어떤 규칙 위반인지 추적 가능하게 한다. */
  fails: string[];
  /** 불합격까지는 아니지만 눈으로 재확인이 필요한 사항(폰트 상태 등). */
  warnings: string[];
  /** 진단 수치 요약 — 로그/모니터링 대시보드에서 그대로 노출 가능. */
  stats: {
    numPages: number;
    overflowPages: number;
    emptyPages: number;
    hanjaCount: number;
    aiMentionCount: number;
    consoleErrorCount: number;
    failedResponseCount: number;
    chapterCount: number;
    tocPageNumberCount: number;
  };
}

const HANJA_RE = /[\u4E00-\u9FFF]/g;
const AI_WORD_RE = /\bAI\b/g;

// [2026-12 사용자 실측 신고 — rule_fallback 원문 유출] job2 PDF 21~23페이지
// 실측에서 "[인생의 계절] 계산 결과를 안내드립니다(해석 준비 중)." 및
// "luck: {'start_age': 34, ...} gan_god: 편인 근거: ..." 같은 Python
// dict-repr 원문이 고객용 PDF 본문에 그대로 노출된 것을 확인했다(원인:
// dowanyeo_service.py::_fallback_section_text() — LLM 생성이 끝내
// 실패했을 때 계산값을 사람이 읽는 문장이 아니라 그대로 나열한 "안내용
// 임시 텍스트"를 반환하는데, buildChapters()가 source 필드를 전혀 보지
// 않고 이 텍스트를 일반 LLM 산문과 동일하게 그대로 렌더링했기 때문).
// 두 겹으로 막는다: (1) source==='rule_fallback' 필드 직접 확인(1차
// 방어선 — build-report-json.ts가 가공 없이 그대로 전달), (2) 혹시
// source가 비어 있는 경우를 대비해 _fallback_section_text()가 실제로
// 만드는 두 가지 고정 문구 패턴을 본문에서 직접 탐지(2차 방어선 —
// dowanyeo_service.py 원문 그대로 가져온 패턴, 추정 아님).
const RULE_FALLBACK_TEXT_RE = /계산 결과를 안내드립니다\(해석 준비 중\)|안내 문구를 준비 중입니다|\{'[a-z_]+':\s*[^}]*'[a-z_]+':/;

/** 챕터2(README §5-02 "10년 문턱 고리")가 실제로 화면에 올리는
 * daeun[] 부분집합을 계산한다 — infographics.js의 buildCh2()와
 * render.js VAR 선택 로직을 그대로 포팅한 것(발명 금지: 직접 읽고
 * 그대로 옮김, 추정 없음).
 *
 * 왜 전체가 아니라 부분집합인가: buildCh2()는 "현재 대운 인덱스 기준
 * 앞 4개 + 현재 + 뒤 2개"만 자른다(주석 원문: "데이터가 그보다 적으면
 * 있는 만큼만 쓴다(새 연도를 지어내지 않음)"). 즉 전체 daeun[]이 8개
 * 라도 대운 7개 구간만 그려지는 것이 README §2 규칙1("엔진이 계산하지
 * 않은 숫자·시기는 인포그래픽에 넣지 않습니다")을 지키기 위한 *의도된*
 * 설계이며, 윈도우 밖의 start_year(예: 맨 마지막 1~2개)는 챕터2
 * 어디에도 등장하지 않는 것이 정상이다. (챕터8/buildCh8은 같은 daeun
 * 8개 전체를 쓰지만 라벨이 start_age이지 start_year가 아니므로 역시
 * start_year 증거가 되지 않는다 — infographics.js 직접 읽기로 확인.)
 */
function windowedDaeunStartYears(report: ReportJson): number[] {
  const daeun = report.daeun ?? [];
  if (!daeun.length) return [];
  const cur = report.daeun_current;
  let curIdx = cur
    ? daeun.findIndex((d) => d.ganji_ko === cur.ganji_ko && d.start_year === cur.start_year)
    : -1;
  if (curIdx < 0) curIdx = daeun.findIndex((d) => !!d.theme);
  if (curIdx < 0) curIdx = 0;
  const from = Math.max(0, curIdx - 4);
  const to = Math.min(daeun.length - 1, curIdx + 2);
  return daeun.slice(from, to + 1).map((d) => d.start_year);
}

/** README §5 표의 "인포그래픽 ↔ 엔진 데이터" 중 "연도/나이"류 숫자 배열만
 * 모은다(문자열 해석 텍스트는 LLM 산문이라 숫자만으로 1:1 대조가
 * 불가능하므로 제외 — §7 "인포그래픽의 모든 숫자·연도"에 해당하는
 * 구조화 필드만 대상으로 한다). 값이 비어있는 필드는 README §2 규칙1
 * "없으면 숨김"에 따라 렌더에도 나타나지 않는 것이 정상이므로 검사
 * 대상에서 자동 제외된다(빈 배열이면 애초에 숫자를 만들지 않는다).
 *
 * daeun[].start_year는 전체가 아니라 챕터2가 실제로 그리는 "현재±4/+2"
 * 윈도우만 대상으로 한다(windowedDaeunStartYears 주석 참고 — 전체를
 * 검사 대상으로 삼으면 설계상 정상인 리포트도 거짓 불합격 처리된다).
 */
function collectEngineYearsAndAges(report: ReportJson): Map<string, number[]> {
  const out = new Map<string, number[]>();
  const add = (label: string, values: Array<number | null | undefined>) => {
    const nums = values.filter((v): v is number => typeof v === "number");
    if (nums.length) out.set(label, nums);
  };

  add("daeun[](챕터2 윈도우).start_year", windowedDaeunStartYears(report));
  add(
    "daeun[].start_age",
    (report.daeun ?? []).map((d) => d.start_age)
  );
  if (report.daeun_current) {
    add("daeun_current.start_year/end_year", [
      report.daeun_current.start_year,
      report.daeun_current.end_year,
    ]);
  }
  add("wealth.realestate_years", report.wealth?.realestate_years ?? []);
  add("career.move_years", report.career?.move_years ?? []);
  add("love.highlight_years", report.love?.highlight_years ?? []);

  return out;
}

/**
 * 렌더된 PDF 텍스트(render-pdf.ts의 bodyText)에 엔진 원본의 연도/나이
 * 숫자가 실제로 나타나는지 대조한다. render.js의 DECO()는 숫자를
 * <span class="nb">로 감싸 강조할 뿐 텍스트 자체는 바꾸지 않으므로
 * innerText 단순 포함 검사로 충분하다(DOM 서식 변형이 텍스트 내용을
 * 바꾸지 않음은 render.js 직접 읽기로 확인 — DECO는 정규식으로 찾은
 * 숫자 토큰을 그대로 <span>으로 감쌀 뿐 숫자 자체를 변형하지 않는다).
 */
function checkInfographicNumbersMatch(report: ReportJson, bodyText: string): string[] {
  const fails: string[] = [];
  const engineNumbers = collectEngineYearsAndAges(report);
  for (const [label, nums] of engineNumbers) {
    for (const n of nums) {
      if (!bodyText.includes(String(n))) {
        fails.push(
          `[§7 인포그래픽-엔진 숫자 불일치] ${label}의 값 ${n}이(가) 렌더된 본문 텍스트에서 발견되지 않음`
        );
      }
    }
  }
  return fails;
}

/** README §3 "9개 챕터는 모두 새 페이지에서 시작" + §7 "목차 쪽 번호와
 * 일치" — render.js가 만드는 #toc의 <span class="pp">P.NN</span> 패턴
 * 개수가 챕터 수와 같고, 쪽 번호가 엄격히 증가하는지 검사한다. */
function checkTocPageNumbers(report: ReportJson, tocHtml: string): { fails: string[]; pageNumbers: number[] } {
  const fails: string[] = [];
  const matches = [...tocHtml.matchAll(/P\.(\d+)/g)].map((m) => Number(m[1]));
  const expectedCount = report.chapters.length;
  if (matches.length !== expectedCount) {
    fails.push(
      `[§3/§7 목차-챕터 수 불일치] 목차 쪽번호 ${matches.length}개 vs chapters[] ${expectedCount}개`
    );
  }
  for (let i = 1; i < matches.length; i++) {
    if (matches[i] <= matches[i - 1]) {
      fails.push(
        `[§3/§7 목차 쪽번호 비증가] ${i}번째 항목(P.${matches[i]})이 이전 항목(P.${matches[i - 1]}) 이하 — 챕터가 새 페이지에서 시작하지 않았을 가능성`
      );
      break;
    }
  }
  return { fails, pageNumbers: matches };
}

/**
 * ReportJson + RenderPdfResult를 대조해 README §2/§4/§7의 자동 판정
 * 가능한 합격 기준을 전부 검사한다.
 */
export function runQaCheck(report: ReportJson, render: RenderPdfResult): QaCheckResult {
  const fails: string[] = [];
  const warnings: string[] = [];

  // README §2 규칙2 "한자 0자" + §6 step5 "한자 0" — 렌더된 본문 텍스트
  // 기준(ReportJson 자체의 한자 여부는 build-report-json.ts가 이미
  // extractKoreanStrengthLabel()/stripHanja()로 제거했지만, 템플릿이
  // 자체적으로 한자를 추가 생성하지 않는지는 렌더 결과로만 확인 가능).
  const hanjaMatches = render.bodyText.match(HANJA_RE) ?? [];
  if (hanjaMatches.length > 0) {
    fails.push(`[§2 규칙2/§6/§7] 렌더된 PDF 본문에 한자 ${hanjaMatches.length}자 발견`);
  }

  // README §2 규칙5 "'AI'를 쓰지 않습니다"
  const aiMatches = render.bodyText.match(AI_WORD_RE) ?? [];
  if (aiMatches.length > 0) {
    fails.push(`[§2 규칙5/§7] 렌더된 PDF 본문에 'AI' 단어 ${aiMatches.length}회 발견`);
  }

  // [2026-12 사용자 실측 신고 — rule_fallback 원문 유출 차단] 어떤 챕터든
  // source==='rule_fallback'이면 해당 섹션 전체가 LLM 생성이 끝내
  // 실패해 "계산값을 그대로 나열한 임시 텍스트"로 채워진 상태다 —
  // 고객에게 발급할 완성품이 아니므로 QA 불합격 처리한다(README §6
  // step5 "실패 시 발급하지 않습니다"와 동일한 원칙을 rule_fallback
  // 케이스에도 적용). 1차 방어선(source 필드) + 2차 방어선(본문 패턴,
  // source가 비어 있던 과거 데이터 대비)을 모두 확인한다.
  const fallbackChapters = report.chapters.filter((c) => c.source === "rule_fallback");
  if (fallbackChapters.length > 0) {
    fails.push(
      `[미완성본문] LLM 생성 실패로 계산값이 그대로 노출되는 섹션 ${fallbackChapters.length}개 ` +
        `발견(rule_fallback): ${fallbackChapters.map((c) => c.title).join(", ")}`
    );
  }
  const rawFallbackHits = report.chapters.filter(
    (c) =>
      c.source !== "rule_fallback" &&
      c.blocks.some((b) => typeof b.text === "string" && RULE_FALLBACK_TEXT_RE.test(b.text))
  );
  if (rawFallbackHits.length > 0) {
    fails.push(
      `[미완성본문] source 표시 없이 계산값 원문 패턴이 발견된 섹션 ${rawFallbackHits.length}개: ` +
        `${rawFallbackHits.map((c) => c.title).join(", ")}`
    );
  }

  // README §4 규칙8 "넘치는 페이지 0" / §7
  if (render.overflowPages > 0) {
    fails.push(`[§4 규칙8/§7] 넘치는(overflow) 페이지 ${render.overflowPages}개 발견`);
  }

  // README §4 규칙8 "빈 페이지 0" / §7
  if (render.emptyPages > 0) {
    fails.push(`[§4 규칙8/§7] 빈 페이지 ${render.emptyPages}개 발견`);
  }

  // 렌더 자체의 무결성 — 콘솔 에러/리소스 404는 README가 명시하지
  // 않지만 "발급 전 검사"(§6 step5)의 당연한 전제(스크립트 실행 실패
  // 또는 폰트/이미지 누락은 레이아웃 깨짐으로 직결)이므로 포함한다.
  if (render.consoleErrors.length > 0) {
    fails.push(
      `[렌더 무결성] 브라우저 콘솔 에러 ${render.consoleErrors.length}건: ${render.consoleErrors.slice(0, 3).join(" / ")}`
    );
  }
  if (render.failedResponses.length > 0) {
    fails.push(
      `[렌더 무결성] 리소스 로드 실패(4xx+) ${render.failedResponses.length}건: ${render.failedResponses
        .slice(0, 3)
        .map((f) => `${f.status} ${f.url}`)
        .join(" / ")}`
    );
  }

  // README §2 규칙2의 전제(fonts.css 로컬 @font-face, CDN 금지)가 실제로
  // 적용됐는지 — 선언된 폰트가 "loaded" 상태가 아니면 레이아웃/자간이
  // 디자인 토큰(§8)과 달라질 수 있다.
  const notLoadedFonts = render.fontsLoaded.filter((f) => f.status !== "loaded");
  if (notLoadedFonts.length > 0) {
    warnings.push(
      `[§8 폰트] ${notLoadedFonts.length}개 폰트가 loaded 상태가 아님: ${notLoadedFonts
        .map((f) => `${f.family}/${f.weight}:${f.status}`)
        .join(", ")}`
    );
  }

  // README §3 "챕터 9개는 모두 새 페이지에서 시작" + §7 "목차 쪽 번호와 일치"
  const toc = checkTocPageNumbers(report, render.tocHtml);
  fails.push(...toc.fails);

  // README §7 "인포그래픽의 모든 숫자·연도가 엔진 JSON과 1:1 일치(자동 대조 스크립트)"
  fails.push(...checkInfographicNumbersMatch(report, render.bodyText));

  // 최소한의 생성 자체 무결성(페이지가 0이면 렌더가 사실상 실패한 것).
  if (render.numPages === 0) {
    fails.push("[렌더 무결성] 생성된 페이지 수가 0 — render.js가 아예 실행되지 않았을 가능성");
  }

  return {
    passed: fails.length === 0,
    fails,
    warnings,
    stats: {
      numPages: render.numPages,
      overflowPages: render.overflowPages,
      emptyPages: render.emptyPages,
      hanjaCount: hanjaMatches.length,
      aiMentionCount: aiMatches.length,
      consoleErrorCount: render.consoleErrors.length,
      failedResponseCount: render.failedResponses.length,
      chapterCount: report.chapters.length,
      tocPageNumberCount: toc.pageNumbers.length,
    },
  };
}
