// ============================================================
//  귀인지도 · 도완녀 해석 리포트 — 페이지네이션 엔진 (데이터 바인딩판)
//  [출처] 도완녀 해석 리포트 템플릿.html(원본)의 <script> 블록(라인
//  130~200)을 README.md §4 "자동 배치 규칙"·§6 "렌더 파이프라인" 지시
//  대로 분리·데이터 바인딩했다. 페이지네이션 알고리즘(el/flow/over/
//  groupChips) 자체는 원본과 동일 — "그리는 방법"은 바꾸지 않는다.
//
//  [수정지시서 defect #4] fetch('dowannyeo/report.json') 제거 →
//  window.__REPORT__를 읽는다. 로컬 디버깅 편의를 위해 __REPORT__가
//  없고 ?report=<url> 쿼리가 있으면 그 URL을 fetch하는 폴백만 남긴다
//  (운영 렌더 경로는 항상 __REPORT__ — render-pdf.ts가 주입).
//
//  [★ 한자 확정 결정 — report.schema.json 근거] schema의 pillars 필드
//  설명에 "한글 간지만. 한자 금지"라고 명시되어 있다(§pillars.description).
//  README §2 규칙2 "한자 0자(본문·제목·인포그래픽 어디에도)"와 함께
//  읽으면, 이전까지 미해결이었던 "네 기둥 표시에 한자(庚戌 등)를 쓸지"
//  질문이 schema 자체로 확정된다 — 정답은 "한글만(경술)", 한자는 전혀
//  쓰지 않는다. 원본 HTML은 이 규칙을 두 곳에서 위반하고 있었다:
//    1) P4 배열에 한자 간지(庚戌/戊子/戊寅/壬子)를 별도 컬럼으로 갖고
//       있었고 INFO 카드에 그대로 노출했다 → 이 판은 ganji_ko만 쓴다
//       (한자 컬럼 자체를 만들지 않음 — stripHanja() 안전망에 기대지
//       않고 애초에 생성하지 않는다).
//    2) 목차(TOC)의 챕터 번호를 한자 숫자(壹貳參肆伍陸柒捌玖)로
//       표시했다 → README 규칙2 위반이므로 이 판에서는 일반 아라비아
//       숫자(01~09)로 교체한다(원본 디자인의 "틀"은 유지하되 한자
//       문자만 제거 — 디자인 변경이 아니라 수정지시서 준수).
//
//  [front_fixed/front_custom 순서 결정 — 원본 재현 버그 수정]
//  원본 스크립트는 `R.front.findIndex(s=>/사주를 펼쳐 보다/.test(s))`로
//  찾은 인덱스부터만 `R.front.slice(fi)`로 잘라 썼다 — 즉 그 앞의
//  "도완녀 선생님 소개 · 인생 이야기"(README 페이지 구조표 2번째 행,
//  "고정 문구" 전체)가 통째로 버려지는 결함이 있었다(원본 report.json의
//  front[] 0~52번 항목이 전혀 렌더되지 않았을 것 — 문자열 마커 탐색에
//  전적으로 의존한 취약한 설계). report.schema.json은 이 둘을
//  front_fixed(고정, 모든 고객 동일)/front_custom(가변, 「…사주를
//  펼쳐 보다」+「리포트를 시작하며」)로 이미 분리해 정의해 두었으므로,
//  이 판은 문자열 마커 탐색 없이 front_fixed → front_custom 순서로
//  그대로 이어 붙인다(README 페이지 구조표 순서와 정확히 일치, 버그
//  재현 없음).
//
//  [사주팔자 기본 정보 카드 — 데이터 바인딩]
//  원본은 INFO 카드를 report.json 안의 특정 문자열 두 개
//  ("사주팔자 기본 정보" / "※ 용신") 사이에 끼워 넣는 취약한 방식이었다.
//  이 판은 그 문자열 탐색을 전혀 쓰지 않고, report.schema.json이 이미
//  정의한 필드(pillars/daymaster/strength/yongsin/heesin/daeun_current)
//  만으로 buildInfoCard(R)이 직접 HTML을 조립한다 — LLM이 생성하는
//  front_custom 텍스트의 정확한 문구에 전혀 의존하지 않으므로 더
//  견고하다. 스키마에 없는 기신(gi)·신살(sinsal) 행은 README §2 규칙1
//  "엔진이 계산하지 않은 값은 넣지 않는다"에 따라 R.gisin / R.sinsal_kr
//  (schema 밖 선택 확장 필드)이 실제로 존재할 때만 추가하고, 없으면
//  행 자체를 숨긴다(빈 칸·추측값 금지).
// ============================================================

