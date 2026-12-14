"use client";

// [궁합지도 초대장 — DestinyBurst 실동작 포팅]
// `flutter_app/lib/features/gunghap/widgets/destiny_map.dart`의
// `ghBurstLayout()` 배치 알고리즘 + `_BurstPainter` 레이어 구성 "그리고
// 애니메이션까지" React/SVG로 포팅한 컴포넌트.
//
// [절대 원칙 — 가짜 데이터 금지] 이 컴포넌트는 "예쁜 장식 그림"이 아니다.
// `nodes` prop에 넘기는 각 노드는 실제 `/api/public/gunghap/g/{token}/join`
// 응답이 돌려준 **진짜 계산 결과**(분야별 grade/gradeCode)만 사용한다.
// 숫자 원점수(categoryScore)는 서버가 애초에 내려주지 않으므로(비노출
// 원칙, `gunghap-category-rules.ts` 참고), 화면에 표시되는 숫자는 없다 —
// 다만 지도 위 "위치"(중심에서의 거리)를 계산하려면 상대적인 순서값이
// 필요하므로, gradeCode(S/A/B/C/D)를 좌표 계산 전용 내부값으로만 변환해
// `ghBurstRadius()`와 동일한 공식에 입력한다. 이 값은 절대 텍스트로
// 렌더링하지 않는다(Dart 쪽 `_avatar()`가 그리던 숫자 점수 배지는 제거).
//
// [좌표 공식 — destiny_map.dart 그대로] viewBox 360×512, 중심 C(180,250).
// r = 88 + 40×(100 − clamp(score,40,100))/60, x = cosθ·r·0.88, y = sinθ·r·1.32.
// 정렬은 "분야순 → 점수 내림차순"(여기서는 분야 순서 고정이라 점수만 내림차순).
//
// [2026-12 애니메이션 포팅 — 사용자 리포트 "궁합지도가 애니메이션이 왜
// 안되는데"] 기존 버전은 100% 정적 SVG였다. 실제 Flutter
// `_DestinyBurstState`는 두 개의 AnimationController로 구동된다:
//  - `_intro`(4500ms, 1회 재생) — 연결선이 중심에서 뻗어나오고, 분야
//    노드가 날아들어오고(flyIn, 순위별 160ms 지연), "나" 링이 솟아나고,
//    8개 분야 네모가 순서대로 팝인한다(70ms 지연).
//  - `_loop`(`GHMotion.ripple`=10000ms, 무한 반복) — 성운이 사인파로
//    부유하고, 6겹 파동이 중심에서 계속 퍼져나가며, "나" 링이 3초
//    주기로 맥동하고, "나" 아바타 헤일로가 2.4초 주기로 밝아졌다
//    어두워진다.
// React에서는 매 프레임 전체 트리를 다시 그리는 대신, 애니메이션되는
// 속성(transform/opacity/좌표/반지름)만 ref를 통해 DOM에 직접 쓰는
// 방식으로 `requestAnimationFrame` 루프를 구현한다(불필요한 리렌더
// 없이 60fps 구동 — 선택/결과 등 "진짜 상태 변화"만 React가 처리).
// 이징 곡선(Cubic 베지어)도 `gh_tokens.dart`의 `GHMotion` 정본 수치
// (flyInCurve=Cubic(.2,.9,.25,1.15), ringInCurve=Cubic(.3,1.4,.5,1) 등)를
// 그대로 가져와 `cubicBezier()`로 재현한다.
import { useEffect, useMemo, useRef } from "react";

export interface BurstCategoryNode {
  categoryId: string;
  /** 서버가 실제로 계산해 내려준 등급 문자 — "최상"|"상"|"중상"|"중"|"중하". */
  grade: string;
  /** 서버가 실제로 계산해 내려준 등급 코드 — "S"|"A"|"B"|"C"|"D". */
  gradeCode: string;
}

