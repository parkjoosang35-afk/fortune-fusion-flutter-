"use client";

// [궁합지도(Gunghap Map) `/gh/[token]` 랜딩 — 앱 메인 화면 실동작 포팅]
// `/g/[token]/guinji-invite-interactive.tsx`(귀인지도)의 "웹에서 완결"
// 원칙을 그대로 따른다: 카톡을 눌러 들어온 사람이 이름+생년월일(+시간,
// 음력/윤달, 성별)을 한 번 입력하면, 그 자리에서 궁합 결과(관계유형·
// 등급·8개 분야 무료 등급)가 나오고, 강제 리다이렉트나 회원가입 없이
// 웹 안에서 완결된다. 앱 전환은 결과 카드 하단 "나도 궁합지도 만들기"
// CTA를 사용자가 직접 눌렀을 때만 일어난다.
//
// [2026-12 "앱 메인 그대로 포팅" 재작업] 사용자가 "텍스트 리스트로만
// 보여주지 말고, 실제 앱의 궁합지도 메인 화면(`gunghap_home_screen.dart`:
// DestinyBurst 궤도맵 → 분야 칩 → CTA → 카테고리 그리드)을 기능까지
// 그대로 Next.js로 옮겨서 초대장을 만들어 달라"고 명시적으로 요청함에
// 따라 전면 재구성한다. 핵심 원칙:
//  1) DestinyBurst는 장식이 아니라 **실제 계산 결과**(join API가 돌려준
//     분야별 grade/gradeCode)로 그려진다 — `gunghap-destiny-burst.tsx`의
//     "비노출 원칙" 그대로, 화면 어디에도 숫자 점수는 노출하지 않는다.
//  2) 폼을 제출하기 전에는 지도가 "결과를 기다리는" 빈 상태로 보이고,
//     제출 직후 서버 응답으로 실제 지도가 그려진다(가짜 미리보기 없음).
//  3) 카테고리 그리드("어떤 인연이 궁금하세요")는 실제 앱이 쓰는 동일
//     이미지 자산(`/gunghap/sq/{majorId}.jpg`, OG 카드 생성기와 동일
//     경로)을 재사용한다 — 새로 만든 가짜 일러스트가 아니다.
//
// [백엔드 — API 신규 개발 없음] 이미 완전히 구현·검증된 기존 엔드포인트
// `POST /api/public/gunghap/g/{token}/join`을 그대로 호출한다(요청 바디
// 형식은 `join/route.ts`의 `RequestBody` 그대로). 이 파일은 그 응답을
// 지도 형태로 시각화할 뿐, 서버 로직은 전혀 건드리지 않는다.
import { useMemo, useState } from "react";
import { SINTONG_WEB_URLS } from "../../g/[token]/sintong-web-urls";
import { withClaimToken } from "../../g/[token]/make-my-map-button";
import { GunghapDestinyBurst, CATEGORY_ORDER, CATEGORY_SHORT } from "./gunghap-destiny-burst";

// [8개 분야 한글 라벨 — `gunghap_data.dart`의 `ghMajors.name` /
// `gunghap-narrative.ts`의 `categoryLabel()`과 동일한 값] 서버 전용 모듈
// (`gunghap-category-rules.ts` 등)을 클라이언트 번들에 끌어들이지 않기
// 위해(그 파일들은 서버 전용 계산 로직을 포함) 표시용 값만 이 클라이언트
// 컴포넌트에 복제한다 — "page.tsx의 RELATION_COLOR가 서버 상수를 복제해
// 쓰는" 기존 패턴과 동일 원칙.
const CATEGORY_LABEL: Record<string, string> = {
  love: "연애 궁합",
  marriage: "결혼 궁합",
  intimacy: "속궁합",
  persona: "성격 궁합",
  wealth: "재물 궁합",
  business: "사업 궁합",
  friend: "친구 궁합",
  family: "가족 궁합",
};

interface CategoryFreeView {
  categoryId: string;
  grade: string;
  gradeCode: string;
}

// [2026-12 "게스트도 상세 보고서를 무료로 본다" 설계] join API가 이제
// majorId가 있는 결과에 한해 이 7단계 서술을 `detail` 필드로 함께 내려준다
// (레거시 majorId=null 결과는 8분야 템플릿 서술 — 이 타입과 호환).
interface CategoryDetailView {
  categoryId: string;
  grade: string;
  relationshipFeature: string;
  strength: string;
  conflictRisk: string;
  communicationStyle?: string;
  growthPotential?: string;
  cautionPoint?: string;
  improvement: string;
}

interface JoinResult {
  resultId: string;
  ownerName: string;
  guestName: string;
  relationType: string;
  relationTypeLabel: string;
  relationTypeDesc: string;
  chemistryScore: number;
  grade: string;
  gradeCode: string;
  timeUnknown: boolean;
  dayMasterKr?: string;
  dayMasterElement?: string;
  // [버그 수정 — 대표 신고 "궁합지도 초대장 주제에 맞는 궁합을 본다고
  // 해야지 8개본다고 돼어있잔아"] join API(`toFreeCategoryView()`)가 이미
  // majorId 기준으로 categories를 1개로 필터링해 내려주므로, 화면 쪽도
  // 이 값을 받아 헤딩 문구를 분기해야 한다.
  majorId?: string | null;
  categories: CategoryFreeView[];
  // [게스트 전용 신규 필드] 상세 보고서(관계특징/잘맞는부분/갈등가능성 등).
  // null이면(상세 생성 실패 등 예외 상황) 기존처럼 등급만 보여준다.
  detail?: CategoryDetailView[] | null;
  unlockCost: number;
  joined: boolean;
  // [1000 복주머니 리퍼럴 보상 — 2026-12, Plan B] 참여가 "새로" 완료된
  // 경우에만 값이 있다(gunghap/g/[token]/join/route.ts). idempotent
  // 재사용/발급 실패 시 null.
  claimToken?: string | null;
}

