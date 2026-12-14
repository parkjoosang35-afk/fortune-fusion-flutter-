"use client";

// [2026-09, 바이럴 흐름 근본 수정 — 핵심 신설 컴포넌트] 사용자가 격노하며
// 지적한 문제를 그대로 해결한다: "링크를 받은 사람이 이름+생년월일을
// 한 번만 입력하면 (1) 그 자리에서 관계 결과가 나오고 (2) 동시에 지도에
// 실제로 추가되고 (3) 관계 지도 그래프가 새로고침 없이 그 자리에서
// 갱신되어야 한다."
//
// [2026-12, "귀인지도도 궁합지도랑 똑같이 메인에 있는 디자인을 갓다 쓰고
// 초대장 기능을 만들어줘" — 사용자 명시 지시] 실제 Flutter 메인 화면
// (`guinji_map_result_screen.dart`, "심야의 신전 — Midnight Temple" v5
// 디자인)의 색상/지도/헤더카피/진행게이지/초대박스/가이드그리드를 전부
// 1:1 이식했다(색상=`guinji-gm-theme.ts`, 지도=`guinji-tp-map.tsx`).
//
// [2026-12, "전체교체" — 사용자 확정 4항목 + 후속 질의 2건 반영]
// 참고용으로 전달받은 새 패키지(`guinji_invite_nextjs`)의
// `InviteFlow.jsx`가 쓰는 명시적 3단계 상태 기계(`step: 'invite'|'form'|
// 'result'`) 구조를 이 컴포넌트에도 그대로 들여온다. 기존에는 "헤더+지도"
// 카드 아래에 폼 또는 결과 카드가 항상 같이 보이는 1단 레이아웃이었는데,
// 이제는:
//   'invite' — 초대장 화면(헤더카피+지도 미리보기+진행게이지+초/직 박스
//              +"내 인연 확인하기" CTA). 아직 아무것도 입력하지 않은
//              첫 진입 화면.
//   'form'   — 참여 폼(이름/생년월일/시간/성별/동의) 단독 화면. 상단
//              ← 버튼을 누르면 'invite'로 돌아간다(아직 제출 전이므로
//              데이터 유실 걱정 없음).
//   'result' — 제출 성공 직후. 지도가 본인 노드로 갱신되고(착지
//              애니메이션), 등급 링(숫자 비노출)+개인화 서술+가이드
//              그리드+"나도 만들기" CTA를 보여준다. 여기서 다시 폼으로
//              못 돌아간다(이미 제출 완료 — 새 패키지 ResultStep과 동일).
// API 계약(`/api/public/guinji/g/{token}/join` 요청/응답 필드)과 인증
// 회피 패턴(서버 컴포넌트의 loadInvite() Prisma 직접조회)은 전혀 바꾸지
// 않았다 — 오직 화면 상태 기계 구조와 결과 카드의 시각 요소만 교체한다.
//
// 결정 ①(점수 비노출): 원점수는 어디에도 노출하지 않는다 — 결과 화면의
// 숫자 링도 `GradeRing`(등급 문자 S/A/B/C/D만 표시)으로 교체했다.
// 결정 ②(한자→한글): 관계유형 6종(`relation-meta.ts`)과 소유자 오행
// 유형(`guinji-character-type.ts`)의 모든 한자 표식을 한글로 전환
// 완료 — 이 파일의 請/記 박스도 초/직 한글 표식을 그대로 쓴다.
// 결정 ③(서사 다양성 유지): `buildRelationNarrative()`를 그대로 재사용.
// 결정 ④(전체교체) + Q1(응): 히어로/ServiceGrid는 `page.tsx`에서
// 제거되고 이 컴포넌트의 단일 플로우로 합쳐졌다 — 이 파일이 이제
// 페이지의 사실상 전체 본문이다.
import { useEffect, useMemo, useState } from "react";
import { ArrowLeft, ChevronRight, Heart, HandHeart, Plus, Scale, Star, Users, Zap } from "lucide-react";
import { track } from "./funnel";
import { GUINJI_RELATION_TYPES } from "./relation-meta";
import { type RelationCount } from "./relation-network-graph";
import { GuinjiTpMap, type SelfNode } from "./guinji-tp-map";
import { GM, GM_TYPE_COLOR, GM_TYPE_ORDER, SERIF_GM } from "./guinji-gm-theme";
import { GUINJI_V2_RELATION_TYPE_ORDER } from "@/lib/guinji-v2/relation";
import { SINTONG_WEB_URLS } from "./sintong-web-urls";
import { buildRelationNarrative, type OhaengEvidenceLike } from "./relation-narrative";
import { GradeRing } from "./grade-ring";
import { charFace } from "./char-face";

