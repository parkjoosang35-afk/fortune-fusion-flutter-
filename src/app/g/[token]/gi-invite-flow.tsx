"use client";
// [2026-12, 진짜 1:1 포팅 — guinji_invite_nextjs/components/InviteFlow.jsx]
// ============================================================
//  귀인지도 초대장 웹 — 한 페이지 4단계 (URL 그대로)
//   1 invite  초대장 (호스트 지도 + "당신의 자리")
//   2 form    사주 입력 → '관계 확인하기' 누르면 버튼 안에서만 로딩
//   3 result  결과 페이지 (바로 열림)
//   4 expired 링크 만료 · 중단
//  규칙: 한자 표기 없음 · 네이비 배경 · 하단바 고정 · 결제 버튼 없음 · 결과 후 자동 이동 없음 · 웹 참여 0P
// ============================================================
//
// [이전 작업과의 차이 — 반드시 기록] Phase 1(`guinji-invite-interactive.tsx`)
// 은 상태 기계 개념(invite/form/result 3단계)만 빌려오고, 실제 마크업은
// 기존 GM 네이비 테마(Tailwind 임의값) + 기존 컴포넌트(AppBar/HeaderCopy/
// 請·記 박스/GuinjiTpMap)로 전부 새로 짰다. 이 파일은 그 대신
// `InviteFlow.jsx`의 JSX 구조·클래스명(`gi-*`)·카피 문구를 단어 하나까지
// 그대로 옮기고, 데이터 연결부(`joinInvite`/`getInvite`/`charFace`)만
// 실제 admin_web 계약에 맞춘 `gi-api.ts`/`char-face.ts`로 교체했다.
//
// [충돌 플래그 — terms 링크] 원본은 `/terms/guinji-birth`(이 프로젝트에
// 존재하지 않는 경로)로 "생년월일 정보 수집·이용 동의" 보기 링크를 건다.
// admin_web에는 `/terms`, `/privacy-policy`만 존재해 가장 가까운
// `/privacy-policy`로 연결했다 — 문구·위치는 원본 그대로, 링크 대상만
// 실존 경로로 대체했다(최종 응답에서 플래그).
import { useEffect, useState } from "react";
import InviteMap from "./gi-invite-map";
import { Seal, Face, Btn, Stars, Field, Seg, ScoreRing, todayLine, TabBar } from "./gi-parts";
import { CATEGORIES, REASONS, TIPS, typeOf, gradeOf, noHanja } from "./gi-types";
import { DEEP_PREVIEW, CHAPTERS, CHAPTER_BODY, fillDeep } from "./gi-deep-preview";
import { joinInvite, appLink, storeLink, type GiInvite, type GiJoinResult } from "./gi-api";
import { charFace } from "./char-face";
import { MakeMyMapButton } from "./make-my-map-button";
import type { GuinjiV2RelationType } from "@/lib/guinji-v2/relation";

interface FormState {
  name: string;
  gender: "M" | "F" | "";
  year: string;
  month: string;
  day: string;
  calendar: "solar" | "lunar" | "leap";
  hour: string;
  minute: string;
  timeUnknown: boolean;
  agree: boolean;
}

const INITIAL_FORM: FormState = {
  name: "", gender: "", year: "", month: "", day: "", calendar: "solar", hour: "", minute: "", timeUnknown: false, agree: false,
};