function GhChip({
  label,
  active,
  disabled,
  onClick,
}: {
  label: string;
  active: boolean;
  disabled?: boolean;
  onClick: () => void;
}) {
  return (
    <button
      type="button"
      disabled={disabled}
      onClick={onClick}
      className={`shrink-0 rounded-full border px-3 py-1.5 text-[12px] font-semibold transition disabled:cursor-default disabled:opacity-40 ${
        active
          ? "border-[#E0668A] bg-[#E0668A] text-white"
          : "border-[#2A3A63] bg-[#18233F] text-[#C9D0DE]"
      }`}
    >
      {label}
    </button>
  );
}

/** [커스텀 체크박스 — gunghap_guest_input_screen.dart `_GhCheckboxBox` 포팅]
 * 네이티브 `<input type="checkbox">`의 각지고 밋밋한 외형 대신, 실제 앱과
 * 동일한 둥근 6px 박스 + 체크 표시(선택 시 골드 채움)로 재현한다. */
function GhCheckbox({ checked, onChange }: { checked: boolean; onChange: (v: boolean) => void }) {
  return (
    <button
      type="button"
      role="checkbox"
      aria-checked={checked}
      onClick={() => onChange(!checked)}
      className="flex h-5 w-5 shrink-0 items-center justify-center rounded-[6px] border text-[11px] font-extrabold transition-colors"
      style={{
        backgroundColor: checked ? "#D4AF37" : "#1E2B4D",
        borderColor: checked ? "#D4AF37" : "#2A3A63",
        color: "#0D162C",
      }}
    >
      {checked ? "✓" : ""}
    </button>
  );
}

/** [초대장 배지 — "사람들이 알아볼 수 있게" 요청 대응]
 * 이 페이지가 "그냥 앱 화면을 옮겨 놓은 것"이 아니라 누군가 나에게 직접
 * 보낸 "초대장"임을 한눈에 알 수 있도록, 봉투 아이콘 + "초대장" 글자를
 * 점선 테두리 티켓 형태로 맨 위에 고정 배치한다.
 *
 * [2026-12 "초대 주제가 안 보인다" 요청 대응] 소유자가 특정 분야(majorId)를
 * 골라 보낸 초대라면, 어떤 궁합을 물어본 것인지 배지 안에 함께 밝힌다.
 * 기존에는 "OO님이 보낸 궁합 초대장이에요"로 주제가 전혀 드러나지 않았는데,
 * 이제는 "OO님이 보낸 연애 궁합 초대장이에요"처럼 주제를 문장 안에 바로
 * 포함하고, 그 아래 전용 주제 칩(topicLabel)을 한 번 더 보여줘 눈에 띄게
 * 한다(majorId가 없는 레거시 초대는 기존 문구 그대로 유지). */
function InvitationRibbon({ ownerName, topicLabel }: { ownerName: string; topicLabel?: string | null }) {
  return (
    <div className="mb-4 rounded-2xl border border-dashed border-[#D4AF37]/50 bg-gradient-to-r from-[#D4AF37]/15 via-[#E0668A]/10 to-transparent px-4 py-3">
      <div className="flex items-center gap-3">
        <span
          className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full text-[16px]"
          style={{ backgroundImage: "linear-gradient(135deg, #FADFA0, #D4AF37)" }}
        >
          ✉️
        </span>
        <div className="min-w-0">
          <p className="text-[10px] font-bold uppercase tracking-[0.12em] text-[#EBD58E]">
            GUNGHAP INVITATION
          </p>
          <p className="truncate text-[12.5px] font-semibold text-[#F3EBDD]">
            {ownerName}님이 보낸 {topicLabel ? `${topicLabel} ` : ""}초대장이에요
          </p>
        </div>
      </div>
      {topicLabel && (
        <div className="mt-2.5 flex items-center gap-1.5 border-t border-dashed border-[#D4AF37]/30 pt-2.5">
          <span className="text-[13px]">💌</span>
          <p className="text-[12px] text-[#EBD58E]">
            오늘 확인할 주제 ·{" "}
            <span className="font-bold text-[#F3EBDD]">{topicLabel}</span>
          </p>
        </div>
      )}
    </div>
  );
}

/** 폼 안에서 각 입력 묶음 위에 붙는 아이콘 + 라벨 — 실제 앱
 * `SajuFieldLabel`(이름·생년월일 라벨)과 같은 역할을 웹에서 재현한다. */
function GhFieldLabel({ icon, text }: { icon: string; text: string }) {
  return (
    <p className="mb-2 flex items-center gap-1.5 text-[12px] font-bold text-[#EBD58E]">
      <span aria-hidden>{icon}</span>
      {text}
    </p>
  );
}