// [2026-09, 웹 전환 원칙 최종 확정 — 사용자 명시 지시] 귀인지도는 원래
// 앱이지만, 지금은 `https://sintong.kr/app/` 경로에 Flutter Web 빌드가
// 이미 배포되어 있어 "앱 설치 없이도" 브라우저에서 즉시 귀인지도 메인을
// 그대로 열 수 있다. 커스텀 URI 스킴 딥링크+스토어 폴백 패턴은 전부
// 제거하고, 웹 귀인지도 메인으로 바로 이동한다 — 앱 설치를 요구하지 않는다.
function goToSintongWeb(url: string) {
  window.location.href = url;
}

/** 공유 유틸 — 이 페이지 자체가 공유 대상인 "초대 링크"이므로, OS
 * 공유시트→클립보드→수동안내 순으로 폴백한다. */
async function shareInviteLink(ownerName: string): Promise<"shared" | "cancelled" | "copied" | "manual"> {
  const url = typeof window !== "undefined" ? window.location.href : "";
  const data = {
    title: "귀인지도",
    text: `${ownerName}님이 귀인지도에 당신을 초대했어요`,
    url,
  };
  if (typeof navigator !== "undefined" && navigator.share) {
    try {
      await navigator.share(data);
      return "shared";
    } catch (e) {
      if ((e as { name?: string })?.name === "AbortError") return "cancelled";
    }
  }
  if (typeof navigator !== "undefined" && navigator.clipboard) {
    try {
      await navigator.clipboard.writeText(url);
      return "copied";
    } catch {
      /* 아래 manual로 폴백 */
    }
  }
  return "manual";
}

type JoinResult = {
  ownerName: string;
  // [호스트 캐릭터] User.gender는 선택 입력이라 비어있을 수 있다(null) —
  // 결과 화면은 null일 때 중립 이니셜 원형으로 폴백한다(비식별 원칙:
  // 호스트의 birthYear는 애초에 응답에 없다 — charFace()는 게스트 전용).
  ownerGender?: string | null;
  relationType: string;
  chemistryScore: number;
  timeUnknown: boolean;
  dayMasterKr?: string;
  dayMasterElement?: string;
  ohaengEvidence?: OhaengEvidenceLike;
  mapSummary: { total: number; counts: Record<string, number> };
};

const RELATION_COLOR = GM_TYPE_COLOR;
const SLOT_TOTAL = 8;

const TYPE_GUIDE_ICON: Record<string, typeof Star> = {
  CHEON_GWII: Star,
  HAP: Heart,
  SANG_SAENG: HandHeart,
  BI_HWA: Users,
  SANG_GEUK: Scale,
  CHUNG: Zap,
};
const TYPE_GUIDE_DESC: Record<string, string> = {
  CHEON_GWII: "타고난 인연으로 서로를 살리고 크게 이끌어 주는 관계",
  HAP: "일지가 합을 이루어 자연스럽게 끌리고 정이 깊어지는 관계",
  SANG_SAENG: "한쪽이 다른 쪽을 살리고 키워주는 상생의 관계",
  BI_HWA: "같은 오행으로 결이 비슷해 편안하게 동행하는 관계",
  SANG_GEUK: "서로 극하는 기운으로 긴장과 조율이 공존하는 관계",
  CHUNG: "일지가 충하여 부딪히지만 그만큼 성장을 만드는 관계",
};

function countsToRelationCounts(counts: Record<string, number>): RelationCount[] {
  return GUINJI_V2_RELATION_TYPE_ORDER.map((key) => ({
    key,
    label: GUINJI_RELATION_TYPES[key].label,
    hanja: GUINJI_RELATION_TYPES[key].hanja,
    color: RELATION_COLOR[key],
    count: counts[key] ?? 0,
  }));
}

function HeaderCopy({ ownerName, total }: { ownerName: string; total: number }) {
  const empty = total === 0;
  if (empty) {
    return (
      <p style={{ fontFamily: SERIF_GM, color: GM.fg }} className="text-[22px] font-black leading-[1.28] tracking-[-0.02em]">
        빈 자리에 귀인의
        <br />
        별을 띄워 보세요
      </p>
    );
  }
  if (total < SLOT_TOTAL) {
    return (
      <p style={{ fontFamily: SERIF_GM, color: GM.fg }} className="text-[22px] font-black leading-[1.28] tracking-[-0.02em]">
        {ownerName}님의 귀인지도를
        <br />
        조금 더 채워 볼까요
      </p>
    );
  }
  return (
    <p style={{ fontFamily: SERIF_GM, color: GM.fg }} className="text-[22px] font-black leading-[1.28] tracking-[-0.02em]">
      {ownerName}님을 비추는
      <br />
      <span style={{ color: GM.gold }}>{total}명</span>의 귀인
    </p>
  );
}