export default function InviteFlow({ token, invite }: { token: string; invite: GiInvite }) {
  const [step, setStep] = useState<"invite" | "form" | "result" | "expired">("invite");
  const [form, setForm] = useState<FormState>(INITIAL_FORM);
  const [result, setResult] = useState<GiJoinResult | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [toast, setToast] = useState<string | null>(null);
  const host = invite.host || { name: "" };
  // [타입 변환 — 2026-12 갱신] GiInvite.host.gender는 "M"|"F"|null|undefined,
  // charFace()의 CharFaceParams.gender는 "male"|"female"|null을 기대해
  // 타입만 변환한다. /profile이 이제 ownerGender를 실제로 내려주므로
  // (gi-api.ts getInvite() 참고) 여기서 실제 호스트 성별 값이 전달된다 —
  // 더 이상 "항상 null" 폴백이 아니다.
  const hostGender: "male" | "female" | null = host.gender === "M" ? "male" : host.gender === "F" ? "female" : null;
  const hostFace = charFace({ id: "host", name: host.name, gender: hostGender, birthYear: host.birthYear ?? null });

  useEffect(() => { window.scrollTo(0, 0); }, [step]);
  useEffect(() => {
    if (!toast) return;
    const t = setTimeout(() => setToast(null), 2200);
    return () => clearTimeout(t);
  }, [toast]);

  // [Plan B — 1회용 초대 토큰, 2026-12] "used"(이미 누군가 이 링크로 참여를
  // 완료해 잠긴 상태)는 "expired"(링크 자체가 만료/중단/미존재)와
  // 안내 문구를 달리해야 한다 — "이미 답한 링크"임을 분명히 알려주어야
  // 해당 사람이 "내 응답이 없어졌나" 혼란하지 않는다.
  if (invite.status === "used") return <Expired token={token} reason="used" />;
  if (invite.status !== "ok") return <Expired token={token} reason="expired" />;

  const submit = async () => {
    if (busy) return;
    setError(null);
    setBusy(true);
    try {
      const r = await joinInvite(token, {
        name: form.name.trim(),
        gender: form.gender,
        year: +form.year,
        month: +form.month,
        day: +form.day,
        calendar: form.calendar,
        hour: form.timeUnknown || form.hour === "" ? null : +form.hour,
        minute: form.timeUnknown || form.minute === "" ? null : +form.minute,
        timeUnknown: form.timeUnknown,
        agree: form.agree,
      });
      setResult(r);
      setStep("result");
    } catch (e) {
      if (e instanceof Error && (e as Error & { code?: string }).code === "expired") {
        setStep("expired");
        return;
      }
      setError("잠시 후 다시 시도해 주세요");
    } finally {
      setBusy(false);
    }
  };

  return (
    <main className="gi-root">
      <Stars />
      <div className="gi-col">
        {step === "invite" && <InviteStep host={host} hostFace={hostFace} invite={invite} token={token} onNext={() => setStep("form")} />}
        {step === "form" && (
          <FormStep host={host} hostFace={hostFace} form={form} setForm={setForm} error={error} busy={busy} onBack={() => setStep("invite")} onSubmit={submit} />
        )}
        {step === "result" && result && (
          <ResultStep host={host} hostFace={hostFace} invite={invite} form={form} r={result} token={token} onToast={setToast} />
        )}
        {step === "expired" && <ExpiredBody token={token} />}
      </div>
      <TabBar href={appLink(token)} />
      {toast && <div className="gi-toast" role="status">{toast}</div>}
    </main>
  );
}

type Host = GiInvite["host"];

