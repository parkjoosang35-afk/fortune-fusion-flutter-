// ============================================================
// 귀인지도 · 도완녀 해석 리포트 — 원소별 고정 사전 (README §5-1)
// ============================================================
// [발명 금지 원칙 준수] 이 사전은 "고객 데이터"가 아니라 README.md §5-1에
// 명시된 "원소별 고정 사전"(목화토금수 → 색/방향/숫자/음식/일간상징)을
// 코드로 옮긴 것이다. 문서에 적힌 표를 그대로 옮겼을 뿐, 새로운 값을
// 만들지 않았다. 고객마다 바뀌는 것은 "어떤 원소를 선택하는지"
// (yongsin.element / daymaster.stem_ko)뿐이고, 선택된 원소에 대한
// 설명 문구 자체는 만세력에서 공통으로 쓰는 고정 지식이다.
(function () {
  // 오행 색상 (infographics.js의 EL 상수와 동일 — 일원화)
  const EL_COLOR = { 목: '#4E8B6F', 화: '#C2553F', 토: '#B38B3E', 금: '#8E8A80', 수: '#3D5F8F' };

  // README §5-1 표 그대로.
  const ELEMENT_DICT = {
    목: { color: '초록 · 청록', colorSwatches: ['#4E8B6F', '#2F6B52'], direction: '동', directionShort: '동', numbers: '3 · 8', food: '신맛, 푸른 채소' },
    화: { color: '빨강 · 주황', colorSwatches: ['#C2553F', '#E08A3C'], direction: '남 · 남동', directionShort: '남', numbers: '2 · 7', food: '쓴맛, 토마토 · 붉은 과일' },
    토: { color: '노랑 · 황토', colorSwatches: ['#D4AF37', '#B38B3E'], direction: '중앙', directionShort: '중앙', numbers: '5 · 10', food: '단맛, 곡물' },
    금: { color: '흰색 · 금색', colorSwatches: ['#D9D4C6', '#D4AF37'], direction: '서', directionShort: '서', numbers: '4 · 9', food: '매운맛, 흰 음식' },
    수: { color: '검정 · 남색', colorSwatches: ['#202634', '#3D5F8F'], direction: '북', directionShort: '북', numbers: '1 · 6', food: '짠맛, 해조류' },
  };

  // 일간(천간) 10종 → 원소 + 상징(README §5-1: "일간 상징 그림은 10종
  // 필요 / 우뚝 선 산(무토)만 그려져 있음" — 나머지 9종을 이 파일의
  // daymasterSvg()에서 같은 스타일(남색 실루엣 + 금색 바닥선 + 노란 점)로
  // 추가한다). 표의 "큰 나무 / 풀꽃"처럼 음양 두 상징 중 첫 번째를
  // 기본으로 쓴다(양간=첫 상징, 음간=두 번째 상징).
  const STEM_TO_ELEMENT = {
    갑: '목', 을: '목',
    병: '화', 정: '화',
    무: '토', 기: '토',
    경: '금', 신: '금',
    임: '수', 계: '수',
  };
  const STEM_IMAGE = {
    갑: '큰 나무', 을: '풀꽃',
    병: '태양', 정: '촛불',
    무: '우뚝 선 산', 기: '들판',
    경: '바위', 신: '보석',
    임: '큰 바다', 계: '이슬비',
  };

  function elementOf(stemKo) {
    return STEM_TO_ELEMENT[stemKo] || null;
  }
  function imageOf(stemKo) {
    return STEM_IMAGE[stemKo] || null;
  }

  window.ELEMENT_DICT = ELEMENT_DICT;
  window.EL_COLOR = EL_COLOR;
  window.STEM_TO_ELEMENT = STEM_TO_ELEMENT;
  window.STEM_IMAGE = STEM_IMAGE;
  window.elementOf = elementOf;
  window.imageOf = imageOf;
})();
