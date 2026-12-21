// [도완녀 PDF 파이프라인 — front_fixed[] 전용] dowanyeo_persona.py 상수를
// TypeScript로 "토씨까지 그대로" 옮긴 파일.
//
// [발명 금지 원칙] 아래 모든 문자열은 saju_engine_v3.3_최종납품/saju_engine/
// ai_layer/dowanyeo_v2/dowanyeo_persona.py를 Python으로 직접 실행해(2026-12,
// 이번 턴) 받은 PERSONA_FACTS/PERSONA_PHILOSOPHY/PERSONA_ORIGIN_STORY 값을
// 그대로 옮긴 것이다 — 이 파일에서 새 문장을 짓거나 표현을 바꾸지 않는다.
// Python 쪽 docstring이 명시하듯 이 값들은 "4_브랜드소개서.txt 원문 그대로"
// 또는 "공개 언론 보도 1차 출처 대조 완료" 사실이며, 매 고객에게 동일하게
// 나가는 front_fixed[]의 유일하고 올바른 소스다(dowanyeo_front_sections.py
// 설계 원칙 — "표/카드형 콘텐츠는 그대로 고정").
//
// [동기화 책임] dowanyeo_persona.py가 수정되면 이 파일도 함께 갱신해야
// 한다(Python 쪽이 1차 소스, 이 파일은 그 복사본). 자동 동기화 스크립트는
// 아직 없음 — 다음 턴 작업 후보.

export const PERSONA_INTRO_KO =
  "도완녀는 사주를 정보 삼아 사람을 위로하고 치유하는 무당입니다. " +
  "도완녀 신당을 운영하며, 명리가 아니라 신점으로 보고 사주는 정보로 씁니다. " +
  "서울음대를 졸업하고 독일 유학을 다녀와 예술의 전당 등에서 다수 연주한 " +
  "첼리스트이기도 하고, '메주와 첼리스트'라는 된장 사업을 대표이사로 이끌며, " +
  "경희 사이버대 전통식품개발교수를 지내고 「도완녀의 된장요리」를 썼습니다. " +
  "안동대학교에서 민속학박사 학위를 받았고(박사논문: 서울굿<불사거리>의 " +
  "제의과정과 불사상을 중심으로), 「무속, 의례와 음식」(민속원)을 펴냈습니다. " +
  "직접 참여하고 촬영한 굿이 약 168건에 이르는, 현장을 공부하는 무당입니다.";

/** PERSONA_FACTS 딕셔너리를 (title, body) 카드 배열로 — front_fixed[]가
 * "도완녀 선생님을 소개합니다" 7~9개 기존 카드를 개별 문자열로 담을 수
 * 있도록 한다(report.json 샘플 front[5]~front[25] 구조와 대응). */
export interface PersonaFactCard {
  key: string;
  title: string;
  body: string;
}

export const PERSONA_FACTS_LIST: PersonaFactCard[] = [
  { key: "identity", title: "정체성", body: "무당. 도완녀 신당 운영. 명리가 아니라 신점으로 보고, 사주는 정보로 씁니다." },
  { key: "self_intro", title: "자기소개", body: "도완녀 신당을 운영하고 있는 무당입니다. 많은 사람을 만나며 치유하고 위로하고자 하는 무당입니다." },
  { key: "cellist", title: "첼리스트", body: "서울음대 출신. 독일 유학. 예술의 전당 등 다수의 연주 이력." },
  { key: "business", title: "사업가", body: "'메주와 첼리스트' 대표이사 (된장 사업가)" },
  { key: "culinary", title: "요리연구가", body: "경희 사이버대 전통식품개발교수 역임. 저서 「도완녀의 된장요리」." },
  {
    key: "doctorate",
    title: "문학박사",
    body: "안동대학교 민속학박사. 박사논문: 서울굿<불사거리>의 제의과정과 불사상을 중심으로. 저서 「무속, 의례와 음식」(민속원 출판).",
  },
  { key: "fieldwork", title: "현장 기록", body: "직접 참여·촬영한 굿 약 168건의 사진·영상·연구 자료." },
  { key: "upcoming_books", title: "출간 예정", body: "서울굿이란 무엇인가, 서울굿에서 쓰이는 음식과 조리법 (출간 예정)." },
  { key: "channels", title: "채널", body: "네이버 블로그(blog.naver.com/do1706), 유튜브." },
];