/* ---------------- 1. 초대장 ---------------- */
function InviteStep({
  host, hostFace, invite, token, onNext,
}: {
  host: Host; hostFace: string; invite: GiInvite; token: string; onNext: () => void;
}) {
  const cat = (k: string) => CATEGORIES.find((c) => c.k === k)!.types.reduce((a, t) => a + (invite.counts[t] || 0), 0);
  return (
    <>
      <header className="gi-top">
        {/* [2026-12, 사용자 지시 — 영어 라벨 삭제] Flutter 앱판 초대장에서는
            이미 제거된 영문 브랜드 라벨("SINTONG · GUINJI MAP")이 이
            Next.js 1:1 포팅판에만 남아 있던 불일치를 바로잡는다. 레이아웃
            (앱으로 열기 버튼을 오른쪽에 두는 flex 구조)은 그대로 유지하기
            위해 빈 span으로 자리만 비워둔다. */}
        <span className="gi-brand" aria-hidden="true" />
        <a className="gi-pill" href={appLink(token)}>앱으로 열기</a>
      </header>
      <section className="gi-body gi-step">
        <article className="gi-card-inv" aria-label="귀인지도 초대장">
          <i className="gi-corner tl" /><i className="gi-corner tr" /><i className="gi-corner bl" /><i className="gi-corner br" />
          <div className="gi-inv-head">
            <div className="gi-mono" style={{ color: "var(--gi-gold)" }}>INVITATION</div>
            <h1 className="gi-h1">{host.name}님이<br />당신을 <span className="gi-gold">귀인지도</span>에<br />초대했어요</h1>
            <p className="gi-sub">생년월일을 넣으면 두 사람이 어떤 인연인지<br />지도 위에 별로 떠올라요</p>
          </div>
          <div className="gi-map"><InviteMap hostFace={hostFace} counts={invite.counts} /></div>
          <div className="gi-inv-count">
            {invite.total > 0 ? (
              <div className="gi-cap" style={{ color: "var(--gi-mut)" }}>이미 <b className="gi-gold">{invite.total}명</b>의 인연이 {host.name}님 곁에 떠 있어요</div>
            ) : (
              <div className="gi-cap" style={{ color: "var(--gi-mut)" }}>당신이 {host.name}님 지도의 첫 번째 별이 돼요</div>
            )}
            {invite.total > 0 && (
              <div className="gi-cats">
                {CATEGORIES.map((c) => (
                  <span key={c.k} className="gi-cat">
                    <span style={{ display: "inline-flex", gap: 2 }}>{c.types.map((t) => <Seal key={t} type={t} size={16} rotate={0} />)}</span>
                    {c.label} {cat(c.k)}
                  </span>
                ))}
              </div>
            )}
          </div>
          <div className="gi-inv-sign">
            <span className="gi-mono" style={{ letterSpacing: ".2em" }}>{todayLine()}</span>
            <b>— {host.name} 드림</b>
          </div>
        </article>

        <div className="gi-steps" aria-label="참여 방법">
          {([["1", "생년월일 입력", "30초면 끝나요"], ["2", "바로 결과", "여섯 가지 인연 중 하나"], ["3", "지도에 내 별", "케미 점수까지"]] as const).map(([n, t, s]) => (
            <div key={n}><div className="n">{n}</div><div className="t">{t}</div><div className="s">{s}</div></div>
          ))}
        </div>
        <p className="gi-cap" style={{ textAlign: "center", marginTop: 14 }}>{host.name}님에게는 이름과 관계 결과만 보여요. 생년월일은 공개되지 않아요.</p>
        {/* [Plan B — 1회용 초대 토큰, 2026-12] 이 링크는 한 번 답하면 다시
            쓸 수 없다는 사실을 참여 전에 가볍게 미리 알려준다(참여 완료 후
            갑자기 "이미 사용됨"을 보고 당황하지 않도록). */}
        <p className="gi-cap" style={{ textAlign: "center", marginTop: 6, color: "var(--gi-gold)" }}>
          ✦ 이 초대장은 1회만 열 수 있어요 — 답하면 바로 닫혀요
        </p>
      </section>
      <footer className="gi-foot">
        <Btn onClick={onNext}>내 인연 확인하기</Btn>
      </footer>
    </>
  );
}