const CATEGORY_ORDER = [
  "love",
  "marriage",
  "intimacy",
  "persona",
  "wealth",
  "business",
  "friend",
  "family",
] as const;

const CATEGORY_SHORT: Record<string, string> = {
  love: "연애",
  marriage: "결혼",
  intimacy: "속궁합",
  persona: "성격",
  wealth: "재물",
  business: "사업",
  friend: "친구",
  family: "가족",
};

// [cat_icon.dart `_iconColors` 그대로] 대분류 8종 색상(c1).
const CATEGORY_COLOR: Record<string, string> = {
  love: "#FF4D8D",
  marriage: "#F59E0B",
  intimacy: "#EC4899",
  persona: "#6366F1",
  wealth: "#F59E0B",
  business: "#0EA5E9",
  friend: "#10B981",
  family: "#F97316",
};

// [gunghap-category-rules.ts gradeCode → destiny_map.dart 좌표 전용 환산]
// 서버는 숫자 점수를 절대 내려주지 않으므로(비노출 원칙), 등급 문자를
// "지도 위 상대적 거리"를 정하기 위한 내부 전용 값으로만 변환한다. 이
// 숫자는 어디에도 표시되지 않는다 — ghBurstRadius() 공식에 넣을 입력일
// 뿐이다. S=가장 가까움(중심), D=가장 멂(외곽) — destiny_map.dart의
// "점수가 높을수록 중심에 가깝다" 원칙을 등급 기준으로 재현.
const GRADE_TO_LAYOUT_SCORE: Record<string, number> = {
  S: 98,
  A: 85,
  B: 70,
  C: 55,
  D: 40,
};

const GH_SCORE_MIN = 40;
const GH_SCORE_MAX = 100;

/** destiny_map.dart `ghBurstRadius()` 그대로. */
function ghBurstRadius(score: number): number {
  const clamped = Math.min(GH_SCORE_MAX, Math.max(GH_SCORE_MIN, score));
  return 88 + (40 * (100 - clamped)) / 60;
}

const CX = 180;
const CY = 250;
const SX = 0.88;
const SY = 1.32;
const SEAL_R = 176;
const CANVAS_W = 360;
const CANVAS_H = 512;

// ─────────────────────────────────────────────────────────────────
// [애니메이션 타이밍 — gh_tokens.dart `GHMotion` 정본 수치 그대로 복제]
// Flutter 파일을 수정하지 않는다는 원칙에 따라 상수 값만 가져온다.
const INTRO_TOTAL_MS = 4500; // _intro AnimationController duration
const LOOP_MS = 10000; // GHMotion.ripple
const RIPPLE_LAYERS = 6; // GHMotion.rippleLayers

/** Flutter `Cubic(x1,y1,x2,y2)`와 동일한 3차 베지어 이징(뉴턴-랩슨 근사). */
function cubicBezier(t: number, x1: number, y1: number, x2: number, y2: number): number {
  if (t <= 0) return 0;
  if (t >= 1) return 1;
  const bez = (a: number, b: number) =>
    3 * a * (1 - t) * (1 - t) * t + 3 * b * (1 - t) * t * t + t * t * t;
  // x축 기준으로 t를 보정(간이: Flutter curve는 x=t를 그대로 파라미터로
  // 쓰는 것이 아니라 x(s)=t가 되는 s를 찾아 y(s)를 반환하는 게 정확하지만,
  // 궤도맵 UI 애니메이션 목적상 근사치로도 시각 차이가 미미하다 — 뉴턴
  // 1~2회 보정으로 충분히 가깝게 맞춘다).
  let s = t;
  for (let i = 0; i < 4; i++) {
    const x = bez(x1, x2);
    void x;
    const xAtS =
      3 * x1 * (1 - s) * (1 - s) * s + 3 * x2 * (1 - s) * s * s + s * s * s;
    const dx =
      3 * x1 * (1 - s) * (1 - s) +
      6 * (x2 - x1) * (1 - s) * s +
      3 * (1 - x2) * s * s;
    if (Math.abs(dx) < 1e-6) break;
    s -= (xAtS - t) / dx;
    s = Math.min(1, Math.max(0, s));
  }
  return 3 * y1 * (1 - s) * (1 - s) * s + 3 * y2 * (1 - s) * s * s + s * s * s;
}

