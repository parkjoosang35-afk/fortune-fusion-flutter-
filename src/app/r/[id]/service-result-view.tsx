// [앱·웹 공유 구조 전면 정리 — REQ-24] 서비스별 웹 결과 뷰.
// 구조화 payload(`kind` 필드 보유)를 서비스별 전용 레이아웃으로 그린다.
// URL 스킴은 그대로 유지(REQ-27)하며 내부 렌더만 교체한다.
//
// [데이터 소스] Flutter 결과 화면들이 POST /api/public/share로 보낸
// `kind` 구조화 payload를 그대로 소비한다(앱이 "admin_web 전용 렌더러"
// 용도로 미리 구조화해 두었다 — tarot/face/palm/saju/wish 각 화면 주석
// 참고). PII(성명·생년월일)는 앱이 애초에 넣지 않으므로 여기서 마스킹
// 대상 자체가 없다(Q4 기본안 준수).
//
// [방어적 파싱] face/palm의 features·topicResults·lines는 앱 모델 직렬화
// 결과라 필드명이 서비스마다 다를 수 있어, 알려진 키 후보들에서 문자열/
// 숫자를 찾는 헬퍼로 정규화한다. 모든 뷰는 payload가 비정상이어도
// summary+highlights 폴백으로 깨지지 않는다(legacy /r/ 링크 호환).
//
// [2027-02 "앱·웹 공유 최종 근본 수정" — 복원 메모] 이 파일은 2026-10-19
// 커밋(7d5ed92)에서 "OG-only SSR + 즉시 Flutter 앱 리다이렉트" 전환 때
// 삭제되었다. 당시 삭제 사유는 "가짜 하단바"(구 5탭: 홈/운세/소원방/
// 귀인지도/마이)였는데, 그 하단바는 바로 다음 날(3fb1998) 실제 앱과
// 일치하는 4탭(홈/신당부적/복주머니/마이)으로 이미 교체되어 `/g/[token]`·
// `/w/[token]`에서 지금도 쓰이고 있다 — 즉 "가짜"라는 삭제 사유가 더는
// 유효하지 않다. 이 콘텐츠 렌더러 자체(payload → 실제 결과 화면 재구성)는
// 문제가 아니었으므로 그대로 복원하고, 하단바는 `../../g/[token]/
// sintong-bottom-nav-bar`의 최신(4탭) 버전을 그대로 재사용한다(새 파일
// 추가 없음 — 기존 공용 컴포넌트 그대로 import).
import Link from "next/link";
import type { ReactNode } from "react";

const SERIF = "'Noto Serif KR', serif";
const BRAND_BG = "#0C0408";
const GOLD = "#E7C878";

type AnyObj = Record<string, unknown>;

function asObj(v: unknown): AnyObj | null {
  return v && typeof v === "object" && !Array.isArray(v) ? (v as AnyObj) : null;
}
function asList(v: unknown): unknown[] {
  return Array.isArray(v) ? v : [];
}
function pickStr(o: AnyObj | null, keys: string[]): string | null {
  if (!o) return null;
  for (const k of keys) {
    const v = o[k];
    if (typeof v === "string" && v.trim()) return v.trim();
    if (typeof v === "number") return String(v);
  }
  return null;
}
function pickNum(o: AnyObj | null, keys: string[]): number | null {
  if (!o) return null;
  for (const k of keys) {
    const v = o[k];
    if (typeof v === "number" && Number.isFinite(v)) return v;
    if (typeof v === "string" && v.trim() && Number.isFinite(Number(v))) return Number(v);
  }
  return null;
}
type Entry = { key: string | null; obj: AnyObj };

/** [전수검수 피드백 반영 — Map/배열 겸용 파서] Flutter FaceResultModel/
 * PalmResultModel은 features·topicResults·lines를 Map<String,String>으로
 * 직렬화한다({"이마": "텍스트"} 형태). 기존 asList() 전용 파싱은 이 구조에서
 * 항상 빈 배열을 반환해 관상·손금 콘텐츠가 통째로 누락됐다(실증 테스트로
 * 확인 — 코드개발자 검증 보고 2026-10-12). Map과 배열을 모두 받아
 * {key, obj} 엔트리로 정규화한다. 배열 항목의 제목 키는 앱 payload 관행
 * (region/title/name/label/part/topic/line)에서 찾는다. */