(function () {
  function esc(s) { return String(s == null ? '' : s).replace(/&/g, '&amp;').replace(/</g, '&lt;'); }

  // README §4 규칙5: 연도·나이·점수·개수 등 숫자를 자동 강조(.nb) —
  // 고객마다 달라지는 숫자를 시각적으로 두드러지게 하는 범용 서식 규칙
  // (특정 고객 값이 아니라 "숫자이면 강조한다"는 포맷 규칙이므로 유지).
  const DECO = s => esc(s).replace(/(\d{4}년|\d{4}[~–-]\d{2,4}|\d{4}|\d+(?:\.\d+)?(?:세|살|점|개|분|번|시간|몫|%)?)/g, m => `<span class="nb">${m}</span>`);

  // [2025-xx 실측 버그 수정 — overflow 역설] 아래 함수는 원래 stripHanja()
  // (파일 하단, README §4 규칙6)가 "문서 조립이 모두 끝난 뒤 한 번에"
  // 수행하던 한자 제거 로직을 그대로 가져온 것이다. 실측 결과, rule_fallback
  // 텍스트(예: "gan_zhi: '丁丑'", "'身强(신강)'", "신대운 子 vs 원국 午 충")에
  // 섞인 한자를 flow()/splitToFit()이 "제거되기 전" 글자 수 기준으로
  // 페이지에 맞춰 넣은 뒤, stripHanja()가 사후에 그 한자를 제거하면 —
  // 글자 수는 줄어들지만 줄바꿈 가능 지점이 바뀌어(한자는 어디서든
  // 줄바꿈 가능한 반면 남는 영숫자·기호 토큰은 그렇지 않다) 오히려 그
  // 페이지가 넘치는(overflow) 역설이 실측으로 확인됐다(9장 "인생의 계절"
  // 섹션, 2670자→2598자로 72자 감소했는데도 969px→1014px로 넘침 발생).
  // "측정한 텍스트"와 "최종 렌더되는 텍스트"가 달랐던 것이 근본 원인이므로,
  // 본문 문단(p.tx)의 원문은 페이지네이션 측정에 들어가기 "이전"에 한자를
  // 제거해 측정값과 최종 결과가 항상 일치하도록 한다(하단 stripHanja()는
  // 이 경로를 타지 않는 블록(quote/chips/html 등)을 위한 전역 안전망으로
  // 그대로 유지 — 동일 로직이므로 이 경로에 대해서는 이제 항상 멱등).
  function stripHanjaStr(s) {
    return String(s == null ? '' : s)
      .replace(/\s*[(（][^()（）]*[\u4E00-\u9FFF][^()（）]*[)）]/g, '')
      .replace(/[\u4E00-\u9FFF]+[、,]?/g, '')
      .replace(/\s*—\s*$/, '').replace(/ {2,}/g, ' ');
  }

  // ---------- README §4 자동 배치 규칙: el/flow/over/groupChips ----------
  // (원본 로직 그대로 — 문자열 블록의 타입을 정규식으로 추정한다. 구조화된
  // {type,text,items} 블록은 blockToElement()가 우선 처리하고, 하위호환을
  // 위해 평문 문자열 블록도 계속 지원한다.)
  function elFromString(s0) {
    const s = s0.trim();
    let e;
    if (/^["“].*["”]( ?—.*)?$/.test(s) && s.length < 160) { e = document.createElement('div'); e.className = 'q'; e.textContent = s; }
    else if (/^— ?도완녀$/.test(s)) { e = document.createElement('div'); e.className = 'sig'; e.textContent = s; }
    else if (/^※/.test(s)) { e = document.createElement('p'); e.className = 'note'; e.textContent = s; }
    else if (s.length <= 24 && !/[.?!다요]$/.test(s)) { e = document.createElement('h3'); e.className = 'h3'; e.textContent = s; }
    else { const sc = stripHanjaStr(s); e = document.createElement('p'); e.className = 'tx'; e.dataset.raw = sc; e.innerHTML = DECO(sc); }
    return e;
  }

  // 구조화 블록(report.schema.json chapters[].blocks[].type) → DOM.
  // build-report-json.ts가 type을 명시하면 정규식 추정 없이 정확하게
  // 렌더된다(평문 문자열은 elFromString()의 추정 로직으로 폴백).
  function blockToElement(b) {
    if (typeof b === 'string') return elFromString(b);
    if (b.html != null) { const d = document.createElement('div'); d.innerHTML = b.html; return d.firstElementChild || d; }
    if (b.chips) { const d = document.createElement('div'); d.className = 'chips'; d.innerHTML = b.chips.map(c => `<span>${esc(c)}</span>`).join(''); return d; }
    switch (b.type) {
      case 'quote': { const e = document.createElement('div'); e.className = 'q'; e.textContent = b.text || ''; return e; }
      case 'sign': { const e = document.createElement('div'); e.className = 'sig'; e.textContent = b.text || ''; return e; }
      case 'note': { const e = document.createElement('p'); e.className = 'note'; e.textContent = b.text || ''; return e; }
      case 'heading': { const e = document.createElement('h3'); e.className = 'h3'; e.textContent = b.text || ''; return e; }
      case 'chips': { const e = document.createElement('div'); e.className = 'chips'; e.innerHTML = (b.items || []).map(c => `<span>${esc(c)}</span>`).join(''); return e; }
      case 'p':
      default: { const tc = stripHanjaStr(b.text || ''); const e = document.createElement('p'); e.className = 'tx'; e.dataset.raw = tc; e.innerHTML = DECO(tc); return e; }
    }
  }

  // README §4 규칙4: "- 12 -" 류 원문 쪽번호 조각 제거. 규칙3: 24자 이하
  // 짧은 낱말 4개 이상 연속 → 칩 묶음. (원본 groupChips 그대로, 문자열
  // 블록에만 적용 — 구조화 블록(object)은 변형 없이 통과).
  function groupChips(blocks) {
    blocks = blocks.filter(b => typeof b !== 'string' || !/^-\s*\d+\s*-$/.test(b.trim()))
      .map(b => typeof b === 'string' ? b.replace(/\s-\s\d+\s-\s/g, ' ') : b);
    const out = []; let run = [];
    const flush = () => { if (run.length >= 4) out.push({ chips: run }); else run.forEach(r => out.push(r)); run = []; };
    for (const b of blocks) {
      if (typeof b === 'object') { flush(); out.push(b); continue; }
      if (b.length <= 14 && !/[.?!]$/.test(b)) run.push(b); else { flush(); out.push(b); }
    }
    flush();
    return out;
  }

  function over(bd) { return bd.scrollHeight > bd.clientHeight + 1; }

  // blocks 배열을 현재 bd(본문 영역)에 순서대로 채우고 넘치면 mk()로
  // 새 페이지를 만들어 이어 쓴다. 문단(p.tx)이 넘치면 문장 단위로 쪼갠다
  // (README §4 규칙2) — 원본 flow() 로직 그대로.
  //
  // [2025-xx 실측 버그 수정 — 무한 루프] rule_fallback(엔진 계산 결과를
  // 텍스트로만 안내하는 비-LLM 경로)이 생성하는 문장은 마침표/물음표/
  // 느낌표가 거의 없어(콜론·중괄호 위주의 dict-repr 형태) 문장 분리
  // 정규식이 하나의 조각을 수천 자 길이로 만들 수 있다(실측: 9장 "인생의
  // 계절" 섹션에서 3074자짜리 조각 발생). 이 조각이 "완전히 빈 새 페이지"
  // 에도 들어가지 않으면 원본 로직은 put===0 → 새 페이지 생성 → continue를
  // 반복할 뿐 sents 배열을 전혀 줄이지 않아 영원히 빈 페이지만 찍어내는
  // 무한 루프에 빠진다(실측: 500회 반복까지 sents.length=10, 선두 조각
  // 길이 3074자로 전혀 진행 없음 확인). 문장 단위로 더 쪼갤 수 없는
  // 경우에만 문자 단위 이진 탐색으로 "현재 빈 페이지에 들어가는 최대
  // 길이"를 찾아 그만큼 배치하고 나머지는 다음 반복에 넘긴다 — 매 반복
  // 최소 1자 이상 진행을 보장해 무한 루프를 원천 차단한다. 그래도 반복이
  // 비정상적으로 길어지는 경우(예: bd 자체가 비정상 상태) 대비해 안전
  // 상한(10000회)에서 명확한 에러를 던져 "조용히 멈춘 서버"가 아니라
  // 즉시 식별 가능한 실패로 만든다.
  // [2025-xx 실측 버그 수정 #2 — fit=0을 fit=1로 오보하는 문제] 최초 구현은
  // fit의 초기값을 1로 두었다 — 현재 페이지에 이미 다른 내용이 가득 차
  // 있어서 문자 1개도 더 안 들어가는 경우(이진탐색의 모든 mid에서
  // over(bd)===true)에도 이 초기값 1이 그대로 반환돼, flow()가 꽉 찬
  // 페이지에 억지로 글자 1개를 끼워 넣고 그 한 글자가 만든 줄 높이만큼
  // 해당 페이지가 overflow하는 새 버그를 만들었다(실측: 폰트 로딩 지연
  // 수정(아래 run() 참고) 적용 후 p8/p11/p12/p18 네 페이지 모두 끝에
  // 1글자짜리 <p>가 남아 있었고, 그 페이지들이 정확히 overflow 목록에
  // 있었다 — p24는 별개로 완전히 해결됨). fit 초기값을 0으로 바꾸고,
  // "0자도 안 들어가면" 그 사실을 flow()에 정직하게 알리도록(p.innerHTML
  // 비움 + 0 반환) 수정한다 — flow() 쪽은 fit===0일 때 새 빈 페이지로
  // 넘어간 뒤 재시도하도록 처리한다(아래 flow() 수정 참고).
  function splitToFit(bd, head) {
    let lo = 1, hi = head.length, fit = 0;
    const p = bd.lastElementChild;
    while (lo <= hi) {
      const mid = (lo + hi) >> 1;
      p.innerHTML = DECO(head.slice(0, mid));
      if (over(bd)) { hi = mid - 1; } else { fit = mid; lo = mid + 1; }
    }
    if (fit === 0) { p.innerHTML = ''; return 0; }
    // 서로게이트 페어(이모지 등) 중간 절단 방지 — 필요한 경우만 한 글자 축소.
    if (fit > 1 && fit < head.length) {
      const code = head.charCodeAt(fit - 1);
      if (code >= 0xd800 && code <= 0xdbff) fit -= 1;
    }
    p.innerHTML = DECO(head.slice(0, fit));
    return fit;
  }

  function flow(blocks, mk) {
    let bd = mk();
    for (const b of groupChips(blocks)) {
      const e = blockToElement(b);
      bd.appendChild(e);
      if (!over(bd)) continue;
      if (e.className === 'tx') {
        bd.removeChild(e);
        const raw = e.dataset.raw;
        let sents = raw.match(/[^.?!]+[.?!]+["”’)]*\s*|[^.?!]+$/g) || [raw];
        let guard = 0;
        while (sents.length) {
          if (++guard > 10000) { throw new Error('flow(): 문단 배치 반복 한도 초과(무한 루프 방지 안전망) — raw_len=' + raw.length); }
          let p = document.createElement('p'); p.className = 'tx'; bd.appendChild(p);
          let put = 0, acc = '';
          for (let k = 0; k < sents.length; k++) {
            p.innerHTML = DECO(acc + sents[k]);
            if (over(bd)) { p.innerHTML = DECO(acc); break; }
            acc += sents[k]; put++;
          }
          if (put === 0) {
            // 선두 "문장" 조각이 현재 페이지에 안 들어가는 경우 — 문자
            // 단위로 강제 분할해 반드시 진행시킨다. splitToFit()이 0을
            // 반환하면(위 주석 참고) "현재 페이지에 이미 다른 내용이 있어서
            // 1글자도 안 들어간다"는 뜻이므로, 방금 만든 빈 <p>를 지우고
            // 완전히 새 빈 페이지로 넘어간 뒤에야 문자 단위 분할을
            // 시도한다(실측 버그 수정 — 위 splitToFit() 주석 참고).
            let fit = splitToFit(bd, sents[0]);
            if (fit === 0) {
              bd.removeChild(p);
              bd = mk(true);
              p = document.createElement('p'); p.className = 'tx'; bd.appendChild(p);
              fit = splitToFit(bd, sents[0]);
              if (fit === 0) { throw new Error('flow(): 완전히 빈 새 페이지에도 한 글자가 안 들어감(비정상) — raw_len=' + raw.length); }
            }
            const rest = sents[0].slice(fit);
            // [2026-12 실측 버그 수정 — "문장 하나만 있는 빈 페이지" 발생]
            // 사용자 실측 신고(6/13/18/23/24/27/38/42페이지 "페이지 부풀리기")를
            // 재현한 결과: splitToFit()이 방금 만든 새 페이지(mk(true))에 짧은
            // 선두 문장을 "통째로"(rest==='') 배치했는데도, 아래서 무조건
            // bd = mk(true)로 또 새 페이지를 만들어 버려 방금 그 페이지에는
            // 짧은 문장 하나만 남고 텅 비었다(실측: "둘째는 차 한 잔이에요."
            // 한 줄만 있는 페이지 — 나머지 문장들은 그 다음 새 페이지로
            // 밀려남). rest가 있을 때(부분 배치 — 이 페이지의 남은 공간을
            // 전부 소진한 것이 확실)만 새 페이지로 넘어가고, 문장 전체가
            // 통째로 들어간 경우(rest==='')는 같은 bd에 남은 여백이 있을 수
            // 있으므로 새 페이지를 강제하지 않고 같은 bd에서 계속 흐르게
            // 한다(다음 while 반복이 일반 경로로 자연스럽게 이어서 채운다).
            if (rest) {
              sents = [rest, ...sents.slice(1)];
              p.style.marginBottom = '0';
              bd = mk(true);
            } else {
              sents = sents.slice(1);
            }
            continue;
          }
          sents = sents.slice(put);
          if (sents.length) { p.style.marginBottom = '0'; bd = mk(true); }
        }
      } else { bd.removeChild(e); bd = mk(true); bd.appendChild(e); }
    }
  }

  // insert_infographic 필드(schema 정의, README §5 "본문 보완 6종")를
  // 블록 뒤에 실제 인포그래픽 HTML로 확장한다. [설계 결정 — infographics.js
  // 주석과 동일] 원본의 문장 정규식(KW) 대신, build-report-json.ts가
  // 해석 생성 단계에서 블록에 직접 붙인 id로 정확히 삽입한다.
  function expandInfographicInserts(blocks, kw) {
    const out = [];
    for (const b of blocks) {
      out.push(b);
      const id = typeof b === 'object' && !Array.isArray(b) ? b.insert_infographic : null;
      if (id && kw && kw[id]) out.push({ html: kw[id] });
    }
    return out;
  }

  // README §4 규칙6: 한자·한자 섞인 괄호 렌더 직전 일괄 제거(안전망).
  // "최종적으로는 해석 생성 단계에서 한자 없는 문장을 받는 것이 원칙"
  // (report.schema.json의 pillars.description "한글 간지만. 한자 금지"도
  // 동일 원칙) — 이 함수는 그 원칙이 어딘가에서 깨졌을 때를 대비한
  // 마지막 방어선일 뿐, 이 템플릿이 스스로 한자를 만들어 넣지 않는다.
  function stripHanja() {
    const w = document.createTreeWalker(document.getElementById('book'), NodeFilter.SHOW_TEXT);
    let n;
    while ((n = w.nextNode())) {
      const t = n.nodeValue;
      const c = t.replace(/\s*[(（][^()（）]*[\u4E00-\u9FFF][^()（）]*[)）]/g, '')
        .replace(/[\u4E00-\u9FFF]+[、,]?/g, '')
        .replace(/\s*—\s*$/, '').replace(/ {2,}/g, ' ');
      if (c !== t) n.nodeValue = c;
    }
  }

  // ---------- 페이지 뼈대 ----------
  const book = document.getElementById('book');
  let pno = 0; const secStart = {};

  function page(cls, secTitle, name, birthFooter) {
    pno++;
    const d = document.createElement('div'); d.className = 'pg ' + (cls || ''); d.id = 'p' + pno;
    if (!/cover/.test(cls || '')) {
      d.innerHTML = `<div class="hd"><span>귀인지도 · 도완녀 해석 리포트</span><span>${esc(secTitle || (name + ' 님'))}</span></div><div class="ft"><span>${esc(birthFooter || '')}</span><b>${String(pno).padStart(2, '0')}</b><span>${esc(secTitle || '')}</span></div>`;
    }
    const bd = document.createElement('div'); bd.className = 'bd'; d.appendChild(bd);
    book.appendChild(d);
    return bd;
  }

  // ---------- 챕터 띠(band) 이미지/제목 — README §3 "9개 챕터" 표.
  // 어느 챕터에 어느 일러스트·영문 부제를 쓰는지는 고정된 디자인
  // 결정(고객 데이터 아님) — 원본 ART/EN 배열을 그대로 가져온다. ----------
  const CHAPTER_ILLUST = ['hero', 'part2', 'part7', 'part3', 'part6', 'part4', 'part1', 'part5', 'part8'];
  const CHAPTER_EN = ['OPENING', 'WHO YOU ARE', 'FIVE ENERGIES', 'ABOUT MONEY', 'ABOUT WORK', 'PEOPLE & LOVE', 'ABOUT BODY', 'SEASONS OF LIFE', 'LAST WORDS'];
  const CHAPTER_ORD_KO = ['첫째', '둘째', '셋째', '넷째', '다섯째', '여섯째', '일곱째', '여덟째', '마지막'];
  const ART_DIR = '../saju/art/v3/';
  // 확정 시안(디자인 결정, README §3 괄호 설명) — 0=가, 1=나, 두 자리=첫머리+중간.
  const VAR = ['1', '1', '0', '0', '1', '10', '01', '10', '1'];

  // 2025-xx 수정: PDF 파이프라인 실측 결과 WebP→PDF 임베딩 시 Chromium이
  // PDF 네이티브 DCTDecode(JPEG) 필터를 쓰지 못해 무손실 비트맵으로
  // 재인코딩함을 확인 (hero.webp 333KB 소스가 PDF 내부에서 4.5MB로 팽창,
  // 동일 이미지의 무손실 PNG 재인코딩 결과(4.02MB)와 PDF 임베딩 크기가
  // 거의 동일함을 실측 확인 → WebP 압축이 완전히 버려짐이 확정적 근거).
  // JPEG는 PDF의 DCTDecode 필터에 직접 매핑되어 원본 압축 크기가 그대로
  // 유지됨을 동일 조건 실측으로 확인(631KB 소스 → PDF 633KB) — 따라서
  // PDF 파이프라인이 사용하는 모든 챕터 일러스트는 JPEG로 변환해 배치함.
  function artUrl(key) { return `${ART_DIR}${key}.jpg`; }

  // ---------- 사주팔자 기본 정보 카드 (주석 상단 설계 결정 참고) ----------
  function buildInfoCard(R) {
    const p = R.pillars || {};
    const P4 = [
      { k: '年', nm: '연주', g: p.year, note: '뿌리 · 어린 시절' },
      { k: '月', nm: '월주', g: p.month, note: '부모 · 사회' },
      { k: '日', nm: '일주', g: p.day, note: '나 · 배우자', me: true },
      { k: '時', nm: '시주', g: p.hour, note: '자녀 · 말년' },
    ];
    const pillarCards = P4.map(x => `<div style="text-align:center;padding:12px 6px;border-radius:8px;background:#fff9;border:1px solid var(--line2)${x.me ? ';border:2px solid var(--gold)' : ''}${!x.g ? ';border-style:dashed' : ''}"><div style="font-family:var(--font-mono);font-size:10px;letter-spacing:.16em;color:var(--muted)">${esc(x.nm)}</div><div style="font-weight:900;font-size:30px;line-height:1.2;margin:4px 0">${x.g ? esc(x.g.ganji_ko) : '시간 미상'}</div><div style="font-size:12px;color:var(--muted);margin-top:2px">${x.g && x.g.elements ? esc(x.g.elements) : ''}</div><div style="font-size:11.5px;color:var(--goldt);font-weight:700;margin-top:4px">${esc(x.note)}</div></div>`).join('');

    const dict = window.ELEMENT_DICT || {};
    const rows = [];
    const dm = R.daymaster;
    if (dm && dm.stem_ko && dm.element) {
      const kw = Array.isArray(dm.keywords) && dm.keywords.length ? dm.keywords.join(' · ') : '';
      rows.push(['일간 · 나를 뜻하는 글자', `${esc(dm.stem_ko)} · ${esc(dm.element)}${dm.image ? ' · ' + esc(dm.image) : ''}`, kw]);
    }
    const st = R.strength;
    if (st && st.label) {
      rows.push(['신강 · 신약', st.score != null ? `${esc(st.label)} (${st.score} / 100점)` : esc(st.label), '']);
    }
    const yEl = R.yongsin && R.yongsin.element;
    if (yEl && dict[yEl]) {
      rows.push(['용신 · 가장 필요한 기운', `${esc(yEl)} · ${esc(dict[yEl].color.split(' · ')[0])}`, esc(dict[yEl].food)]);
    }
    const hEl = R.heesin && R.heesin.element;
    if (hEl && dict[hEl]) {
      rows.push(['희신 · 돕는 기운', `${esc(hEl)} · 돕는 기운`, `${esc(hEl)}의 기운이 강해지는 시기가 선생님께 유리해요`]);
    }
    // 기신(R.gisin)·신살(R.sinsal_kr)은 schema 정의 필드가 아니다 —
    // build-report-json.ts가 실제로 채워 보내는 경우에만(엔진이 계산한
    // 값일 때만) 표시하고, 없으면 행 자체를 만들지 않는다(README §2
    // 규칙1 — 임의값으로 채우지 않는다).
    if (R.gisin && dict[R.gisin]) {
      rows.push(['기신 · 조심할 기운', `${esc(R.gisin)} · 조심할 기운`, '']);
    }
    const cur = R.daeun_current;
    if (cur && cur.ganji_ko) {
      rows.push(['지금의 큰 흐름 (대운)', `${esc(cur.ganji_ko)} · ${cur.start_year}년${cur.end_year ? '~' + cur.end_year + '년' : '~'}`, '']);
    }
    if (Array.isArray(R.sinsal_kr) && R.sinsal_kr.length) {
      rows.push(['타고난 별 (신살)', R.sinsal_kr.map(esc).join(' · '), '']);
    }

    const rowsHtml = rows.map(r => `<div style="display:grid;grid-template-columns:150px 150px 1fr;gap:10px;padding:9px 0;border-bottom:1px solid var(--line2);align-items:baseline"><span style="font-size:12.5px;color:var(--muted);font-weight:600">${esc(r[0])}</span><b style="font-size:14px">${r[1]}</b><span style="font-size:13px">${esc(r[2])}</span></div>`).join('');

    return `<div style="margin:4px 0 14px"><div style="font-weight:900;font-size:20px;margin-bottom:10px">사주팔자 기본 정보</div>
      <div style="display:grid;grid-template-columns:repeat(4,1fr);gap:8px">${pillarCards}</div>
      ${rows.length ? `<div style="margin-top:12px;border-top:1px solid var(--line2)">${rowsHtml}</div>` : ''}</div>`;
  }

  // ---------- 메인 렌더 ----------
  function render(R) {
    const profile = R.profile || {};
    const name = profile.name || '고객';
    const birthText = profile.birth_text || '';
    const sex = profile.sex || '';
    const footerBirth = `${name} 님${birthText ? ' · ' + birthText : ''}`;

    // 표지 — README §3 1행: "이름·생일만 가변"
    page('cover dark');
    const c = book.lastChild;
    c.insertAdjacentHTML('afterbegin', `<div class="frame"></div><div class="art"><img src="${artUrl('cover')}"></div><div class="ct"><div style="font-family:var(--font-mono);font-size:11px;letter-spacing:.5em;color:var(--gold)">GUIIN JIDO · DO WAN NYEO</div><div style="font-size:20px;font-weight:700;margin-top:16px;color:#B9B9B0">귀인지도 · 도완녀 해석 리포트</div><div style="font-weight:900;font-size:64px;letter-spacing:-.04em;margin-top:10px">${esc(name)} 님</div><div style="margin-top:16px;font-size:15px;color:#D9D4C6">${esc(birthText)}${sex ? ' · ' + esc(sex) : ''}</div><div style="margin-top:8px;font-family:var(--font-mono);font-size:10px;letter-spacing:.22em;color:#B9B9B0">도완녀 전속 해석 · 정통사주 엔진 실계산 기반</div></div>`);

    // 도완녀 소개 · 인생 이야기(고정) → 사주를 펼쳐 보다 · 리포트를 시작하며(가변)
    // → 사주팔자 기본 정보 카드. 순서는 README 페이지 구조표와 정확히 일치
    // (주석 상단 "front_fixed/front_custom 순서 결정" 참고 — 문자열 마커
    // 탐색에 의존하지 않는다).
    const frontFixed = Array.isArray(R.front_fixed) ? R.front_fixed : [];
    const frontCustom = Array.isArray(R.front_custom) ? R.front_custom : [];
    const infoHtml = buildInfoCard(R);
    const frontAll = [...frontFixed, ...frontCustom, { html: infoHtml }];
    if (frontAll.length > 1 || frontFixed.length || frontCustom.length) {
      flow(frontAll, () => page('', '도완녀 선생님', name, footerBirth));
    }

    // 목차
    const tb = page('', '목차', name, footerBirth);
    tb.innerHTML = `<div style="font-weight:900;font-size:34px;letter-spacing:-.03em">목차</div><div class="note" style="margin-bottom:18px">아홉 갈래로 선생님의 사주를 풀어 드립니다</div><div class="toc" id="toc"></div>`;

    // 9개 챕터
    const IG = (window.buildAllIG && window.buildAllIG(R)) || [];
    const KW = (window.buildKwInfographics && window.buildKwInfographics(R)) || {};
    const chapters = Array.isArray(R.chapters) ? R.chapters : [];
    chapters.forEach((s, i) => {
      let first = true;
      const rawBlocks = Array.isArray(s.blocks) ? s.blocks : [];
      const body = expandInfographicInserts(rawBlocks, KW);
      const mid = Math.max(1, Math.floor(body.length / 2));
      const sel = VAR[i] == null ? '10' : String(VAR[i]);
      const variants = IG[i] || [];
      const A = variants[+sel[0]] || variants[0] || null;
      const Bv = sel.length > 1 ? variants[+sel[1]] : null;
      const blocks = [
        ...(A ? [{ html: A }] : []),
        ...body.slice(0, mid),
        ...(Bv ? [{ html: Bv }] : []),
        ...body.slice(mid),
      ];
      secStart[i] = pno + 1;
      const illust = artUrl(CHAPTER_ILLUST[i] || CHAPTER_ILLUST[0]);
      flow(blocks, () => {
        if (first) {
          first = false;
          const b = page('op', s.title, name, footerBirth);
          b.parentNode.insertAdjacentHTML('afterbegin', `<div class="band"><img src="${illust}"><div class="t"><div class="k">${CHAPTER_ORD_KO[i] || ''} 이야기</div><div class="n">${esc(s.title || '')}</div></div></div>`);
          const hd = b.parentNode.querySelector('.hd');
          if (hd) hd.style.display = 'none';
          return b;
        }
        return page('', s.title, name, footerBirth);
      });
    });

    // [2026-12 사용자 요청 — "도완녀의 귀인지도 하면서 인장 같은 걸로
    // 마무리을 해야지"] 9개 챕터가 모두 끝난 뒤, 표지(.pg.dark)와 짝을
    // 이루는 전용 클로징 페이지를 추가한다 — 신규 디자인 요소이며 계산
    // 데이터에 의존하지 않는 고정 레이아웃(모든 고객 동일, 이름만
    // footerBirth로 하단에 노출). report.html의 .pg.seal 클래스(상단
    // 추가 CSS) 참고. 한자 글자는 쓰지 않는다(README §2 규칙2 "한자
    // 0자" — font-hanja는 Noto Serif KR 세리프 서체일 뿐, 실제 텍스트는
    // 전부 한글이므로 규칙 위반 아님).
    {
      // [emptyPages 오탐 방지] page()가 반환하는 bd(.bd 요소) 안에 직접
      // 콘텐츠를 채운다 — render-pdf.ts의 emptyPages 판정은 "cover"가
      // 아닌 페이지에서 bd.children.length===0이면 빈 페이지로 간주하므로
      // (위 .pg.dark 표지는 cover 클래스라 예외지만 이 인장 페이지는
      // 아니다), bd 바깥(outer page div)을 건드리는 대신 bd 자체를
      // flex 중앙정렬 컨테이너로 쓰고 그 안에 자식 요소들을 넣는다.
      const sp = page('seal dark', '', name, footerBirth);
      sp.parentNode.querySelector('.hd')?.remove();
      sp.parentNode.querySelector('.ft')?.remove();
      sp.style.cssText = 'position:absolute;inset:0;display:flex;align-items:center;justify-content:center;flex-direction:column;text-align:center;overflow:hidden';
      sp.innerHTML = `
        <div class="seal-mark">
          <div class="seal-ko">귀인</div>
          <div class="seal-sub">GUIIN JIDO</div>
        </div>
        <div class="seal-title">도완녀의 귀인지도</div>
        <div class="seal-line"></div>
        <div class="seal-note">${esc(name)} 님의 오늘까지 함께한 이 리포트가<br>앞으로의 걸음에 작은 지도 한 장이 되기를 바랍니다.</div>
        <div class="seal-sign">DO WAN NYEO · 도완녀</div>`;
    }

    // README §4 규칙6 안전망 실행 + 목차 번호 조립(한자 숫자 대신
    // 아라비아 숫자 — 상단 "★ 한자 확정 결정" 주석 참고)
    stripHanja();
    const toc = document.getElementById('toc');
    if (toc) {
      toc.innerHTML = chapters.map((s, i) => `<a href="#p${secStart[i]}"><span class="hz" style="font-family:var(--font-ui)">${String(i + 1).padStart(2, '0')}</span><span class="nm">${esc(s.title || '')}</span><span class="pp">P.${String(secStart[i]).padStart(2, '0')}</span></a>`).join('');
    }
  }

  // ---------- 진입점 ----------
  // README §6 step3: fetch 제거, window.__REPORT__를 읽는다. 디버깅
  // 편의로만 ?report=<url> 쿼리 폴백을 남긴다(운영 렌더는 항상 __REPORT__).
  function boot() {
    if (window.__REPORT__) { run(window.__REPORT__); return; }
    const qs = new URLSearchParams(location.search);
    const reportUrl = qs.get('report');
    if (reportUrl) {
      fetch(reportUrl).then(r => r.json()).then(run).catch(err => {
        document.body.insertAdjacentHTML('beforeend', `<pre style="color:#fff;background:#900;padding:16px">report.json 로드 실패: ${esc(String(err))}</pre>`);
      });
      return;
    }
    document.body.insertAdjacentHTML('beforeend', '<pre style="color:#fff;background:#900;padding:16px">window.__REPORT__ 가 없습니다 (render-pdf.ts가 주입해야 함)</pre>');
  }

  // [2025-xx 실측 버그 수정 #3 — 측정 시점 폰트 ≠ 최종 폰트로 인한 지연
  // overflow] fonts.css는 font-display:block이라 render(R)이 동기 실행되는
  // 시점에는 커스텀 웹폰트(Pretendard 등)가 아직 로드되지 않은 상태
  // (document.fonts.status==='loading')다 — 이 상태에서 flow()/over()가
  // 폴백 폰트 메트릭으로 페이지 분량을 측정·확정하고, 그 뒤 이벤트 루프가
  // 폰트 로딩 완료 콜백을 처리하며 실제 폰트로 교체(font-swap)되면
  // 재레이아웃이 일어나 이미 확정된 페이지의 줄바꿈이 바뀌어 overflow가
  // 발생함을 실측으로 확인했다(9장 "인생의 계절" p24: render() 동기 실행
  // 종료 시점 fontsStatus='loading'·scrollHeight=969(안 넘침) →
  // document.fonts.ready 콜백 시점 fontsStatus='loaded'·scrollHeight=1014
  // (45px 넘침), 동일 DOM에 대해 폰트 교체 하나만으로 재현). 측정
  // 시점의 폰트와 최종 렌더 시점의 폰트가 항상 같아야 하므로, render(R)을
  // 호출하기 전에 등록된 모든 FontFace를 명시적으로 로드하고 전부
  // 완료될 때까지 기다린다(document.fonts.ready 한 번만으로는 부족함을
  // 실측 확인 — load()를 먼저 명시적으로 트리거해야 ready가 그 요청들을
  // 포함해 resolve된다. 문자열 디스크립터 기반 document.fonts.load(...)는
  // 유니코드 레인지 등 매칭이 모호할 수 있어, 이미 등록된 FontFace 객체를
  // 직접 순회해 f.load()를 호출해 모호성을 없앴다).
  async function run(R) {
    await Promise.all([...document.fonts].map(f => f.load().catch(() => undefined)));
    render(R);
    // README §6 step4: headless Chromium이 폰트/이미지 로딩 완료를 기다린
    // 뒤 이 플래그를 폴링한다. document.fonts.ready + 모든 이미지 load는
    // render-pdf.ts(Playwright)가 page.evaluate로 별도 대기하므로, 여기서는
    // "DOM 조립(페이지네이션) 완료" 신호만 세운다.
    window.__READY__ = true;
  }

  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', boot);
  else boot();
})();