function ProgressGauge({ total }: { total: number }) {
  if (total === 0 || total >= SLOT_TOTAL) return null;
  return (
    <div className="mt-3 flex justify-center">
      <div className="flex items-center gap-2 rounded-full px-3.5 py-[7px]" style={{ background: "rgba(17,28,51,0.5)", border: `1px solid ${GM.line}` }}>
        <div className="flex items-center gap-[3px]">
          {Array.from({ length: SLOT_TOTAL }).map((_, i) => {
            const filled = i < total;
            return (
              <span
                key={i}
                className="block h-[7px] w-[7px] rounded-full"
                style={{ background: filled ? GM.gold : "transparent", border: `1px solid ${GM.gold}99` }}
              />
            );
          })}
        </div>
        <span className="text-[12px] font-semibold" style={{ color: GM.fg }}>
          귀인 {total}명 · 빈 자리 {SLOT_TOTAL - total}
        </span>
      </div>
    </div>
  );
}

type Step = "invite" | "form" | "result";

export function GuinjiInviteInteractive({
  token,
  ownerName,
  initialCounts,
}: {
  token: string;
  ownerName: string;
  initialCounts: RelationCount[];
}) {
  const [step, setStep] = useState<Step>("invite");

  const [name, setName] = useState("");
  const [year, setYear] = useState("");
  const [month, setMonth] = useState("");
  const [day, setDay] = useState("");
  const [calendarType, setCalendarType] = useState<"solar" | "lunar">("solar");
  const [timeKnown, setTimeKnown] = useState(false);
  const [hour, setHour] = useState("");
  const [minute, setMinute] = useState("");
  const [gender, setGender] = useState<"female" | "male" | null>(null);
  const [agreePolicy, setAgreePolicy] = useState(false);
  const [agreeAge14, setAgreeAge14] = useState(false);
  const [policyModal, setPolicyModal] = useState<{ title: string; path: string } | null>(null);
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [result, setResult] = useState<JoinResult | null>(null);
  const [counts, setCounts] = useState<RelationCount[]>(initialCounts);
  const [self, setSelf] = useState<SelfNode | null>(null);
  const [shareNotice, setShareNotice] = useState<string | null>(null);

  const total = useMemo(() => counts.reduce((sum, c) => sum + c.count, 0), [counts]);

  useEffect(() => {
    track("share_og_open", token);
  }, [token]);

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    setError(null);

    if (!name.trim()) {
      setError("이름을 입력해 주세요.");
      return;
    }
    const y = Number(year);
    const m = Number(month);
    const d = Number(day);
    if (!Number.isInteger(y) || y < 1900 || y > 2100 || !Number.isInteger(m) || m < 1 || m > 12 || !Number.isInteger(d) || d < 1 || d > 31) {
      setError("생년월일을 다시 확인해 주세요.");
      return;
    }
    const birthDate = `${y}-${String(m).padStart(2, "0")}-${String(d).padStart(2, "0")}`;

    let birthTime: string | null = null;
    if (timeKnown) {
      const hh = Number(hour);
      const mm = Number(minute) || 0;
      if (!Number.isInteger(hh) || hh < 0 || hh > 23) {
        setError("태어난 시간을 다시 확인해 주세요.");
        return;
      }
      birthTime = `${String(hh).padStart(2, "0")}:${String(mm).padStart(2, "0")}`;
    }

    if (!gender) {
      setError("성별을 선택해 주세요.");
      return;
    }

    if (!agreePolicy || !agreeAge14) {
      setError("개인정보처리방침 동의와 14세 이상 확인에 체크해 주세요.");
      return;
    }

    setSubmitting(true);
    try {
      const res = await fetch(`/api/public/guinji/g/${token}/join`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ name: name.trim(), birthDate, calendarType, birthTime, gender, agreePolicy, agreeAge14 }),
      });
      const json = await res.json();
      if (!res.ok || !json.success) {
        setError(json.error ?? "결과를 확인할 수 없어요.");
        return;
      }
      setResult(json.data);
      track("join_done", token);
      setCounts(countsToRelationCounts(json.data.mapSummary.counts));
      setSelf({ name: name.trim(), relationType: json.data.relationType });
      setStep("result");
    } catch {
      setError("네트워크 오류가 발생했어요. 잠시 후 다시 시도해 주세요.");
    } finally {
      setSubmitting(false);
    }
  }

  const inputClass =
    "mb-3 w-full rounded-2xl px-3 py-2.5 text-center text-sm placeholder:opacity-60 focus:outline-none focus:ring-2 transition-colors";
  const inputStyle = { background: GM.card, border: `1px solid ${GM.line}`, color: GM.fg };

  function chipStyle(active: boolean): React.CSSProperties {
    return active
      ? { background: GM.gold, color: GM.onFg, border: `1px solid ${GM.gold}` }
      : { background: GM.card, color: GM.muted, border: `1px solid ${GM.line}` };
  }

  async function handleShare() {
    const outcome = await shareInviteLink(ownerName);
    if (outcome === "copied") {
      setShareNotice("링크를 복사했어요");
      window.setTimeout(() => setShareNotice(null), 2200);
    } else if (outcome === "manual") {
      setShareNotice("공유가 지원되지 않아요. 주소창의 링크를 복사해 전달해 주세요.");
      window.setTimeout(() => setShareNotice(null), 3200);
    }
  }

  // [3단계 상태 기계] ← 버튼 동작: 'form'에서는 아직 제출 전이므로
  // 'invite'로 안전하게 돌아간다(데이터 유실 없음). 'invite'에서는
  // 브라우저 히스토리가 있으면 그쪽으로, 없으면(카톡 인앱 최초 진입)
  // 아무 동작도 하지 않는다. 'result'는 이미 완결된 화면이라 ← 자체를
  // 숨긴다(아래 AppBar에서 분기).
  function handleBack() {
    if (step === "form") {
      setStep("invite");
      return;
    }
    if (typeof window !== "undefined" && window.history.length > 1) {
      window.history.back();
    }
  }

  return (
    <>
      {/* 공통 앱바 — 'result' 단계는 뒤로가기 의미가 없어(이미 제출 완료)
          타이틀만 가운데 두고 ← 자리를 비워 둔다. */}
      <div className="mb-3 flex items-center justify-between">
        {step !== "result" ? (
          <button type="button" onClick={handleBack} aria-label="뒤로가기" className="flex h-9 w-9 items-center justify-center rounded-full">
            <ArrowLeft size={20} color={GM.fg} />
          </button>
        ) : (
          <span className="h-9 w-9" />
        )}
        <p style={{ color: GM.fg }} className="text-[17px] font-bold">
          귀인지도
        </p>
        <button type="button" onClick={handleShare} aria-label="귀인 초대" className="flex h-9 w-9 items-center justify-center rounded-full">
          <Plus size={22} color={GM.fg} />
        </button>
      </div>
      {shareNotice && (
        <p className="mb-2 text-center text-[11.5px]" style={{ color: GM.gold }}>
          {shareNotice}
        </p>
      )}

      {/* 헤더 + 지도 + 진행 게이지 — 3단계 모두 공통으로 보여 "지금 보고
          있는 지도가 곧 내가 올라갈 지도"라는 맥락을 끊지 않는다.
          'result' 단계에서는 self가 채워져 있어 착지 애니메이션이
          자동으로 1회 재생된다(GuinjiTpMap 내부 로직). */}
      <div
        className="rounded-3xl px-4 pb-5 pt-6"
        style={{ background: `radial-gradient(130% 70% at 50% 0%, #1A2847 0%, ${GM.bgTop} 45%, ${GM.bgBottom} 100%)`, border: `1px solid ${GM.line}` }}
      >
        <HeaderCopy ownerName={ownerName} total={total} />
        <div className="mt-3">
          <GuinjiTpMap ownerName={ownerName} counts={counts} self={self} />
        </div>
        <ProgressGauge total={total} />
        <p className="mt-2.5 text-center text-[12px] leading-[1.6]" style={{ color: GM.dim }}>
          {step === "result"
            ? "가운데에 가까울수록 케미가 높아요"
            : total === 0
              ? "생년월일을 입력하면 당신의 별이 지도 위에 떠요"
              : "점선 별은 빈 자리예요 · 당신의 이름도 올릴 수 있어요"}
        </p>
      </div>

      {step === "invite" && (
        <>
          <div className="mt-4 flex flex-col gap-2.5">
            <GuinjiInviteBoxGm onTap={handleShare} />
            <GuinjiDirectAddBoxGm onTap={() => setStep("form")} />
          </div>

          <button
            type="button"
            onClick={() => setStep("form")}
            className="mt-4 block w-full rounded-2xl px-4 py-3.5 text-sm font-bold shadow-[0_8px_32px_-12px_rgba(254,229,0,0.28)] transition-transform active:scale-[0.98]"
            style={{ background: GM.primary, color: GM.onPrimary }}
          >
            나는 {ownerName}님에게 어떤 사람일까?
          </button>
        </>
      )}

      {step === "form" && (
        <div className="mt-4 rounded-3xl p-6" style={{ background: GM.card, border: `1px solid ${GM.line}`, boxShadow: `0 4px 24px -10px ${GM.goldShadow}` }}>
          <p className="mb-1 flex items-center justify-center gap-1.5 text-center text-[13px]" style={{ color: GM.muted }}>
            <span style={{ color: GM.gold }}>✦</span>
            나는 {ownerName}님에게 어떤 사람일까?
            <span style={{ color: GM.gold }}>✦</span>
          </p>

          <form onSubmit={handleSubmit} className="mt-4">
            <p className="mb-3 text-center text-xs" style={{ color: GM.dim }}>
              이름과 생년월일을 입력하면, 바로 결과가 나오고 지도에 이름이 올라가요.
            </p>

            <input value={name} onChange={(e) => setName(e.target.value)} placeholder="이름(닉네임도 괜찮아요)" maxLength={20} className={inputClass} style={inputStyle} />

            <div className="mb-3 flex justify-center gap-2">
              {(["solar", "lunar"] as const).map((v) => (
                <button key={v} type="button" onClick={() => setCalendarType(v)} className="rounded-full px-4 py-1.5 text-xs font-medium transition" style={chipStyle(calendarType === v)}>
                  {v === "solar" ? "양력" : "음력"}
                </button>
              ))}
            </div>

            <div className="mb-3 flex gap-2">
              <input value={year} onChange={(e) => setYear(e.target.value)} placeholder="년(예: 1998)" inputMode="numeric" maxLength={4} className={`w-1/3 ${inputClass}`} style={inputStyle} />
              <input value={month} onChange={(e) => setMonth(e.target.value)} placeholder="월" inputMode="numeric" maxLength={2} className={`w-1/3 ${inputClass}`} style={inputStyle} />
              <input value={day} onChange={(e) => setDay(e.target.value)} placeholder="일" inputMode="numeric" maxLength={2} className={`w-1/3 ${inputClass}`} style={inputStyle} />
            </div>

            <div className="mb-3 flex justify-center gap-2">
              <button type="button" onClick={() => setTimeKnown(false)} className="rounded-full px-4 py-1.5 text-xs font-medium transition" style={chipStyle(!timeKnown)}>
                시간 모름
              </button>
              <button type="button" onClick={() => setTimeKnown(true)} className="rounded-full px-4 py-1.5 text-xs font-medium transition" style={chipStyle(timeKnown)}>
                시간 입력
              </button>
            </div>

            {timeKnown && (
              <div className="mb-3 flex justify-center gap-2">
                <input value={hour} onChange={(e) => setHour(e.target.value)} placeholder="시(0~23)" inputMode="numeric" maxLength={2} className={`w-1/2 max-w-[120px] ${inputClass}`} style={inputStyle} />
                <input value={minute} onChange={(e) => setMinute(e.target.value)} placeholder="분" inputMode="numeric" maxLength={2} className={`w-1/2 max-w-[120px] ${inputClass}`} style={inputStyle} />
              </div>
            )}

            <p className="mb-2 text-center text-xs" style={{ color: GM.dim }}>성별</p>
            <div className="mb-4 flex gap-2">
              {(["female", "male"] as const).map((g) => (
                <button key={g} type="button" onClick={() => setGender(g)} className="flex-1 rounded-2xl px-4 py-2.5 text-sm font-medium transition" style={chipStyle(gender === g)}>
                  {g === "female" ? "여성" : "남성"}
                </button>
              ))}
            </div>

            <div className="mb-3 space-y-1.5 text-left">
              <label className="flex items-center justify-between gap-2 text-xs" style={{ color: GM.muted }}>
                <span className="flex items-center gap-2">
                  <input type="checkbox" checked={agreePolicy} onChange={(e) => setAgreePolicy(e.target.checked)} className="h-4 w-4" style={{ accentColor: GM.gold }} />
                  (필수) 개인정보처리방침에 동의합니다.
                </span>
                <button type="button" onClick={() => setPolicyModal({ title: "개인정보처리방침", path: "/privacy-policy" })} className="shrink-0 underline underline-offset-2" style={{ color: GM.gold }}>
                  보기
                </button>
              </label>
              <label className="flex items-center gap-2 text-xs" style={{ color: GM.muted }}>
                <input type="checkbox" checked={agreeAge14} onChange={(e) => setAgreeAge14(e.target.checked)} className="h-4 w-4" style={{ accentColor: GM.gold }} />
                (필수) 만 14세 이상입니다.
              </label>
            </div>

            <div className="mb-3 text-center">
              <button type="button" onClick={() => setPolicyModal({ title: "이용약관(회원약관)", path: "/terms" })} className="text-xs underline underline-offset-2" style={{ color: GM.dim }}>
                회원약관 보기
              </button>
            </div>

            {error && (
              <p className="mb-3 text-center text-xs" style={{ color: GM.danger }}>
                {error}
              </p>
            )}
            <button
              type="submit"
              disabled={submitting}
              className="mb-2 block w-full rounded-2xl px-4 py-3.5 text-sm font-bold shadow-[0_8px_32px_-12px_rgba(254,229,0,0.28)] transition-transform active:scale-[0.98] disabled:opacity-60"
              style={{ background: GM.primary, color: GM.onPrimary }}
            >
              {submitting ? "확인하는 중" : `${ownerName}님과 나의 관계 보기`}
            </button>
            <p className="text-center text-xs" style={{ color: GM.dim }}>
              결과 확인과 동시에 지도에 이름이 올라가요. 다시 입력할 필요 없어요.
            </p>
          </form>
        </div>
      )}

      {step === "result" && result && (
        <div className="mt-4" id="guinji-join-form">
          <ResultCard ownerName={ownerName} result={result} guestName={name.trim()} guestGender={gender} guestBirthYear={Number(year) || null} />
        </div>
      )}

      {/* "여섯 가지 인연 알아보기" — 모든 단계에 공통으로 보여 로그인
          없이도 볼 수 있는 정적 설명을 항상 제공한다(비식별 원칙 저촉 없음). */}
      <div className="mt-4 rounded-3xl p-5" style={{ background: GM.card, border: `1px solid ${GM.line}` }}>
        <p className="mb-0.5 text-[10px] font-semibold tracking-[0.2em]" style={{ color: GM.dim }}>
          GUIDE · 06
        </p>
        <p className="mb-3 text-[16px] font-bold" style={{ color: GM.fg }}>
          여섯 가지 인연 알아보기
        </p>
        <div className="grid grid-cols-2 gap-2">
          {GM_TYPE_ORDER.map((type) => {
            const Icon = TYPE_GUIDE_ICON[type] ?? Star;
            const color = GM_TYPE_COLOR[type] ?? GM.gold;
            const meta = GUINJI_RELATION_TYPES[type as keyof typeof GUINJI_RELATION_TYPES];
            const count = counts.find((c) => c.key === type)?.count ?? 0;
            return (
              <div key={type} className="flex flex-col rounded-2xl px-3 py-3" style={{ border: `1px solid ${GM.hair}`, background: `linear-gradient(135deg, ${color}14, ${GM.card})` }}>
                <div className="mb-2 flex items-center gap-2">
                  <span className="flex h-[26px] w-[26px] shrink-0 items-center justify-center rounded-[6px]" style={{ background: color }}>
                    <Icon size={15} color={GM.onFg} strokeWidth={2.4} />
                  </span>
                  <span className="text-[14px] font-bold leading-tight" style={{ color: GM.fg }}>
                    {meta?.label}
                  </span>
                </div>
                <p className="mb-2 text-[11.5px] leading-[1.4]" style={{ color: GM.muted }}>
                  {TYPE_GUIDE_DESC[type]}
                </p>
                <p className="mt-auto text-[11px] font-semibold" style={{ color }}>
                  {count}명 · 자세히 ›
                </p>
              </div>
            );
          })}
        </div>
      </div>

      {policyModal && (
        <div className="fixed inset-0 z-50 flex items-end justify-center bg-black/60" onClick={() => setPolicyModal(null)}>
          <div className="flex h-[88vh] w-full max-w-md flex-col overflow-hidden rounded-t-3xl" style={{ background: GM.sheet }} onClick={(e) => e.stopPropagation()}>
            <div className="flex items-center justify-between px-4 py-3" style={{ borderBottom: `1px solid ${GM.line}` }}>
              <p className="text-sm font-bold" style={{ color: GM.fg }}>{policyModal.title}</p>
              <button type="button" onClick={() => setPolicyModal(null)} aria-label="닫기" className="text-lg" style={{ color: GM.muted }}>
                ✕
              </button>
            </div>
            <iframe src={policyModal.path} title={policyModal.title} className="flex-1 bg-white" />
            <div className="p-4">
              <button type="button" onClick={() => setPolicyModal(null)} className="block w-full rounded-2xl px-4 py-3 text-sm font-bold" style={{ background: GM.primary, color: GM.onPrimary }}>
                닫기
              </button>
            </div>
          </div>
        </div>
      )}
    </>
  );
}