function entriesOf(v: unknown): Entry[] {
  if (Array.isArray(v)) {
    return v
      .map((x): Entry | null => {
        const o = asObj(x);
        if (!o) return null;
        const key = pickStr(o, ["region", "title", "name", "label", "part", "topic", "line"]);
        return { key, obj: o };
      })
      .filter((x): x is Entry => !!x);
  }
  const m = asObj(v);
  if (!m) return [];
  return Object.entries(m)
    .map(([k, val]): Entry | null => {
      if (typeof val === "string") return { key: k, obj: { text: val } as AnyObj };
      const o = asObj(val);
      return o ? { key: k, obj: o } : null;
    })
    .filter((x): x is Entry => !!x);
}

function pickBool(o: AnyObj | null, keys: string[]): boolean | null {
  if (!o) return null;
  for (const k of keys) if (typeof o[k] === "boolean") return o[k] as boolean;
  return null;
}

export function isStructuredPayload(payload: unknown, resultType: string): boolean {
  const o = asObj(payload);
  if (!o) return false;
  const kind = typeof o.kind === "string" ? o.kind : resultType;
  return ["tarot", "saju", "face", "palm", "wish", "relationship", "gunghap"].includes(kind);
}

function Shell(props: { label: string; children: ReactNode; footer?: ReactNode }) {
  return (
    <section style={{ color: "#F5EFE6" }}>
      <div style={{ display: "flex", alignItems: "center", gap: 8, marginBottom: 18 }}>
        <span style={{ fontSize: 12, fontWeight: 700, letterSpacing: 1, color: GOLD, border: `1px solid ${GOLD}55`, borderRadius: 999, padding: "4px 12px" }}>
          {props.label}
        </span>
      </div>
      {props.children}
      {props.footer}
    </section>
  );
}

function Section(props: { title: string; children: ReactNode }) {
  return (
    <div style={{ marginTop: 18, borderRadius: 14, background: "#FFFFFF0A", border: "1px solid #FFFFFF14", padding: "16px 18px" }}>
      <h3 style={{ margin: 0, fontSize: 15, fontWeight: 700, color: GOLD, fontFamily: SERIF }}>{props.title}</h3>
      <div style={{ marginTop: 8, fontSize: 14.5, lineHeight: 1.75, color: "#EFE7DA", whiteSpace: "pre-wrap" }}>{props.children}</div>
    </div>
  );
}

function FallbackLines({ summary, highlights }: { summary?: string | null; highlights?: unknown }) {
  return (
    <>
      {summary ? <Section title="요약">{summary}</Section> : null}
      {asList(highlights).length > 0 ? (
        <Section title="주요 내용">
          {asList(highlights).map((h, i) => (
            <div key={i}>· {typeof h === "string" ? h : JSON.stringify(h)}</div>
          ))}
        </Section>
      ) : null}
    </>
  );
}

function ErrorEmpty({ text }: { text: string }) {
  return (
    <div style={{ marginTop: 18, borderRadius: 14, background: "#FFFFFF08", border: "1px dashed #FFFFFF20", padding: 20, fontSize: 14, color: "#C9BFAF", textAlign: "center" }}>
      {text}
    </div>
  );
}

// ---------- 타로 (5절: 카드명 정/역방향 · 스프레드 · 카드별 해석 · 총평) ----------
function TarotView({ p }: { p: AnyObj }) {
  const positions = asList(p.positions).map(asObj).filter((x): x is AnyObj => !!x);
  const advice = asObj(p.advice);
  const question = pickStr(p, ["question"]);
  const hero = pickStr(p, ["cardName"]);
  const summary = pickStr(p, ["summary"]);
  return (
    <Shell label="타로">
      {question ? <p style={{ margin: "0 0 14px", fontSize: 13.5, color: "#C9BFAF" }}>질문 · {question}</p> : null}
      {hero ? (
        <div style={{ display: "flex", alignItems: "center", gap: 14, marginBottom: 6 }}>
          <div style={{ width: 64, height: 96, borderRadius: 10, background: "linear-gradient(160deg,#2A1F3D,#141021)", border: `1.5px solid ${GOLD}88`, display: "flex", alignItems: "center", justifyContent: "center", fontSize: 30 }}>🔮</div>
          <div>
            <div style={{ fontSize: 18, fontWeight: 800, fontFamily: SERIF }}>{hero}</div>
            <div style={{ fontSize: 12.5, color: "#C9BFAF" }}>대표 카드</div>
          </div>
        </div>
      ) : null}
      {positions.map((pos, i) => {
        const label = pickStr(pos, ["label", "position", "name"]) ?? `포지션 ${i + 1}`;
        const card = pickStr(pos, ["cardName", "card", "name"]) ?? "카드";
        const reversed = pickBool(pos, ["isReversed", "reversed"]);
        const interp = pickStr(pos, ["interpretation", "text", "body", "meaning"]);
        return (
          <div key={i} style={{ marginTop: 14, display: "flex", gap: 12 }}>
            <div style={{ flexShrink: 0, width: 46, height: 68, borderRadius: 8, background: "linear-gradient(160deg,#2A1F3D,#141021)", border: `1px solid ${GOLD}66`, display: "flex", alignItems: "center", justifyContent: "center", fontSize: 20, transform: reversed ? "rotate(180deg)" : undefined }}>🃏</div>
            <div style={{ flex: 1 }}>
              <div style={{ fontSize: 13.5, fontWeight: 700, color: GOLD }}>{label} · {card} {reversed ? "(역방향)" : "(정방향)"}</div>
              <div style={{ fontSize: 14, lineHeight: 1.7, color: "#EFE7DA", marginTop: 4, whiteSpace: "pre-wrap" }}>{interp ?? "해석 정보가 없어요"}</div>
            </div>
          </div>
        );
      })}
      {advice ? (
        <Section title={pickStr(advice, ["label"]) ?? "오늘의 조언"}>{pickStr(advice, ["text", "body"]) ?? ""}</Section>
      ) : null}
      <Section title="총평">{summary ?? "요약이 준비되지 않았어요"}</Section>
      <Section title="행운 요소">
        {`행운의 색: ${pickStr(p, ["luckyColor"]) ?? "-"}\n행운의 숫자: ${pickStr(p, ["luckyNumber"]) ?? "-"}`}
      </Section>
    </Shell>
  );
}