export function GunghapInviteInteractive({
  token,
  ownerName,
  majorId,
}: {
  token: string;
  ownerName: string;
  majorId?: string | null;
}) {
  // [궁합지도 메인 화면 실동작 포팅] 입력 폼 자체는 아래로 유지하되,
  // 그 위에 실제 앱 `gunghap_home_screen.dart` 구조(헤드라인 → 지도 →
  // 카테고리 칩 → CTA → "어떤 인연이 궁금하세요" 그리드)를 그대로
  // 재현한다. 폼을 펼치기 전까지는 지도가 "결과를 기다리는" 빈 상태로,
  // 폼 제출 후에는 서버가 실제로 계산한 등급으로 지도가 그려진다.
  const [showForm, setShowForm] = useState(false);
  const [selectedCategory, setSelectedCategory] = useState<string | null>(majorId ?? null);
  const [name, setName] = useState("");
  const [year, setYear] = useState("");
  const [month, setMonth] = useState("");
  const [day, setDay] = useState("");
  const [calendarType, setCalendarType] = useState<"solar" | "lunar">("solar");
  const [isLeapMonth, setIsLeapMonth] = useState(false);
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

  // [비노출 원칙 유지] 숫자 점수는 어디에도 쓰지 않는다 — 지도 컴포넌트에
  // 넘기는 건 서버가 실제로 계산한 grade/gradeCode 문자뿐이다.
  const burstNodes = useMemo(
    () => (result ? result.categories.map((c) => ({ categoryId: c.categoryId, grade: c.grade, gradeCode: c.gradeCode })) : []),
    [result],
  );

  // 특정 주제를 골라 보낸 초대(majorId)는 그 1개 분야만, 레거시(미선택)
  // 초대는 8개 분야 전체를 그리드/칩에 노출한다 — join API의
  // `toFreeCategoryView()` 필터링 원칙과 동일 기준.
  const previewCategories = majorId ? [majorId] : [...CATEGORY_ORDER];
  // [주제 노출 강화] "OO 궁합"처럼 사람이 읽는 라벨 — 헤드라인/배지/CTA
  // 곳곳에서 반복 사용해 "이 초대가 어떤 주제인지" 계속 눈에 띄게 한다.
  const topicLabel = majorId ? CATEGORY_LABEL[majorId] ?? null : null;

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
      const res = await fetch(`/api/public/gunghap/g/${token}/join`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          name: name.trim(),
          birthDate,
          calendarType,
          isLeapMonth: calendarType === "lunar" ? isLeapMonth : false,
          birthTime,
          gender,
          agreePolicy,
          agreeAge14,
        }),
      });
      const json = await res.json();
      if (!res.ok || !json.success) {
        setError(json.error ?? "결과를 확인할 수 없어요.");
        return;
      }
      setResult(json.data as JoinResult);
      setSelectedCategory(null);
    } catch {
      setError("네트워크 오류가 발생했어요. 잠시 후 다시 시도해 주세요.");
    } finally {
      setSubmitting(false);
    }
  }

  return (
    <>
      <div className="space-y-5">
        {/* ① 헤드라인 + ② DestinyBurst 궤도맵 + ③ 분야 칩
            — gunghap_home_screen.dart 상단 섹션 그대로 재현 */}
        <div
          className="rounded-3xl border border-[#2A3A63] px-4 pb-5 pt-6"
          style={{
            backgroundImage: "linear-gradient(180deg, #192749 0%, #0F182F 55%, #0D162C 100%)",
          }}
        >
          {/* [초대장임을 한눈에 — 사용자 요청 "초대장이면 사람들이 알아보수
              있게 잘만들고"] 결과가 아직 없는 상태(= 받은 사람이 막 링크를
              열어본 시점)에만 봉투 아이콘 + "GUNGHAP INVITATION" 배지를
              보여준다. 결과가 생기면(실제 궁합 계산 완료) 이 자리는 두
              사람의 궁합 요약으로 바뀌므로 리본은 사라지고 결과 톤으로
              전환된다 — "초대장을 열었더니 결과가 나왔다"는 흐름을 그대로
              살린다. */}
          {!result && <InvitationRibbon ownerName={ownerName} topicLabel={topicLabel} />}
          <p className="mb-1 text-center text-[15px] font-bold leading-snug text-[#F3EBDD]">
            {result ? (
              <>
                {ownerName}님과 {result.guestName}님의
                <br />
                {topicLabel ?? "궁합지도"}예요
              </>
            ) : topicLabel ? (
              <>
                {ownerName}님이 궁금해하는
                <br />
                {topicLabel}, 지금 확인해보세요
              </>
            ) : (
              <>
                {ownerName}님이
                <br />
                궁합지도를 보내왔어요
              </>
            )}
          </p>
          <p className="mb-4 text-center text-[12px] text-[#C9D0DE]">
            {result
              ? "지금 막 계산된 실제 결과예요"
              : topicLabel
                ? `${ownerName}님이 나와의 ${topicLabel}을 물어봤어요 · 무료로 확인해보세요`
                : "무료로 나의 인연 지도를 확인해보세요"}
          </p>

          <GunghapDestinyBurst
            meName={ownerName}
            nodes={burstNodes}
            selectedCategoryId={selectedCategory}
            onSelectCategory={result ? (id) => setSelectedCategory((prev) => (prev === id ? null : id)) : undefined}
          />

          <div className="mt-3 flex flex-wrap justify-center gap-1.5 px-2">
            <GhChip label="전체" active={!selectedCategory} disabled={!result} onClick={() => setSelectedCategory(null)} />
            {previewCategories.map((id) => (
              <GhChip
                key={id}
                label={CATEGORY_SHORT[id] ?? id}
                active={selectedCategory === id}
                disabled={!result}
                onClick={() => setSelectedCategory((prev) => (prev === id ? null : id))}
              />
            ))}
          </div>

          {/* 선택된 분야 상세 — 실제 결과가 있을 때만(장식 아님) */}
          {result && selectedCategory && (
            <CategoryGradeDetail categoryId={selectedCategory} categories={result.categories} />
          )}

          {!result && (
            <button
              type="button"
              onClick={() => {
                setShowForm(true);
                requestAnimationFrame(() => {
                  document.getElementById("gh-join-form")?.scrollIntoView({ behavior: "smooth", block: "start" });
                });
              }}
              className="mt-5 block w-full rounded-2xl px-4 py-3.5 text-center text-sm font-bold text-white shadow-[0_8px_32px_-12px_rgba(224,102,138,0.45)] transition-transform active:scale-[0.98]"
              style={{ backgroundImage: "linear-gradient(135deg, #F07A9C, #E0668A 55%, #B76BD0)" }}
            >
              ✦ {topicLabel ? `${topicLabel} 확인하기` : "내 궁합 확인하기"}
            </button>
          )}
        </div>

        {/* ④ "어떤 인연이 궁금하세요" 카테고리 카드
            — 실제 앱과 동일한 이미지 자산 재사용. 결과가 나오면 이 자리는
            결과 요약 카드로 바뀐다(아래).
            [2026-12 "이빨 빠진 것처럼 보인다" 버그 수정] majorId가 선택된
            초대는 previewCategories가 항상 1개뿐이라, 기존 2열 그리드
            (grid-cols-2)를 쓰면 칸 하나가 통째로 비어 위 초대장 박스와
            폭이 안 맞고 허전해 보였다. 1개일 때는 2열 그리드를 아예 쓰지
            않고, 위 초대장 카드와 동일한 폭의 와이드 카드(16:9) 1장으로
            보여준다 — 레거시(majorId 없음, 8개 전체)는 기존 2열 그리드를
            그대로 유지한다(하위 호환, 동작 변경 없음). */}
        {!result && (
          <div>
            <p className="mb-3 px-1 text-[15px] font-bold text-[#F3EBDD]">
              {topicLabel ? `${ownerName}님이 보낸 ${topicLabel} 초대예요` : "어떤 인연이 궁금하세요"}
            </p>
            {previewCategories.length === 1 ? (
              <div className="relative aspect-[16/9] overflow-hidden rounded-2xl border border-[#2A3A63] bg-[#18233F]">
                {/* eslint-disable-next-line @next/next/no-img-element */}
                <img
                  src={`/gunghap/sq/${previewCategories[0]}.jpg`}
                  alt=""
                  className="block h-full w-full object-cover"
                />
                <div className="absolute inset-x-0 bottom-0 bg-gradient-to-t from-black/75 via-black/20 to-transparent px-4 pb-3 pt-10">
                  <span className="text-[14px] font-bold text-white">
                    {CATEGORY_LABEL[previewCategories[0]] ?? previewCategories[0]}
                  </span>
                </div>
              </div>
            ) : (
              <div className="grid grid-cols-2 gap-2.5">
                {previewCategories.map((id) => (
                  <div key={id} className="relative aspect-square overflow-hidden rounded-2xl border border-[#2A3A63] bg-[#18233F]">
                    {/* eslint-disable-next-line @next/next/no-img-element */}
                    <img src={`/gunghap/sq/${id}.jpg`} alt="" className="block h-full w-full object-cover" />
                    <div className="absolute inset-x-0 bottom-0 bg-gradient-to-t from-black/75 via-black/20 to-transparent px-2.5 pb-2 pt-6">
                      <span className="text-[12.5px] font-semibold text-white">{CATEGORY_LABEL[id] ?? id}</span>
                    </div>
                  </div>
                ))}
              </div>
            )}
          </div>
        )}

        {/* ⑤ 입력 폼 — "내 궁합 확인하기" 버튼을 눌렀을 때만 펼쳐진다.
            [2026-12 "이쁘게 만들어줘" 요청 대응] 밋밋한 플랫 입력창
            나열에서, 섹션별 아이콘 라벨(`GhFieldLabel`) + 입력창 자체의
            은은한 내부 그림자/포커스 글로우 + 카드 헤더(점선 별 장식)로
            격을 높인다. 필드 순서·검증 로직·API 호출은 전혀 바꾸지 않음. */}
        {!result && showForm && (
          <div
            id="gh-join-form"
            className="rounded-3xl border border-[#3A4A78] p-6 shadow-[0_12px_40px_-16px_rgba(0,0,0,0.5)]"
            style={{ backgroundImage: "linear-gradient(180deg, #1C2846 0%, #161F38 100%)" }}
          >
            <div className="mb-4 flex items-center justify-center gap-2">
              <span className="h-px flex-1 bg-gradient-to-r from-transparent to-[#D4AF37]/60" />
              <p className="flex shrink-0 items-center gap-1.5 text-center text-[13px] font-semibold text-[#F3EBDD]">
                <span className="text-[#EBD58E]">✦</span>
                나와 {ownerName}님의 {topicLabel ?? "궁합"}은 어떨까?
                <span className="text-[#EBD58E]">✦</span>
              </p>
              <span className="h-px flex-1 bg-gradient-to-l from-transparent to-[#D4AF37]/60" />
            </div>
            <form onSubmit={handleSubmit} className="mt-4">
              <p className="mb-5 text-center text-xs text-[#8891A6]">
                이름과 생년월일을 입력하면, 바로 {topicLabel ? `${topicLabel} 상세 보고서까지` : "두 사람의 궁합 결과가"} 나와요.
              </p>

              <GhFieldLabel icon="✎" text="이름 · 닉네임" />
              <input
                value={name}
                onChange={(e) => setName(e.target.value)}
                placeholder="어떻게 불릴까요"
                maxLength={20}
                className="mb-5 w-full rounded-2xl border border-[#2A3A63] bg-[#141D36] px-4 py-3 text-center text-sm text-[#F3EBDD] shadow-[inset_0_1px_3px_rgba(0,0,0,0.35)] placeholder:text-[#6B7796] transition focus:border-[#D4AF37] focus:outline-none focus:ring-2 focus:ring-[#D4AF37]/20"
              />

              <GhFieldLabel icon="🎂" text="생년월일" />
              {/* 음력/양력 토글 */}
              <div className="mb-3 flex justify-center gap-2">
                {(["solar", "lunar"] as const).map((v) => (
                  <button
                    key={v}
                    type="button"
                    onClick={() => setCalendarType(v)}
                    className={`rounded-full px-4 py-1.5 text-xs font-medium transition ${
                      calendarType === v
                        ? "bg-[#E0668A] text-white"
                        : "border border-[#2A3A63] bg-[#1E2B4D] text-[#C9D0DE]"
                    }`}
                  >
                    {v === "solar" ? "양력" : "음력"}
                  </button>
                ))}
              </div>

              {calendarType === "lunar" && (
                <div className="mb-3 flex justify-center">
                  <label className="flex items-center gap-2 text-xs text-[#C9D0DE]">
                    <input
                      type="checkbox"
                      checked={isLeapMonth}
                      onChange={(e) => setIsLeapMonth(e.target.checked)}
                      className="h-4 w-4 accent-[#E0668A]"
                    />
                    윤달이에요
                  </label>
                </div>
              )}

              <div className="mb-3 flex gap-2">
                <input
                  value={year}
                  onChange={(e) => setYear(e.target.value)}
                  placeholder="년(예: 1998)"
                  inputMode="numeric"
                  maxLength={4}
                  className="w-1/3 rounded-2xl border border-[#2A3A63] bg-[#141D36] px-3 py-3 text-center text-sm text-[#F3EBDD] shadow-[inset_0_1px_3px_rgba(0,0,0,0.35)] placeholder:text-[#6B7796] transition focus:border-[#D4AF37] focus:outline-none focus:ring-2 focus:ring-[#D4AF37]/20"
                />
                <input
                  value={month}
                  onChange={(e) => setMonth(e.target.value)}
                  placeholder="월"
                  inputMode="numeric"
                  maxLength={2}
                  className="w-1/3 rounded-2xl border border-[#2A3A63] bg-[#141D36] px-3 py-3 text-center text-sm text-[#F3EBDD] shadow-[inset_0_1px_3px_rgba(0,0,0,0.35)] placeholder:text-[#6B7796] transition focus:border-[#D4AF37] focus:outline-none focus:ring-2 focus:ring-[#D4AF37]/20"
                />
                <input
                  value={day}
                  onChange={(e) => setDay(e.target.value)}
                  placeholder="일"
                  inputMode="numeric"
                  maxLength={2}
                  className="w-1/3 rounded-2xl border border-[#2A3A63] bg-[#141D36] px-3 py-3 text-center text-sm text-[#F3EBDD] shadow-[inset_0_1px_3px_rgba(0,0,0,0.35)] placeholder:text-[#6B7796] transition focus:border-[#D4AF37] focus:outline-none focus:ring-2 focus:ring-[#D4AF37]/20"
                />
              </div>

              <GhFieldLabel icon="🕐" text="태어난 시간" />
              <div className="mb-3 flex justify-center gap-2">
                <button
                  type="button"
                  onClick={() => setTimeKnown(false)}
                  className={`rounded-full px-4 py-1.5 text-xs font-medium transition ${
                    !timeKnown ? "bg-[#E0668A] text-white" : "border border-[#2A3A63] bg-[#1E2B4D] text-[#C9D0DE]"
                  }`}
                >
                  시간 모름
                </button>
                <button
                  type="button"
                  onClick={() => setTimeKnown(true)}
                  className={`rounded-full px-4 py-1.5 text-xs font-medium transition ${
                    timeKnown ? "bg-[#E0668A] text-white" : "border border-[#2A3A63] bg-[#1E2B4D] text-[#C9D0DE]"
                  }`}
                >
                  시간 입력
                </button>
              </div>

              {timeKnown && (
                <div className="mb-3 flex justify-center gap-2">
                  <input
                    value={hour}
                    onChange={(e) => setHour(e.target.value)}
                    placeholder="시(0~23)"
                    inputMode="numeric"
                    maxLength={2}
                    className="w-1/2 max-w-[120px] rounded-2xl border border-[#2A3A63] bg-[#141D36] px-3 py-3 text-center text-sm text-[#F3EBDD] shadow-[inset_0_1px_3px_rgba(0,0,0,0.35)] placeholder:text-[#6B7796] transition focus:border-[#D4AF37] focus:outline-none focus:ring-2 focus:ring-[#D4AF37]/20"
                  />
                  <input
                    value={minute}
                    onChange={(e) => setMinute(e.target.value)}
                    placeholder="분"
                    inputMode="numeric"
                    maxLength={2}
                    className="w-1/2 max-w-[120px] rounded-2xl border border-[#2A3A63] bg-[#141D36] px-3 py-3 text-center text-sm text-[#F3EBDD] shadow-[inset_0_1px_3px_rgba(0,0,0,0.35)] placeholder:text-[#6B7796] transition focus:border-[#D4AF37] focus:outline-none focus:ring-2 focus:ring-[#D4AF37]/20"
                  />
                </div>
              )}

              <GhFieldLabel icon="◐" text="성별" />
              <div className="mb-6 flex gap-2">
                {(["female", "male"] as const).map((g) => (
                  <button
                    key={g}
                    type="button"
                    onClick={() => setGender(g)}
                    className={`flex-1 rounded-2xl px-4 py-3 text-sm font-semibold transition ${
                      gender === g
                        ? "text-white shadow-[0_6px_20px_-8px_rgba(224,102,138,0.6)]"
                        : "border border-[#2A3A63] bg-[#141D36] text-[#C9D0DE]"
                    }`}
                    style={
                      gender === g
                        ? { backgroundImage: "linear-gradient(135deg, #F07A9C, #E0668A)" }
                        : undefined
                    }
                  >
                    {g === "female" ? "♀ 여성" : "♂ 남성"}
                  </button>
                ))}
              </div>

              {/* 동의 체크박스 — 개인정보처리방침 / 14세 이상 확인 (필수)
                  [GhCheckbox 적용] 네이티브 체크박스를 실제 앱 톤(둥근
                  6px 박스 + 골드 채움)의 커스텀 컴포넌트로 교체. */}
              <div className="mb-3 space-y-2.5 rounded-2xl border border-[#2A3A63] bg-[#141D36]/60 p-4 text-left">
                <label className="flex items-center justify-between gap-2 text-xs text-[#C9D0DE]">
                  <span className="flex items-center gap-2.5">
                    <GhCheckbox checked={agreePolicy} onChange={setAgreePolicy} />
                    (필수) 개인정보처리방침에 동의합니다.
                  </span>
                  <button
                    type="button"
                    onClick={() => setPolicyModal({ title: "개인정보처리방침", path: "/privacy-policy" })}
                    className="shrink-0 text-[#EBD58E] underline underline-offset-2"
                  >
                    보기
                  </button>
                </label>
                <label className="flex items-center gap-2.5 text-xs text-[#C9D0DE]">
                  <GhCheckbox checked={agreeAge14} onChange={setAgreeAge14} />
                  (필수) 만 14세 이상입니다.
                </label>
              </div>

              <div className="mb-3 text-center">
                <button
                  type="button"
                  onClick={() => setPolicyModal({ title: "이용약관(회원약관)", path: "/terms" })}
                  className="text-xs text-[#8891A6] underline underline-offset-2"
                >
                  회원약관 보기
                </button>
              </div>

              {error && <p className="mb-3 text-center text-xs text-[#FF8A80]">{error}</p>}
              <button
                type="submit"
                disabled={submitting}
                className="mb-2 block w-full rounded-2xl px-4 py-3.5 text-sm font-bold text-white shadow-[0_8px_32px_-12px_rgba(224,102,138,0.45)] transition-transform active:scale-[0.98] disabled:opacity-60"
                style={{ backgroundImage: "linear-gradient(135deg, #F07A9C, #E0668A 55%, #B76BD0)" }}
              >
                {submitting ? "확인하는 중" : `${ownerName}님과 나의 ${topicLabel ?? "궁합"} 보기`}
              </button>
              <p className="text-center text-xs text-[#8891A6]">
                상세 보고서까지 모두 무료예요. 다시 입력할 필요 없어요.
              </p>
            </form>
          </div>
        )}

        {/* ⑥ 결과 요약 — 숫자 점수는 노출하지 않고, 등급/서술만 제공
            (지도에서 이미 분야별 등급은 확인 가능하므로 여기서는 관계유형
            전체 요약 + 상세 보고서 안내 + 앱 CTA만 담당). */}
        {result && <ResultSummaryCard ownerName={ownerName} result={result} topicLabel={topicLabel} claimToken={result.claimToken} />}
      </div>

      {policyModal && (
        <div
          className="fixed inset-0 z-50 flex items-end justify-center bg-black/60"
          onClick={() => setPolicyModal(null)}
        >
          <div
            className="flex h-[88vh] w-full max-w-md flex-col overflow-hidden rounded-t-3xl bg-[#0D162C]"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="flex items-center justify-between border-b border-[#2A3A63] px-4 py-3">
              <p className="text-sm font-bold text-[#F3EBDD]">{policyModal.title}</p>
              <button
                type="button"
                onClick={() => setPolicyModal(null)}
                aria-label="닫기"
                className="text-lg text-[#C9D0DE]"
              >
                ✕
              </button>
            </div>
            <iframe
              src={policyModal.path}
              title={policyModal.title}
              className="flex-1 bg-white"
            />
            <div className="p-4">
              <button
                type="button"
                onClick={() => setPolicyModal(null)}
                className="block w-full rounded-2xl bg-[#E0668A] px-4 py-3 text-sm font-bold text-white"
              >
                닫기
              </button>
            </div>
          </div>
        </div>
      )}
    </>
  );
}

