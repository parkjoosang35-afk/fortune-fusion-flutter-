// ============================================================
//  귀인지도 · 도완녀 해석 리포트 — 인포그래픽 (데이터 바인딩판)
//  [출처] design_handoff_dowannyeo_pdf/extracted/design_files/dowannyeo/
//  infographics.js(디자인 원본, 샘플 고객 "이권호" 값이 전부 하드코딩)를
//  README.md §5 "인포그래픽 ↔ 엔진 데이터 연결" 표 그대로 데이터 바인딩
//  판으로 재작성했다. 그리기 방식(SVG 좌표·CSS 클래스·레이아웃)은 원본과
//  동일하게 유지하고(디자인 변경 금지 — 수정지시서 "하지 말 것" 목록),
//  "무엇을 그리는지"의 소스만 리터럴 상수 → report.schema.json 데이터로
//  바꿨다.
//
//  ★ 절대 규칙(README §2-1): "엔진이 계산하지 않은 숫자·시기는
//  인포그래픽에 넣지 않는다. 값이 없으면 그 인포그래픽(또는 해당 칸)을
//  숨긴다. 임의값·평균값으로 채우지 않는다." — 아래 각 함수는 이 규칙을
//  지키기 위해 필요한 데이터가 없으면 null을 반환하고, buildChapterIG()가
//  null인 시안을 건너뛴다(그 챕터에 인포그래픽이 0개가 될 수도 있다 —
//  그래도 "빈 상자"를 그리지 않는다).
//
//  [함수형으로 전환한 이유] 원본은 모듈 로드 시점에 즉시 9개 챕터의
//  IG 배열을 전부 만들어 window.IG에 박아 두었다(샘플 데이터가 전역
//  상수였으므로 가능했던 방식). 이 판은 고객마다 데이터가 다르므로,
//  render.js가 window.__REPORT__를 읽은 "이후"에 buildAllIG(R)을 호출해
//  그 시점의 고객 데이터로 조립한다.
(function () {
  const EL = window.EL_COLOR; // element-dict.js가 먼저 로드되어야 함
  const NAVY = '#0B1326', GOLD = '#D4AF37', INK = '#202634';

  const head = (t, s) => `<div class="ig-h">한눈에 보기</div><div class="ig-t">${esc(t)}</div>${s ? `<div class="ig-s">${esc(s)}</div>` : ''}`;
  const tl = (items) => `<div class="tl"><div class="tl-line"></div>${items.map(it => `<div class="tl-i ${it.c || ''}"><div class="tl-dot"></div><div class="tl-y">${esc(it.y)}</div><div class="tl-l">${esc(it.l || '')}</div></div>`).join('')}</div>`;
  const card = (k, v, d, cls = '') => `<div class="ig-card ${cls}"><div class="ig-k">${esc(k)}</div><div class="ig-v">${esc(v)}</div>${d ? `<div class="ig-d">${esc(d)}</div>` : ''}</div>`;
  const grid = (n, html) => `<div class="ig-grid" style="grid-template-columns:repeat(${n},1fr)">${html}</div>`;
  const nowBar = (txt, tag = '지금') => `<div class="ig-now"><span class="ig-now-tag">${esc(tag)}</span><span>${txt}</span></div>`;
  const yearGrid = (from, to, mark, now, cols = 10) => {
    const ys = []; for (let y = from; y <= to; y++) ys.push(y);
    return `<div class="yg" style="grid-template-columns:repeat(${cols},1fr)">${ys.map(y => `<span class="${mark.includes(y) ? 'on' : ''} ${now.includes(y) ? 'now' : ''}">${y}</span>`).join('')}</div>`;
  };
  const checks = (rows) => `<div class="chk">${rows.map(r => `<div class="chk-i"><i></i><div><b>${esc(r[0])}</b><div class="ig-d">${esc(r[1])}</div></div></div>`).join('')}</div>`;
  function esc(s) { return String(s == null ? '' : s).replace(/&/g, '&amp;').replace(/</g, '&lt;'); }

  // README §5-01 "아래 3단계 문구 | 고정" — 설명문 자체가 모든 고객에게
  // 동일한 "이 리포트를 읽는 법"이라 고정 유지(수정지시서가 금지하는
  // "고객 데이터"가 아니라 "이용 안내문"이므로 안전).
  const STEPS = `<div class="ig-steps">${[['정보예요', '여덟 글자는 선생님을 규정하는 표지가 아니라 이해를 돕는 정보예요'], ['흐름이에요', '물결의 방향을 알아도, 배를 어디로 움직일지는 선생님이 정해요'], ['한 문장부터', '모든 답을 한 번에 찾지 말고, 마음에 남는 한 문장부터 품어 보세요']].map((s, i) => `<div class="ig-step"><b>${i + 1}</b><div><div class="ig-step-t">${s[0]}</div><div class="ig-d">${s[1]}</div></div></div>`).join('')}</div>`;

  // ---------- SVG 도우미 (좌표/스타일은 원본 그대로, 입력만 매개변수화) ----------

  /** 10년 문턱 고리(챕터2 시안2). items: [{y, c}] — y=연도, c='past'|'now'|'fut'.
   * README §5-02: "점 개수 가변 — 대운이 7개 미만이면 있는 만큼만 원에
   * 균등 배치." items.length가 적어도 그대로 N등분해 그린다(새 점을
   * 지어내지 않음). */
  function ringSvg(items) {
    const c = 120, R = 72;
    const n = items.length;
    // 주의: it.y(연도)와 SVG 픽셀좌표 y가 이름이 같아 스프레드 후 y가 덮어써진다.
    // 원본 디자인 핸드오프(design_files/dowannyeo/infographics.js:27)도 동일한 충돌을
    // 피하기 위해 yr: it.y로 먼저 보존해두고 텍스트 렌더링에는 p.yr을 썼다. 데이터
    // 바인딩 재작성 과정에서 이 보존 라인이 누락되어 라벨이 연도 대신 SVG y 픽셀
    // 좌표(예: 48, 84, 156)로 표시되는 회귀가 있었다 — 원본 그대로 복원한다.
    const pts = items.map((it, i) => { const a = -Math.PI / 2 + i * 2 * Math.PI / n; return { ...it, yr: it.y, x: c + R * Math.cos(a), y: c + R * Math.sin(a), lx: c + (R + 26) * Math.cos(a), ly: c + (R + 26) * Math.sin(a) }; });
    // 금색 호(현재까지의 진행률) — '지금' 위치를 고리 기준 n분의 (지금 인덱스+1)로 표시
    const nowIdx = items.findIndex(it => it.c === 'now');
    const frac = nowIdx >= 0 ? (nowIdx + 1) / n : 0;
    return `<svg width="240" height="240" viewBox="0 0 240 240" style="overflow:visible;flex-shrink:0">
      <circle cx="${c}" cy="${c}" r="${R}" fill="none" stroke="rgba(32,38,52,.15)" stroke-width="3"/>
      ${frac > 0 ? `<circle cx="${c}" cy="${c}" r="${R}" fill="none" stroke="${GOLD}" stroke-width="3" stroke-dasharray="${2 * Math.PI * R * frac} 999" transform="rotate(${-90 + 360 * frac} ${c} ${c})"/>` : ''}
      ${pts.map(p => `<circle cx="${p.x}" cy="${p.y}" r="${p.c === 'now' ? 11 : 7}" fill="${p.c === 'now' ? '#FFD23F' : p.c === 'fut' ? GOLD : '#fff'}" stroke="${p.c === 'now' ? NAVY : p.c === 'fut' ? GOLD : 'rgba(32,38,52,.35)'}" stroke-width="${p.c === 'now' ? 3 : 2}"/>
        <text x="${p.lx}" y="${p.ly + 4}" text-anchor="middle" font-family="Pretendard" font-weight="900" font-size="13" fill="${p.c === 'past' ? 'rgba(32,38,52,.5)' : INK}">${esc(p.yr)}</text>`).join('')}
      <text x="${c}" y="${c - 4}" text-anchor="middle" font-family="Pretendard" font-weight="900" font-size="15" fill="${INK}">10년마다</text>
      <text x="${c}" y="${c + 16}" text-anchor="middle" font-family="Pretendard" font-weight="700" font-size="12" fill="#9A7A1E">한 번씩 오는 문턱</text>
    </svg>`;
  }

  /** 오행 순환도(챕터3 시안2). O: [[이름,원소,개수,가중치], ...] 5개
   * (ohang.count/ohang.weighted에서 조립 — build-report-json.ts가 담당). */
  function pentaSvg(O) {
    const c = 130, R = 88;
    const pts = O.map((o, i) => { const a = -Math.PI / 2 + i * 2 * Math.PI / 5; return { o, x: c + R * Math.cos(a), y: c + R * Math.sin(a) }; });
    const arrows = pts.map((p, i) => { const q = pts[(i + 1) % 5]; const mx = (p.x + q.x) / 2, my = (p.y + q.y) / 2; return `<path d="M${p.x},${p.y} Q${c + (mx - c) * 1.35},${c + (my - c) * 1.35} ${q.x},${q.y}" fill="none" stroke="rgba(154,122,30,.45)" stroke-width="1.6" stroke-dasharray="4 4"/>`; }).join('');
    return `<svg width="260" height="260" viewBox="0 0 260 260" style="overflow:visible;flex-shrink:0">${arrows}
      ${pts.map(({ o, x, y }) => { const r = 16 + o[3] * 9; const isZero = o[2] === 0; return `<circle cx="${x}" cy="${y}" r="${r}" fill="${EL[o[1]]}" fill-opacity="${isZero ? .12 : .22}" stroke="${EL[o[1]]}" stroke-width="2" ${isZero ? 'stroke-dasharray="4 3"' : ''}/>
        <text x="${x}" y="${y - 2}" text-anchor="middle" font-family="Pretendard" font-weight="900" font-size="15" fill="${INK}">${esc(o[0])}</text>
        <text x="${x}" y="${y + 15}" text-anchor="middle" font-family="Pretendard" font-weight="800" font-size="12" fill="${EL[o[1]]}">${o[3]}</text>`; }).join('')}
      <text x="${c}" y="${c + 5}" text-anchor="middle" font-family="Pretendard" font-weight="700" font-size="11" fill="rgba(32,38,52,.55)">서로 살리는 순환</text>
    </svg>`;
  }

  /** 재물 항아리(챕터4 시안2). jeong/pyeon = 정재/편재 개수(라벨 텍스트만
   * 숫자를 반영 — 모양 자체는 원본 유지). */
  function jarSvg(jeong, pyeon) {
    return `<svg width="150" height="190" viewBox="0 0 150 190" style="flex-shrink:0">
      <defs><clipPath id="jarc"><path d="M45,22 h60 v14 q30,18 30,70 q0,74 -60,74 q-60,0 -60,-74 q0,-52 30,-70 z"/></clipPath></defs>
      <g clip-path="url(#jarc)"><rect x="0" y="0" width="150" height="190" fill="#fffaf0"/>
        <rect x="0" y="126" width="150" height="64" fill="#B38B3E"/><rect x="0" y="92" width="150" height="34" fill="#C2553F" opacity=".85"/></g>
      <path d="M45,22 h60 v14 q30,18 30,70 q0,74 -60,74 q-60,0 -60,-74 q0,-52 30,-70 z" fill="none" stroke="${NAVY}" stroke-width="3"/>
      <rect x="40" y="12" width="70" height="12" rx="4" fill="${NAVY}"/>
      <text x="75" y="160" text-anchor="middle" font-family="Pretendard" font-weight="900" font-size="13" fill="#fff">쌓는 돈 ${jeong}몫</text>
      <text x="75" y="114" text-anchor="middle" font-family="Pretendard" font-weight="900" font-size="12" fill="#fff">움직이는 돈 ${pyeon}몫</text>
      <text x="75" y="68" text-anchor="middle" font-family="Pretendard" font-weight="700" font-size="11" fill="rgba(32,38,52,.55)">여유 · 기회 자리</text>
    </svg>`;
  }

  /** 기울어진 저울(챕터7 시안2). heavy: [{label,element,value}×2](무거운
   * 상위 2원소), light: {label,element,value}(가벼운 최하위 원소). */
  function seesawSvg(heavy, light) {
    const h0 = heavy[0], h1 = heavy[1];
    return `<svg width="300" height="150" viewBox="0 0 300 150" style="flex-shrink:0">
      <polygon points="150,98 132,138 168,138" fill="${NAVY}"/>
      <g transform="rotate(14 150 98)">
        <rect x="20" y="92" width="260" height="10" rx="5" fill="${GOLD}"/>
        <circle cx="62" cy="64" r="26" fill="${EL[h0.element]}"/><text x="62" y="62" text-anchor="middle" font-family="Pretendard" font-weight="900" font-size="13" fill="#fff">${esc(h0.label)}</text><text x="62" y="77" text-anchor="middle" font-family="Pretendard" font-weight="800" font-size="11" fill="#fff">${h0.value}</text>
        <circle cx="112" cy="68" r="22" fill="${EL[h1.element]}"/><text x="112" y="66" text-anchor="middle" font-family="Pretendard" font-weight="900" font-size="13" fill="#fff">${esc(h1.label)}</text><text x="112" y="80" text-anchor="middle" font-family="Pretendard" font-weight="800" font-size="11" fill="#fff">${h1.value}</text>
        <circle cx="244" cy="80" r="12" fill="#fff" stroke="${EL[light.element]}" stroke-width="2.5" stroke-dasharray="3 2"/><text x="244" y="84" text-anchor="middle" font-family="Pretendard" font-weight="900" font-size="11" fill="${EL[light.element]}">${esc(light.label)}</text>
      </g>
      <text x="244" y="40" text-anchor="middle" font-family="Pretendard" font-weight="800" font-size="12" fill="${EL[light.element]}">${light.value} · 채워 주기</text>
      <text x="80" y="148" text-anchor="middle" font-family="Pretendard" font-weight="700" font-size="11" fill="rgba(32,38,52,.6)">무거운 쪽 · 덜어 내기</text>
    </svg>`;
  }

  /** 대기만성 산길 곡선(챕터8 시안2). du: daeun[] 원본 배열(최대 8개),
   * README §5-08: "엔진에 지수(favor)가 없으면 곡선 시안을 쓰지 말고
   * 대운 8칸만 표시" — 이 함수는 du 전원이 favor를 가진 경우에만
   * 호출되어야 한다(buildCh8이 그 판단을 담당, 이 함수 자체는 favor가
   * 전부 있다는 전제로 그린다). */
  function curveSvg(du) {
    const n = du.length;
    const lv = du.map(d => d.favor);
    const W = Math.max(380, n * 78), H = 170, px = 40;
    const X = i => px + i * (W - px * 2) / Math.max(1, n - 1), Y = v => H - 34 - v / 100 * (H - 60);
    let d = `M${X(0)},${Y(lv[0])}`;
    for (let i = 1; i < n; i++) { const x0 = X(i - 1), x1 = X(i); d += ` C${(x0 + x1) / 2},${Y(lv[i - 1])} ${(x0 + x1) / 2},${Y(lv[i])} ${x1},${Y(lv[i])}`; }
    const nowIdx = du.findIndex(u => u.isNow);
    // 신중했던 시기(과거 중 favor 최저) 표시
    let minPastIdx = -1, minPastVal = Infinity;
    du.forEach((u, i) => { if (u.isPast && u.favor < minPastVal) { minPastVal = u.favor; minPastIdx = i; } });
    return `<svg width="${W}" height="${H}" viewBox="0 0 ${W} ${H}" style="max-width:100%">
      <defs><linearGradient id="cvg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${GOLD}" stop-opacity=".35"/><stop offset="1" stop-color="${GOLD}" stop-opacity="0"/></linearGradient></defs>
      <path d="${d} L${X(n - 1)},${H - 34} L${X(0)},${H - 34} Z" fill="url(#cvg)"/><path d="${d}" fill="none" stroke="${GOLD}" stroke-width="3"/>
      ${du.map((u, i) => `<circle cx="${X(i)}" cy="${Y(lv[i])}" r="${i === nowIdx ? 8 : i === minPastIdx ? 6 : 5}" fill="${i === nowIdx ? '#FFD23F' : i === minPastIdx ? EL.화 : '#fff'}" stroke="${i === nowIdx ? NAVY : GOLD}" stroke-width="2.5"/>
        <text x="${X(i)}" y="${H - 16}" text-anchor="middle" font-family="Pretendard" font-weight="900" font-size="13" fill="${INK}">${esc(u.ganji_ko)}</text>
        <text x="${X(i)}" y="${H - 2}" text-anchor="middle" font-family="Pretendard" font-weight="700" font-size="10.5" fill="rgba(32,38,52,.55)">${u.start_age}세~</text>`).join('')}
      ${nowIdx >= 0 ? `<g transform="translate(${X(nowIdx) - 34},${Y(lv[nowIdx]) - 34})"><rect width="68" height="22" rx="11" fill="${NAVY}"/><text x="34" y="15" text-anchor="middle" font-family="Pretendard" font-weight="900" font-size="11.5" fill="#FFD23F">지금 · ${esc(du[nowIdx].ganji_ko)}</text></g>` : ''}
      ${minPastIdx >= 0 ? `<text x="${X(minPastIdx)}" y="${Y(lv[minPastIdx]) + 22}" text-anchor="middle" font-family="Pretendard" font-weight="800" font-size="11" fill="${EL.화}">신중했던 시기</text>` : ''}
    </svg>`;
  }

  // ---------- README §5-01 한 그루 나무 ----------
  function buildCh1(R) {
    const p = R.pillars || {};
    const PIL = [
      { key: '연주', pillar: p.year, note: '뿌리 · 어린 시절' },
      { key: '월주', pillar: p.month, note: '부모 · 사회' },
      { key: '일주', pillar: p.day, note: '나 · 배우자', isMe: true },
      { key: '시주', pillar: p.hour, note: '자녀 · 말년' },
    ];
    // 시간 미상(§5-01 "pillars.hour = null → 열매 칸 '시간 미상'으로,
    // 점선 테두리")도 그대로 그린다 — 칸 자체를 숨기지 않는다(네 기둥
    // 틀을 유지하는 것이 디자인의 핵심이므로).
    const v1 = `<div class="ig">${head('선생님의 네 기둥과 이 풀이를 읽는 법')}
      ${grid(4, PIL.map(x => `<div class="ig-card c ${x.isMe ? 'me' : ''}" ${!x.pillar ? 'style="border-style:dashed"' : ''}><div class="ig-k">${x.key}</div><div class="ig-v big">${x.pillar ? esc(x.pillar.ganji_ko) : '시간 미상'}</div><div class="ig-d">${x.note}</div></div>`).join(''))}${STEPS}</div>`;
    const treeRows = [
      { label: '열매', pillar: p.hour, note: '자녀 · 말년', key: '시주' },
      { label: '꽃', pillar: p.day, note: '나 · 배우자', key: '일주', isMe: true },
      { label: '줄기', pillar: p.month, note: '부모 · 사회', key: '월주' },
      { label: '뿌리', pillar: p.year, note: '어린 시절', key: '연주' },
    ];
    const v2 = `<div class="ig">${head('한 그루 나무로 보는 네 기둥', '뿌리에서 열매까지, 아래에서 위로 자라요')}
      <div class="tree">${treeRows.map(r => `<div class="tr ${r.isMe ? 'me' : ''}"><span class="tr-k">${r.label}</span><span class="tr-dot"></span><b>${r.pillar ? esc(r.pillar.ganji_ko) : '시간 미상'}</b><span class="ig-d" style="margin:0">${r.key} · ${r.note}${r.isMe ? ' <em class="tr-me">나</em>' : ''}</span></div>`).join('')}</div>${STEPS}</div>`;
    return [v1, v2];
  }

  // ---------- README §5-02 10년 문턱 고리 ----------
  function buildCh2(R) {
    const daeun = R.daeun || [];
    const cur = R.daeun_current;
    if (!daeun.length) return [null, null];
    // 현재 대운 인덱스를 찾아 "앞 4 + 현재 + 뒤 2"를 자른다 — 데이터가
    // 그보다 적으면 있는 만큼만 쓴다(새 연도를 지어내지 않음).
    let curIdx = cur ? daeun.findIndex(d => d.ganji_ko === cur.ganji_ko && d.start_year === cur.start_year) : -1;
    if (curIdx < 0) curIdx = daeun.findIndex(d => d.theme); // 폴백: 못 찾으면 0
    if (curIdx < 0) curIdx = 0;
    const from = Math.max(0, curIdx - 4), to = Math.min(daeun.length - 1, curIdx + 2);
    const slice = daeun.slice(from, to + 1);
    const items = slice.map((d, i) => {
      const absIdx = from + i;
      const c = absIdx < curIdx ? 'past' : absIdx === curIdx ? 'now' : 'fut';
      return { y: d.start_year, c, l: absIdx === curIdx ? '지금의 문턱' : (c === 'fut' ? '다음 문턱' : '') };
    });
    const strengthCard = R.llm && R.llm.ch2 && R.llm.ch2.strength;
    const cautionCard = R.llm && R.llm.ch2 && R.llm.ch2.caution;
    const cardsHtml = (strengthCard || cautionCard)
      ? grid(2, (strengthCard ? card('선생님의 힘', strengthCard.title, strengthCard.desc) : '') + (cautionCard ? card('살펴볼 점', cautionCard.title, cautionCard.desc) : ''))
      : '';
    const nowLabel = cur ? `<b>${cur.start_year}–${cur.end_year || cur.start_year + 9} · ${esc(cur.ganji_ko)}의 10년</b> 생활의 우선순위와 사람을 대하는 방식이 조금씩 달라지는 시기` : null;
    const v1 = `<div class="ig">${head('10년마다 찾아오는 인생의 문턱', '문턱이 되는 해를 기준으로 앞뒤 3년은 전환기로 작용할 수 있어요')}
      ${tl(items)}
      ${nowLabel ? nowBar(nowLabel) : ''}${cardsHtml}</div>`;
    const v2 = `<div class="ig">${head('돌고 도는 10년의 고리', '노란 점이 지금, 금빛 점이 앞으로 올 문턱이에요')}
      <div style="display:flex;gap:22px;align-items:center;margin-top:10px">${ringSvg(items)}
      <div style="flex:1;display:flex;flex-direction:column;gap:8px">${cur ? card('지금', `${cur.start_year}–${cur.end_year || cur.start_year + 9} ${cur.ganji_ko}`, '우선순위와 관계 방식이 조금씩 바뀌어요', 'warm') : ''}</div></div>${cardsHtml}</div>`;
    return [v1, v2];
  }

  // ---------- README §5-03 오행 막대그래프 ----------
  const FIVE_NAMES = { wood: '나무', fire: '불', earth: '흙', metal: '쇠', water: '물' };
  const FIVE_KO = { wood: '목', fire: '화', earth: '토', metal: '금', water: '수' };
  function buildCh3(R) {
    const w = R.ohang && R.ohang.weighted, c = R.ohang && R.ohang.count;
    if (!w || !c) return [null, null, null];
    const O = Object.keys(FIVE_NAMES).map(k => [FIVE_NAMES[k], FIVE_KO[k], c[k], w[k]]);
    const maxV = Math.max(3.5, ...O.map(o => o[3]));
    const maxIdx = O.reduce((m, o, i) => o[3] > O[m][3] ? i : m, 0);
    const minIdx = O.reduce((m, o, i) => o[3] < O[m][3] ? i : m, 0);
    const yongsinEl = R.yongsin && R.yongsin.element;
    const heesinEl = R.heesin && R.heesin.element;
    const dict = window.ELEMENT_DICT;
    const cardsHtml = (yongsinEl || heesinEl)
      ? grid(2,
        (yongsinEl ? card('채우면 좋은 기운', `${yongsinEl} · ${dict[yongsinEl].food.split(',')[1] || dict[yongsinEl].color}`, `${dict[yongsinEl].food} — 용신의 기운을 생활에서 채워 보세요`, 'warm') : '') +
        (heesinEl ? card('곁에서 돕는 기운', `${heesinEl} · 돕는 기운`, `희신(${heesinEl})이 강해지는 시기가 선생님께 유리해요`) : ''))
      : '';
    const v1 = `<div class="ig">${head('선생님 안의 다섯 기운', '막대 = 무게를 반영한 값 · 작은 숫자 = 드러난 개수')}
      <div class="ohang">${O.map((o, i) => `<div class="oh-row"><span class="oh-n" style="color:${EL[o[1]]}">${o[0]}</span><div class="oh-bar"><i style="width:${o[3] / maxV * 100}%;background:${EL[o[1]]}"></i></div><span class="oh-v">${o[3]}<small>개수 ${o[2]}</small></span>${i === minIdx ? '<span class="oh-tag">가장 부족</span>' : i === maxIdx ? '<span class="oh-tag g">가장 많음</span>' : '<span></span>'}</div>`).join('')}</div>${cardsHtml}</div>`;
    const v2 = `<div class="ig">${head('서로 살리는 다섯 기운의 고리', '원이 클수록 그 기운이 강해요 · 점선 원은 비어 있는 기운')}
      <div style="display:flex;gap:18px;align-items:center;margin-top:6px">${pentaSvg(O)}
      <div style="flex:1;display:flex;flex-direction:column;gap:8px">${card('가장 많은 기운', O[maxIdx][0], '')}${O[minIdx][2] === 0 ? card('비어 있는 기운', O[minIdx][0], '생활에서 채워 보세요', 'warm') : ''}</div></div></div>`;
    const v3 = `<div class="ig">${head('여덟 글자 속 기운의 개수', '동그라미 하나가 글자 하나예요')}
      <div class="dots">${O.map(o => `<div class="dots-r"><span class="oh-n" style="color:${EL[o[1]]}">${o[0]}</span><div class="dots-c">${o[2] ? Array.from({ length: o[2] }).map(() => `<i style="background:${EL[o[1]]}"></i>`).join('') : `<i class="empty" style="border-color:${EL[o[1]]}"></i><em>비어 있어요</em>`}</div></div>`).join('')}</div>${cardsHtml}</div>`;
    return [v1, v2, v3];
  }

  // ---------- README §5-04 재물 지도 ----------
  function buildCh4(R) {
    const wl = R.wealth;
    if (!wl) return [null, null];
    const hasRatio = wl.jeongjae_count != null && wl.pyeonjae_count != null && (wl.jeongjae_count + wl.pyeonjae_count) > 0;
    const total = hasRatio ? wl.jeongjae_count + wl.pyeonjae_count : 0;
    const jeongPct = hasRatio ? (wl.jeongjae_count / total * 100) : 0;
    const hasGauge = wl.invest_aggressiveness != null;
    const years = Array.isArray(wl.realestate_years) ? wl.realestate_years.slice(0, 4) : [];
    const cur = R.daeun_current;
    const cautions = Array.isArray(wl.cautions) ? wl.cautions : [];
    const tips = Array.isArray(wl.tips) ? wl.tips : [];
    const warnHtml = (cautions.length || tips.length)
      ? `<div class="warn-row">${cautions.map(w => `<span>⚠ ${esc(w)}은 신중하게</span>`).join('')}${tips.map(t => `<span class="ok">✓ ${esc(t)}</span>`).join('')}</div>`
      : '';
    const donutHtml = hasRatio
      ? `<div class="donut" style="background:conic-gradient(#B38B3E 0 ${jeongPct}%, #C2553F ${jeongPct}% 100%)"><div><b>${wl.jeongjae_count} : ${wl.pyeonjae_count}</b><span>돈의 모습</span></div></div>`
      : '';
    const gaugeHtml = hasGauge
      ? `<div class="gauge"><div class="gauge-k"><span>안정형</span><b>적극성 ${wl.invest_aggressiveness}</b><span>공격형</span></div><div class="gauge-bar"><i style="left:${wl.invest_aggressiveness}%"></i></div>${wl.invest_type ? `<div class="ig-d">${esc(wl.invest_type)}</div>` : ''}</div>`
      : '';
    const moneyRight = `<div class="money-r"><div class="lg"><i style="background:#B38B3E"></i><b>차곡차곡 쌓는 돈</b> 정재 ${wl.jeongjae_count ?? '-'}개 · 월급 · 정기 저축</div><div class="lg"><i style="background:#C2553F"></i><b>크게 들어왔다 움직이는 돈</b> 편재 ${wl.pyeonjae_count ?? '-'}개 · 기회 · 여유 자금</div>${gaugeHtml}</div>`;
    const yearsTlItems = years.length ? [
      ...(cur ? [{ y: cur.start_year, l: `${esc(cur.ganji_ko)} 시작`, c: 'now' }] : []),
      ...years.map(y => ({ y, l: '검토', c: 'fut key' })),
    ] : [];
    const v1 = (hasRatio || hasGauge)
      ? `<div class="ig">${head('선생님의 재물 지도', '돈복의 구조를 함께 살펴볼게요')}
      <div class="money">${donutHtml}${moneyRight}</div>
      ${years.length ? `<div class="ig-sub">집과 땅 매매를 검토해 볼 시기</div>${tl(yearsTlItems)}` : ''}${warnHtml}</div>`
      : null;
    const badges = [wl.structure, wl.grade, wl.combo].filter(Boolean);
    const v2 = years.length
      ? `<div class="ig">${head('재물 항아리와 매매 달력', '항아리 = 돈이 머무는 모습 · 달력의 금빛 칸 = 집과 땅 매매를 검토해 볼 해')}
      <div style="display:flex;gap:20px;align-items:center;margin-top:10px">${jarSvg(wl.jeongjae_count ?? '-', wl.pyeonjae_count ?? '-')}
      <div style="flex:1">${yearGrid(Math.min(...years, cur ? cur.start_year : years[0]), Math.max(...years) + 1, years, cur ? [cur.start_year, cur.start_year + 1] : [], 5)}
      <div class="yg-lg"><span><i class="now"></i>지금</span><span><i class="on"></i>검토해 볼 해</span></div>
      ${badges.length ? `<div class="badges">${badges.map(b => `<span>${esc(b)}</span>`).join('')}</div>` : ''}</div></div>${warnHtml}</div>`
      : null;
    return [v1, v2];
  }

  // ---------- README §5-05 일의 길 ----------
  const PATH_DICT = {
    mixed: ['조직에서', '전문성 쌓기', '내 일로 넓히기'],
    org: ['조직에서', '전문성 쌓기', '책임자로'],
    indep: ['준비하기', '독립하기', '확장하기'],
  };
  function buildCh5(R) {
    const cr = R.career;
    if (!cr) return [null, null];
    const base = Array.isArray(cr.base_industries) ? cr.base_industries.slice(0, 4) : [];
    const sup = Array.isArray(cr.supplement_industries) ? cr.supplement_industries.slice(0, 4) : [];
    const moveYears = Array.isArray(cr.move_years) ? cr.move_years : [];
    const nowYear = new Date().getFullYear();
    const pathLabels = PATH_DICT[cr.path_type] || PATH_DICT.mixed;
    const vennHtml = (base.length || sup.length)
      ? `<div class="venn">${base.length ? `<div class="vc a"><div class="ig-k">기본 축</div><b>${base.map(esc).join('<br>')}</b><div class="ig-d">실제 기반을 다지고 경험을 쌓는 분야</div></div>` : ''}${base.length && sup.length ? '<div class="vplus">+</div>' : ''}${sup.length ? `<div class="vc b"><div class="ig-k">보완 분야</div><b>${sup.map(esc).join('<br>')}</b><div class="ig-d">알리고 온기를 더하는 분야</div></div>` : ''}</div>`
      : '';
    const moveTlItems = moveYears.length ? moveYears.map(y => ({ y, l: '이동', c: 'fut key' })) : [];
    const v1 = (base.length || sup.length)
      ? `<div class="ig">${head('빛이 나는 일의 조합')}
      ${vennHtml}
      ${moveYears.length ? `<div class="ig-sub">이직 · 이동을 살펴볼 시기</div>${tl(moveTlItems)}` : ''}</div>`
      : null;
    const tags2 = (base.length || sup.length)
      ? `<div class="tags2">${base.length ? `<div><div class="ig-k">기본 축</div>${base.map(t => `<span class="t a">${esc(t)}</span>`).join('')}</div>` : ''}${sup.length ? `<div><div class="ig-k">보완 분야</div>${sup.map(t => `<span class="t b">${esc(t)}</span>`).join('')}</div>` : ''}</div>`
      : '';
    const v2 = `<div class="ig">${head('조직에서 쌓고, 내 일로 넓히는 길')}
      <div class="path">${pathLabels.map((s, i) => `<div class="path-i ${i === 2 ? 'end' : ''}"><b>${i + 1}</b><div class="ig-v" style="margin:0">${esc(s)}</div></div>`).join('<span class="path-ar">›</span>')}</div>
      ${tags2}
      ${moveYears.length ? `<div class="ig-sub">이직 · 이동을 살펴볼 해</div>${yearGrid(nowYear, nowYear + 20, moveYears, [nowYear, nowYear + 1], 7)}` : ''}</div>`;
    return [v1, v2];
  }

  // ---------- README §5-06 인연 ----------
  function buildCh6(R) {
    const lv = R.love || {}, fam = R.family || {};
    const years = Array.isArray(lv.highlight_years) ? lv.highlight_years : [];
    const cur = R.daeun_current;
    const relCards = [
      lv.spouse && ['연인 · 배우자', lv.spouse.title, lv.spouse.desc],
      fam.children && ['자녀 · 제자', fam.children.title, fam.children.desc],
      fam.siblings && ['형제 · 동료', fam.siblings.title, fam.siblings.desc],
      fam.parents && ['부모 · 배움', fam.parents.title, fam.parents.desc],
    ].filter(Boolean);
    if (!years.length && !relCards.length) return [null, null];
    const tlItems = years.length ? [
      ...(cur ? [{ y: cur.start_year, l: `${esc(cur.ganji_ko)} 시작`, c: 'now' }] : []),
      ...years.map(y => ({ y, l: '인연 또렷', c: 'fut key' })),
    ] : [];
    const v1 = years.length
      ? `<div class="ig">${head('인연이 또렷해지는 시기', '관계를 새롭게 살피고, 마음 맞는 사람과 정식 관계를 생각해 보기 좋은 흐름')}
      ${tl(tlItems)}
      ${cur ? grid(3, card('지금의 10년', '관계를 다시 살피는 때', `${esc(cur.ganji_ko)} · ${cur.start_year}–${cur.end_year || cur.start_year + 9}`) + card('가장 또렷한 해', years.join(' · '), '') + card('기억할 것', '운은 흐름일 뿐', '인연을 알아보고 잇는 건 선생님의 몫')) : ''}</div>`
      : null;
    const v2 = (years.length || relCards.length)
      ? `<div class="ig">${head('인연의 흐름', years.length ? '분홍 칸 = 인연이 한층 또렷해지는 해' : undefined)}
      ${years.length ? yearGrid(Math.min(...years, cur ? cur.start_year : years[0]), Math.max(...years) + 1, years, cur ? [cur.start_year, cur.start_year + 1] : [], 10).replace('class="yg"', 'class="yg love"') : ''}
      ${relCards.length ? `<div class="rel">${relCards.map(r => `<div class="rel-i"><div class="ig-k">${esc(r[0])}</div><div class="ig-v" style="font-size:14.5px">${esc(r[1])}</div><div class="ig-d">${esc(r[2])}</div></div>`).join('')}</div>` : ''}</div>`
      : null;
    return [v1, v2];
  }

  // ---------- README §5-07 몸 이야기 ----------
  const SEASON_ORDER = ['봄', '여름', '가을', '겨울'];
  function buildCh7(R) {
    const season = R.birth && R.birth.season;
    const w = R.ohang && R.ohang.weighted;
    const foods = Array.isArray(R.health && R.health.foods) ? R.health.foods : [];
    const routines = Array.isArray(R.health && R.health.routines) ? R.health.routines : [];
    const note7 = `<div class="ig-note">사주의 몸 이야기는 진단이 아닌 생활 참고예요. 불편이 계속되면 전문가와 상의하세요.</div>`;
    const seasonHtml = season
      ? `<div class="season">${SEASON_ORDER.map(s => `<div class="ss ${s === season ? 'on' : ''}"><span>${s}</span>${s === season ? '<small>태어난 계절</small>' : ''}</div>`).join('')}</div>`
      : '';
    const foodHtml = foods.length ? grid(Math.min(4, foods.length), foods.slice(0, 4).map(f => card(f.title, f.desc, '')).join('')) : '';
    const v1 = (season || foods.length)
      ? `<div class="ig">${head('태어난 계절과 몸을 돌보는 습관')}
      <div class="body">${seasonHtml}</div>
      ${foods.length ? `<div class="ig-sub">식탁에 더해 보면 좋은 것</div>${foodHtml}` : ''}${note7}</div>`
      : null;
    let heavySorted = null, light = null;
    if (w) {
      const arr = Object.keys(FIVE_NAMES).map(k => ({ label: FIVE_NAMES[k], element: FIVE_KO[k], value: w[k] })).sort((a, b) => b.value - a.value);
      heavySorted = [arr[0], arr[1]];
      light = arr[arr.length - 1];
    }
    const v2 = (w || routines.length)
      ? `<div class="ig">${head('기울어진 저울 · 덜어 내고 채우기', w ? '무거운 쪽은 덜어 내고, 가벼운 쪽은 채워요' : undefined)}
      <div style="display:flex;gap:16px;align-items:center;margin-top:8px">${w ? seesawSvg(heavySorted, light) : ''}
      <div style="flex:1">${routines.length ? checks(routines.map(r => [r.title, r.desc])) : ''}</div></div>${note7}</div>`
      : null;
    return [v1, v2];
  }

  // ---------- README §5-08 인생의 계절 ----------
  function buildCh8(R) {
    const daeun = (R.daeun || []).slice(0, 8);
    if (!daeun.length) return [null, null];
    const cur = R.daeun_current;
    const nowGanji = cur && cur.ganji_ko;
    let seenNow = false;
    const duDisplay = daeun.map(d => {
      const isNow = nowGanji && d.ganji_ko === nowGanji;
      if (isNow) seenNow = true;
      return { ...d, isNow, isPast: !seenNow && !isNow };
    });
    const year = R.seun_this_year;
    const year26 = (year && (year.mind || year.work || year.money))
      ? grid(3, [year.mind && card(year.mind.title, year.mind.desc, '', 'warm'), year.work && card(year.work.title, year.work.desc, ''), year.money && card(year.money.title, year.money.desc, '')].filter(Boolean).join(''))
      : '';
    const yearSubtitle = year ? `${year.year}년 ${esc(year.ganji_ko)} · 올해의 세 가지` : '';
    const v1 = `<div class="ig">${head('여덟 번의 인생 계절', '금빛 = 지금 · 힘이 가장 잘 살아나는 흐름')}
      <div class="du">${duDisplay.map(d => `<div class="du-i ${d.isNow ? 'now' : ''}"><div class="du-a">${d.start_age}세~</div><div class="du-g">${esc(d.ganji_ko)}</div>${d.theme ? `<div class="du-l">${esc(d.theme)}</div>` : ''}${d.isNow ? '<i class="du-now">지금</i>' : ''}</div>`).join('')}</div>
      ${year26 ? `<div class="ig-sub">${yearSubtitle}</div>${year26}` : ''}</div>`;
    // README §5-08: "엔진에 지수(favor)가 없으면 곡선 시안을 쓰지 말고
    // 대운 8칸만 표시" — favor가 전원 숫자일 때만 곡선 버전 제공.
    const allHaveFavor = duDisplay.every(d => typeof d.favor === 'number');
    const v2 = allHaveFavor
      ? `<div class="ig">${head('대기만성의 산길', '선의 높낮이는 풀이의 표현을 모양으로 옮긴 것이에요')}
      <div style="margin-top:8px">${curveSvg(duDisplay)}</div>
      ${year26 ? `<div class="ig-sub">${yearSubtitle}</div>${year26}` : ''}</div>`
      : null;
    return [v1, v2];
  }

  // ---------- README §5-09 처방전 ----------
  function buildCh9(R) {
    const yEl = R.yongsin && R.yongsin.element;
    if (!yEl) return [null, null];
    const dict = window.ELEMENT_DICT[yEl];
    const extra = R.llm && R.llm.ch9 && R.llm.ch9.extra;
    const checkRows = [
      ['색 소품', `${dict.color.split(' · ')[0]} 소품 하나 곁에 두기`],
      ['방향', `${dict.direction} 방향을 향해 일을 시작해요`],
      ['숫자', `중요한 날 ${dict.numbers}로 마음을 가다듬어요`],
      ['음식', dict.food],
    ];
    if (extra) checkRows.push([extra.title, extra.desc]);
    const v1 = `<div class="ig">${head('도완녀의 살림 처방 · 부족한 기운을 들이는 법', `${yEl}의 기운을 생활에 조금씩`)}
      ${grid(3, `<div class="ig-card c"><div class="ig-k">색</div><div class="sw">${dict.colorSwatches.map(c2 => `<i style="background:${c2}"></i>`).join('')}</div><div class="ig-v">${esc(dict.color)}</div></div>` +
        `<div class="ig-card c"><div class="ig-k">방향</div><div class="ig-v">${esc(dict.direction)}</div><div class="ig-d">일을 시작할 때 그쪽을 향해</div></div>` +
        `<div class="ig-card c"><div class="ig-k">숫자</div><div class="ig-v big">${esc(dict.numbers)}</div><div class="ig-d">중요한 날 마음을 가다듬는 작은 표시</div></div>`)}
      ${nowBar('<b>가장 중요한 처방</b> 다른 사람을 품는 그 품 안에, 선생님 자신도 넣어 주세요', '처방')}</div>`;
    const v2 = `<div class="ig">${head('오늘부터 하는 살림 처방 체크리스트', '하나씩 해 보고 표시해 보세요')}
      <div class="ticket"><div class="ticket-l"><div class="ig-k" style="color:#FFD23F">처방전</div><div class="tk-n">${esc(R.profile && R.profile.name)} 님</div><div class="ig-d" style="color:#d6d3c8">${esc(yEl)}의 기운을<br>생활에서 채우기</div><div class="sw" style="justify-content:flex-start">${dict.colorSwatches.map(c2 => `<i style="background:${c2}"></i>`).join('')}</div></div>
      <div class="ticket-r">${checks(checkRows)}</div></div></div>`;
    return [v1, v2];
  }

  // ---------- 본문 키워드 보완 인포그래픽 (README §5 "본문 보완 6종") ----------
  // [설계 결정] 원본은 문장 정규식(KW)으로 삽입 위치를 찾았으나, README가
  // "운영에서는 해석 생성 결과에 insert_after_block_id를 함께 받아 정확한
  // 위치에 넣으세요"라고 명시 권고한다 — 해석 LLM이 매번 다른 문장을
  // 쓰므로(이번 세션 front_intro/front_story 작업과 같은 맥락) 정규식은
  // 운영에서 신뢰할 수 없다. 이 판은 chapters[].blocks[].insert_infographic
  // 필드(report.schema.json에 이미 정의됨)에 적힌 id 문자열로 삽입한다
  // (build-report-json.ts가 해석 생성 단계에서 이 id를 블록에 붙여야
  // 한다 — 템플릿 쪽 책임이 아니다).
  function buildKwInfographics(R) {
    const out = {};
    const cr = R.career || {}, dm = R.daymaster || {}, wl = R.wealth || {}, fam = R.family || {}, lv = R.love || {};

    if ((Array.isArray(cr.work_style) && cr.work_style.length) && dm.stem_ko) {
      out.kw_work_style = `<div class="ig mini">${head('선생님이 일하는 방식')}
        <div class="roles">${cr.work_style.slice(0, 3).map(w => `<div class="role"><div class="role-c">${esc(w).slice(0, 2)}</div><div class="ig-v">${esc(w)}</div></div>`).join('')}</div>
        <div class="mt-row">${window.daymasterSvg(dm.stem_ko)}<div><div class="ig-k">${esc(dm.image || '')}</div>${Array.isArray(dm.keywords) && dm.keywords.length ? `<div class="badges">${dm.keywords.map(k => `<span>${esc(k)}</span>`).join('')}</div>` : ''}</div></div></div>`;
    }
    if (dm.stem_ko && dm.image) {
      out.kw_daymaster_intro = `<div class="ig mini"><div class="mt-row">${window.daymasterSvg(dm.stem_ko)}<div><div class="ig-k">타고난 모습</div><div class="ig-t" style="margin-top:2px">${esc(dm.image)}</div>${Array.isArray(dm.keywords) && dm.keywords.length ? `<div class="badges">${dm.keywords.map(k => `<span>${esc(k)}</span>`).join('')}</div>` : ''}</div></div></div>`;
    }
    if (wl.structure || wl.grade || wl.combo) {
      out.kw_wealth_structure = `<div class="ig mini">${grid(3, (wl.structure ? card('재물 구조', wl.structure, '') : '') + (wl.grade ? card('평생 재물 그릇', wl.grade, '', 'warm') : '') + (wl.combo ? card('함께 오는 것', wl.combo, '') : ''))}</div>`;
    }
    if (wl.saving_type) {
      out.kw_saving_type = `<div class="ig mini"><div class="ig-k">${esc(wl.saving_type)} — 체질에 맞는 모으기</div>${grid(3, card('안정 자산', '월급 · 정기적금', '') + card('보완', '여유 자금', '') + card('장기', '연금 등 장기 자산', ''))}</div>`;
    }
    if (fam.parents || fam.siblings) {
      out.kw_family_parents_siblings = `<div class="ig mini">${grid(2, (fam.parents ? card('부모 · 배움의 통로', fam.parents.title, fam.parents.desc) : '') + (fam.siblings ? card('형제 · 동료', fam.siblings.title, fam.siblings.desc, 'warm') : ''))}</div>`;
    }
    if (fam.children || (Array.isArray(lv.highlight_years) && lv.highlight_years.length)) {
      out.kw_family_children_love = `<div class="ig mini">${grid(2, (fam.children ? card('자녀 인연', fam.children.title, fam.children.desc) : '') + (Array.isArray(lv.highlight_years) && lv.highlight_years.length ? card('또렷해지는 해', lv.highlight_years.join(' · '), '', 'warm') : ''))}</div>`;
    }
    return out;
  }

  /** 9개 챕터 전체의 인포그래픽 시안을 데이터로부터 조립한다.
   * 반환: IG[i] = [시안1html|null, 시안2html|null, ...] (원본과 동일한
   * 모양 — render.js의 VAR 선택 로직이 그대로 재사용 가능). */
  function buildAllIG(R) {
    return [
      buildCh1(R), buildCh2(R), buildCh3(R), buildCh4(R), buildCh5(R),
      buildCh6(R), buildCh7(R), buildCh8(R), buildCh9(R),
    ];
  }

  window.buildAllIG = buildAllIG;
  window.buildKwInfographics = buildKwInfographics;
})();
