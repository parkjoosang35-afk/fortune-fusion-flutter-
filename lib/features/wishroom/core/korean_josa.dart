// [QA 14건 — #5] 아침카드 "밤사이 {수호자 이름}이(가)\n촛불을 지켰어요" 문장이
// 수호자 이름(받침 유무)과 무관하게 항상 "이(가)"를 그대로 출력하고 있었다
// (app3/guide3.jsx MorningCard3 원본도 `{c.name}이(가)`로 두 형태를 모두
// 보여주는 placeholder 표기였을 뿐, 실제 서비스 문장에서는 올바른 조사
// 하나만 골라 붙여야 자연스럽다 — 하린→하린이, 준→준이 처럼 받침이 있으면
// "이가", 월하→월하가 처럼 받침이 없으면 "가"). 유니코드 한글 완성형
// 코드포인트(가=0xAC00 ~ 힣=0xD7A3) 공식을 그대로 써서 마지막 글자의
// 종성(받침) 유무를 판정한다 — 발명 없이 수학적으로 결정되는 값이라 조사
// 표만 두면 어떤 이름이 와도 정확하다.
//
// 유니코드 한글 완성형 인코딩: code = 0xAC00 + (초성*21 + 중성)*28 + 종성.
// 종성이 없으면(받침 없음) code % 28 == 0.
library;

/// 한글 문자열 끝 글자의 받침(종성) 유무를 반환한다.
/// 완성형 한글 범위(가~힣) 밖의 문자(영문/숫자/기호 등)로 끝나면 null —
/// 호출부는 null일 때 조사 없이 원문을 그대로 쓰거나 기본값으로 처리한다.
bool? hasFinalConsonant(String text) {
  if (text.isEmpty) return null;
  final code = text.codeUnitAt(text.length - 1);
  if (code < 0xAC00 || code > 0xD7A3) return null;
  return (code - 0xAC00) % 28 != 0;
}

/// 이/가 조사 — 받침 있으면 "이", 없으면 "가". 판정 불가(한글 아님)면 "가"로 폴백.
String josaIGa(String text) => (hasFinalConsonant(text) ?? false) ? '이' : '가';

/// 은/는 조사 — 받침 있으면 "은", 없으면 "는". 판정 불가(한글 아님)면 "는"으로 폴백.
String josaEunNeun(String text) =>
    (hasFinalConsonant(text) ?? false) ? '은' : '는';

/// 을/를 조사 — 받침 있으면 "을", 없으면 "를". 판정 불가(한글 아님)면 "를"로 폴백.
String josaEulReul(String text) =>
    (hasFinalConsonant(text) ?? false) ? '을' : '를';

/// 과/와 조사 — 받침 있으면 "과", 없으면 "와". 판정 불가(한글 아님)면 "와"로 폴백.
String josaGwaWa(String text) => (hasFinalConsonant(text) ?? false) ? '과' : '와';

/// `name`에 이/가 조사를 자연스럽게 붙인 문자열을 반환한다 (예: "하린" → "하린이", "월하" → "월하가").
String withJosaIGa(String name) => '$name${josaIGa(name)}';

/// `name`에 은/는 조사를 자연스럽게 붙인 문자열을 반환한다.
String withJosaEunNeun(String name) => '$name${josaEunNeun(name)}';

/// `name`에 을/를 조사를 자연스럽게 붙인 문자열을 반환한다.
String withJosaEulReul(String name) => '$name${josaEulReul(name)}';

/// `name`에 과/와 조사를 자연스럽게 붙인 문자열을 반환한다.
String withJosaGwaWa(String name) => '$name${josaGwaWa(name)}';
