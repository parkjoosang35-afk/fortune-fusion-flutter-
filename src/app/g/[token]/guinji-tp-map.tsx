"use client";

// [2026-12, "귀인지도 초대장도 앱 메인 디자인 그대로" 포팅]
// `lib/features/guinji/widgets/guinji_layout.dart`의 `tpPlace()`(v5 "심야의
// 신전" 지도 배치 알고리즘)와 `guinji_animated_graph.dart`
// (`GuinjiAnimatedRelationGraph`)의 시각 언어를 웹(SVG)으로 이식한다.
// 기존 `guinji-orbit-map.tsx`(동심원 궤도 — 구버전 "아이보리+로즈골드"
// 디자인 시절 신설된 웹 전용 컴포넌트)를 대체한다 — 앱 메인은 이미
// 동심원이 아니라 "관계유형별 고정 60도 방향 + 점수 기반 거리"로 흩뿌리는
// 산점도 배치를 쓰고 있어(v5 핸드오프), 웹도 같은 모양으로 맞춘다.
//
// [비식별 원칙 — 기존 orbit-map과 동일한 제약 계승] 이 익명 랜딩페이지는
// 멤버 개별 점수를 서버로부터 받지 않는다(mapSummary.counts는 유형별
// 집계만 제공 — `join/route.ts` 참고). 따라서 "실제 점수 기반 거리"를
// 그대로 재현할 수는 없다 — 대신 같은 유형 안에서는 `tpPlace()`와 동일한
// 공식(고정 60도 섹터 + 섹터 내 지그재그 스프레드)으로 점을 배치하되,
// 거리(k)는 같은 유형 내에서 보기 좋게 고르게 분산시키는 값을 쓴다
// (실제 케미 점수를 대신 추정하지 않는다 — 어디까지나 레이아웃 전용 값).
// 방금 참여한 본인(self)만 정확한 relationType으로 유형을 알 수 있으므로,
// 해당 유형 섹터 안에서 가장 중심에 가까운 자리(k 최솟값)를 차지해
// "막 들어온 사람이 지도 가까이에 보인다"는 느낌을 재현한다.
import { useEffect, useRef, useState } from "react";
import { GM, GM_TYPE_COLOR, GM_TYPE_ORDER } from "./guinji-gm-theme";

// [2026-12, "전체교체" — 새 패키지 InviteMap.jsx의 코멧/충격파 착지
// 애니메이션 이식] 좌표 공식(posOf)이 이 파일의 tpPos()와 사실상 동일해
// (rx=62+k*76, ry=78+k*118) 좌표 재계산 없이 애니메이션만 얹을 수 있음을
// 확인했다. 이 페이지 기존 관행(relation-network-graph.tsx/guinji-orbit-
// map.tsx)대로 외부 CSS 파일을 새로 만들지 않고, SVG 네이티브 SMIL
// <animate>로 "위에서 뚝 떨어지는 별 → 착지 지점 충격파" 1회성 연출을
// 구현한다(React state로 1회만 트리거하고 끝나면 DOM에서 제거한다 —
// 반복 재생/루프 없음, self가 처음 생길 때만 보인다).
const LANDING_DURATION_MS = 1500;

// `guinji_layout.dart`의 고정 캔버스 상수 그대로.
const CANVAS_W = 390;
const CANVAS_H = 520;
const CENTER_X = 195;
const CENTER_Y = 262;
const OWNER_RADIUS = 32;
// `guinji-temple.jsx`/`guinji_layout.dart`의 `tpTypeLegendPos()` 공식
// (`lx=TCX+cos(la)*176, ly=TCY+sin(la)*240`) 그대로.
const SEAL_RING_RX = 176;
const SEAL_RING_RY = 240;
const SEAL_SIZE = 30;