/* ---------------- 2. 사주 입력 ---------------- */
function FormStep({
  host, hostFace, form, setForm, error, busy, onBack, onSubmit,
}: {
  host: Host; hostFace: string; form: FormState; setForm: (fn: (f: FormState) => FormState) => void;
  error: string | null; busy: boolean; onBack: () => void; onSubmit: () => void;
}) {
  const set = <K extends keyof FormState>(k: K) => (v: FormState[K]) => setForm((f) => ({ ...f, [k]: v }));
  const num = (k: "year" | "month" | "day" | "hour" | "minute", max: number) => (e: React.ChangeEvent<HTMLInputElement>) =>
    setForm((f) => ({ ...f, [k]: e.target.value.replace(/\D/g, "").slice(0, max) }));
  const y = +form.year, mo = +form.month, d = +form.day;
  const dateOk = y >= 1920 && y <= new Date().getFullYear() && mo >= 1 && mo <= 12 && d >= 1 && d <= 31;
  const filled = form.name.trim() && form.gender && dateOk;
  const ok = Boolean(filled) && form.agree && !busy;
  // [사용자 지시 반영 — 2차] 무엇이 비었는지 안내하던 3단계 문구
  // ("이름·생년월일·동의를 채워 주세요" / "정보 이용에 동의해 주세요" /
  // "관계 확인하기")를 없애고, 버튼은 항상 "결과 보기"로 고정한다.
  // 입력이 덜 되었으면(ok=false) 버튼은 비활성 상태(.gi-btn--dis)로
  // 보이는 것만으로 충분하고, 무엇이 비었는지는 입력란 자체(필수 배지)가
  // 이미 보여주고 있어 버튼 문구로 또 반복할 필요가 없다.
  const label = busy ? (<><span className="gi-spin" aria-hidden />두 사람의 사주를 읽는 중</>) : "결과 보기";
  const preview = dateOk && form.gender ? charFace({ id: "guest", name: form.name, gender: form.gender === "M" ? "male" : "female", birthYear: y }) : null;

  return (
    <>
      <header className="gi-top">
        <button className="gi-back" onClick={onBack} aria-label="초대장으로">‹</button>
        <span className="gi-brand">MY BIRTH</span>
        <span style={{ width: 38 }} />
      </header>
      <section className="gi-body gi-step">
        <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
          <span style={{ position: "relative", width: 104, height: 56, flexShrink: 0 }}>
            <Face src={hostFace} d={56} glow />
            <span style={{ position: "absolute", left: 48, top: 0 }}>
              {preview ? (
                <Face src={preview} d={56} ring="var(--gi-fg)" />
              ) : (
                <span style={{ width: 56, height: 56, borderRadius: 28, display: "inline-flex", alignItems: "center", justifyContent: "center", border: "1.5px dashed var(--gi-gold)", background: "rgba(24,33,63,.9)", color: "var(--gi-gold)", font: "700 20px/1 var(--gi-display)" }}>?</span>
              )}
            </span>
          </span>
          <div>
            <div className="gi-mono">YOUR STAR</div>
            <div className="gi-h2" style={{ marginTop: 6 }}>{host.name}님과 나,<br />어떤 인연일까요</div>
          </div>
        </div>

        <Field label="이름" req>
          <input className="gi-in" value={form.name} onChange={(e) => set("name")(e.target.value.slice(0, 10))} placeholder={`${host.name}님 지도에 표시될 이름`} autoComplete="nickname" />
        </Field>
        <Field label="성별" req hint="성별과 나이에 맞는 캐릭터로 지도에 떠요">
          <Seg options={[["F", "여성"], ["M", "남성"]]} value={form.gender} onChange={(v) => set("gender")(v as FormState["gender"])} />
        </Field>
        <Field label="생년월일" req>
          <div className="gi-row" style={{ gridTemplateColumns: "1.6fr 1fr 1fr" }}>
            <input className="gi-in" inputMode="numeric" placeholder="년 (1996)" value={form.year} onChange={num("year", 4)} aria-label="태어난 해" />
            <input className="gi-in" inputMode="numeric" placeholder="월" value={form.month} onChange={num("month", 2)} aria-label="태어난 달" />
            <input className="gi-in" inputMode="numeric" placeholder="일" value={form.day} onChange={num("day", 2)} aria-label="태어난 날" />
          </div>
          <div style={{ marginTop: 8 }}><Seg options={[["solar", "양력"], ["lunar", "음력"], ["leap", "음력(윤달)"]]} value={form.calendar} onChange={(v) => set("calendar")(v as FormState["calendar"])} /></div>
        </Field>
        <Field label="태어난 시간" opt hint="시간을 몰라도 관계는 볼 수 있어요. 알면 조금 더 정확해져요.">
          <div className="gi-row" style={{ gridTemplateColumns: "1fr 1fr 96px" }}>
            <input className="gi-in" inputMode="numeric" placeholder="시 (0~23)" value={form.hour} onChange={num("hour", 2)} disabled={form.timeUnknown} aria-label="태어난 시" />
            <input className="gi-in" inputMode="numeric" placeholder="분" value={form.minute} onChange={num("minute", 2)} disabled={form.timeUnknown} aria-label="태어난 분" />
            <div className="gi-seg" style={{ gridTemplateColumns: "1fr" }}>
              <button type="button" aria-pressed={form.timeUnknown} onClick={() => set("timeUnknown")(!form.timeUnknown)} style={{ height: 52 }}>{form.timeUnknown ? "✓ 모름" : "모름"}</button>
            </div>
          </div>
        </Field>

        <div style={{ marginTop: 22 }}>
          <button type="button" className="gi-check" role="checkbox" aria-checked={form.agree} onClick={() => set("agree")(!form.agree)}>
            <span className="bx">{form.agree ? "✓" : ""}</span>
            <span><b>[필수]</b> 생년월일 정보 수집·이용 동의</span>
            {/* [플래그] 원본 경로 `/terms/guinji-birth`는 admin_web에 없어 `/privacy-policy`로 대체 */}
            <a href="/privacy-policy" className="gi-cap" style={{ marginLeft: "auto", textDecoration: "underline" }} onClick={(e) => e.stopPropagation()}>보기</a>
          </button>
        </div>
        {/* [사용자 지시 반영 — 2차] 포인트 안내 박스 자체를 완전히 삭제.
            애초에 지급되지 않는 포인트를 "안 쌓인다"고 굳이 알려주는 건
            초대장을 받은 사람 입장에서 아무 가치도 없는 정보이자 신뢰만
            깎는 문구이므로, 박스 전체를 들어낸다. */}
        {error && <div className="gi-err" role="alert">{error}</div>}
      </section>
      <footer className="gi-foot">
        <Btn disabled={!ok} onClick={onSubmit} style={busy ? { background: "var(--gi-primary)", color: "var(--gi-on-primary)", opacity: 0.85 } : undefined}>{label}</Btn>
      </footer>
    </>
  );
}