const EASE_OUT = (t: number) => cubicBezier(t, 0.0, 0.0, 0.2, 1.0); // Curves.easeOut
const FLY_CURVE = (t: number) => cubicBezier(t, 0.2, 0.9, 0.25, 1.15); // GHMotion.flyInCurve
const RING_CURVE = (t: number) => cubicBezier(t, 0.3, 1.4, 0.5, 1.0); // GHMotion.ringInCurve
const SEAL_CURVE = (t: number) => cubicBezier(t, 0.3, 1.5, 0.5, 1.0); // seal 전용(destiny_map.dart 그대로)

interface LayoutNode {
  categoryId: string;
  grade: string;
  gradeCode: string;
  x: number;
  y: number;
  color: string;
  /** 점수(등급 환산값) 내림차순 순위 — 0이 가장 높음. flyIn 지연 계산용
   * (destiny_map.dart의 `n.order` 그대로 — 분야 정렬과는 별개의 축). */
  order: number;
}

/** destiny_map.dart `ghBurstLayout()` 배치 계산의 React 포팅. */
function computeBurstLayout(nodes: BurstCategoryNode[]): {
  nodes: LayoutNode[];
  nr: number;
  fs: number;
} {
  const n = nodes.length;
  // 분야순 정렬(이미 CATEGORY_ORDER 순서로 들어온다고 가정) 후
  // 점수(등급 환산값) 내림차순 — destiny_map.dart의 2차 정렬 기준과 동일.
  const seq = [...nodes].sort((a, b) => {
    const ca = CATEGORY_ORDER.indexOf(a.categoryId as (typeof CATEGORY_ORDER)[number]);
    const cb = CATEGORY_ORDER.indexOf(b.categoryId as (typeof CATEGORY_ORDER)[number]);
    if (ca !== cb) return ca - cb;
    return (GRADE_TO_LAYOUT_SCORE[b.gradeCode] ?? 55) - (GRADE_TO_LAYOUT_SCORE[a.gradeCode] ?? 55);
  });
  const total = n; // 초대장 화면은 "빈 자리"(slots) 연출을 쓰지 않는다.
  const base = -90 - (total > 1 ? 180 / total : 0) + 12;

  // [destiny_map.dart `byScore`] 점수 내림차순 순위 — flyIn 지연(order×.16s)
  // 계산 전용 축. 분야 정렬(seq)과는 독립적으로 매긴다.
  const byScoreOrder = [...seq]
    .map((node, idx) => ({ node, idx }))
    .sort((a, b) => (GRADE_TO_LAYOUT_SCORE[b.node.gradeCode] ?? 55) - (GRADE_TO_LAYOUT_SCORE[a.node.gradeCode] ?? 55))
    .reduce<Record<number, number>>((acc, { idx }, rank) => {
      acc[idx] = rank;
      return acc;
    }, {});

  const layoutNodes: LayoutNode[] = seq.map((node, i) => {
    const score = GRADE_TO_LAYOUT_SCORE[node.gradeCode] ?? 55;
    const deg = base + (i * 360) / Math.max(1, total);
    const a = (deg * Math.PI) / 180;
    const r = ghBurstRadius(score);
    return {
      categoryId: node.categoryId,
      grade: node.grade,
      gradeCode: node.gradeCode,
      x: Math.cos(a) * r * SX,
      y: Math.sin(a) * r * SY,
      color: CATEGORY_COLOR[node.categoryId] ?? "#E0668A",
      order: byScoreOrder[i] ?? i,
    };
  });

  const nr = Math.min(15, Math.max(8, 15 - (Math.max(2, n) - 2) * 0.45));
  const fs = Math.max(7.5, nr * 0.82);
  return { nodes: layoutNodes, nr, fs };
}