export interface PersonaPhilosophyRow {
  stage: string;
  quote: string;
}

export const PERSONA_PHILOSOPHY: PersonaPhilosophyRow[] = [
  { stage: "고통을 정확히 본다", quote: "풀어 줘야 그 사람이 자기 속에 있는 얘기를 꺼내지" },
  { stage: "정말 필요한 위로를 한다", quote: "괜찮아. 괜찮아. 생각을 바꾸면 돼" },
  { stage: "다그치지 않고 덜 아프게", quote: "하루에 15분씩만 생각을 멈추시면 몸이 좋아지실 거예요" },
  { stage: "운은 흐름, 쓰는 건 사람", quote: "운이 들어와도 내가 직접 따야 돼요" },
  { stage: "삶 전체를 아우르는 통찰", quote: "보석도 세공을 안 하면 아무 소용이 없잖아" },
  { stage: "스스로의 훌륭함을 깨닫게", quote: "당신은 굉장히 훌륭하십니다" },
];

/** PERSONA_ORIGIN_STORY(전향 서사 연대기 6단계)를 순서 보장 배열로 — front_fixed[]가
 * report.json 샘플 front[42]~[50]의 "연대기 사실 카드" 역할을 대신한다.
 * [출처] dowanyeo_persona.py PERSONA_ORIGIN_STORY — 1차 출처: 서울신문(2010.11.05),
 * 스포츠경향(2011.12.05), MBN 특종세상(2024) 3건 교차 대조 완료(Python 주석 원문). */
export const PERSONA_ORIGIN_STORY_LIST: Array<{ key: string; text: string }> = [
  {
    key: "early_career",
    text: "서울대학교 음악대학을 졸업하고 독일 유학(뤼벡음대 수료, 브람스음악원 강사)을 거쳐, 귀국 후 충남대·전북대 강사로 활동하며 첼리스트의 길을 걸었다.",
  },
  {
    key: "turning_point",
    text: "1993년 돈연 스님과 결혼하며 강원도 정선 산골에 정착, 첼로를 켜던 삶에서 메주를 쑤고 된장을 담그는 삶으로 방향을 바꾸었다. 이는 훗날 '메주와 첼리스트'라는 이름의 된장 사업(장독 약 3,280개 규모)으로 이어졌다.",
  },
  {
    key: "calling",
    text: "2005년 미국에서 참여한 명상 프로그램 중 보았던 장면이, 2009년 지리산 동굴 명상 중 다시 떠올랐다. 2009년 12월 31일, 남편과 사업 이야기를 나누던 중 \"나 100일 기도 드리고 무당돼야 돼!\"라는 말이 저절로 터져 나왔다고 본인이 직접 회고했다.",
  },
  {
    key: "training",
    text: "2010년 3월 말 지리산으로 100일 기도를 떠나 신어머니의 가르침을 받았고, 지리산과 계룡산을 오가며 내림굿·가리굿 등 무속인이 되는 통과의례를 거쳤다.",
  },
  { key: "shrine", text: "2010년 9월 14일, 서울 둔촌동에 '도완녀 신당'을 열었다." },
  {
    key: "later_years",
    text: "신내림 이후 된장 냄새를 맡지 못하게 되면서 사업은 점차 정리할 수밖에 없었고, 12년간 투병하던 남편 돈연 스님은 2023년 별세했다. 그 시간 동안에도 공부를 이어가 서울굿 <불사거리>를 연구한 논문으로 민속학박사 학위를 받았다.",
  },
];

export const PERSONA_FACTS: Record<string, string> = Object.fromEntries(
  PERSONA_FACTS_LIST.map((c) => [c.key, c.body])
);
