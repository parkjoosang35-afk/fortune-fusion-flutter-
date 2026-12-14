"use client";
// [2026-12, 진짜 1:1 포팅 — guinji_invite_nextjs/components/InviteMap.jsx]
// 초대장 지도 — 앱 메인 지도(H4 TpMap)와 같은 좌표계 · 같은 연출
//  · 가운데 = 호스트(초대한 사람)
//  · 이미 들어온 지인 = 얼굴·이름 없이 유형색 별로만 (relation-summary 집계값만 사용 · 비식별 원칙)
//  · 금색 점선 "?" 자리 = 받은 사람의 자리
//  · guest 가 주어지면: 유성이 날아와 그 유형 방향 · 점수 거리에 착지 (결과 화면)
//  · phase='judging': 6방향 인장이 차례로 빛나며 판정 중 연출
//
// [이전 작업과의 차이 — 반드시 기록] Phase 1에서는 기존 `guinji-tp-map.tsx`
// (별개의 자체 좌표계·단순화된 comet 연출 3개 SVG circle)에 이 컴포넌트의
// 좌표식만 베껴 넣는 식으로 "참고"했을 뿐, 성운/16광선/먼지입자/6인장
// 범례/완전한 착지 연출(꼬리·백색버스트·블러글로우·이중충격파·12개
// spray·최종 노드 조립+스탬프)은 전혀 재현하지 않았다. 이 파일은 그
// 전체를 1:1로 옮긴 것이다 — `guinji-tp-map.tsx`는 더 이상 이 라우트에서
// 쓰지 않는다(호스트 메인 지도 전용 컴포넌트로 남겨두되, 초대장 화면은
// 이 파일만 사용).
import { useMemo } from "react";
import { TYPES, TYPE_ORDER } from "./gi-types";
import type { GuinjiV2RelationType } from "@/lib/guinji-v2/relation";

const W = 390, H = 520, CX = 195, CY = 262, ME = 34;
const VB_TOP = -6, VB_H = 546; // 12시·6시 인장 라벨까지 SVG 안에 들어오도록 (520 → 546)
const rad = (d: number) => (d * Math.PI) / 180;
const clampS = (s: number) => Math.max(40, Math.min(100, s));
/** 앱과 같은 거리 공식: 점수 100 → 안쪽, 40 → 바깥 */
export const posOf = (angDeg: number, t: number): [number, number] => [
  CX + Math.cos(rad(angDeg)) * (62 + t * 76),
  CY + Math.sin(rad(angDeg)) * (78 + t * 118),
];
const tOf = (score: number) => (100 - clampS(score)) / 60;

interface AnonStar { code: GuinjiV2RelationType; x: number; y: number; i: number }

/** 익명 별 배치 — 유형별 최대 6개, 결정적(새로고침해도 같은 자리) */
function anonStars(counts: Record<string, number>): AnonStar[] {
  const out: AnonStar[] = [];
  TYPE_ORDER.forEach((code) => {
    const n = Math.min(6, counts?.[code] || 0);
    const base = TYPES[code].angle;
    for (let i = 0; i < n; i++) {
      const spread = n > 1 ? (((i % 2 ? 1 : -1) * Math.ceil(i / 2)) / Math.max(1, Math.ceil((n - 1) / 2))) * 20 : 0;
      const t = [0.35, 0.62, 0.48, 0.85, 0.25, 0.72][(i + code.length) % 6];
      const [x, y] = posOf(base + spread, t);
      out.push({ code, x, y, i });
    }
  });
  return out;
}

export interface InviteMapGuest {
  relationType: GuinjiV2RelationType;
  chemistryScore: number;
  name?: string;
}

