/// 9개 카테고리 표시 순서(design_handoff_doawannyeo_app/prototype/app.jsx의
/// `ORDER` 배열과 동일 — 수능이 맨 앞) —
/// admin_web DB의 `sortOrder`는 카테고리 "안" 항목 순서만 보장하고 카테고리
/// "탭" 순서는 보장하지 않으므로, 화면의 필터 칩 순서는 이 상수를 기준으로 한다.
const List<String> kShrineCategoryOrder = [
  'suneung',
  'exam',
  'wealth',
  'biz',
  'love',
  'harmony',
  'health',
  'ward',
  'wish',
];