/** "초" 박스 — 카카오 옐로 그라데이션. 클릭 시 이 초대 링크 자체를
 * 공유한다(원본 `_openShareSheet`에 대응하는, 웹에서 실행 가능한 가장
 * 가까운 동작). */
function GuinjiInviteBoxGm({ onTap }: { onTap: () => void }) {
  return (
    <button
      type="button"
      onClick={onTap}
      className="flex w-full items-center gap-3.5 rounded-[18px] p-[18px] text-left shadow-[0_8px_28px_-10px_rgba(254,229,0,0.35)] transition-transform active:scale-[0.98]"
      style={{ border: `1px solid ${GM.onPrimary}59`, backgroundImage: "linear-gradient(135deg, #FFE066, #FEE500, #E6B800)" }}
    >
      <span className="flex h-[50px] w-[50px] shrink-0 -rotate-[5deg] items-center justify-center rounded-[10px]" style={{ background: GM.onPrimary }}>
        <span style={{ fontFamily: SERIF_GM, color: GM.primary }} className="text-[25px] font-black">초</span>
      </span>
      <span className="min-w-0 flex-1">
        <span className="block text-[17.5px] font-bold" style={{ color: GM.onPrimary }}>귀인 초대장 보내기</span>
        <span className="mt-[5px] block text-[12.5px] leading-[1.45]" style={{ color: "rgba(25,22,0,0.8)" }}>
          카카오톡으로 보내면 지인이 직접 입력해요
          <br />앱으로 참여하면 +20P
        </span>
      </span>
      <ChevronRight size={22} color={GM.onPrimary} />
    </button>
  );
}