/* ---------------- 3. 결과 페이지 ---------------- */
function ResultStep({
  host, hostFace, invite, form, r, token, onToast,
}: {
  host: Host; hostFace: string; invite: GiInvite; form: FormState; r: GiJoinResult; token: string; onToast: (s: string) => void;
}) {
  const code = r.relationType as GuinjiV2RelationType;
  const T = typeOf(code);
  const score = r.chemistryScore;
  const grade = r.grade || gradeOf(score);
  const reasons = ((r.reasons && r.reasons.length ? r.reasons : REASONS[code]) || []).map(([s, t]) => [s, noHanja(t)] as [string, string]);
  const tips = TIPS[code] || [];
  const guestName = form.name.trim() || "나";
  const guestFace = charFace({ id: "guest", name: form.name, gender: form.gender === "M" ? "male" : "female", birthYear: +form.year });
  const deep = DEEP_PREVIEW[code];
  const teaser = deep ? fillDeep(deep.s0, host.name, guestName) : "";
  const keywords = deep ? deep.kw.map(noHanja).filter(Boolean).slice(0, 5) : [];
  // [2026-12, 사용자 지시 — "결과풀이 미리보기하지말고 다보여줘"] 초대받은
  // 사람(게스트)의 결과 화면은 10장 전체를 자물쇠 없이 바로 다 보여준다.
  // 초대한 사람(호스트)이 복주머니에서 자기 지도 풀이를 여는 플로우는
  // 이 라우트와 별개이며 이번 변경의 대상이 아니다. 2~10장 본문은
  // 관계유형별로 CHAPTER_BODY에 고정돼 있고, {n}/{me} 치환과 한자 제거는
  // fillDeep()을 그대로 재사용한다.
  const chapterBodies: (string | string[])[] = CHAPTER_BODY[code] || [];
  const dash = T.dash
    ? `repeating-linear-gradient(90deg, ${T.color} 0 ${Number(T.dash.split(" ")[0]) * 2}px, transparent 0 ${(Number(T.dash.split(" ")[0]) + Number(T.dash.split(" ")[1])) * 2}px)`
    : T.color;

  const share = async () => {
    const url = typeof window !== "undefined" ? window.location.href : "";
    const text = `나는 ${host.name}님에게 ${T.label}이래요. 당신은 어떤 인연일까요`;
    if (navigator.share) {
      try { await navigator.share({ title: "귀인지도", text, url }); } catch { /* 사용자 취소 — 무시 */ }
    } else {
      try { await navigator.clipboard.writeText(url); } catch { /* 클립보드 권한 없음 — 무시 */ }
      onToast("결과 링크를 복사했어요");
    }
  };

  return (
    <>
      <header className="gi-top">
        <span className="gi-brand" style={{ color: T.color }}>RESULT</span>
        <a className="gi-pill" href={appLink(token)}>앱으로 열기</a>
      </header>
      <section className="gi-body gi-step">
        {/* A. 두 사람 + 유형 */}
        <div className="gi-hero">
          <div className="gi-pair">
            <span style={{ textAlign: "center" }}><Face src={guestFace} d={64} ring="var(--gi-fg)" /><div className="gi-cap" style={{ marginTop: 6, color: "var(--gi-fg)", fontWeight: 700 }}>{guestName}</div></span>
            <span className="ln" style={{ background: dash, margin: "0 6px 22px" }}><span><Seal type={code} size={28} style={{ boxShadow: "0 0 0 3px #10172d" }} /></span></span>
            <span style={{ textAlign: "center" }}><Face src={hostFace} d={64} glow /><div className="gi-cap" style={{ marginTop: 6, color: "var(--gi-fg)", fontWeight: 700 }}>{host.name}</div></span>
          </div>
          <p className="gi-sub" style={{ margin: 0 }}>당신은 {host.name}님에게</p>
          <h1 className="gi-type-big" style={{ color: T.color }}>{T.label}</h1>
          <p className="gi-sub" style={{ marginTop: 4, color: "var(--gi-fg)", fontSize: 16 }}>이에요</p>
        </div>

        {/* B. 점수 — 사용자 확인 완료: 초대받은 사람(게스트)에게는 원점수 그대로 노출 */}
        <div className="gi-box" style={{ marginTop: 18, borderColor: T.color + "55", background: `linear-gradient(180deg, ${T.color}14, rgba(226,232,255,.03))` }}>
          <div className="gi-score">
            <ScoreRing score={score} color={T.color} d={72} />
            <div style={{ flex: 1 }}>
              <div style={{ display: "flex", alignItems: "baseline", justifyContent: "space-between" }}>
                <b style={{ font: "700 15px/1 var(--gi-ui)" }}>케미 점수</b>
                <span style={{ font: "800 14px/1 var(--gi-ui)", color: T.color }}>{grade}등급</span>
              </div>
              <div style={{ height: 6, borderRadius: 3, background: "rgba(226,232,255,.1)", marginTop: 10, overflow: "hidden" }}><div style={{ width: score + "%", height: "100%", borderRadius: 3, background: T.color }} /></div>
              <div className="gi-cap" style={{ marginTop: 8 }}>점수가 높을수록 {host.name}님 지도 가운데에 가까워요</div>
            </div>
          </div>
        </div>

        {/* C. 지도에 내 별 */}
        <div className="gi-box" style={{ padding: "14px 0 4px", background: "rgba(14,20,40,.5)" }}>
          <div className="gi-mono" style={{ padding: "0 16px" }}>{host.name}님의 귀인지도</div>
          <div style={{ margin: "0 -2px" }}><InviteMap hostFace={hostFace} counts={invite.counts} guest={{ relationType: code, chemistryScore: score, name: guestName }} guestFace={guestFace} /></div>
        </div>

        {/* D. 관계의 결 */}
        <div className="gi-box">
          <div className="gi-mono" style={{ marginBottom: 10 }}>관계의 결</div>
          <p className="gi-body-t">{T.desc}</p>
          {keywords.length > 0 && <div className="gi-chips">{keywords.map((k) => <span key={k} className="gi-chip" style={{ borderColor: T.color + "66", color: T.color }}># {k}</span>)}</div>}
        </div>

        {/* E. 근거 */}
        <div className="gi-box">
          <div className="gi-mono" style={{ marginBottom: 6 }}>왜 이렇게 나왔나요</div>
          {reasons.map(([s, t], i) => (
            <div key={i} className="gi-reason">
              <span className="gi-sbadge" style={{ borderColor: T.color, color: T.color }}>{s}</span>
              <span style={{ font: "500 14px/1.5 var(--gi-ui)" }}>{t}</span>
            </div>
          ))}
        </div>

        {/* F. 이어가는 법 */}
        {tips.length > 0 && (
          <div className="gi-box">
            <div className="gi-mono" style={{ marginBottom: 6 }}>이렇게 이어가요</div>
            {tips.map((t, i) => <div key={i} className="gi-tip"><b style={{ color: T.color }}>{i + 1}</b><span>{t}</span></div>)}
          </div>
        )}

        {/* G. 10장 풀이 — 초대받은 사람(게스트)에게는 자물쇠 없이 전체 공개
            (사용자 지시: "결과풀이 미리보기하지말고 다보여줘") */}
        {deep && (
          <div className="gi-box" style={{ background: "linear-gradient(180deg, #18213f, #121a33)" }}>
            <div className="gi-mono" style={{ marginBottom: 12 }}>10장 풀이</div>
            <div style={{ font: "700 12px/1 var(--gi-ui)", color: T.color, marginBottom: 8 }}>01 · {CHAPTERS[0]}</div>
            <p className="gi-body-t" style={{ fontSize: 15, lineHeight: 1.8, marginBottom: 20 }}>{teaser}</p>
            {CHAPTERS.slice(1).map((c, i) => {
              const body = chapterBodies[i];
              if (!body) return null;
              return (
                <div key={i} style={{ marginBottom: i === CHAPTERS.length - 2 ? 0 : 20 }}>
                  <div style={{ font: "700 12px/1 var(--gi-ui)", color: T.color, marginBottom: 8 }}>{String(i + 2).padStart(2, "0")} · {c}</div>
                  {Array.isArray(body) ? (
                    <ul style={{ margin: 0, padding: 0, listStyle: "none" }}>
                      {body.map((line, li) => (
                        <li key={li} className="gi-tip"><b style={{ color: T.color }}>{li + 1}</b><span>{fillDeep(line, host.name, guestName)}</span></li>
                      ))}
                    </ul>
                  ) : (
                    <p className="gi-body-t" style={{ fontSize: 15, lineHeight: 1.8 }}>{fillDeep(body, host.name, guestName)}</p>
                  )}
                </div>
              );
            })}
          </div>
        )}

        <div className="gi-box gi-box--dash">
          <p className="gi-cap" style={{ margin: 0, color: "var(--gi-mut)" }}>참여가 완료돼 {host.name}님의 지도에 당신의 별이 떴어요. 내 지도를 만들면 내 곁의 귀인도 볼 수 있어요.</p>
        </div>

        {/* [1000 복주머니 리퍼럴 보상 — 2026-12, Plan B] r.claimToken은 "참여가
            새로 완료된" 경우에만 내려온다(idempotent 재사용/발급 실패 시 null)
            — 그 경우에만 보상 안내 + 긴급성 문구를 보여준다. claimToken이
            없으면(이미 열람했던 결과를 다시 연 경우 등) 이 박스 자체를
            숨겨 허위 정보를 주지 않는다. */}
        {r.claimToken && (
          <div
            className="gi-box"
            style={{ marginTop: 14, borderColor: "rgba(226,192,127,.45)", background: "linear-gradient(180deg, rgba(226,192,127,.12), rgba(226,232,255,.03))" }}
          >
            <div className="gi-mono" style={{ color: "var(--gi-gold)", marginBottom: 6 }}>WELCOME GIFT</div>
            <p className="gi-body-t" style={{ fontSize: 15, margin: 0 }}>
              지금 <b className="gi-gold">내 지도</b>를 만들면 <b className="gi-gold">복주머니 1000개</b>를 받아요
            </p>
            {/* [2026-12, 사용자 지시 — "나도 내 귀인지도 만들러가기을 누르면
                뭐하냐구 웹으로 들어가는데 이걸 왜 그냥 넘어 간거지?"]
                기존 문구 "48시간 안에 설치하고 가입해야"는 네이티브 앱
                "설치"가 필수인 것처럼 안내했지만, 바로 아래 버튼
                (MakeMyMapButton)은 실제로는 설치 없이 Flutter Web
                (`SINTONG_WEB_URLS.guinji`)을 열고, 이 보상(`?ic=` 클레임
                토큰)도 오직 그 웹 페이지에서의 회원가입으로만 소비된다
                (Flutter `inviteRewardClaimTokenFromUrl()`은 `kIsWeb`이
                아니면 항상 null을 반환 — 네이티브 앱 설치 경로로는 애초에
                이 보상을 받을 방법이 없다). 즉 "설치"는 실제로 필요하지도,
                가능하지도 않은 거짓 약속이었다 — 실제 동작(웹에서 바로
                가입하면 받는다)과 일치하도록 문구만 정정한다(기능은
                그대로, 거짓 안내만 제거 — 발명 금지 원칙). */}
            <p className="gi-cap" style={{ marginTop: 6, color: "#ffb39b" }}>
              ⏳ 48시간 안에 가입해야 받을 수 있어요 — 지금 안 하면 사라져요
            </p>
            <div style={{ marginTop: 12 }}>
              <MakeMyMapButton claimToken={r.claimToken} />
            </div>
          </div>
        )}

        <div style={{ marginTop: 14 }}><Btn kind="ghost" h={48} onClick={share}>결과 링크 복사</Btn></div>
      </section>
    </>
  );
}

/* ---------------- 링크 만료 · 중단 · 이미 사용됨 ---------------- */
// [Plan B — 1회용 초대 토큰, 2026-12] "used"(이미 누군가 이 링크로 참여를
// 완료해 잠긴 상태)는 "expired"(링크 자체가 만료/중단/미존재)와 원인이
// 다르므로 안내 문구를 분리한다 — "이미 답했다"는 사실을 정확히 알려줘야
// 사용자가 "내 링크가 고장났나" 혼란스러워하지 않는다.
function ExpiredBody({ token, reason = "expired" }: { token: string; reason?: "expired" | "used" }) {
  const isUsed = reason === "used";
  return (
    <section className="gi-body" style={{ paddingTop: 140, textAlign: "center" }}>
      <span style={{ display: "inline-flex", width: 70, height: 70, borderRadius: 35, border: "1.5px dashed var(--gi-gold)", color: "var(--gi-gold)", font: "700 30px/1 var(--gi-display)", alignItems: "center", justifyContent: "center", opacity: 0.75 }}>✦</span>
      {isUsed ? (
        <>
          <h1 className="gi-h1" style={{ fontSize: 22, marginTop: 26 }}>이미 답한<br />초대장이에요</h1>
          <p className="gi-sub">이 초대장은 1회만 열 수 있어서<br />이미 참여가 끝나 닫혔어요.<br />초대한 분에게 새 링크를 요청해 주세요.</p>
        </>
      ) : (
        <>
          <h1 className="gi-h1" style={{ fontSize: 22, marginTop: 26 }}>초대 링크가<br />닫혀 있어요</h1>
          <p className="gi-sub">링크가 만료됐거나 공유가 중단됐어요.<br />초대한 분에게 새 링크를 요청해 주세요.</p>
        </>
      )}
      <div style={{ marginTop: 34 }}><Btn href={storeLink(token || "expired")}>내 귀인지도 만들기</Btn></div>
    </section>
  );
}

export function Expired({ token, reason = "expired" }: { token: string; reason?: "expired" | "used" }) {
  return (
    <main className="gi-root">
      <Stars />
      <div className="gi-col"><ExpiredBody token={token} reason={reason} /></div>
      <TabBar href={appLink(token || "")} />
    </main>
  );
}
