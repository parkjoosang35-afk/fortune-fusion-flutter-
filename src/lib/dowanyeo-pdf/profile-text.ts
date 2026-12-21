// [도완녀 PDF 파이프라인 — TodoWrite #9b 선행] profile-text.ts
// ====================================================================
// [이 파일의 역할] BuildReportJsonInput.profile의 두 "호출부 책임" 필드
// (birthText, name)를 실제 사용자 데이터로부터 조립한다. build-report-json.ts
// 자신의 주석(§1 BuildReportJsonInput.birthText)이 명시하듯 이 조립은
// "호출부의 책임"이므로, build-report-json.ts를 건드리지 않고 별도
// 파일로 둔다(호출부 = 새 PDF 생성 라우트, TodoWrite #9b).
//
// [발명 금지 — birth_text 포맷 결정 근거, 전부 기존 문서/코드 재확인]
//   1) report.schema.json(profile.birth_text 필드 자체의 공식 설명):
//      "예: 1970년 11월 26일(음력) 새벽 01시(자시)" — 이 필드의 "공식
//      스키마 정의"이므로 이 포맷을 기준으로 채택한다(다른 두 근거는
//      각각 "디자인 시안 표지 문구의 축약형"과 "렌더 테스트용 임시
//      픽스처"일 뿐 — schema.json 쪽이 이 필드의 1차 소스).
//   2) render.js(263~264행 실제 확인): `profile.birth_text`를 그대로
//      출력하는 불투명 문자열로만 다룬다(`const birthText = profile.birth_text
//      || '';`) — 템플릿 쪽이 내부 형식을 파싱/검증하지 않으므로, 포맷
//      결정은 전적으로 이 파일(admin_web 쪽) 재량이다.
//   3) saju-engine-client.ts의 주석(§시진 적용 규칙)이 명시: "UserProfile.
//      birthTime을 쓰는 모든 실사용자 입력 경로는 BirthdayPickerModal(12지신
//      정각 선택 UI)만 사용하며 저장값은 항상 '{rangeStart 2자리}:00'이다."
//      즉 정상 입력이라면 birthTime은 항상 12지신 중 하나의 rangeStart와
//      정확히 일치한다 — 이 사실을 이용해 시(hour)→지신 라벨을 "검색"할
//      뿐 새로 추정하지 않는다.
//   4) 지신 한글 라벨(자시/축시/…/해시)과 rangeStart 매핑은
//      flutter_app/lib/core/widgets/birthday_picker/birthday_picker_types.dart의
//      kBirthdayZhiTimes(12지신 정각 UI의 1차 소스 상수)를 그대로
//      TypeScript로 포팅한 것이다 — 새 분류를 만들지 않는다
//      (saju-engine-client.ts의 ZHI_RANGE_START_TO_HANJA는 한자만 있고
//      한글 라벨 배열이 TS 쪽에 없어, 이 파일에서 한글 라벨만 추가로
//      포팅한다).
//
// [하루 5단계(새벽/오전/오후/저녁/밤) 매핑] 12지신 각각의 rangeStart는
// 고정 상수이므로(1)~4) 참고), "그 rangeStart가 통상적으로 어느 시간대에
// 속하는가"는 매 고객마다 달라지는 사실이 아니라 12개 고정 슬롯 각각에
// 대한 1회성 라벨 배치일 뿐이다(고객별 사실을 지어내는 것이 아니다 —
// "23시는 통상 밤이다" 같은 일반 상식적 분류일 뿐). report.schema.json
// 예시가 "새벽"을 쓰므로 이 5단어 집합(새벽/오전/오후/저녁/밤)을 그대로
// 채택한다.

export interface BirthTextInput {
  year: number;
  month: number;
  day: number;
  /** true=음력, false=양력. UserProfile.isLunar와 동일 의미. */
  isLunar: boolean;
  /** "HH:mm" 또는 undefined(= 시간 모름). dowanyeo-report/start route.ts의
   * parseBirthTime()이 만드는 모양과 동일(birthTimeUnknown이면 비워 전달). */
  hour?: number;
  minute?: number;
  /** UserProfile.birthTimeUnknown 그대로. true면 hour/minute을 무시하고
   * 시간 부분 자체를 생략한다(README §4 "시간 미상" — pillars.hour=null과
   * 중복 표현하지 않기 위해 birth_text에는 아예 시간을 적지 않는다). */
  timeUnknown: boolean;
}

/** kBirthdayZhiTimes(birthday_picker_types.dart) 포팅 — rangeStart(hour) →
 * 한글 라벨. 자시만 23시 고정이고 나머지는 2시간 간격 정각이다(원본과
 * 완전히 동일한 값·순서). */