/** "직" 박스 — 클릭 시 참여 폼 단계('form')로 전환한다. */
function GuinjiDirectAddBoxGm({ onTap }: { onTap: () => void }) {
  return (
    <button
      type="button"
      onClick={onTap}
      className="flex w-full items-center gap-3.5 rounded-[18px] px-[18px] py-[15px] text-left transition-transform active:scale-[0.98]"
      style={{ border: `1px solid ${GM.primary}66`, background: `${GM.primary}1A` }}
    >
      <span className="flex h-[50px] w-[50px] shrink-0 -rotate-[5deg] items-center justify-center rounded-[10px]" style={{ border: `1px solid ${GM.gold}` }}>
        <span style={{ fontFamily: SERIF_GM, color: GM.gold }} className="text-[23px] font-black">직</span>
      </span>
      <span className="min-w-0 flex-1">
        <span className="block text-[16.5px] font-bold" style={{ color: GM.fg }}>생년월일을 알아요 · 직접 추가</span>
        <span className="mt-[5px] block text-[12.5px] leading-[1.45]" style={{ color: GM.muted }}>가족·연인처럼 생일을 아는 사람은 바로 볼 수 있어요</span>
      </span>
      <ChevronRight size={22} color={GM.muted} />
    </button>
  );
}

/** "나도 귀인지도 만들기" CTA — 결과 확인 뒤(`ResultCard`)에 노출. */
function SelfMapCtaBox({ onClick }: { onClick: () => void }) {
  return (
    <button
      type="button"
      onClick={onClick}
      className="flex w-full items-center gap-3.5 rounded-[18px] p-[18px] text-left shadow-[0_8px_32px_-12px_rgba(254,229,0,0.28)] transition-transform active:scale-[0.98]"
      style={{ border: `1px solid ${GM.onPrimary}59`, backgroundImage: "linear-gradient(135deg, #FFE066, #FEE500, #E6B800)" }}
    >
      <span className="flex h-[50px] w-[50px] shrink-0 -rotate-[5deg] items-center justify-center rounded-[10px]" style={{ background: GM.onPrimary }}>
        <span style={{ fontFamily: SERIF_GM, color: GM.primary }} className="text-[25px] font-black">✧</span>
      </span>
      <span className="min-w-0 flex-1">
        <span className="block text-[17px] font-bold" style={{ color: GM.onPrimary }}>나도 귀인지도 만들기</span>
        <span className="mt-[5px] block text-[12.5px] leading-[1.45]" style={{ color: "rgba(25,22,0,0.8)" }}>설치 없이 바로 열려요 · 가입하면 +1,000P</span>
      </span>
      <ChevronRight size={22} color={GM.onPrimary} />
    </button>
  );
}