// ---------- 정통사주 (5절: 구성 요약 · 엔진 해석 요약 · 생성 일시) ----------
// [계산 흔적 노출 2026-10-12 — 신뢰 자산] 앱이 payload.trace로 실측
// 명식 한 줄(일주·용신 등)을 보내주면 결과 최상단에 배지로 노출한다 —
// 공유받은 사람이 열기 전에 "실제로 사주를 계산해서 해석하는 앱"임을
// 먼저 느끼게 한다. 값은 앱이 계산한 표시값만 전달하며(생년월일 등 PII
// 금지 원칙 유지), legacy 링크처럼 trace가 없으면 이 줄 자체가
// 렌더되지 않는다(하위 호환).
function SajuView({ p, createdAt }: { p: AnyObj; createdAt: string | null }) {
  const blocks = asList(p.blocks).map(asObj).filter((x): x is AnyObj => !!x);
  const summary = pickStr(p, ["summary"]);
  const trace = pickStr(p, ["trace"]);
  return (
    <Shell
      label="정통사주"
      footer={createdAt ? <p style={{ marginTop: 22, fontSize: 12, color: "#8F857A" }}>생성 일시 · {createdAt}</p> : undefined}
    >
      {trace ? (
        <div style={{ margin: "0 0 14px", display: "inline-flex", alignItems: "center", gap: 7, border: `1px solid ${GOLD}55`, borderRadius: 999, padding: "6px 14px", fontSize: 12.5, fontWeight: 700, color: GOLD }}>
          <span aria-hidden="true">⚖️</span> 정통 만세력 계산 · {trace}
        </div>
      ) : null}
      {summary ? <Section title="한 줄 요약">{summary}</Section> : null}
      {blocks.map((b, i) => {
        const title = pickStr(b, ["title", "name", "label"]) ?? `해석 ${i + 1}`;
        const body = pickStr(b, ["body", "text", "content"]);
        return <Section key={i} title={title}>{body ?? "해석 정보가 없어요"}</Section>;
      })}
      {blocks.length === 0 && !summary ? <ErrorEmpty text="해석 내용이 준비되지 않았어요" /> : null}
    </Shell>
  );
}