const ZHI_LABEL_BY_RANGE_START: Record<number, string> = {
  23: "자시",
  1: "축시",
  3: "인시",
  5: "묘시",
  7: "진시",
  9: "사시",
  11: "오시",
  13: "미시",
  15: "신시",
  17: "유시",
  19: "술시",
  21: "해시",
};

/** 12지신 각 rangeStart(고정 상수, 고객마다 달라지지 않음)에 통상적으로
 * 대응하는 하루 5단계 표현. report.schema.json 예시가 쓰는 5단어
 * 집합(새벽/오전/오후/저녁/밤) 그대로 사용한다. */
const DAYPART_BY_RANGE_START: Record<number, string> = {
  23: "밤", // 자시 23:00~01:00
  1: "새벽", // 축시 01:00~03:00
  3: "새벽", // 인시 03:00~05:00
  5: "새벽", // 묘시 05:00~07:00
  7: "오전", // 진시 07:00~09:00
  9: "오전", // 사시 09:00~11:00
  11: "오전", // 오시 11:00~13:00(정오 직전 쪽 기준)
  13: "오후", // 미시 13:00~15:00
  15: "오후", // 신시 15:00~17:00
  17: "오후", // 유시 17:00~19:00
  19: "저녁", // 술시 19:00~21:00
  21: "저녁", // 해시 21:00~23:00
};

/** AM/PM 12시간제 fallback 포맷(레거시/분단위 정밀 데이터 등 12지신
 * 정각이 아닌 입력에 한해서만 쓰인다 — 정상 사용자 입력은 전부 위
 * ZHI_LABEL_BY_RANGE_START 경로를 탄다). */
function formatAmPmFallback(hour: number, minute: number): string {
  const period = hour < 12 ? "오전" : "오후";
  const hour12 = hour % 12 === 0 ? 12 : hour % 12;
  return minute > 0 ? `${period} ${hour12}시 ${minute}분` : `${period} ${hour12}시`;
}

/** profile.birth_text 조립 — report.schema.json의 필드 설명 포맷
 * ("{년}년 {월}월 {일}일({양력|음력}) {하루 5단계} {HH}시(지신명)")을
 * 그대로 따른다. */
export function formatBirthTextKo(input: BirthTextInput): string {
  const calendar = input.isLunar ? "음력" : "양력";
  const datePart = `${input.year}년 ${input.month}월 ${input.day}일(${calendar})`;

  if (input.timeUnknown || input.hour === undefined) {
    return datePart;
  }

  const hour = input.hour;
  const minute = input.minute ?? 0;
  const zhiLabel = ZHI_LABEL_BY_RANGE_START[hour];
  if (zhiLabel && minute === 0) {
    const daypart = DAYPART_BY_RANGE_START[hour] ?? "";
    const hourStr = String(hour).padStart(2, "0");
    return `${datePart} ${daypart} ${hourStr}시(${zhiLabel})`.replace(/\s+/g, " ").trim();
  }

  // 12지신 정각이 아닌 입력(레거시 분단위 데이터 등) — AM/PM 포맷으로 폴백.
  return `${datePart} ${formatAmPmFallback(hour, minute)}`;
}

/**
 * profile.name 해석 — 두 기존 관례 중 "소프트 폴백"을 채택한다.
 * [근거] shrine/order/route.ts는 profile.realName을 하드 요구(409
 * PROFILE_INCOMPLETE)하지만, 이는 "신당 부적" 전용 정책이다.
 * dowanyeo-report/start/route.ts는 실명을 전혀 요구한 적이 없으므로
 * (birthDate/gender만 검사), 지금 와서 PDF 생성 단계에서 실명을
 * 하드 요구하면 이미 생성된 Job(실명 미입력 사용자분)이 PDF만 영구히
 * 받을 수 없게 되는 회귀가 생긴다. render.js 자신의 기본값도
 * `const name = profile.name || '고객';`이므로, 그 관례와 동일하게
 * "실명 → 닉네임 → '고객'" 순으로 폴백한다(premium_saju_share_screen.dart의
 * _resolveName()과도 사실상 동일한 우선순위 — 거기선 마지막 폴백이
 * '회원'이지만, 이 파일은 render.js 자체의 기본 문구인 '고객'을 그대로
 * 따른다 — 같은 PDF 안에서 다른 폴백 단어가 섞이지 않도록).
 */
export function resolveProfileName(realName: string | null | undefined, nickname: string | null | undefined): string {
  const trimmedReal = realName?.trim();
  if (trimmedReal) return trimmedReal;
  const trimmedNick = nickname?.trim();
  if (trimmedNick) return trimmedNick;
  return "고객";
}