/** 지도에서 분야 노드를 탭했을 때 펼쳐지는 등급 상세 — 실제 결과 값만 표시. */
function CategoryGradeDetail({
  categoryId,
  categories,
}: {
  categoryId: string;
  categories: CategoryFreeView[];
}) {
  const c = categories.find((x) => x.categoryId === categoryId);
  if (!c) return null;
  return (
    <div className="mt-3 flex items-center justify-between rounded-xl border border-[#2A3A63] bg-[#18233F] px-4 py-2.5">
      <span className="text-sm text-[#C9D0DE]">{CATEGORY_LABEL[c.categoryId] ?? c.categoryId}</span>
      <span className="rounded-full bg-[#E0668A] px-2.5 py-1 text-xs font-bold text-white">{c.grade}</span>
    </div>
  );
}

// [상세 보고서 필드 라벨 — Flutter `gunghap_result_screen.dart`의
// `_DetailSection(label: ...)`과 완전히 동일한 한글 문구를 그대로 쓴다.
// 앱에서 소유자가 100P로 보는 화면과 게스트가 웹에서 무료로 보는 화면이
// 똑같은 느낌을 주도록(다른 라벨을 새로 짓지 않음).]
const DETAIL_FIELD_LABELS: { key: keyof CategoryDetailView; label: string }[] = [
  { key: "relationshipFeature", label: "두 사람의 관계 특징" },
  { key: "strength", label: "잘 맞는 부분" },
  { key: "conflictRisk", label: "갈등 가능성" },
  { key: "communicationStyle", label: "대화와 교감의 방식" },
  { key: "growthPotential", label: "관계가 깊어지는 계기" },
  { key: "cautionPoint", label: "조심해야 할 순간" },
  { key: "improvement", label: "관계 개선 방향" },
];