// ---------- 관상 (5절: 유형·점수 · 부위별 해석 · 얼굴 구역 도식) ----------
function FaceView({ p }: { p: AnyObj }) {
  const features = entriesOf(p.features);
  const topics = entriesOf(p.topicResults);
  const summary = pickStr(p, ["summary"]);
  const typeStr = pickStr(p, ["faceType", "type", "typeName"]);
  const totalScore = pickNum(p, ["score", "totalScore", "faceScore"]);
  return (
    <Shell label="관상">
      {(typeStr || totalScore != null) && (
        <div style={{ display: "flex", gap: 10, marginBottom: 4 }}>
          {typeStr ? <span style={{ fontSize: 13, fontWeight: 700, background: "#FFFFFF12", borderRadius: 10, padding: "8px 14px" }}>유형 · {typeStr}</span> : null}
          {totalScore != null ? <span style={{ fontSize: 13, fontWeight: 700, background: "#FFFFFF12", borderRadius: 10, padding: "8px 14px" }}>점수 · {totalScore}</span> : null}
        </div>
      )}
      <div style={{ margin: "14px 0", display: "flex", justifyContent: "center" }}>
        {/* 얼굴 구역 강조 도식 — 이마/눈/코/입/턱 */}
        <svg width="150" height="190" viewBox="0 0 150 190" role="img" aria-label="얼굴 구역 도식">
          <ellipse cx="75" cy="95" rx="52" ry="70" fill="none" stroke={GOLD} strokeWidth="2" opacity="0.8" />
          <rect x="48" y="30" width="54" height="20" rx="8" fill={GOLD} opacity="0.25" />
          <text x="75" y="44" textAnchor="middle" fontSize="9" fill="#F5EFE6">이마</text>
          <rect x="34" y="62" width="34" height="14" rx="7" fill={GOLD} opacity="0.25" />
          <rect x="82" y="62" width="34" height="14" rx="7" fill={GOLD} opacity="0.25" />
          <text x="75" y="73" textAnchor="middle" fontSize="9" fill="#F5EFE6">눈</text>
          <rect x="64" y="88" width="22" height="16" rx="8" fill={GOLD} opacity="0.25" />
          <text x="75" y="100" textAnchor="middle" fontSize="9" fill="#F5EFE6">코</text>
          <rect x="56" y="114" width="38" height="14" rx="7" fill={GOLD} opacity="0.25" />
          <text x="75" y="125" textAnchor="middle" fontSize="9" fill="#F5EFE6">입</text>
          <rect x="55" y="140" width="40" height="16" rx="8" fill={GOLD} opacity="0.25" />
          <text x="75" y="152" textAnchor="middle" fontSize="9" fill="#F5EFE6">턱</text>
        </svg>
      </div>
      {features.map((f, i) => (
        <Section key={i} title={f.key ?? pickStr(f.obj, ["region", "title", "name", "label", "part"]) ?? `특징 ${i + 1}`}>
          {pickStr(f.obj, ["text", "description", "interpretation", "body", "content"]) ?? "해석 정보가 없어요"}
        </Section>
      ))}
      {topics.map((t, i) => {
        const score = pickNum(t.obj, ["score", "point", "value"]);
        return (
          <Section key={i} title={`${t.key ?? pickStr(t.obj, ["topic", "title", "name", "label"]) ?? `운세 ${i + 1}`}${score != null ? ` · ${score}점` : ""}`}>
            {pickStr(t.obj, ["text", "description", "interpretation", "body"]) ?? "해석 정보가 없어요"}
          </Section>
        );
      })}
      {summary ? <Section title="총평">{summary}</Section> : null}
      {features.length === 0 && topics.length === 0 && !summary ? <ErrorEmpty text="관상 분석 내용이 준비되지 않았어요" /> : null}
    </Shell>
  );
}

// ---------- 손금 (5절: 주요 라인 분석 · 점수 · 손 라인 도식) ----------
function PalmView({ p }: { p: AnyObj }) {
  const lines = entriesOf(p.lines);
  const topics = entriesOf(p.topicResults);
  const summary = pickStr(p, ["summary"]);
  const lineNames = ["생명선", "두뇌선", "감정선", "운명선"];
  return (
    <Shell label="손금">
      <div style={{ margin: "10px 0 16px", display: "flex", justifyContent: "center" }}>
        {/* 손 라인 도식 — 4대 주요 라인 강조 */}
        <svg width="140" height="200" viewBox="0 0 140 200" role="img" aria-label="손금 라인 도식">
          <path d="M40 60 L40 20 M58 55 L58 12 M76 57 L76 14 M94 62 L94 26 M40 62 L108 62 L104 150 Q74 178 44 150 Z" fill="none" stroke={GOLD} strokeWidth="2" opacity="0.85" strokeLinejoin="round" />
          <path d="M46 84 Q68 96 96 86" fill="none" stroke="#FF8E8E" strokeWidth="2.2" />
          <text x="8" y="90" fontSize="8" fill="#F5EFE6">생명선</text>
          <path d="M46 100 Q70 104 98 98" fill="none" stroke={GOLD} strokeWidth="2.2" />
          <text x="8" y="106" fontSize="8" fill="#F5EFE6">두뇌선</text>
          <path d="M48 116 Q70 112 96 114" fill="none" stroke="#8EB4FF" strokeWidth="2.2" />
          <text x="8" y="122" fontSize="8" fill="#F5EFE6">감정선</text>
          <path d="M70 62 L66 132" fill="none" stroke="#B48EFF" strokeWidth="2.2" />
          <text x="98" y="70" fontSize="8" fill="#F5EFE6">운명선</text>
        </svg>
      </div>
      {lines.map((l, i) => {
        const score = pickNum(l.obj, ["score", "point", "value"]);
        return (
          <Section key={i} title={`${l.key ?? pickStr(l.obj, ["name", "title", "label", "line"]) ?? lineNames[i] ?? `라인 ${i + 1}`}${score != null ? ` · ${score}점` : ""}`}>
            {pickStr(l.obj, ["text", "description", "interpretation", "body"]) ?? "해석 정보가 없어요"}
          </Section>
        );
      })}
      {topics.map((t, i) => {
        const score = pickNum(t.obj, ["score", "point", "value"]);
        return (
          <Section key={i} title={`${t.key ?? pickStr(t.obj, ["topic", "title", "name", "label"]) ?? `운세 ${i + 1}`}${score != null ? ` · ${score}점` : ""}`}>
            {pickStr(t.obj, ["text", "description", "interpretation", "body"]) ?? "해석 정보가 없어요"}
          </Section>
        );
      })}
      {summary ? <Section title="총평">{summary}</Section> : null}
      {lines.length === 0 && topics.length === 0 && !summary ? <ErrorEmpty text="손금 분석 내용이 준비되지 않았어요" /> : null}
    </Shell>
  );
}