// [2026-12, "귀인지도도 영상(궁합지도)처럼 그대로 만들면 돼" — 사용자
// 재지시 반영] `guinji_layout.dart`의 `guinjiTpSlots`(8개 "빈 자리 별" —
// 엄마/절친/연인/동료/아빠/선배/형제자매/친구) 데이터를 1:1 그대로
// 옮긴다. 값 변경 금지 — label/hint/angleDeg/k 전부 Dart 원본과 동일.
const GUINJI_TP_SLOTS: { label: string; hint: string; angleDeg: number; k: number }[] = [
  { label: "엄마", hint: "가장 가까운 사람", angleDeg: -90, k: 0.45 },
  { label: "절친", hint: "오래 곁에 있을 사람", angleDeg: -38, k: 0.85 },
  { label: "연인", hint: "마음이 가는 사람", angleDeg: 8, k: 0.55 },
  { label: "동료", hint: "매일 마주치는 사람", angleDeg: 55, k: 0.95 },
  { label: "아빠", hint: "말보다 마음인 사람", angleDeg: 100, k: 0.5 },
  { label: "선배", hint: "먼저 길을 걸어 본 사람", angleDeg: 148, k: 0.9 },
  { label: "형제·자매", hint: "함께 자란 사람", angleDeg: 192, k: 0.55 },
  { label: "친구", hint: "편하게 웃는 사이", angleDeg: 236, k: 0.92 },
];
// `guinji_layout.dart`의 `tpSlotTotal = 8`과 동일.
const TP_SLOT_TOTAL = 8;

export interface SelfNode {
  name: string;
  relationType: string;
}

export interface TpCountItem {
  key: string;
  label: string;
  hanja: string;
  color: string;
  count: number;
}

function deg2rad(deg: number) {
  return (deg * Math.PI) / 180;
}

/** `tpPlace()`의 `pos()` 공식 그대로 — k(0~1, 0=중심에 가장 가까움)와
 * 각도(도)로 좌표를 계산한다. */
function tpPos(angleDeg: number, k: number) {
  const rx = 62 + k * 76;
  const ry = 78 + k * 118;
  const a = deg2rad(angleDeg);
  return { x: CENTER_X + Math.cos(a) * rx, y: CENTER_Y + Math.sin(a) * ry };
}

interface DotNode {
  x: number;
  y: number;
  color: string;
  label: string;
  isSelf: boolean;
  name?: string;
}

function buildDots(counts: TpCountItem[], self?: SelfNode | null): DotNode[] {
  const byKey = new Map(counts.map((c) => [c.key, c]));
  const dots: DotNode[] = [];

  GM_TYPE_ORDER.forEach((type, typeIndex) => {
    const item = byKey.get(type);
    if (!item) return;
    const base = typeIndex * 60 - 90; // tpPlace() base = k*60-90
    const isSelfType = self?.relationType === type;
    const anonymousCount = isSelfType ? Math.max(0, item.count - 1) : item.count;
    if (anonymousCount === 0 && !isSelfType) return;

    // 본인은 섹터 중앙·가장 중심 가까운 자리(k 최솟값 0.12)에 고정 배치.
    if (isSelfType && self) {
      const { x, y } = tpPos(base, 0.12);
      dots.push({ x, y, color: item.color, label: item.hanja, isSelf: true, name: self.name });
    }

    // 익명 점들 — `tpPlace()`의 지그재그 스프레드(최대 ±22도) + 거리(k)를
    // 고르게 분산(0.35~1.0 구간, 레이아웃 전용 추정값)해 섹터 안을 채운다.
    const n = anonymousCount;
    for (let i = 0; i < n; i++) {
      const spread = n > 1 ? ((i % 2 === 1 ? 1 : -1) * Math.ceil(i / 2)) / Math.max(1, Math.ceil((n - 1) / 2)) * 22 : 0;
      const k = n > 1 ? 0.35 + (0.65 * i) / (n - 1) : 0.55;
      const { x, y } = tpPos(base + spread, k);
      dots.push({ x, y, color: item.color, label: item.hanja, isSelf: false });
    }
  });

  return dots;
}