/** [2026-12 신규] 게스트가 무료로 보는 상세 보고서 카드 — join API가 함께
 * 내려준 `detail`(7단계 서술)을 그대로 렌더링한다. majorId가 없는 레거시
 * 결과는 4필드(관계특징/잘맞는부분/갈등가능성/개선방향)만 채워져 있으므로
 * `communicationStyle` 등은 undefined → 해당 섹션은 자동으로 생략된다. */
function DetailReportCard({ detail }: { detail: CategoryDetailView[] }) {
  return (
    <div className="mt-4 space-y-3 rounded-3xl border border-[#D4AF37]/40 bg-[#18233F] p-5 text-left">
      <div className="mb-1 flex items-center gap-2">
        <span className="text-[15px]">📜</span>
        <p className="text-[14px] font-bold text-[#F3EBDD]">상세 보고서</p>
        <span className="ml-auto rounded-full bg-[#3FA884]/15 px-2.5 py-1 text-[10px] font-bold text-[#6FC9A8]">
          무료로 모두 열람
        </span>
      </div>
      {detail.map((c) => (
        <div key={c.categoryId} className="space-y-3">
          {DETAIL_FIELD_LABELS.map(({ key, label }) => {
            const text = c[key];
            if (!text) return null;
            return (
              <div key={key}>
                <p className="mb-1 text-[11.5px] font-bold text-[#EBD58E]">{label}</p>
                <p className="text-[13px] leading-relaxed text-[#C9D0DE]">{text}</p>
              </div>
            );
          })}
        </div>
      ))}
    </div>
  );
}

