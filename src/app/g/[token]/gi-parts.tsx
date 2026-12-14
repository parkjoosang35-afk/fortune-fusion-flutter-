"use client";
// [2026-12, 진짜 1:1 포팅 — guinji_invite_nextjs/components/parts.jsx]
// 공용 부품 — 인장 · 얼굴 · 버튼 · 별 · 폼 필드
//
// [충돌 플래그 1 — ScoreRing] 과거 결정("점수 비노출 원칙" —
// chemistryScore 원점수는 어디에도 노출하지 않는다)과 이 컴포넌트가 정면
// 충돌한다. 핸드오프 원본은 링 중앙에 원점수 숫자를 그대로 그린다. 이
// 파일은 README의 "디자인은 손대지 않습니다" 지시에 따라 원본 그대로
// 포팅했다 — 사용자 확인 없이 임의로 등급 문자로 바꾸지 않는다(이전에
// 바로 이런 식의 임의 판단이 이번 사고의 원인이었다). 최종 응답에서
// 반드시 재확인 요청.
// [충돌 플래그 2 — 하단바 라벨/링크] TABS의 2번째 탭 라벨이 "신당부적"
// (핸드오프 원본)인데, Flutter 앱 실제 git 이력(`c15eaaaf`)은 이미
// "도완녀부적"으로 바뀌어 있다. 또한 TabBar href는 전부 앱 딥링크(또는
// 스토어)로 연결되는데, 기존 웹 전용 원칙(SINTONG_WEB_URLS, 앱 설치
// 불요)과 다르다. 원본 그대로 두되 최종 응답에서 플래그.
import { useMemo } from "react";
import type { CSSProperties, ReactNode } from "react";
import type { GuinjiV2RelationType } from "@/lib/guinji-v2/relation";
import { TYPES } from "./gi-types";

export function Seal({
  type, size = 22, solid = true, rotate = -4, style,
}: {
  type: GuinjiV2RelationType | string;
  size?: number;
  solid?: boolean;
  rotate?: number;
  style?: CSSProperties;
}) {
  const T = TYPES[type as GuinjiV2RelationType];
  return (
    <span
      style={{
        width: size, height: size, borderRadius: Math.max(4, size * 0.22), flexShrink: 0, display: "inline-flex", alignItems: "center", justifyContent: "center",
        background: solid ? T.color : "transparent", border: solid ? 0 : `1px solid ${T.color}`, color: solid ? "var(--gi-ink)" : T.color,
        font: `800 ${size * 0.56}px/1 var(--gi-ui)`, transform: `rotate(${rotate}deg)`, ...style,
      }}
    >
      {T.mark}
    </span>
  );
}

export function Face({
  src, d = 48, ring = "var(--gi-gold)", glow = false, style,
}: {
  src: string;
  d?: number;
  ring?: string;
  glow?: boolean;
  style?: CSSProperties;
}) {
  return (
    <span
      style={{
        display: "inline-block", width: d, height: d, borderRadius: "50%", flexShrink: 0, background: `#1e2848 center/cover url("${src}")`,
        boxShadow: `0 0 0 ${d > 60 ? 2.5 : 1.5}px ${ring}${glow ? ", 0 0 26px var(--gi-gold-sh)" : ""}`, ...style,
      }}
    />
  );
}

export function Btn({
  kind = "primary", disabled, onClick, href, children, style, h,
}: {
  kind?: "primary" | "ghost";
  disabled?: boolean;
  onClick?: () => void;
  href?: string;
  children: ReactNode;
  style?: CSSProperties;
  h?: number;
}) {
  const cls = `gi-btn ${disabled ? "gi-btn--dis" : `gi-btn--${kind}`}`;
  const st: CSSProperties = { ...(h ? { height: h } : null), ...style };
  if (href && !disabled) return <a className={cls} href={href} style={st}>{children}</a>;
  return (
    <button type="button" className={cls} onClick={disabled ? undefined : onClick} aria-disabled={disabled || undefined} style={st}>
      {children}
    </button>
  );
}

export function Stars({ n = 44 }: { n?: number }) {
  const stars = useMemo(
    () => Array.from({ length: n }, (_, i) => ({ x: (i * 37 + 11) % 100, y: (i * 61 + 7) % 100, r: i % 6 === 0 ? 1.6 : 1, t: 2 + (i % 5) * 0.8 })),
    [n],
  );
  return (
    <div className="gi-stars" aria-hidden>
      {stars.map((s, i) => (
        <i key={i} style={{ left: s.x + "%", top: s.y + "%", width: s.r * 2, height: s.r * 2, animationDuration: s.t + "s", animationDelay: i * 0.17 + "s" }} />
      ))}
    </div>
  );
}