/** `guinji_animated_graph.dart`의 `_paintEmptySlots()`(1443~1514행) 포팅.
 * 실제 앱은 `people.map((p) => p.name)`으로 이미 채워진 자리를 걸러내지만,
 * 이 익명 랜딩페이지는 멤버 개별 이름을 서버로부터 받지 않으므로(비식별
 * 원칙) 그 필터는 재현할 수 없다 — 대신 "총 인원수(total)"만큼 앞에서부터
 * 자리를 채운 것으로 간주하고, 남은 `8 - total`개의 빈 자리를 그대로
 * 순서대로 보여준다(방금 참여한 self가 있으면 본인 유형 자리 하나가 이미
 * 채워졌다고 보는 것과 동일한 결의 근사치). */
function buildEmptySlots(total: number) {
  const remaining = Math.max(0, TP_SLOT_TOTAL - total);
  return GUINJI_TP_SLOTS.slice(0, remaining);
}

export function GuinjiTpMap({
  ownerName,
  counts,
  self,
}: {
  ownerName: string;
  counts: TpCountItem[];
  self?: SelfNode | null;
}) {
  const total = counts.reduce((sum, c) => sum + c.count, 0);
  const dots = buildDots(counts, self);
  const byKey = new Map(counts.map((c) => [c.key, c]));
  const emptySlots = buildEmptySlots(total);

  // [착지 애니메이션] self가 null→값으로 바뀌는 "최초 1회"만 코멧+충격파를
  // 재생한다. 이미 self가 있는 상태로 마운트되거나(새로고침 등) 그 이후
  // counts만 갱신되는 경우는 재생하지 않는다 — 과거 landedRef가 있으면
  // 건너뛴다.
  const prevSelfRef = useRef<SelfNode | null | undefined>(undefined);
  const [landing, setLanding] = useState(false);
  useEffect(() => {
    const prev = prevSelfRef.current;
    if (!prev && self) {
      setLanding(true);
      const t = window.setTimeout(() => setLanding(false), LANDING_DURATION_MS);
      prevSelfRef.current = self;
      return () => window.clearTimeout(t);
    }
    prevSelfRef.current = self;
  }, [self]);
  const selfDot = dots.find((d) => d.isSelf);

  return (
    <div
      className="relative mx-auto w-full overflow-hidden rounded-3xl"
      style={{ maxWidth: 390, background: `radial-gradient(120% 90% at 50% 10%, #182445 0%, ${GM.bgTop} 55%, ${GM.bgBottom} 100%)` }}
    >
      <svg viewBox={`0 0 ${CANVAS_W} ${CANVAS_H}`} width="100%" height="auto" role="img" aria-label={`${ownerName}님의 귀인지도, 총 ${total}명`}>
        <defs>
          <radialGradient id="gm-aurora-gold" cx="50%" cy="38%" r="60%">
            <stop offset="0%" stopColor={GM.gold} stopOpacity="0.16" />
            <stop offset="100%" stopColor={GM.gold} stopOpacity="0" />
          </radialGradient>
          <radialGradient id="gm-owner-fill" cx="35%" cy="30%" r="75%">
            <stop offset="0%" stopColor="#2A3A63" />
            <stop offset="100%" stopColor={GM.card} />
          </radialGradient>
          {dots.map((d, i) => (
            <radialGradient key={`gm-node-grad-${i}`} id={`gm-node-grad-${i}`} cx="30%" cy="30%" r="75%">
              <stop offset="0%" stopColor="#FFFFFF" stopOpacity="0.9" />
              <stop offset="35%" stopColor={d.color} />
              <stop offset="100%" stopColor={d.color} stopOpacity="0.85" />
            </radialGradient>
          ))}
        </defs>

        {/* 오로라 배경 — v5 TpMap의 은은한 금빛 성운 레이어 */}
        <circle cx={CENTER_X} cy={CENTER_Y - 40} r={220} fill="url(#gm-aurora-gold)" />

        {/* 중심 방사선 — 각 분야 노드로 뻗어나가는 가는 선 */}
        {dots
          .filter((d) => !d.isSelf)
          .map((d, i) => (
            <line
              key={`ray-${i}`}
              x1={CENTER_X}
              y1={CENTER_Y}
              x2={d.x}
              y2={d.y}
              stroke={d.color}
              strokeOpacity={0.22}
              strokeWidth={1}
            />
          ))}
        {dots
          .filter((d) => d.isSelf)
          .map((d, i) => (
            <line key={`ray-self-${i}`} x1={CENTER_X} y1={CENTER_Y} x2={d.x} y2={d.y} stroke={GM.gold} strokeOpacity={0.55} strokeWidth={1.4} />
          ))}

        {/* 바깥 6각 인장 — 관계유형 범례(v5 바깥 한자 인장 그대로, 라운드 사각형) */}
        {GM_TYPE_ORDER.map((type, i) => {
          const item = byKey.get(type);
          const has = !!item && item.count > 0;
          const base = i * 60 - 90;
          const a = deg2rad(base);
          const ox = CENTER_X + Math.cos(a) * SEAL_RING_RX;
          const oy = CENTER_Y + Math.sin(a) * SEAL_RING_RY;
          const color = GM_TYPE_COLOR[type] ?? GM.gold;
          return (
            <g key={`seal-${type}`} opacity={has ? 1 : 0.4}>
              <rect
                x={ox - SEAL_SIZE / 2}
                y={oy - SEAL_SIZE / 2}
                width={SEAL_SIZE}
                height={SEAL_SIZE}
                rx={8}
                fill={has ? `${color}29` : GM.card}
                stroke={color}
                strokeWidth={1.4}
              />
              <text x={ox} y={oy + 2} textAnchor="middle" dominantBaseline="central" fontSize={14} fontWeight={800} fill={color}>
                {item?.hanja ?? ""}
              </text>
              <text x={ox} y={oy + SEAL_SIZE / 2 + 13} textAnchor="middle" fontSize={9.5} fontWeight={700} fill={GM.muted}>
                {item ? `${item.count}명` : ""}
              </text>
            </g>
          );
        })}

        {/* 참여자 노드 — 익명 점(이름 없음) + 본인(이름 노출) */}
        {dots
          .filter((d) => !d.isSelf)
          .map((d, i) => (
            <g key={`dot-${i}`}>
              <circle cx={d.x} cy={d.y} r={15} fill={`url(#gm-node-grad-${dots.indexOf(d)})`} stroke="#FFFFFF" strokeOpacity={0.5} strokeWidth={1.2} />
              <text x={d.x} y={d.y + 1} textAnchor="middle" dominantBaseline="central" fontSize={12} fontWeight={800} fill="#FFFFFF">
                {d.label}
              </text>
            </g>
          ))}
        {dots
          .filter((d) => d.isSelf)
          .map((d, i) => (
            <g key={`self-${i}`}>
              <circle cx={d.x} cy={d.y} r={21} fill="none" stroke="#FFFFFF" strokeOpacity={0.85} strokeWidth={1.6} />
              <circle cx={d.x} cy={d.y} r={18} fill={`url(#gm-node-grad-${dots.indexOf(d)})`} stroke="#FFFFFF" strokeWidth={1.6} />
              <text x={d.x} y={d.y + 1} textAnchor="middle" dominantBaseline="central" fontSize={14} fontWeight={800} fill="#FFFFFF">
                {d.label}
              </text>
              <text x={d.x} y={d.y - 26} textAnchor="middle" fontSize={9.5} fontWeight={800} fill={GM.gold}>
                ✦ 당신
              </text>
              <text x={d.x} y={d.y + 32} textAnchor="middle" fontSize={10.5} fontWeight={800} fill={GM.fg}>
                {d.name}
              </text>
            </g>
          ))}

        {/* [착지 애니메이션] 본인이 방금 참여했을 때만 1회 재생되는 코멧
            (위에서 떨어지는 별) + 착지 충격파. `self`가 이미 있는 채로
            마운트된 경우(새로고침)에는 재생하지 않는다 — 위 landing
            state가 그 조건을 이미 걸러준다. */}
        {landing && selfDot && (
          <g>
            <circle cx={selfDot.x} cy={selfDot.y} r={0} fill="none" stroke={GM.gold} strokeWidth={2}>
              <animate attributeName="r" values="0;34" dur="0.9s" begin="0.5s" fill="freeze" />
              <animate attributeName="opacity" values="0.9;0" dur="0.9s" begin="0.5s" fill="freeze" />
            </circle>
            <circle cx={selfDot.x} cy={selfDot.y} r={0} fill="none" stroke={GM.gold} strokeWidth={1}>
              <animate attributeName="r" values="0;52" dur="1.1s" begin="0.55s" fill="freeze" />
              <animate attributeName="opacity" values="0.6;0" dur="1.1s" begin="0.55s" fill="freeze" />
            </circle>
            <circle r={2.4} fill="#FFFFFF">
              <animate
                attributeName="cx"
                values={`${selfDot.x - 10};${selfDot.x}`}
                dur="0.5s"
                fill="freeze"
              />
              <animate
                attributeName="cy"
                values={`${selfDot.y - 160};${selfDot.y}`}
                dur="0.5s"
                fill="freeze"
              />
              <animate attributeName="opacity" values="1;1;0" dur="0.6s" begin="0.45s" fill="freeze" />
            </circle>
          </g>
        )}

        {/* 빈 자리 "+" 점선 별 — `_paintEmptySlots()` 포팅. 아직 8자리가 다
            채워지지 않았을 때, "여기에 귀인이 올 수 있어요"를 점선 원 +
            "+" 기호 + 자리 이름(엄마/절친/연인 등)으로 보여준다. 정적
            SVG라 펄스 애니메이션은 생략하고 고정 투명도로 근사한다. */}
        {emptySlots.map((s, i) => {
          const a = deg2rad(s.angleDeg);
          const x = CENTER_X + Math.cos(a) * (62 + s.k * 76);
          const y = CENTER_Y + Math.sin(a) * (78 + s.k * 118);
          const lineFromX = CENTER_X + Math.cos(a) * 36;
          const lineFromY = CENTER_Y + Math.sin(a) * 36;
          const lineToX = x - Math.cos(a) * 18;
          const lineToY = y - Math.sin(a) * 18;
          return (
            <g key={`empty-slot-${i}`}>
              <line
                x1={lineFromX}
                y1={lineFromY}
                x2={lineToX}
                y2={lineToY}
                stroke={GM.gold}
                strokeOpacity={0.22}
                strokeWidth={0.8}
                strokeDasharray="2 4"
              />
              <circle cx={x} cy={y} r={13} fill="#1A0D2E" fillOpacity={0.75} />
              <circle
                cx={x}
                cy={y}
                r={13}
                fill="none"
                stroke={GM.gold}
                strokeOpacity={0.75}
                strokeWidth={1}
                strokeDasharray="2.5 2.5"
              />
              <text x={x} y={y + 1} textAnchor="middle" dominantBaseline="central" fontSize={14} fontWeight={600} fill="#FFE9A8">
                +
              </text>
              <text x={x} y={y + 26} textAnchor="middle" fontSize={10} fontWeight={700} fill={GM.muted}>
                {s.label}
              </text>
            </g>
          );
        })}

        {/* 중앙 "나"(지도 주인) 노드 */}
        <circle cx={CENTER_X} cy={CENTER_Y} r={OWNER_RADIUS + 3} fill="none" stroke={GM.gold} strokeOpacity={0.4} strokeWidth={1.4} />
        <circle cx={CENTER_X} cy={CENTER_Y} r={OWNER_RADIUS} fill="url(#gm-owner-fill)" stroke={GM.gold} strokeOpacity={0.6} strokeWidth={1.4} />
        <text x={CENTER_X} y={CENTER_Y - 2} textAnchor="middle" dominantBaseline="central" fontSize={15} fontWeight={800} fill={GM.gold}>
          {ownerName.trim().charAt(0) || "나"}
        </text>
        <text x={CENTER_X} y={CENTER_Y + 14} textAnchor="middle" fontSize={9} fontWeight={600} fill={GM.muted}>
          나
        </text>

        {total === 0 && (
          <text x={CENTER_X} y={CENTER_Y + 110} textAnchor="middle" fontSize={12} fontWeight={700} fill={GM.muted}>
            생년월일을 입력하면 지도가 그려져요
          </text>
        )}
      </svg>
    </div>
  );
}