function ResultSummaryCard({
  ownerName,
  result,
  topicLabel,
  claimToken,
}: {
  ownerName: string;
  result: JoinResult;
  topicLabel: string | null;
  claimToken?: string | null;
}) {
  // [핵심 — 2026-12 변경] 초대를 "받은" 게스트는 이제 결제/리다이렉트 없이
  // 상세 보고서(7단계 서술)까지 이 화면 안에서 전부 확인한다(join API가
  // `detail` 필드로 이미 생성해 내려줌). 소유자(초대를 "보낸" 사람)만
  // 기존 그대로 앱에서 100 복주머니로 잠금해제하는 구조는 변하지 않았다 —
  // 여기서는 그 안내 문구만 "게스트는 이미 봤다"는 흐름에 맞게 바꾼다.
  const hasDetail = !!result.detail && result.detail.length > 0;

  return (
    <div className="rounded-3xl border border-[#2A3A63] bg-[#18233F] p-6 text-center">
      <p className="mb-1 text-xs text-[#8891A6]">
        {result.dayMasterKr ? `나의 일간 · ${result.dayMasterKr}(${result.dayMasterElement})` : "궁합 결과"}
      </p>
      <p style={{ fontFamily: "'Noto Serif KR', serif" }} className="mb-2 text-2xl font-bold text-[#E0668A]">
        {result.relationTypeLabel}
      </p>
      <div className="mb-3 inline-flex items-center gap-2 rounded-full border border-[#E0668A] bg-[#1E2B4D] px-3 py-1 text-[12px] text-[#E0668A]">
        종합 {result.grade}
      </div>
      <p className="mb-4 text-sm leading-relaxed text-[#C9D0DE]">{result.relationTypeDesc}</p>
      {result.timeUnknown && (
        <p className="mb-3 text-xs leading-relaxed text-[#8891A6]">
          태어난 시간을 입력하지 않아 정오(12:00) 기준으로 계산했어요.
        </p>
      )}
      <p className="mb-1 text-xs text-[#8891A6]">위 지도의 분야 노드를 눌러보면</p>
      <p className="mb-4 text-xs text-[#8891A6]">분야별 등급을 하나씩 확인할 수 있어요.</p>

      {hasDetail ? (
        <>
          <p className="mb-1 rounded-xl bg-[#3FA884]/10 px-3 py-2 text-xs font-medium text-[#6FC9A8]">
            {ownerName}님이 보낸 선물이에요 — {topicLabel ?? "궁합"} 상세 보고서를
            <br />
            복주머니 결제 없이 지금 바로 전부 확인할 수 있어요.
          </p>
          <DetailReportCard detail={result.detail as CategoryDetailView[]} />
        </>
      ) : (
        <p className="mb-4 rounded-xl bg-[#3FA884]/10 px-3 py-2 text-xs font-medium text-[#6FC9A8]">
          상세 보고서를 불러오는 중 문제가 생겼어요. 잠시 후 이 링크로 다시
          들어와 주세요.
        </p>
      )}

      {/* [2026-12 "내 지도 만들기" 리워드 문구] 게스트가 방금 공짜 상세
          보고서를 경험한 직후, 자연스러운 다음 행동으로 "나도 만들어보기"를
          유도한다. [Plan B — 실제 claimToken 연동] 참여가 "새로" 완료되어
          claimToken이 발급된 경우에만 이 박스를 보여주고, 긴급성 문구(48시간)을
          실제로 안내한다 — claimToken이 없으면(이미 열람했던 결과 재조회 등)
          허위 안내를 주지 않도록 박스 자체를 숨긴다. */}
      {claimToken && (
        <div className="mb-3 rounded-2xl border border-dashed border-[#D4AF37]/50 bg-gradient-to-r from-[#D4AF37]/15 via-[#E0668A]/10 to-transparent px-4 py-3 text-left">
          <p className="mb-1 flex items-center gap-1.5 text-[12.5px] font-bold text-[#F3EBDD]">
            <span>🎁</span> 지금 이 링크로 오신 분께 드리는 혜택
          </p>
          {/* [2026-12, 사용자 지시 — 귀인지도 gi-invite-flow.tsx와 동일한
              문제가 궁합지도에도 그대로 있어 함께 수정] 아래 버튼은 실제로는
              앱 설치 없이 Flutter Web(SINTONG_WEB_URLS.gunghap)을 열고,
              이 claimToken 보상도 그 웹 페이지의 회원가입에서만 소비된다
              (inviteRewardClaimTokenFromUrl()이 kIsWeb 가드로 네이티브
              설치 경로에서는 항상 null) — "설치"를 요구하는 기존 문구는
              실제 동작과 맞지 않는 안내였다. */}
          <p className="text-[11.5px] leading-relaxed text-[#EBD58E]">
            이 초대장을 통해 가입하면 복주머니 1,000개를 무료로 드려요.
            <br />
            지금 바로 가입만 해도 1,000개가 적립돼요.
          </p>
          <p className="mt-1.5 text-[11px] font-semibold text-[#FF8A80]">
            ⏳ 48시간 안에 가입해야 받을 수 있어요 — 지금 안 하면 사라져요
          </p>
        </div>
      )}

      <p className="mb-2 text-xs text-[#8891A6]">나도 두 사람의 궁합이 궁금하다면</p>
      <button
        type="button"
        onClick={() => {
          window.location.href = withClaimToken(SINTONG_WEB_URLS.gunghap, claimToken);
        }}
        className="block w-full rounded-2xl px-4 py-3.5 text-sm font-bold text-white shadow-[0_8px_32px_-12px_rgba(224,102,138,0.45)] transition-transform active:scale-[0.98]"
        style={{ backgroundImage: "linear-gradient(135deg, #F07A9C, #E0668A 55%, #B76BD0)" }}
      >
        ✧ 나도 내 지도 만들기{claimToken ? " · 복주머니 1,000개 받기" : ""}
      </button>
      <p className="mt-2 text-center text-[11px] text-[#8891A6]">
        설치 없이 바로 열려요 · 귀인지도 웹
      </p>
    </div>
  );
}