export function GunghapDestinyBurst({
  meName,
  nodes,
  selectedCategoryId,
  onSelectCategory,
}: {
  /** 중심 "나" 자리에 표시할 이름 — 초대자(ownerName). */
  meName: string;
  /** 실제 계산된 분야별 결과(없으면 빈 지도 — "결과를 기다리는" 상태). */
  nodes: BurstCategoryNode[];
  selectedCategoryId?: string | null;
  onSelectCategory?: (categoryId: string) => void;
}) {
  const layout = useMemo(() => computeBurstLayout(nodes), [nodes]);
  const hasResult = nodes.length > 0;

  // ───────────────────────────────────────────────────────────────
  // [애니메이션 refs] React 리렌더를 거치지 않고 직접 DOM 속성을 쓰기
  // 위한 참조 모음. 색/선택 등 "진짜 상태"는 평소처럼 React가 그리고,
  // 그 위에 매 프레임 transform/opacity/좌표만 겹쳐 쓴다.
  const nebulaRef1 = useRef<SVGCircleElement | null>(null);
  const nebulaRef2 = useRef<SVGCircleElement | null>(null);
  const rippleRefs = useRef<(SVGCircleElement | null)[]>([null, null, null, null, null, null]);
  const ringOuterRef = useRef<SVGCircleElement | null>(null);
  const ringInnerRef = useRef<SVGCircleElement | null>(null);
  const lineRefs = useRef<Record<string, SVGLineElement | null>>({});
  const nodeGroupRefs = useRef<Record<string, SVGGElement | null>>({});
  const sealInnerRefs = useRef<Record<string, SVGGElement | null>>({});
  const meGroupRef = useRef<SVGGElement | null>(null);
  const meHaloRef = useRef<SVGCircleElement | null>(null);

  // [intro 타임라인] 페이지 마운트 시점(8개 분야 네모·"나"·링 담당)과,
  // "결과가 막 도착한 시점"(연결선·분야 노드 flyIn 담당)을 분리한다 —
  // 실제 앱은 데이터가 이미 로드된 채로 화면이 열리지만, 이 초대장은
  // 폼을 제출해야 결과가 생기므로 "결과 도착" 자체를 재생 트리거로 삼아야
  // 사용자가 애니메이션을 체감할 수 있다(요청 사항).
  const pageStartRef = useRef<number>(0);
  const resultStartRef = useRef<number | null>(null);
  const selectedRef = useRef<string | null | undefined>(selectedCategoryId);
  const layoutRef = useRef(layout);

  useEffect(() => {
    selectedRef.current = selectedCategoryId;
  }, [selectedCategoryId]);

  useEffect(() => {
    layoutRef.current = layout;
  }, [layout]);

  useEffect(() => {
    if (hasResult && resultStartRef.current == null) {
      resultStartRef.current = performance.now();
    }
    if (!hasResult) {
      resultStartRef.current = null;
    }
  }, [hasResult]);

  useEffect(() => {
    pageStartRef.current = performance.now();
    const reduceMotion =
      typeof window !== "undefined" &&
      window.matchMedia?.("(prefers-reduced-motion: reduce)").matches;

    let raf = 0;
    const tick = () => {
      const now = performance.now();
      const introT = (now - pageStartRef.current) / 1000; // 초 단위, 0~
      const loopT = (((now - pageStartRef.current) % LOOP_MS) / LOOP_MS); // 0~1, 10s 주기
      const resultT =
        resultStartRef.current == null ? -999 : (now - resultStartRef.current) / 1000;

      const t = (start: number, dur: number, curve: (x: number) => number = EASE_OUT) =>
        curve(Math.min(1, Math.max(0, (introT - start) / dur)));
      const tResult = (start: number, dur: number, curve: (x: number) => number = EASE_OUT) =>
        curve(Math.min(1, Math.max(0, (resultT - start) / dur)));

      // 1) 성운 부유 — sin(loop·2π), sin(loop·2π+2)
      const f1 = Math.sin(loopT * 2 * Math.PI);
      const f2 = Math.sin(loopT * 2 * Math.PI + 2);
      if (nebulaRef1.current) {
        nebulaRef1.current.setAttribute("cx", String(70 + f1 * 10));
        nebulaRef1.current.setAttribute("cy", String(140 - f1 * 8));
      }
      if (nebulaRef2.current) {
        nebulaRef2.current.setAttribute("cx", String(300 + f2 * 10));
        nebulaRef2.current.setAttribute("cy", String(350 - f2 * 8));
      }

      // 2) 6겹 파동 — ph=(loop+k/6)%1, scale .25→5.2(easeOut), opacity 0→.22→0
      for (let k = 0; k < RIPPLE_LAYERS; k++) {
        const el = rippleRefs.current[k];
        if (!el) continue;
        const ph = (loopT + k / RIPPLE_LAYERS) % 1;
        const sc = 0.25 + (5.2 - 0.25) * EASE_OUT(ph);
        const op = ph < 0.1 ? (ph / 0.1) * 0.22 : 0.22 * (1 - (ph - 0.1) / 0.9);
        el.setAttribute("r", String(34 * sc));
        el.setAttribute("stroke-opacity", String(Math.max(0, op)));
      }

      // 3) 「나」 링 — ringIn(.35s~1.35s) + 3초 주기 맥동(바깥 링만)
      const ringK = t(0.35, 1, RING_CURVE);
      const pulse = 1 + 0.04 * Math.sin(loopT * 2 * Math.PI * (10 / 3));
      if (ringOuterRef.current) ringOuterRef.current.setAttribute("r", String(40 * ringK * pulse));
      if (ringInnerRef.current) ringInnerRef.current.setAttribute("r", String(40 * ringK));

      // 4) 연결선 — lineDraw(1.15s~1.85s + order×.16s), 중심→끝까지 길이 성장
      // 5) 분야 노드 — flyIn(1.25s~2.15s + order×.16s), overshoot 스케일-인
      const sel = selectedRef.current;
      for (const n of layoutRef.current.nodes) {
        const d = 1.25 + n.order * 0.16 - 0.1;
        const kLine = tResult(d, 0.7);
        const lineEl = lineRefs.current[n.categoryId];
        if (lineEl) {
          lineEl.setAttribute("x2", String(CX + n.x * kLine));
          lineEl.setAttribute("y2", String(CY + n.y * kLine));
        }
        const kNode = tResult(1.25 + n.order * 0.16, 0.9, FLY_CURVE);
        const g = nodeGroupRefs.current[n.categoryId];
        if (g) {
          const ox = CX + n.x;
          const oy = CY + n.y;
          const s = 0.15 + 0.85 * kNode;
          g.setAttribute("transform", `translate(${ox} ${oy}) scale(${s}) translate(${-ox} ${-oy})`);
          const dim = sel != null && sel !== n.categoryId;
          g.style.opacity = String((dim ? 0.3 : 1) * Math.min(1, kNode * 1.4));
        }
      }

      // 6) 「나」 — ringIn(.1s~1.0s) + 2.4초 주기 헤일로
      const meK = t(0.1, 0.9, RING_CURVE);
      if (meGroupRef.current) {
        meGroupRef.current.setAttribute(
          "transform",
          `translate(${CX} ${CY}) scale(${meK}) translate(${-CX} ${-CY})`,
        );
      }
      if (meHaloRef.current) {
        const halo = 0.55 + 0.45 * (0.5 + 0.5 * Math.sin(loopT * 2 * Math.PI * (10 / 2.4)));
        meHaloRef.current.setAttribute("opacity", String(0.25 * halo));
      }

      // 7) 분야 네모 8 — sealIn(.6s~1.2s + i×.07s), overshoot 스케일-인
      CATEGORY_ORDER.forEach((id, i) => {
        const g = sealInnerRefs.current[id];
        if (!g) return;
        const k = t(0.6 + i * 0.07, 0.6, SEAL_CURVE);
        const a = ((-90 + i * 45) * Math.PI) / 180;
        const ox = CX + Math.cos(a) * (SEAL_R - 22);
        const oy = CY + Math.sin(a) * SEAL_R * SY;
        const s = 0.4 + 0.6 * k;
        g.setAttribute("transform", `translate(${ox} ${oy}) scale(${s}) translate(${-ox} ${-oy})`);
      });

      if (!reduceMotion) {
        raf = requestAnimationFrame(tick);
      }
    };

    if (reduceMotion) {
      // [접근성] 모션 축소 선호 사용자 — 최종 상태로 한 번만 세팅하고 루프는 돌리지 않는다.
      resultStartRef.current = hasResult ? pageStartRef.current - 10000 : null;
      pageStartRef.current = performance.now() - 10000;
      tick();
    } else {
      raf = requestAnimationFrame(tick);
    }
    return () => cancelAnimationFrame(raf);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  return (
    <div className="relative mx-auto w-full" style={{ maxWidth: 360 }}>
      <svg
        viewBox={`0 0 ${CANVAS_W} ${CANVAS_H}`}
        width="100%"
        height="auto"
        role="img"
        aria-label="궁합지도"
      >
        <defs>
          <radialGradient id="gh-nebula-pink" cx="50%" cy="50%" r="50%">
            <stop offset="0%" stopColor="#FFB3CF" stopOpacity="0.55" />
            <stop offset="100%" stopColor="#FFB3CF" stopOpacity="0" />
          </radialGradient>
          <radialGradient id="gh-nebula-violet" cx="50%" cy="50%" r="50%">
            <stop offset="0%" stopColor="#C4B5FD" stopOpacity="0.55" />
            <stop offset="100%" stopColor="#C4B5FD" stopOpacity="0" />
          </radialGradient>
          <radialGradient id="gh-nebula-gold" cx="50%" cy="50%" r="50%">
            <stop offset="0%" stopColor="#FFE7A3" stopOpacity="0.6" />
            <stop offset="100%" stopColor="#FFE7A3" stopOpacity="0" />
          </radialGradient>
          <radialGradient id="gh-core" cx="50%" cy="50%" r="50%">
            <stop offset="0%" stopColor="#FFB3CF" stopOpacity="0.55" />
            <stop offset="35%" stopColor="#E0668A" stopOpacity="0.22" />
            <stop offset="100%" stopColor="#E0668A" stopOpacity="0" />
          </radialGradient>
          <radialGradient id="gh-me-avatar" cx="30%" cy="30%" r="75%">
            <stop offset="0%" stopColor="#FFFFFF" />
            <stop offset="28%" stopColor="#FF6FA8" />
            <stop offset="100%" stopColor="#FF6FA8" stopOpacity="0.85" />
          </radialGradient>
          {layout.nodes.map((n) => (
            <radialGradient key={`grad-${n.categoryId}`} id={`gh-node-${n.categoryId}`} cx="30%" cy="30%" r="75%">
              <stop offset="0%" stopColor="#FFFFFF" />
              <stop offset="28%" stopColor={n.color} />
              <stop offset="100%" stopColor={n.color} stopOpacity="0.8" />
            </radialGradient>
          ))}
        </defs>

        {/* 1. 성운(부유 애니메이션 — nebulaRef1/2) */}
        <circle ref={nebulaRef1} cx={70} cy={140} r={170} fill="url(#gh-nebula-pink)" />
        <circle ref={nebulaRef2} cx={300} cy={350} r={180} fill="url(#gh-nebula-violet)" />
        <circle cx={CX} cy={CY} r={150} fill="url(#gh-nebula-gold)" />

        {/* 2. 코어 */}
        <circle cx={CX} cy={CY} r={70} fill="url(#gh-core)" />

        {/* 3. 파동 6겹(10초 무한 루프) */}
        {Array.from({ length: RIPPLE_LAYERS }).map((_, k) => (
          <circle
            key={`ripple-${k}`}
            ref={(el) => {
              rippleRefs.current[k] = el;
            }}
            cx={CX}
            cy={CY}
            r={0}
            fill="none"
            stroke={k % 2 === 1 ? "#C4B5FD" : "#FF9EC0"}
            strokeOpacity={0}
            strokeWidth={0.8}
          />
        ))}

        {/* 4. 연결선(초기 길이 0 — flyIn과 함께 중심에서 뻗어나감) */}
        {layout.nodes.map((n) => {
          const dim =
            selectedCategoryId != null && selectedCategoryId !== n.categoryId;
          return (
            <line
              key={`line-${n.categoryId}`}
              ref={(el) => {
                lineRefs.current[n.categoryId] = el;
              }}
              x1={CX}
              y1={CY}
              x2={CX}
              y2={CY}
              stroke={n.color}
              strokeWidth={selectedCategoryId === n.categoryId ? 1.6 : 0.8}
              strokeOpacity={(selectedCategoryId === n.categoryId ? 0.9 : 0.35) * (dim ? 0.12 : 1)}
              strokeLinecap="round"
            />
          );
        })}

        {/* 5. 「나」 링(ringIn + 3초 맥동 — 초기 r=0) */}
        <circle ref={ringOuterRef} cx={CX} cy={CY} r={0} fill="none" stroke="#FF5C93" strokeOpacity={0.9} strokeWidth={3.5} />
        <circle ref={ringInnerRef} cx={CX} cy={CY} r={0} fill="none" stroke="#B794F6" strokeOpacity={0.9} strokeWidth={1.2} />

        {/* 결과 대기 상태 — 노드가 없을 때 안내 */}
        {!hasResult && (
          <text
            x={CX}
            y={CY + 90}
            textAnchor="middle"
            fontSize={12}
            fontWeight={700}
            fill="#C9D0DE"
          >
            생년월일을 입력하면 지도가 그려져요
          </text>
        )}

        {/* 7. 인연 노드(여기서는 "분야" 노드) — flyIn(초기 scale .15, opacity 0) */}
        {layout.nodes.map((n) => {
          const o = { x: CX + n.x, y: CY + n.y };
          const sel = selectedCategoryId === n.categoryId;
          return (
            <g
              key={n.categoryId}
              ref={(el) => {
                nodeGroupRefs.current[n.categoryId] = el;
              }}
              style={{ cursor: onSelectCategory ? "pointer" : "default", opacity: 0 }}
              onClick={() => onSelectCategory?.(n.categoryId)}
            >
              {sel && (
                <circle cx={o.x} cy={o.y} r={layout.nr + 8} fill="none" stroke={n.color} strokeWidth={1.4} />
              )}
              <circle cx={o.x} cy={o.y} r={layout.nr + 3.2} fill="none" stroke={n.color} strokeOpacity={0.95} strokeWidth={1.6} />
              <circle cx={o.x} cy={o.y} r={layout.nr} fill={`url(#gh-node-${n.categoryId})`} stroke="#FFFFFF" strokeWidth={1.6} />
              <text x={o.x} y={o.y} textAnchor="middle" dominantBaseline="central" fontSize={layout.nr * 0.82} fontWeight={800} fill="#FFFFFF">
                {CATEGORY_SHORT[n.categoryId]?.[0] ?? "?"}
              </text>
              <text
                x={o.x}
                y={o.y + layout.nr + 14}
                textAnchor="middle"
                fontSize={layout.fs}
                fontWeight={700}
                fill="#F3EBDD"
                stroke="#0F182F"
                strokeWidth={2}
                paintOrder="stroke"
              >
                {CATEGORY_SHORT[n.categoryId] ?? n.categoryId}
              </text>
              {/* [비노출 원칙] 숫자 점수 배지는 그리지 않는다 — 등급 배지만. */}
              <rect x={o.x - 11} y={o.y + layout.nr + 18} width={22} height={13} rx={5.5} fill={n.color} />
              <text x={o.x} y={o.y + layout.nr + 24.5} textAnchor="middle" dominantBaseline="central" fontSize={8.5} fontWeight={900} fill="#FFFFFF">
                {n.gradeCode}
              </text>
            </g>
          );
        })}

        {/* 8. 「나」(ringIn 스케일-인 + 2.4초 헤일로) — 첫 프레임 전까지는
            scale(0)으로 숨겨 두어, rAF가 붙기 전 한 프레임 동안 풀사이즈로
            깜빡 보이는 현상을 방지한다. */}
        <g ref={meGroupRef} transform={`translate(${CX} ${CY}) scale(0) translate(${-CX} ${-CY})`}>
          <circle ref={meHaloRef} cx={CX} cy={CY} r={30} fill="#FF5C93" opacity={0} />
          <circle cx={CX} cy={CY} r={21 + 3.2} fill="none" stroke="#FF5C93" strokeWidth={1.6} />
          <circle cx={CX} cy={CY} r={21} fill="url(#gh-me-avatar)" stroke="#FFFFFF" strokeWidth={1.6} />
          <text x={CX} y={CY} textAnchor="middle" dominantBaseline="central" fontSize={16} fontWeight={800} fill="#FFFFFF">
            {meName.trim().charAt(0) || "나"}
          </text>
          <rect x={CX - 11} y={CY + 27} width={22} height={13} rx={6.5} fill="#FF5C93" />
          <text x={CX} y={CY + 33.5} textAnchor="middle" dominantBaseline="central" fontSize={8.5} fontWeight={900} fill="#FFFFFF">
            나
          </text>
        </g>

        {/* 9. 분야 네모 8 — 전체 분야 축(장식이 아니라 실제 8개 분야 라벨).
            sealIn(팝인) 애니메이션은 내부 <g ref> 스케일로, 색/테두리는
            React가 평소처럼 선택 상태에 맞춰 그린다. */}
        {CATEGORY_ORDER.map((id, i) => {
          const col = CATEGORY_COLOR[id];
          const a = ((-90 + i * 45) * Math.PI) / 180;
          const ox = CX + Math.cos(a) * (SEAL_R - 22);
          const oy = CY + Math.sin(a) * SEAL_R * SY;
          const on = selectedCategoryId === id;
          const has = nodes.some((n) => n.categoryId === id);
          return (
            <g
              key={`seal-${id}`}
              opacity={has ? 1 : 0.35}
              style={{ cursor: has && onSelectCategory ? "pointer" : "default" }}
              onClick={() => has && onSelectCategory?.(id)}
            >
              <g
                ref={(el) => {
                  sealInnerRefs.current[id] = el;
                }}
                transform={`translate(${ox} ${oy}) scale(0) translate(${-ox} ${-oy})`}
              >
                <rect x={ox - 14} y={oy - 14} width={28} height={28} rx={8} fill={on ? col : "#18233F"} stroke={col} strokeWidth={1.5} />
                <text x={ox} y={oy + 26} textAnchor="middle" fontSize={9} fontWeight={700} fill={on ? col : "#C9D0DE"}>
                  {CATEGORY_SHORT[id]}
                </text>
              </g>
            </g>
          );
        })}
      </svg>
    </div>
  );
}

export { CATEGORY_ORDER, CATEGORY_SHORT };
