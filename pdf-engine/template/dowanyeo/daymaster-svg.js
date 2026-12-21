// ============================================================
// 귀인지도 · 도완녀 해석 리포트 — 일간(日干) 10종 상징 SVG
// ============================================================
// [배경 — README §5-1] "일간 상징 그림(SVG)은 10종(갑~계) 필요합니다.
// 현재는 '우뚝 선 산'(무토)만 그려져 있으니 나머지 9종을 같은
// 스타일(남색 실루엣 + 금색 바닥선 + 노란 점)로 추가해야 합니다."
// 원본 infographics.js의 mountainSvg()(무토)를 그대로 유지하고,
// 동일한 구성 요소(180×120 캔버스, NAVY 실루엣 fill, GOLD 바닥선
// stroke, 노란 점 장식)로 나머지 9종을 추가했다 — 원본이 쓰지 않은
// 새 색상 팔레트나 스타일을 발명하지 않았다.
(function () {
  const NAVY = '#0B1326', GOLD = '#D4AF37';

  // 공통 뼈대: 실루엣 path + 바닥선 + 노란 점 하나. 각 상징마다 실루엣
  // path와 점 위치만 다르게 조립한다(mountainSvg와 동일한 "뼈대"를
  // 재사용 — 새 그리기 방식을 발명하지 않음).
  function frame(silhouettePath, dotCx, dotCy, dotR, extra) {
    return `<svg width="180" height="120" viewBox="0 0 180 120" style="flex-shrink:0">
      <path d="${silhouettePath}" fill="${NAVY}"/>
      ${extra || ''}
      <circle cx="${dotCx}" cy="${dotCy}" r="${dotR}" fill="#FFD23F" opacity=".9"/>
      <path d="M8,112 L172,112" stroke="${GOLD}" stroke-width="3"/>
    </svg>`;
  }

  // 갑(甲) 목 — 큰 나무: 둥근 수관 + 기둥
  function gapSvg() {
    return frame(
      'M90,112 L90,66 M66,112 L66,80 M114,112 L114,80',
      90, 40, 30,
      `<rect x="84" y="66" width="12" height="46" fill="${NAVY}"/>`
    );
  }
  // 을(乙) 목 — 풀꽃: 가는 줄기 + 작은 잎사귀들
  function eulSvg() {
    return frame(
      'M90,112 C84,96 96,80 90,62 C98,76 108,86 100,100 C106,90 118,86 112,70',
      90, 46, 14,
      ''
    );
  }
  // 병(丙) 화 — 태양: 원 + 햇살
  function byeongSvg() {
    const rays = [...Array(8)].map((_, i) => {
      const a = (i * Math.PI) / 4;
      const x1 = 90 + 34 * Math.cos(a), y1 = 46 + 34 * Math.sin(a);
      const x2 = 90 + 46 * Math.cos(a), y2 = 46 + 46 * Math.sin(a);
      return `<line x1="${x1}" y1="${y1}" x2="${x2}" y2="${y2}" stroke="${NAVY}" stroke-width="5" stroke-linecap="round"/>`;
    }).join('');
    return `<svg width="180" height="120" viewBox="0 0 180 120" style="flex-shrink:0">
      ${rays}<circle cx="90" cy="46" r="26" fill="${NAVY}"/>
      <circle cx="90" cy="46" r="10" fill="#FFD23F" opacity=".9"/>
      <path d="M8,112 L172,112" stroke="${GOLD}" stroke-width="3"/>
    </svg>`;
  }
  // 정(丁) 화 — 촛불: 심지 + 불꽃
  function jeongSvg() {
    return frame(
      'M86,112 L86,52 L94,52 L94,112 Z M90,50 C78,38 78,22 90,10 C102,22 102,38 90,50 Z',
      90, 24, 9,
      ''
    );
  }
  // 무(戊) 토 — 우뚝 선 산 (원본 mountainSvg 그대로 유지)
  function muSvg() {
    return `<svg width="180" height="120" viewBox="0 0 180 120" style="flex-shrink:0">
      <path d="M8,112 L70,30 L92,54 L112,22 L172,112 Z" fill="${NAVY}"/>
      <path d="M112,22 L124,40 L114,38 L104,44 Z M70,30 L80,43 L72,42 L63,47 Z" fill="#F5F5F0" opacity=".9"/>
      <circle cx="150" cy="26" r="12" fill="#FFD23F" opacity=".9"/>
      <path d="M8,112 L172,112" stroke="${GOLD}" stroke-width="3"/>
    </svg>`;
  }
  // 기(己) 토 — 들판: 완만한 언덕 능선
  function giSvg() {
    return frame(
      'M8,112 C40,80 60,96 90,78 C120,96 140,74 172,92 L172,112 Z',
      150, 40, 10,
      ''
    );
  }
  // 경(庚) 금 — 바위: 각진 암석
  function gyeongSvg() {
    return frame(
      'M30,112 L36,78 L58,56 L100,50 L132,64 L150,92 L150,112 Z',
      126, 44, 9,
      ''
    );
  }
  // 신(辛) 금 — 보석: 다이아몬드 컷
  function sinSvg() {
    return frame(
      'M90,24 L116,52 L90,108 L64,52 Z M64,52 L116,52 M90,24 L74,52 L90,108 M90,24 L106,52 L90,108',
      90, 38, 8,
      ''
    );
  }
  // 임(壬) 수 — 큰 바다: 물결
  function imSvg() {
    return frame(
      'M8,112 L8,86 C24,76 40,96 56,86 C72,76 88,96 104,86 C120,76 136,96 152,86 C160,82 166,84 172,86 L172,112 Z',
      150, 56, 9,
      ''
    );
  }
  // 계(癸) 수 — 이슬비: 가는 빗줄기
  function gyeSvg() {
    const drops = [60, 84, 108, 132].map((x, i) =>
      `<line x1="${x}" y1="${30 + (i % 2) * 10}" x2="${x - 10}" y2="${74 + (i % 2) * 10}" stroke="${NAVY}" stroke-width="5" stroke-linecap="round"/>`
    ).join('');
    return `<svg width="180" height="120" viewBox="0 0 180 120" style="flex-shrink:0">
      ${drops}
      <circle cx="150" cy="30" r="9" fill="#FFD23F" opacity=".9"/>
      <path d="M8,112 L172,112" stroke="${GOLD}" stroke-width="3"/>
    </svg>`;
  }

  const DAYMASTER_SVG = {
    갑: gapSvg, 을: eulSvg,
    병: byeongSvg, 정: jeongSvg,
    무: muSvg, 기: giSvg,
    경: gyeongSvg, 신: sinSvg,
    임: imSvg, 계: gyeSvg,
  };

  /** stemKo(예: "무") -> 해당 일간 상징 SVG 문자열. 모르는 글자면
   * 안전하게 무(산) SVG로 폴백한다(렌더가 빈 칸으로 깨지는 것보다
   * 안전 — 실제로는 10천간 중 하나만 들어오므로 폴백 경로를 타지
   * 않는다). */
  function daymasterSvg(stemKo) {
    const fn = DAYMASTER_SVG[stemKo] || DAYMASTER_SVG['무'];
    return fn();
  }

  window.DAYMASTER_SVG = DAYMASTER_SVG;
  window.daymasterSvg = daymasterSvg;
})();