/** 결과 화면 쌍방 아바타 — 호스트는 비식별 원칙상 이니셜 원형 고정,
 * 게스트만 방금 입력한 성별+출생연도로 `charFace()` 사진 아바타를
 * 쓴다(결정론적 — 같은 입력이면 항상 같은 얼굴). */
function PairFaces({
  ownerName,
  ownerGender,
  guestName,
  guestGender,
  guestBirthYear,
}: {
  ownerName: string;
  ownerGender?: string | null;
  guestName: string;
  guestGender: "female" | "male" | null;
  guestBirthYear: number | null;
}) {
  const guestSrc = charFace({ name: guestName, gender: guestGender, birthYear: guestBirthYear });
  const ownerInitial = ownerName.trim().charAt(0) || "나";
  return (
    <div className="mb-4 flex items-center justify-center gap-3">
      <div className="flex flex-col items-center gap-1.5">
        <span
          className="flex h-14 w-14 items-center justify-center rounded-full text-[18px] font-black"
          style={{ background: "linear-gradient(135deg, #2A3A63, #1C1230)", border: `1.5px solid ${GM.gold}99`, color: GM.gold }}
          aria-label={`${ownerName} 아바타`}
        >
          {ownerInitial}
        </span>
        <span className="text-[10.5px] font-semibold" style={{ color: GM.dim }}>
          {ownerName}
        </span>
      </div>
      <span style={{ color: GM.gold }} className="text-lg">⟡</span>
      <div className="flex flex-col items-center gap-1.5">
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img
          src={guestSrc}
          alt={`${guestName || "나"} 아바타`}
          className="h-14 w-14 rounded-full object-cover"
          style={{ border: `1.5px solid ${GM.gold}99` }}
        />
        <span className="text-[10.5px] font-semibold" style={{ color: GM.dim }}>
          {guestName || "나"}
        </span>
      </div>
      {/* [비식별 원칙] ownerGender는 현재 아바타 선택에 쓰이지 않는다(호스트는
          birthYear를 알 수 없어 charFace()를 쓸 수 없음) — 추후 호스트 전용
          성별 기반 실루엣 아이콘을 추가할 때 참고할 수 있도록 값만 받아둔다. */}
      {ownerGender ? null : null}
    </div>
  );
}