export default function InviteMap({
  hostFace, counts = {}, guest = null, guestFace, phase = "invite",
}: {
  hostFace: string;
  counts?: Record<string, number>;
  guest?: InviteMapGuest | null;
  guestFace?: string;
  phase?: "invite" | "judging";
}) {
  const stars = useMemo(() => anonStars(counts), [counts]);
  const judging = phase === "judging";
  const landed = !!guest;
  const T = guest ? TYPES[guest.relationType] : null;
  const [gx, gy] = guest && T ? posOf(T.angle, tOf(guest.chemistryScore)) : posOf(-58, 0.98); // "?" 자리는 2시 바깥
  const GR = 19, AT = 0.9; // 착지 시각(초)
  const sx = W + 40, sy = -50, dx = sx - gx, dy = sy - gy, L = Math.hypot(dx, dy), ux = dx / L, uy = dy / L;

  const dust = useMemo(
    () => Array.from({ length: 22 }, (_, i) => ({ x: (i * 53 + 17) % W, y: (i * 97 + 31) % H, r: 0.6 + (i % 3) * 0.5, d: 3 + (i % 5) })),
    [],
  );

  return (
    <svg
      className="gi-svg"
      viewBox={`0 ${VB_TOP} ${W} ${VB_H}`}
      role="img"
      aria-label={guest ? `${TYPES[guest.relationType].label} 자리에 내 별이 떴어요` : "귀인지도"}
    >
      <defs>
        <radialGradient id="gi-core"><stop offset="0%" stopColor="#e2c07f" stopOpacity=".5" /><stop offset="40%" stopColor="#e2c07f" stopOpacity=".12" /><stop offset="100%" stopColor="#e2c07f" stopOpacity="0" /></radialGradient>
        <radialGradient id="gi-neb"><stop offset="0%" stopColor="#3d64c4" stopOpacity=".34" /><stop offset="60%" stopColor="#24407e" stopOpacity=".12" /><stop offset="100%" stopColor="#141f44" stopOpacity="0" /></radialGradient>
        <radialGradient id="gi-flare"><stop offset="0%" stopColor="#fbf1dc" stopOpacity=".9" /><stop offset="25%" stopColor="#e2c07f" stopOpacity=".45" /><stop offset="100%" stopColor="#e2c07f" stopOpacity="0" /></radialGradient>
        <linearGradient id="gi-ray" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stopColor="#f3dcae" stopOpacity=".55" /><stop offset="1" stopColor="#f3dcae" stopOpacity="0" /></linearGradient>
        <linearGradient id="gi-tail" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stopColor="#fff" /><stop offset="1" stopColor="#fff" stopOpacity="0" /></linearGradient>
        {TYPE_ORDER.map((c) => (
          <radialGradient key={c} id={`gi-g-${c}`}><stop offset="0%" stopColor={TYPES[c].color} stopOpacity=".8" /><stop offset="100%" stopColor={TYPES[c].color} stopOpacity="0" /></radialGradient>
        ))}
        <filter id="gi-blur" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="2.5" /></filter>
        <filter id="gi-nebf" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="22" /></filter>
        <clipPath id="gi-me"><circle cx={CX} cy={CY} r={ME} /></clipPath>
        <clipPath id="gi-gc"><circle cx={gx} cy={gy} r={GR} /></clipPath>
      </defs>

      {/* 1. 성운 + 유형 오로라 */}
      <g filter="url(#gi-nebf)" style={{ mixBlendMode: "screen" }}>
        <ellipse cx={CX} cy={CY} rx="190" ry="250" fill="url(#gi-neb)" />
        {TYPE_ORDER.map((c) => {
          const n = counts[c] || 0;
          const on = landed && guest!.relationType === c;
          if (!n && !on) return null;
          const a = rad(TYPES[c].angle);
          const ex = CX + Math.cos(a) * 112, ey = CY + Math.sin(a) * 158;
          return (
            <ellipse
              key={c} cx={ex} cy={ey} rx={52 + Math.min(n, 6) * 6} ry={70 + Math.min(n, 6) * 8} fill={TYPES[c].color}
              opacity={on ? 0.5 : landed ? 0.12 : 0.24} style={{ transition: "opacity 1s" }}
            />
          );
        })}
      </g>

      {/* 2. 금빛 광선 */}
      <g style={{ transformOrigin: `${CX}px ${CY}px`, animation: "gi-spin 90s linear infinite", mixBlendMode: "screen" }}>
        {Array.from({ length: 16 }, (_, i) => {
          const a = rad(i * 22.5);
          const Ln = i % 2 ? 150 : 230;
          const w = i % 2 ? 4 : 7;
          const px = -Math.sin(a) * w, py = Math.cos(a) * w;
          return (
            <polygon
              key={i}
              points={`${CX + px},${CY + py} ${CX - px},${CY - py} ${CX + Math.cos(a) * Ln},${CY + Math.sin(a) * Ln * 1.15}`}
              fill="url(#gi-ray)" opacity={i % 2 ? 0.35 : 0.55}
              style={{ animation: `gi-ray ${3 + (i % 4)}s ease-in-out ${i * 0.25}s infinite` }}
            />
          );
        })}
      </g>
      {dust.map((s, i) => (
        <circle key={i} cx={s.x} cy={s.y} r={s.r} fill={i % 4 ? "#fff" : "#e2c07f"} style={{ animation: `gi-tw ${s.d}s ease-in-out ${i * 0.3}s infinite` }} />
      ))}

      {/* 3. 바깥 6인장 (= 범례) */}
      {TYPE_ORDER.map((c, k) => {
        const Tt = TYPES[c];
        const a = rad(Tt.angle);
        const lx = CX + Math.cos(a) * 176, ly = CY + Math.sin(a) * 240;
        const n = counts[c] || 0;
        const mine = landed && guest!.relationType === c;
        const lit = n > 0 || mine;
        return (
          <g key={c} opacity={landed && !mine ? 0.45 : 1} style={{ transition: "opacity .8s" }}>
            <g
              style={{
                transformOrigin: `${lx}px ${ly}px`, color: Tt.color,
                animation: judging ? `gi-scan 1.8s ease-in-out ${k * 0.3}s infinite` : `gi-stamp2 .5s cubic-bezier(.3,.8,.3,1.3) ${0.5 + k * 0.08}s both`,
              }}
            >
              <rect
                x={lx - 12} y={ly - 12} width="24" height="24" rx="6" transform={`rotate(-4 ${lx} ${ly})`}
                fill={mine ? Tt.color : lit ? "#141c36" : "transparent"} stroke={Tt.color} strokeOpacity={lit || judging ? 1 : 0.4} strokeWidth="1.3"
              />
              <text
                x={lx} y={ly + 0.5} textAnchor="middle" dominantBaseline="central" fill={mine ? "#10172d" : Tt.color} fontSize="12.5" fontWeight="800"
                style={{ fontFamily: "var(--gi-ui)" }} opacity={lit || judging ? 1 : 0.55}
              >
                {Tt.mark}
              </text>
              {n > 0 && (
                <g>
                  <circle cx={lx + 11} cy={ly - 11} r="7" fill={Tt.color} stroke="#0e1428" strokeWidth="1.5" />
                  <text x={lx + 11} y={ly - 10.5} textAnchor="middle" dominantBaseline="central" fill="#10172d" fontSize="8" fontWeight="800">{n}</text>
                </g>
              )}
              <text x={lx} y={ly + 23} textAnchor="middle" fill={mine ? Tt.color : "rgba(232,234,245,.62)"} fontSize="9.5" fontWeight="700" opacity={lit ? 1 : 0.5}>
                {Tt.short}
              </text>
            </g>
          </g>
        );
      })}

      {/* 4. 중심 코어 */}
      <circle cx={CX} cy={CY} r="96" fill="url(#gi-core)" style={{ transformOrigin: `${CX}px ${CY}px`, animation: "gi-breathe 4s ease-in-out infinite" }} />
      <g style={{ mixBlendMode: "screen", transformOrigin: `${CX}px ${CY}px`, animation: "gi-breathe 3s ease-in-out infinite" }}>
        <ellipse cx={CX} cy={CY} rx="120" ry="2.2" fill="url(#gi-flare)" />
        <ellipse cx={CX} cy={CY} rx="2.2" ry="150" fill="url(#gi-flare)" />
      </g>

      {/* 5. 이미 들어온 지인 = 익명 별 (얼굴·이름 없음) */}
      {stars.map((s, idx) => {
        const Tt = TYPES[s.code];
        const dx2 = s.x - CX, dy2 = s.y - CY, Ln = Math.hypot(dx2, dy2), u = dx2 / Ln, v = dy2 / Ln;
        return (
          <g key={idx} opacity={landed ? 0.4 : 1} style={{ transition: "opacity .8s" }}>
            <g style={{ transformOrigin: `${CX}px ${CY}px`, animation: `gi-shoot .55s cubic-bezier(.5,0,.2,1) ${0.8 + idx * 0.08}s both` }}>
              <line
                x1={CX + u * (ME + 3)} y1={CY + v * (ME + 3)} x2={s.x - u * 8} y2={s.y - v * 8}
                stroke={Tt.color} strokeOpacity=".45" strokeWidth="1"
                strokeDasharray={Tt.dash ? Tt.dash.split(" ").map((x) => Number(x) * 0.55).join(" ") : undefined}
              />
            </g>
            <g style={{ transformOrigin: `${s.x}px ${s.y}px`, animation: `gi-pop .5s cubic-bezier(.2,.9,.3,1.35) ${1.2 + idx * 0.08}s both` }}>
              <circle cx={s.x} cy={s.y} r="15" fill={`url(#gi-g-${s.code})`} opacity=".7" />
              <circle cx={s.x} cy={s.y} r="5.5" fill="#141c36" stroke={Tt.color} strokeWidth="1.4" />
              <circle cx={s.x} cy={s.y} r="2" fill={Tt.color} />
            </g>
          </g>
        );
      })}

      {/* 6. 받은 사람의 자리 */}
      {!landed && (
        <g style={{ animation: "gi-fade .8s ease 1.8s both" }}>
          <line
            x1={CX + Math.cos(rad(-58)) * 40} y1={CY + Math.sin(rad(-58)) * 40}
            x2={gx - Math.cos(rad(-58)) * 26} y2={gy - Math.sin(rad(-58)) * 26}
            stroke="#e2c07f" strokeOpacity=".4" strokeWidth="1" strokeDasharray="2 4"
          />
          <circle cx={gx} cy={gy} r={GR} fill="none" stroke="#e2c07f" strokeOpacity=".7" strokeWidth="1" style={{ transformOrigin: `${gx}px ${gy}px`, animation: "gi-pulse 2.4s ease-out infinite" }} />
          <circle
            cx={gx} cy={gy} r={GR} fill="rgba(24,33,63,.8)" stroke="#e2c07f" strokeWidth="1.3" strokeDasharray="3 3"
            style={judging ? { transformOrigin: `${gx}px ${gy}px`, animation: "gi-spin 4s linear infinite" } : undefined}
          />
          <text x={gx} y={gy + 1} textAnchor="middle" dominantBaseline="central" fill="#f3dcae" fontSize="17" fontWeight="700" style={{ fontFamily: "var(--gi-display)" }}>?</text>
          <g transform={`translate(${gx} ${gy + GR + 15})`}>
            <rect x="-38" y="-10" width="76" height="20" rx="10" fill="#e2c07f" />
            <text x="0" y="0.5" textAnchor="middle" dominantBaseline="central" fill="#10172d" fontSize="10" fontWeight="800">당신의 자리</text>
          </g>
        </g>
      )}

      {/* 7. 착지 연출 (결과) */}
      {landed && T && (
        <g>
          <g style={{ transformOrigin: `${CX}px ${CY}px`, animation: `gi-shoot .6s cubic-bezier(.5,0,.2,1) ${AT + 0.4}s both` }}>
            <line
              x1={CX + ((gx - CX) / Math.hypot(gx - CX, gy - CY)) * (ME + 3)} y1={CY + ((gy - CY) / Math.hypot(gx - CX, gy - CY)) * (ME + 3)}
              x2={gx - ((gx - CX) / Math.hypot(gx - CX, gy - CY)) * (GR + 3)} y2={gy - ((gy - CY) / Math.hypot(gx - CX, gy - CY)) * (GR + 3)}
              stroke={T.color} strokeWidth="2.6" strokeLinecap="round"
              strokeDasharray={T.dash ? T.dash.split(" ").map((x) => Number(x) * 0.8).join(" ") : undefined}
            />
          </g>
          <g style={{ "--sx": `${dx}px`, "--sy": `${dy}px`, animation: `gi-comet .8s cubic-bezier(.55,0,.9,.45) ${AT - 0.8}s both, gi-out .15s linear ${AT}s forwards` } as React.CSSProperties}>
            <line x1={gx} y1={gy} x2={gx + ux * 70} y2={gy + uy * 70} stroke="url(#gi-tail)" strokeWidth="4" strokeLinecap="round" />
            <circle cx={gx} cy={gy} r="6" fill="#fff" />
            <circle cx={gx} cy={gy} r="14" fill={T.color} opacity=".5" filter="url(#gi-blur)" />
          </g>
          {[0, 0.14].map((d, k) => (
            <circle
              key={k} cx={gx} cy={gy} r="14" fill="none" stroke={k ? T.color : "#fff"} strokeWidth={k ? 2 : 3}
              style={{ transformOrigin: `${gx}px ${gy}px`, animation: `gi-shock .9s ease-out ${AT + d}s both` }}
            />
          ))}
          {Array.from({ length: 12 }, (_, k) => {
            const a = (k / 12) * Math.PI * 2 + 0.2;
            const r = 30 + (k % 3) * 12;
            return (
              <circle
                key={k} cx={gx} cy={gy} r={k % 2 ? 1.6 : 2.4} fill={k % 3 ? T.color : "#fff8e6"}
                style={{ "--fx": `${Math.cos(a) * r}px`, "--fy": `${Math.sin(a) * r}px`, animation: `gi-spray .8s cubic-bezier(.2,.8,.3,1) ${AT}s both` } as React.CSSProperties}
              />
            );
          })}
          <g style={{ transformOrigin: `${gx}px ${gy}px`, animation: `gi-pop .6s cubic-bezier(.2,.9,.3,1.35) ${AT}s both` }}>
            <circle cx={gx} cy={gy} r={GR * 2} fill={`url(#gi-g-${guest.relationType})`} />
            <circle cx={gx} cy={gy} r={GR + 5} fill="none" stroke={T.color} strokeWidth="1.4" style={{ transformOrigin: `${gx}px ${gy}px`, animation: "gi-pulse 1.6s ease-out 2s infinite" }} />
            <circle cx={gx} cy={gy} r={GR} fill="#1e2848" />
            {guestFace && <image href={guestFace} x={gx - GR} y={gy - GR} width={GR * 2} height={GR * 2} clipPath="url(#gi-gc)" preserveAspectRatio="xMidYMid slice" />}
            <circle cx={gx} cy={gy} r={GR} fill="none" stroke={T.color} strokeWidth="2.4" />
            <text x={gx} y={gy + GR + 14} textAnchor="middle" fontSize="11.5" fontWeight="800" style={{ paintOrder: "stroke", stroke: "rgba(11,16,32,.95)", strokeWidth: 3 }}>
              <tspan fill="#f8f2e6">{guest.name || "나"}</tspan>
              <tspan dx="4" fill={T.color}>{guest.chemistryScore}</tspan>
            </text>
          </g>
          <g style={{ transformOrigin: `${gx + GR + 4}px ${gy - GR - 4}px`, animation: `gi-stamp2 .5s cubic-bezier(.3,.8,.3,1.4) ${AT + 0.3}s both` }}>
            <rect x={gx + GR - 7} y={gy - GR - 15} width="22" height="22" rx="5" transform={`rotate(-6 ${gx + GR + 4} ${gy - GR - 4})`} fill={T.color} stroke="#0b1020" strokeWidth="1.5" />
            <text x={gx + GR + 4} y={gy - GR - 3.5} textAnchor="middle" dominantBaseline="central" fill="#10172d" fontSize="12" fontWeight="800" style={{ fontFamily: "var(--gi-ui)" }}>{T.mark}</text>
          </g>
        </g>
      )}

      {/* 8. 호스트 (가운데) */}
      <circle cx={CX} cy={CY} r={ME + 2} fill="none" stroke="#e2c07f" strokeWidth="1" style={{ transformOrigin: `${CX}px ${CY}px`, animation: "gi-pulse 3.2s ease-out 1.6s infinite" }} />
      <circle cx={CX} cy={CY} r={ME + 9} fill="none" stroke="#e2c07f" strokeOpacity=".55" strokeWidth=".9" strokeDasharray="1.5 5" style={{ transformOrigin: `${CX}px ${CY}px`, animation: "gi-spin 30s linear infinite" }} />
      <g style={{ transformOrigin: `${CX}px ${CY}px`, animation: "gi-pop .7s cubic-bezier(.2,.9,.3,1.3) .2s both" }}>
        <circle cx={CX} cy={CY} r={ME} fill="#1e2848" />
        <image href={hostFace} x={CX - ME} y={CY - ME} width={ME * 2} height={ME * 2} clipPath="url(#gi-me)" preserveAspectRatio="xMidYMid slice" />
        <circle cx={CX} cy={CY} r={ME + 0.5} fill="none" stroke="#e2c07f" strokeWidth="2.4" />
      </g>
    </svg>
  );
}