export function Field({
  label, req, opt, children, hint,
}: {
  label: string;
  req?: boolean;
  opt?: boolean;
  children: ReactNode;
  hint?: string;
}) {
  return (
    <div className="gi-field">
      <div className="gi-label">
        {label}
        {req && <span className="gi-req">필수</span>}
        {opt && <span className="gi-opt">선택</span>}
      </div>
      {children}
      {hint && <div className="gi-cap" style={{ marginTop: 8 }}>{hint}</div>}
    </div>
  );
}

export function Seg({
  options, value, onChange,
}: {
  options: [string, string][];
  value: string;
  onChange: (v: string) => void;
}) {
  return (
    <div className="gi-seg" style={{ gridTemplateColumns: `repeat(${options.length}, 1fr)` }}>
      {options.map(([v, l]) => (
        <button key={v} type="button" aria-pressed={value === v} onClick={() => onChange(v)}>{l}</button>
      ))}
    </div>
  );
}

/** 점수 링 — [플래그] 원점수를 중앙에 그대로 표시(핸드오프 원본 그대로). */
export function ScoreRing({ score, color, d = 64 }: { score: number; color: string; d?: number }) {
  const r = d / 2 - 4;
  const c = 2 * Math.PI * r;
  return (
    <svg width={d} height={d} viewBox={`0 0 ${d} ${d}`} style={{ flexShrink: 0 }}>
      <circle cx={d / 2} cy={d / 2} r={r} fill="none" stroke="rgba(226,232,255,.1)" strokeWidth="4" />
      <circle
        cx={d / 2} cy={d / 2} r={r} fill="none" stroke={color} strokeWidth="4" strokeLinecap="round"
        strokeDasharray={`${(c * score) / 100} ${c}`} transform={`rotate(-90 ${d / 2} ${d / 2})`}
      />
      <text x="50%" y="52%" textAnchor="middle" dominantBaseline="middle" fill={color} style={{ font: `900 ${d * 0.34}px var(--gi-display)` }}>
        {score}
      </text>
    </svg>
  );
}

/** 오늘 날짜 — 초대장 서명줄 */
export function todayLine(d: Date = new Date()): string {
  const p = (n: number) => String(n).padStart(2, "0");
  return `${d.getFullYear()}. ${p(d.getMonth() + 1)}. ${p(d.getDate())}`;
}

/** 하단바 — [플래그] 라벨/링크 원본 그대로(사용자 확인 전까지 변경하지 않음) */
const TABS: [string, string][] = [["home", "홈"], ["talisman", "신당부적"], ["pouch", "복주머니"], ["my", "마이"]];

function TabIcon({ id }: { id: string }) {
  const p = { fill: "none", stroke: "currentColor", strokeWidth: 1.6, strokeLinecap: "round" as const, strokeLinejoin: "round" as const };
  return (
    <svg width="22" height="22" viewBox="0 0 24 24" aria-hidden>
      {id === "home" && <path d="M4 10.5 12 4l8 6.5V20a1 1 0 0 1-1 1h-4.5v-6h-5v6H5a1 1 0 0 1-1-1z" {...p} />}
      {id === "talisman" && (
        <>
          <path d="M12 3 5 6v5.5c0 4.4 3 8 7 9.5 4-1.5 7-5.1 7-9.5V6z" {...p} />
          <path d="M12 8.5v6M9.5 11.5h5" {...p} />
        </>
      )}
      {id === "pouch" && (
        <>
          <path d="M9 6.5h6M10 4h4l-1 2.5h-2z" {...p} />
          <path d="M9 6.5C6 9 5 12 5 14.5 5 18.5 8 21 12 21s7-2.5 7-6.5C19 12 18 9 15 6.5" {...p} />
          <path d="M12 12.5v4M10.2 14.5h3.6" {...p} />
        </>
      )}
      {id === "my" && (
        <>
          <circle cx="12" cy="8.5" r="4" {...p} />
          <path d="M4.5 20.5c1.2-3.6 4.2-5.5 7.5-5.5s6.3 1.9 7.5 5.5" {...p} />
        </>
      )}
    </svg>
  );
}

export function TabBar({ href }: { href: string }) {
  return (
    <nav className="gi-tab" aria-label="신통방통 메뉴">
      {TABS.map(([id, l]) => (
        <a key={id} href={href} aria-current={id === "home" ? "page" : undefined}>
          <TabIcon id={id} />
          {l}
        </a>
      ))}
    </nav>
  );
}