function ResultCard({
  ownerName,
  result,
  guestName,
  guestGender,
  guestBirthYear,
}: {
  ownerName: string;
  result: JoinResult;
  guestName: string;
  guestGender: "female" | "male" | null;
  guestBirthYear: number | null;
}) {
  const meta = (GUINJI_RELATION_TYPES as Record<string, (typeof GUINJI_RELATION_TYPES)[keyof typeof GUINJI_RELATION_TYPES] | undefined>)[
    result.relationType
  ];

  const narrative = buildRelationNarrative({
    baseDescription: meta?.description ?? "",
    chemistryScore: result.chemistryScore,
    dayMasterElement: result.dayMasterElement,
    ohaengEvidence: result.ohaengEvidence,
  });

  return (
    <div className="rounded-2xl p-6 text-center" style={{ background: GM.sheet, border: `1px solid ${GM.line}` }}>
      <PairFaces
        ownerName={result.ownerName ?? ownerName}
        ownerGender={result.ownerGender}
        guestName={guestName}
        guestGender={guestGender}
        guestBirthYear={guestBirthYear}
      />

      <p className="mb-1 text-xs" style={{ color: GM.dim }}>
        {result.dayMasterKr ? `나의 일간 · ${result.dayMasterKr}(${result.dayMasterElement})` : "관계 결과"}
      </p>
      <p style={{ fontFamily: SERIF_GM, color: GM.gold }} className="mb-3 text-3xl font-bold">
        {meta?.hanja} {meta?.label}
      </p>
      <p className="mb-4 text-sm" style={{ color: GM.muted }}>
        {result.ownerName ?? ownerName}님과 당신은{" "}
        <span className="font-medium" style={{ color: GM.gold }}>{meta?.subtitle}</span>의 결이에요.
      </p>

      {/* [결정 ① 점수 비노출] 원점수 숫자 대신 등급 글자(S/A/B/C/D)만
          보여주는 링. 숫자는 절대 노출하지 않는다. */}
      <div className="mb-4">
        <GradeRing score={result.chemistryScore} />
      </div>

      <div className="mb-3 space-y-2 text-left">
        {narrative.map((p, i) => (
          <p key={i} className="text-xs leading-relaxed" style={{ color: GM.muted }}>
            {p}
          </p>
        ))}
      </div>
      {result.timeUnknown && (
        <p className="mb-3 text-xs leading-relaxed" style={{ color: GM.dim }}>
          태어난 시간을 입력하지 않아 정오(12:00) 기준으로 계산했어요.
        </p>
      )}
      <p className="mb-4 rounded-xl px-3 py-2 text-xs font-medium" style={{ background: "rgba(111,211,160,0.12)", color: "#6FD3A0" }}>
        지도에 이름이 올라갔어요. 위쪽 지도에서 바로 확인해 보세요.
      </p>

      <div
        className="mb-3 rounded-2xl px-4 py-3 text-left"
        style={{ border: `1px dashed ${GM.gold}80`, background: `linear-gradient(90deg, ${GM.gold}26, rgba(240,138,166,0.1), transparent)` }}
      >
        <p className="mb-1 flex items-center gap-1.5 text-[12.5px] font-bold" style={{ color: GM.fg }}>
          <span>🎁</span> 지금 이 링크로 오신 분께 드리는 혜택
        </p>
        <p className="text-[11.5px] leading-relaxed" style={{ color: "#EBD58E" }}>
          이 초대장을 통해 가입하면 복주머니 1,000개를 무료로 드려요.
          <br />
          앱을 설치하고 가입만 해도 1,000개가 적립돼요.
        </p>
      </div>

      <p className="mb-2 text-xs" style={{ color: GM.dim }}>당신의 지도에는 누가 있을까요</p>
      <SelfMapCtaBox onClick={() => goToSintongWeb(SINTONG_WEB_URLS.guinji)} />
      <p className="mt-2 text-center text-[11px]" style={{ color: GM.dim }}>
        설치 없이 바로 열려요 · 귀인지도 웹
      </p>
    </div>
  );
}