// ---------- 소원방 결과 (REQ-25 — 초대(/w/)와 화면·문구 구분) ----------
function WishResultView({ p }: { p: AnyObj }) {
  const summary = pickStr(p, ["summary"]);
  const levelName = pickStr(p, ["levelName"]);
  const daysLit = pickNum(p, ["daysLit"]);
  const level = pickNum(p, ["level"]);
  const color = pickStr(p, ["wishColor"]) ?? "hope";
  const colorHex: Record<string, string> = { hope: "#7FB5FF", love: "#FF8EB4", health: "#7BE0A8", wealth: "#FFD36E", dream: "#C39BFF" };
  const c = colorHex[color] ?? GOLD;
  return (
    <Shell label="소원방 결과">
      <p style={{ margin: "0 0 16px", fontSize: 15, fontFamily: SERIF, color: "#F5EFE6" }}>
        이 소원의 여정이 어떻게 끝났는지 보여드려요 <span style={{ color: "#C9BFAF", fontSize: 12 }}>(초대 화면이 아닙니다)</span>
      </p>
      <div style={{ display: "flex", alignItems: "center", gap: 16, borderRadius: 14, background: "#FFFFFF0A", border: `1px solid ${c}44`, padding: 18 }}>
        <div style={{ fontSize: 40 }}>🏮</div>
        <div>
          <div style={{ fontSize: 16, fontWeight: 800, fontFamily: SERIF, color: c }}>소원이 하늘에 닿았어요</div>
          <div style={{ fontSize: 12.5, color: "#C9BFAF", marginTop: 2 }}>
            {levelName ? `레벨 ${level ?? "-"} · ${levelName}` : null}
            {daysLit != null ? ` · ${daysLit}일 점등` : null}
          </div>
        </div>
      </div>
      {daysLit != null ? (
        <div style={{ marginTop: 14 }}>
          <div style={{ height: 8, borderRadius: 999, background: "#FFFFFF12", overflow: "hidden" }}>
            <div style={{ width: `${Math.min(100, (daysLit / 100) * 100)}%`, height: "100%", background: `linear-gradient(90deg, ${c}66, ${c})` }} />
          </div>
          <div style={{ fontSize: 11.5, color: "#8F857A", marginTop: 4 }}>달성 여정 — {daysLit}일의 정성</div>
        </div>
      ) : null}
      <FallbackLines summary={summary} highlights={p.highlights} />
    </Shell>
  );
}

// ---------- 귀인지도 관계 결과 ----------
// [V2 6종 전환 — 2026-11] 기존에는 구 5종 체계 중 3종만 쓰는 레거시
// 집계(guin=귀인/oreunpal=오른팔/horang=호랑이 선생)만 지원했는데, Flutter
// 쪽 화면(`guinji_result_card_screen.dart`)은 V2 6종(CHEON_GWII/HAP/
// SANG_SAENG/SANG_GEUK/BI_HWA/CHUNG) 집계 맵을 `relationCounts` 필드로
// 보낸 지 오래라 실제로는 항상 폴백(summary/highlights)만 타고 있었다.
// `relationCounts`를 최우선으로 읽어 V2 6종 카드형 집계를 그리고, 레거시
// `guin/oreunpal/horang`(이미 생성된 과거 공유 링크 보존용)은 하위
// 호환으로만 유지한다. 1:1 관계 상세 공유(관계 유형 하나만 담긴
// `relationType`/`relationLabel`)는 집계가 아니라 그 유형 하나의 소개를
// 보여준다.
const V2_RELATION_LABELS: Record<string, string> = {
  CHEON_GWII: "천생귀인",
  HAP: "인연합",
  SANG_SAENG: "상생동행",
  SANG_GEUK: "상극조율",
  BI_HWA: "동류동반",
  CHUNG: "충돌극복",
};
const V2_RELATION_ORDER = ["CHEON_GWII", "HAP", "SANG_SAENG", "SANG_GEUK", "BI_HWA", "CHUNG"];
const V2_RELATION_COLORS: Record<string, string> = {
  CHEON_GWII: "#F5CF6A",
  HAP: "#6FD3A0",
  SANG_SAENG: "#7FB5FF",
  SANG_GEUK: "#FF8E8E",
  BI_HWA: "#B59CF0",
  CHUNG: "#E7975A",
};

function asRelationCounts(v: unknown): Record<string, number> | null {
  const o = asObj(v);
  if (!o) return null;
  const out: Record<string, number> = {};
  for (const key of V2_RELATION_ORDER) {
    const n = pickNum(o, [key]);
    if (n !== null) out[key] = n;
  }
  return Object.keys(out).length > 0 ? out : null;
}

// [1:1 관계 상세 오행 한글 표기 — 2027-02] Flutter
// `guinji_relation_meta.dart`의 guinjiOhaengTypes와 동일한 한자/한글
// 매핑. 앱이 payload.ohaeng에 'mok'/'hwa'/'to'/'geum'/'su' 코드값만
// 보내므로(guinji_map_relation_detail_screen.dart), 웹에서 사람이 읽을
// 수 있는 표기로 변환한다.
const OHAENG_LABEL: Record<string, { hanja: string; name: string; color: string }> = {
  mok: { hanja: "木", name: "목", color: "#6FD3A0" },
  hwa: { hanja: "火", name: "화", color: "#FF8E8E" },
  to: { hanja: "土", name: "토", color: "#E7C878" },
  geum: { hanja: "金", name: "금", color: "#C9BFAF" },
  su: { hanja: "水", name: "수", color: "#7FB5FF" },
};

function RelationshipView({ p }: { p: AnyObj }) {
  const summary = pickStr(p, ["summary"]);
  const highlights = asList(p.highlights).filter((h): h is string => typeof h === "string");
  const relationLabel = pickStr(p, ["relationLabel"]);

  // [1:1 관계 상세 개인 데이터 — 2027-02 버그수정] 귀인지도 "관계 상세"
  // 화면(GuinjiMapRelationDetailScreen._handleShare)이 personName/
  // personBirth/score/ohaeng/note를 payload로 이미 보내고 있었는데,
  // 이 렌더러가 그 필드들을 전혀 읽지 않아 공유 페이지가 앱 화면
  // (이름·생년·점수 카드)과 완전히 다른 "일반 설명문"만 보여주는
  // 문제가 있었다(사용자 리포트: "왜 이게 뜨냐 근본적으로 잘못됐다").
  // 전체 지도 집계 공유(guinji_result_card_screen.dart)는 personName을
  // 보내지 않고 relationCounts만 보내므로, personName이 있을 때만 이
  // 개인 카드를 그리고 없으면 기존 집계/폴백 분기를 그대로 탄다
  // (하위 호환 — 기존에 생성된 공유 링크 렌더를 바꾸지 않는다).
  const personName = pickStr(p, ["personName"]);
  const personBirth = pickStr(p, ["personBirth"]);
  const score = pickNum(p, ["score"]);
  const ohaengKey = pickStr(p, ["ohaeng"]);
  const note = pickStr(p, ["note"]);
  const ohaeng = ohaengKey ? OHAENG_LABEL[ohaengKey] : null;

  // 1) V2 6종 집계(귀인지도 전체 지도 공유 — `relationCounts` 맵).
  const v2Counts = asRelationCounts(p.relationCounts);
  // 2) 레거시 구 3종 집계(과거 생성된 공유 링크 하위 호환).
  const guin = pickNum(p, ["guin"]);
  const oreunpal = pickNum(p, ["oreunpal"]);
  const horang = pickNum(p, ["horang"]);
  const legacyCards = [
    { label: "귀인", value: guin, color: "#F5CF6A" },
    { label: "오른팔", value: oreunpal, color: "#6FD3A0" },
    { label: "호랑이 선생", value: horang, color: "#B59CF0" },
  ].filter((c) => c.value !== null);

  const v2Cards = v2Counts
    ? V2_RELATION_ORDER.filter((k) => v2Counts[k] !== undefined).map((k) => ({
        label: V2_RELATION_LABELS[k],
        value: v2Counts[k],
        color: V2_RELATION_COLORS[k],
      }))
    : [];

  const cards = v2Cards.length > 0 ? v2Cards : legacyCards;
  const relationColor = ohaeng?.color ?? GOLD;

  // [개인 관계 상세 카드] personName이 있는 공유만 이 경로를 탄다.
  if (personName) {
    const initial = personName.trim().slice(0, 1) || "?";
    return (
      <Shell label={relationLabel ? `귀인지도 · ${relationLabel}` : "귀인지도"}>
        <div style={{ borderRadius: 20, background: "#FFFFFF0A", border: "1px solid #FFFFFF14", padding: "28px 20px", textAlign: "center" }}>
          <div
            style={{
              width: 64,
              height: 64,
              margin: "0 auto",
              borderRadius: "50%",
              display: "flex",
              alignItems: "center",
              justifyContent: "center",
              fontSize: 26,
              fontWeight: 800,
              fontFamily: SERIF,
              color: "#fff",
              background: `linear-gradient(160deg, ${relationColor}, ${relationColor}CC)`,
            }}
          >
            {initial}
          </div>
          {relationLabel ? (
            <div style={{ marginTop: 12, display: "inline-flex", alignItems: "center", gap: 6, fontSize: 12, fontWeight: 700, color: relationColor, border: `1px solid ${relationColor}55`, borderRadius: 999, padding: "4px 12px" }}>
              {relationLabel}
            </div>
          ) : null}
          <div style={{ marginTop: 10, fontSize: 20, fontWeight: 800, fontFamily: SERIF, color: "#F5EFE6" }}>{personName}</div>
          {personBirth ? <div style={{ marginTop: 2, fontSize: 11, color: "#8F857A" }}>{personBirth}</div> : null}
          {score != null ? (
            <>
              <div style={{ marginTop: 16, display: "flex", alignItems: "baseline", justifyContent: "center", gap: 4 }}>
                <span style={{ fontSize: 40, fontWeight: 800, color: relationColor }}>{score}</span>
                <span style={{ fontSize: 13, color: "#C9BFAF" }}>/ 100</span>
              </div>
              <div style={{ marginTop: 2, fontSize: 10.5, color: "#8F857A" }}>관계 케미 점수</div>
            </>
          ) : null}
        </div>

        {summary ? (
          <Section title="관계의 결">{summary}</Section>
        ) : null}

        {ohaeng ? (
          <div style={{ marginTop: 14, display: "flex", alignItems: "center", gap: 12, borderRadius: 14, background: "#FFFFFF0A", border: "1px solid #FFFFFF14", padding: 16 }}>
            <div style={{ width: 44, height: 44, flexShrink: 0, borderRadius: 12, display: "flex", alignItems: "center", justifyContent: "center", fontSize: 18, fontWeight: 800, fontFamily: SERIF, color: ohaeng.color, border: `1px solid ${ohaeng.color}66`, background: `${ohaeng.color}22` }}>
              {ohaeng.hanja}
            </div>
            <div>
              <div style={{ fontSize: 13, fontWeight: 700, color: "#F5EFE6" }}>{ohaeng.name}({ohaeng.hanja}) 기운의 사람</div>
              {note ? <div style={{ marginTop: 2, fontSize: 11, color: "#C9BFAF" }}>{note}</div> : null}
            </div>
          </div>
        ) : null}

        {highlights.length > 0 ? (
          <Section title="주요 내용">
            {highlights.map((h, i) => (
              <div key={i}>· {h}</div>
            ))}
          </Section>
        ) : null}
      </Shell>
    );
  }

  return (
    <Shell label={relationLabel ? `귀인지도 · ${relationLabel}` : "귀인지도"}>
      {summary ? <p style={{ margin: "0 0 14px", fontSize: 14, lineHeight: 1.7, color: "#C9BFAF" }}>{summary}</p> : null}
      {cards.length > 0 ? (
        <div style={{ display: "grid", gridTemplateColumns: `repeat(${Math.min(cards.length, 3)}, 1fr)`, gap: 10 }}>
          {cards.map((c) => (
            <div
              key={c.label}
              style={{ borderRadius: 14, background: "#FFFFFF0A", border: "1px solid #FFFFFF14", padding: "16px 10px", textAlign: "center" }}
            >
              <p style={{ margin: 0, fontSize: 22, fontWeight: 800, color: c.color }}>
                {c.value}
                <span style={{ marginLeft: 2, fontSize: 13, fontWeight: 700 }}>명</span>
              </p>
              <p style={{ margin: "6px 0 0", fontSize: 11.5, fontWeight: 700, color: "#C9BFAF" }}>{c.label}</p>
            </div>
          ))}
        </div>
      ) : null}
      {cards.length === 0 && highlights.length > 0 ? (
        <Section title="주요 내용">
          {highlights.map((h, i) => (
            <div key={i}>· {h}</div>
          ))}
        </Section>
      ) : null}
      {cards.length === 0 && highlights.length === 0 && !summary ? <ErrorEmpty text="관계 분석 내용이 준비되지 않았어요" /> : null}
    </Shell>
  );
}

// ---------- 궁합지도 결과 카드 ----------
// [궁합지도 "결과 카드" FeedTemplate화 — 2027-02] GunghapShareCardScreen이
// 보내는 payload(ownerName/guestName/majorHanja/majorName/subDisplay/score/
// quote)를 귀인지도 1:1 관계상세 카드(RelationshipView의 personName 분기)와
// 유사한 레이아웃으로 그린다. 생년월일·사주 한자 등은 앱이 애초에 이
// payload에 담지 않는다(화이트리스트 원칙 — gunghap_share_card_screen.dart
// 참고).
const GH_ACCENT = "#B59CF0";

function GunghapView({ p }: { p: AnyObj }) {
  const ownerName = pickStr(p, ["ownerName"]) ?? "";
  const guestName = pickStr(p, ["guestName"]) ?? "";
  const majorHanja = pickStr(p, ["majorHanja"]);
  const majorName = pickStr(p, ["majorName"]);
  const subDisplay = pickStr(p, ["subDisplay"]);
  const score = pickNum(p, ["score"]);
  const quote = pickStr(p, ["quote"]);
  const showSub = subDisplay && subDisplay !== majorName;

  return (
    <Shell label="궁합지도">
      <div style={{ borderRadius: 20, background: "#FFFFFF0A", border: "1px solid #FFFFFF14", padding: "28px 20px", textAlign: "center" }}>
        <div style={{ fontSize: 12, fontWeight: 700, letterSpacing: 2, color: GH_ACCENT }}>GUINJIDO</div>
        <div style={{ marginTop: 14, fontSize: 20, fontWeight: 800, fontFamily: SERIF, color: "#F5EFE6" }}>
          {ownerName} ✦ {guestName}
        </div>
        {(majorHanja || majorName) ? (
          <div style={{ marginTop: 6, fontSize: 13, color: "#C9BFAF" }}>
            {majorHanja ? `${majorHanja} · ` : ""}
            {majorName ?? ""}
            {showSub ? ` · ${subDisplay}` : ""}
          </div>
        ) : null}
        {score != null ? (
          <>
            <div style={{ marginTop: 18, display: "flex", alignItems: "baseline", justifyContent: "center", gap: 4 }}>
              <span style={{ fontSize: 40, fontWeight: 800, color: GH_ACCENT }}>{score}</span>
              <span style={{ fontSize: 13, color: "#C9BFAF" }}>/ 100</span>
            </div>
            <div style={{ marginTop: 2, fontSize: 10.5, color: "#8F857A" }}>궁합 점수</div>
          </>
        ) : null}
      </div>
      {quote ? <Section title="한 줄 요약">{quote}</Section> : null}
      {!quote && score == null && !majorName ? <ErrorEmpty text="궁합 결과 내용이 준비되지 않았어요" /> : null}
    </Shell>
  );
}

export function ServiceResultView(props: { resultType: string; payload: unknown; createdAt: string | null }) {
  const o = asObj(props.payload);
  if (!o) {
    return (
      <Shell label={props.resultType}>
        <FallbackLines summary={null} highlights={[]} />
      </Shell>
    );
  }
  const kind = typeof o.kind === "string" ? o.kind : props.resultType;
  switch (kind) {
    case "tarot":
      return <TarotView p={o} />;
    case "saju":
    case "fortune":
      return <SajuView p={o} createdAt={props.createdAt} />;
    case "face":
      return <FaceView p={o} />;
    case "palm":
      return <PalmView p={o} />;
    case "wish":
      return <WishResultView p={o} />;
    case "relationship":
      return <RelationshipView p={o} />;
    case "gunghap":
      return <GunghapView p={o} />;
    default:
      return (
        <Shell label={props.resultType}>
          <FallbackLines summary={pickStr(o, ["summary"])} highlights={o.highlights} />
        </Shell>
      );
  }
}

// [REQ-21/23 — 웹 공유 버튼용 링크는 웹 결과 페이지 URL]
export function isWebShareSource(v: string | undefined): boolean {
  return v === "web";
}

export { BRAND_BG, GOLD, SERIF };
export const _unusedLink = Link;
