// 귀인지도 초대 링크 — 로그인 없는 "웹 정식 참여" API.
//
// [2026-09, 바이럴 흐름 근본 수정] 사용자가 극도로 분노하며 지적한 문제:
// "링크를 보내면 사주(생년월일)를 넣으면 거기서 끝나야지, 앱에서 또
// 들어가서 몰라야 해? 정보를 넣어도 지도에 올라가지도 않고 랭킹도 안
// 보이고 지도도 안 올라간다" — 즉 기존 `/preview` 라우트는 DB에 아무것도
// 저장하지 않는 "순수 계산 전용"으로 의도적으로 설계되어 있었고, 실제로
// 지도에 반영하는 `/guinji/maps/{mapId}/members`는 `requireUser()`로
// 로그인을 강제해, 웹에서는 절대 실제 참여가 불가능한 구조였다(이중 API
// 분리 문제). 이 라우트는 그 구조를 깨고, **로그인 없이 이름+생년월일을
// 한 번만 입력하면 그 자리에서 (1) 관계 결과가 나오고 (2) 실제로
// GuinjiMapMember/GuinjiRelationship이 생성되어 지도·랭킹에 즉시 반영**
// 되도록 한다 — doryeong.app(경쟁 서비스) 레퍼런스와 동등한 수준.
//
// [설계 결정 1 — 포인트 보상 미지급] `guinji_join` PointPolicy(+20P)는
// 로그인 기반 정식 참여(`/guinji/maps/{mapId}/members`, requireUser 강제)
// 에서만 지급한다. 익명 참여는 신원 확인이 없어 동일인이 반복 제출해
// 소유자에게 포인트를 무한정 farming할 수 있는 악용 위험이 있으므로,
// 이 라우트는 포인트를 절대 지급하지 않는다(이 결정은 사용자에게 투명하게
// 공유해야 한다).
//
// [설계 결정 2 — 중복 방지] 로그인이 없으므로 User.id 기준 중복 검사가
// 불가능하다. 대신 (mapId, name.trim(), birthDate) 조합이 이미 활성
// 멤버로 존재하면 새로 만들지 않고 기존 관계를 그대로 반환한다(에러가
// 아니라 idempotent 응답 — 새로고침/재제출로 지도에 중복 인물이 쌓이는
// 것을 막는다). 완벽한 악용 방지는 아니지만(다른 이름으로 재제출은 막지
// 못함) 신원 확인 장치가 없는 익명 플로우의 현실적 최소선이다.
//
// [절대 원칙 — 개인정보/연령 동의] `agreePolicy`(개인정보처리방침 동의)와
// `agreeAge14`(14세 이상 확인)가 모두 true가 아니면 참여를 거부한다.
//
// [Plan B — 1회용 초대 토큰 + 복주머니 리퍼럴 보상, 2026-12]
// 이 라우트는 이제 영구 `GuinjiMap.token` 대신 1회용 `GuinjiInvite.token`을
// 조회한다. 참여가 "새로" 완료되는 순간(outcome.created===true):
//   1) 해당 GuinjiInvite를 status='used'로 잠근다(usedAt/usedMemberId 기록).
//      이후 같은 토큰으로 다시 열면 /route.ts(GET)이 410 CLOSED를 반환한다.
//   2) `InviteRewardClaim`을 하나 발급한다(claimToken, sourceType="guinji",
//      sourceId=invite.id, inviterUserId=map.ownerId, rewardAmount=1000,
//      expiresAt=now+48h). 응답 바디에 claimToken을 포함해, 프론트가
//      "내 지도 만들기" 버튼 URL(?ic={claimToken})에 심을 수 있게 한다.
// 이미 사용된 토큰으로 재제출(네트워크 재시도/중복 클릭)된 경우는
// outcome.created===false이므로 기존 claimToken을 재발급하지 않고(이미
// 발급된 InviteRewardClaim을 조회해 그대로 재사용) — 동일 참여에 대해
// claimToken이 매번 바뀌면 사용자가 먼저 연 탭의 "내 지도 만들기" 링크가
// 깨지는 문제를 방지한다.
import { NextRequest, NextResponse } from "next/server";
import { randomBytes } from "crypto";
import { prisma } from "@/lib/db";
import { GuinjiSajuInput } from "@/lib/guinji-relation-judger";
import { judgeGuinjiRelationV2 } from "@/lib/guinji-v2/judge";
import { GUINJI_V2_RELATION_TYPE_ORDER } from "@/lib/guinji-v2/relation";
import { calculateSajuViaPython } from "@/lib/saju-manseryeok-engine";

export const dynamic = "force-dynamic";

const CORS_HEADERS = { "Access-Control-Allow-Origin": "*" };
const CORS_HEADERS_WITH_METHODS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type, Authorization",
};

// [리퍼럴 보상 — 설계 확정값] 발급 후 48시간 이내에 설치+가입을 완료해야
// 1000 복주머니를 받을 수 있다("지금 설치 안하면 사라진다"는 UI 긴급성
// 문구와 쌍을 이루는 실제 서버측 강제값).
const CLAIM_EXPIRY_HOURS = 48;
const CLAIM_REWARD_AMOUNT = 1000;

function generateClaimToken(): string {
  return randomBytes(16).toString("base64url");
}

interface RequestBody {
  name?: string;
  birthDate?: string; // 'YYYY-MM-DD'
  calendarType?: string; // 'solar' | 'lunar', 기본 solar
  birthTime?: string | null; // 'HH:mm', null/미입력이면 시간모름
  gender?: string; // 'male' | 'female'
  agreePolicy?: boolean;
  agreeAge14?: boolean;
}

export async function POST(
  request: NextRequest,
  { params }: { params: Promise<{ token: string }> }
) {
  const { token } = await params;

  let body: RequestBody;
  try {
    body = await request.json();
  } catch {
    return NextResponse.json(
      { success: false, error: "요청 본문이 올바르지 않습니다." },
      { status: 400, headers: CORS_HEADERS }
    );
  }

  const name = body.name?.trim();
  if (!name || name.length > 20) {
    return NextResponse.json(
      { success: false, error: "이름을 입력해 주세요(1~20자)." },
      { status: 400, headers: CORS_HEADERS }
    );
  }
  if (body.agreePolicy !== true || body.agreeAge14 !== true) {
    return NextResponse.json(
      { success: false, error: "개인정보처리방침 동의와 14세 이상 확인이 필요해요." },
      { status: 400, headers: CORS_HEADERS }
    );
  }

  const birthDate = body.birthDate?.trim();
  if (!birthDate || !/^\d{4}-\d{2}-\d{2}$/.test(birthDate)) {
    return NextResponse.json(
      { success: false, error: "생년월일을 YYYY-MM-DD 형식으로 입력해 주세요." },
      { status: 400, headers: CORS_HEADERS }
    );
  }
  const [y, m, d] = birthDate.split("-").map((s) => Number(s));
  const isLunar = body.calendarType === "lunar";
  if (!isLunar) {
    const parsed = new Date(y, m - 1, d);
    const isRealDate =
      !Number.isNaN(parsed.getTime()) &&
      parsed.getFullYear() === y &&
      parsed.getMonth() === m - 1 &&
      parsed.getDate() === d;
    if (!isRealDate) {
      return NextResponse.json(
        { success: false, error: "생년월일을 다시 확인해 주세요." },
        { status: 400, headers: CORS_HEADERS }
      );
    }
  } else if (m < 1 || m > 12 || d < 1 || d > 30) {
    return NextResponse.json(
      { success: false, error: "생년월일을 다시 확인해 주세요." },
      { status: 400, headers: CORS_HEADERS }
    );
  }

  // [2026-11 긴급 수정 — "성별 미입력 시 무조건 female로 저장" 버그]
  // 기존에는 body.gender가 없거나 유효하지 않으면 묵시적으로 "female"로
  // 폴백해, 웹 경로(`guinji-invite-interactive.tsx`)에 성별 선택 UI 자체가
  // 없었던 시기에 들어온 모든 게스트가 실제로는 성별을 선택하지 않았음에도
  // 전부 여성 캐린터로 저장되는 결함이 있었다. Flutter 앱(`guinji_map_
  // guest_join_screen.dart`)과 동일하게 gender를 필수값으로 바꿔, 값이
  // 없거나 'male'/'female'이 아니면 400으로 명시 거부한다(암묵적 기본값
  // 금지 — 사용자가 실제로 선택한 값만 저장).
  if (body.gender !== "male" && body.gender !== "female") {
    return NextResponse.json(
      { success: false, error: "성별을 선택해 주세요." },
      { status: 400, headers: CORS_HEADERS }
    );
  }
  const gender = body.gender;
  let timeUnknown = true;
  let hour = 12;
  let minute = 0;
  const birthTime = body.birthTime?.trim();
  if (birthTime && /^\d{2}:\d{2}$/.test(birthTime)) {
    const [hh, mm] = birthTime.split(":").map((s) => Number(s));
    if (hh >= 0 && hh <= 23 && mm >= 0 && mm <= 59) {
      hour = hh;
      minute = mm;
      timeUnknown = false;
    }
  }

  try {
    const invite = await prisma.guinjiInvite.findUnique({
      where: { token },
      include: { map: { include: { owner: { select: { nickname: true, gender: true } } } } },
    });

    if (!invite) {
      return NextResponse.json(
        { success: false, error: "초대 링크를 찾을 수 없어요.", code: "NOT_FOUND" },
        { status: 404, headers: CORS_HEADERS }
      );
    }
    const map = invite.map;

    if (!map || map.deletedAt != null || map.status !== "active") {
      return NextResponse.json(
        { success: false, error: "지도를 찾을 수 없어요.", code: "NOT_FOUND" },
        { status: 404, headers: CORS_HEADERS }
      );
    }

    // [Plan B — 1회용 토큰] 이미 사용된 티켓이면 결과를 새로 만들지 않고
    // 멱등하게 기존 결과(usedMemberId가 가리키는 멤버)를 반환한다 —
    // "같은 링크를 다시 눌러도 중복 생성되지 않는다"는 기존 설계 결정 2를
    // 그대로 계승하되, 판정 기준이 (mapId,name,birthDate) 대신 "이 토큰이
    // 이미 어떤 멤버를 만들었는가"로 바뀐 것뿐이다.
    if (invite.status === "used" && invite.usedMemberId != null) {
      const existingMember = await prisma.guinjiMapMember.findUnique({
        where: { id: invite.usedMemberId },
        include: { relationship: true },
      });
      if (existingMember?.relationship) {
        const allRelationships = await prisma.guinjiRelationship.findMany({
          where: { mapId: map.id, member: { status: "active" } },
          select: { relationType: true },
        });
        const rawCounts: Record<string, number> = {};
        for (const t of GUINJI_V2_RELATION_TYPE_ORDER) rawCounts[t] = 0;
        for (const r of allRelationships) {
          if (rawCounts[r.relationType] != null) rawCounts[r.relationType] += 1;
        }
        const existingClaim = await prisma.inviteRewardClaim.findFirst({
          where: { sourceType: "guinji", sourceId: invite.id },
          select: { claimToken: true, status: true, expiresAt: true },
        });
        return NextResponse.json(
          {
            success: true,
            data: {
              ownerName: map.owner.nickname,
              // [2026-12 성별 불일치 버그 수정] "내 정보 수정"(PATCH .../owner)은
              // 계정 전역 User.gender가 아니라 귀인지도 전용 GuinjiMap.ownerGender를
              // 갱신한다. 여기서 계정 전역 값(map.owner.gender)만 읽으면, 사용자가
              // 귀인지도에서 성별을 고쳐도 이미 보낸/기존 초대장 결과에는 반영되지
              // 않는 모순이 생긴다 — GuinjiMap.ownerGender를 우선하고, 레거시 지도
              // (이 필드가 아직 없는 경우)만 계정 전역 값으로 폴백한다.
              ownerGender: map.ownerGender ?? map.owner.gender ?? null,
              relationType: existingMember.relationship.relationType,
              chemistryScore: existingMember.relationship.chemistryScore,
              timeUnknown: existingMember.birthTimeMissing,
              joined: true,
              ohaengEvidence: JSON.parse(existingMember.relationship.ohaengEvidence),
              mapSummary: { total: allRelationships.length, counts: rawCounts },
              claimToken:
                existingClaim && existingClaim.status === "ISSUED" && existingClaim.expiresAt > new Date()
                  ? existingClaim.claimToken
                  : null,
            },
          },
          { status: 200, headers: CORS_HEADERS }
        );
      }
      // usedMemberId가 가리키는 멤버/관계를 찾을 수 없는 비정상 상태(소프트
      // 삭제 등) — 닫힌 링크로 취급해 재참여를 막는다(새로 생성하지 않음).
      return NextResponse.json(
        { success: false, error: "이미 사용된 링크예요.", code: "CLOSED" },
        { status: 410, headers: CORS_HEADERS }
      );
    }
    if (invite.status === "revoked" || map.inviteStatus === "revoked") {
      return NextResponse.json(
        { success: false, error: "지도 주인이 이 링크를 중단했어요.", code: "REVOKED" },
        { status: 403, headers: CORS_HEADERS }
      );
    }
    if (invite.expiresAt != null && new Date() > invite.expiresAt) {
      return NextResponse.json(
        { success: false, error: "만료된 링크예요. 새 초대 링크를 요청해 주세요.", code: "EXPIRED" },
        { status: 410, headers: CORS_HEADERS }
      );
    }
    if (!map.ownerSajuParsed) {
      return NextResponse.json(
        { success: false, error: "지도 소유자 사주 정보가 없어요." },
        { status: 500, headers: CORS_HEADERS }
      );
    }

    // [엔진 통일 2단계] 기존 TS 자체계산(calculateSaju) 대신 Python
    // "신통방통 사주 엔진"(calculateSajuViaPython)을 쓴다. 익명 참여라
    // userId는 넘기지 않는다(로그인 세션 없음 — getSajuFacts()의 캐시는
    // userId=null로 귀속됨, 기존 설계와 동일).
    let guestSajuResult;
    try {
      guestSajuResult = await calculateSajuViaPython({
        year: y, month: m, day: d,
        hour, minute,
        gender,
        isLunar,
        timeUnknown,
      });
    } catch {
      return NextResponse.json(
        { success: false, error: "생년월일을 다시 확인해 주세요(달력상 존재하지 않는 날짜일 수 있어요)." },
        { status: 400, headers: CORS_HEADERS }
      );
    }
    const guestSaju: GuinjiSajuInput = guestSajuResult.guinjiSajuInput;
    const ownerSaju = JSON.parse(map.ownerSajuParsed) as GuinjiSajuInput;
    // [V2 전환 — 4단계] 기존 12종 judgeGuinjiRelation() 대신 V2 6종 엔진을 사용한다.
    const judged = await judgeGuinjiRelationV2(ownerSaju, guestSaju, { other: name });

    const outcome = await prisma.$transaction(async (tx) => {
      // [동시성 방어] 트랜잭션 안에서 티켓 상태를 다시 확인한다(두 탭에서
      // 동시에 제출하는 경쟁 상황 대비) — 이미 다른 요청이 먼저 잠갔다면
      // 여기서 멈춘다.
      const freshInvite = await tx.guinjiInvite.findUnique({ where: { id: invite.id } });
      if (!freshInvite || freshInvite.status !== "active") {
        throw new Error("ALREADY_USED_RACE");
      }

      // [설계 결정 2 — 레거시 호환] (mapId, name.trim(), birthDate) 조합이
      // 이미 활성 멤버로 있으면(예: 과거 영구 토큰 시절 참여 이력) 새로
      // 만들지 않고 그 관계를 재사용한다 — 완전한 동일인 중복 방지.
      const existingMember = await tx.guinjiMapMember.findFirst({
        where: { mapId: map.id, name, birthDate, status: "active" },
        include: { relationship: true },
      });
      if (existingMember?.relationship) {
        // [2026-11 성별 캐릭터 저장 오류 수정] 마이그레이션 이전에 생성된
        // 기존 멤버는 gender가 null일 수 있다. 동일인이 재제출(idempotent
        // 경로)하면 이번에 보낸 gender 값으로 보정해, 레거시 데이터도
        // 재방문 시 자연스럽게 채워지도록 한다.
        const patchedMember =
          existingMember.gender == null
            ? await tx.guinjiMapMember.update({
                where: { id: existingMember.id },
                data: { gender },
              })
            : existingMember;
        await tx.guinjiInvite.update({
          where: { id: invite.id },
          data: { status: "used", usedAt: new Date(), usedMemberId: patchedMember.id },
        });
        return { member: patchedMember, relationship: existingMember.relationship, created: false, claimToken: null as string | null };
      }

      const member = await tx.guinjiMapMember.create({
        data: {
          mapId: map.id,
          joinedUserId: null, // [설계 결정] 익명 참여 — 스키마가 이미 nullable로 지원.
          name,
          // [2026-11 성별 캐릭터 저장 오류 수정] 초대장에서 선택한 성별값을
          // 그대로 저장한다. 이전에는 이 값이 calculateSaju() 호출에만
          // 쓰이고 DB에는 저장되지 않아, /guinji/maps/me가 gender를 항상
          // null로 반환 → Flutter GuinjiCharacter.of()가 해시 기반 50/50
          // 랜덤 성별로 폴백하는 버그의 근본 원인이었다.
          gender,
          solarLunar: isLunar ? "lunar" : "solar",
          birthDate,
          birthTime: timeUnknown ? null : birthTime ?? null,
          birthTimeMissing: timeUnknown,
          sajuParsed: JSON.stringify(guestSaju),
        },
      });

      const relationship = await tx.guinjiRelationship.create({
        data: {
          mapId: map.id,
          ownerId: map.ownerId,
          memberId: member.id,
          relationType: judged.relationType,
          chemistryScore: judged.chemistryScore,
          ohaengEvidence: JSON.stringify(judged.ohaengEvidence),
        },
      });

      // [설계 결정 1] 익명 참여는 포인트 미지급 — guinji_join PointPolicy는
      // 로그인 기반 /guinji/maps/{mapId}/members 에서만 지급된다.

      // [Plan B — 1회용 토큰 잠금] 참여가 "새로" 완료됐으므로 이 티켓을
      // 즉시 잠근다(이후 같은 토큰 재진입은 /route.ts GET이 410 CLOSED).
      await tx.guinjiInvite.update({
        where: { id: invite.id },
        data: { status: "used", usedAt: new Date(), usedMemberId: member.id },
      });

      // [복주머니 리퍼럴 보상 — Plan B 부속 기능] "초대 링크를 통한
      // 설치+가입"에만 지급되는 1000 복주머니 보상 티켓을 발급한다. 실제
      // 지급은 여기서 하지 않는다 — 신규 가입(회원가입/소셜 최초 가입)
      // 트랜잭션에서 이 claimToken을 함께 보내야만 earnLuckPouch()가
      // 호출된다(auth/signup, auth/social-login 참고). 토큰 충돌(사실상
      // 발생하지 않지만 unique 제약 방어적 재시도)은 트랜잭션 안에서는
      // 재시도 루프 대신 단순 재생성 1회로 충분하다(16바이트 CSPRNG).
      let claimToken: string | null = null;
      try {
        const claim = await tx.inviteRewardClaim.create({
          data: {
            claimToken: generateClaimToken(),
            sourceType: "guinji",
            sourceId: invite.id,
            inviterUserId: map.ownerId,
            rewardAmount: CLAIM_REWARD_AMOUNT,
            expiresAt: new Date(Date.now() + CLAIM_EXPIRY_HOURS * 60 * 60 * 1000),
          },
          select: { claimToken: true },
        });
        claimToken = claim.claimToken;
      } catch (e) {
        // [설계 결정 — 보상 발급 실패가 참여 자체를 막으면 안 됨] claimToken
        // unique 충돌 등 예외적인 경우에도 사용자의 참여/결과 생성은
        // 그대로 성공해야 한다(보상은 "덤"이지 참여의 전제조건이 아님).
        console.error("[POST /api/public/guinji/g/[token]/join] InviteRewardClaim 발급 실패(참여는 계속 진행):", e);
      }

      return { member, relationship, created: true, claimToken };
    });

    // 최신 관계 지도 집계(비식별) — 프론트가 이 응답만으로 즉시 그래프를
    // 다시 그릴 수 있게 한다(추가 GET 호출 없이 1회 요청으로 완결).
    // [2026-11 멤버 삭제 기능] 소유자가 잘못 입력된 멤버를 삭제(소프트
    // 삭제, GuinjiMapMember.status="removed")하면 그 관계는 더 이상
    // 집계·그래프에 나타나면 안 된다. relationType만 보고 카운트하던
    // 기존 로직은 memberId↔member.status 조인이 없어 삭제해도 숫자가
    // 줄지 않는 버그가 있었으므로, member.status="active" 조건을 조인해
    // 필터링한다.
    const allRelationships = await prisma.guinjiRelationship.findMany({
      where: { mapId: map.id, member: { status: "active" } },
      select: { relationType: true },
    });
    const rawCounts: Record<string, number> = {};
    for (const t of GUINJI_V2_RELATION_TYPE_ORDER) rawCounts[t] = 0;
    for (const r of allRelationships) {
      if (rawCounts[r.relationType] != null) rawCounts[r.relationType] += 1;
    }

    return NextResponse.json(
      {
        success: true,
        data: {
          ownerName: map.owner.nickname,
          // [귀인지도 초대장 리디자인 — 초대한사람 캐릭터 부여] 결과 화면에서
          // 호스트(초대한 사람) 성별에 맞는 캐릭터(도령/선녀)를 보여주기 위해
          // 추가. User.gender는 선택 입력 필드라 비어있을 수 있어(null),
          // 클라이언트는 null일 때 중립/기본 캐릭터로 폴백해야 한다.
          // [2026-12 성별 불일치 버그 수정] "귀인지도에서 내 정보를 남자로
          // 바꿨는데 초대장은 여자로 간다" 버그의 원인 — "내 정보 수정"은
          // GuinjiMap.ownerGender만 갱신하고 계정 전역 User.gender는 건드리지
          // 않는다. map.owner.gender(계정 전역)만 읽으면 귀인지도에서의 수정이
          // 전혀 반영되지 않으므로, 귀인지도 전용 필드를 우선 사용한다.
          ownerGender: map.ownerGender ?? map.owner.gender ?? null,
          relationType: outcome.relationship.relationType,
          chemistryScore: outcome.relationship.chemistryScore,
          timeUnknown: guestSajuResult.timeUnknown,
          dayMasterKr: guestSajuResult.dayMaster.kr,
          dayMasterElement: guestSajuResult.dayMaster.element,
          joined: true, // [명시] 이 응답은 실제로 지도에 반영되었음을 뜻한다.
          // [2026-11 추가 — "같은 귀인 4명이 다 똑같다" 버그 수정] 사람마다
          // 다르게 계산되는 오행/합충/방향성 근거 데이터를 응답에 포함한다.
          // 지금까지 이 값은 DB(guinjiRelationship.ohaengEvidence)에만
          // 저장되고 클라이언트로는 절대 전달되지 않아, 결과 화면이
          // 관계유형별 고정 문구 1개만 보여주는 원인이었다. 이제
          // `relation-narrative.ts`가 이 값을 받아 사람마다 다른 서술을
          // 조합해 만든다(어뷰징 없이 — 완전 무작위가 아니라 실제 계산값
          // 기반). idempotent 재사용 경로(기존 멤버 재제출)에서도
          // relationType/chemistryScore와 마찬가지로 outcome.relationship
          // (DB 저장값) 기준으로 통일해, 매번 재계산한 judged 대신 실제
          // 저장된 값과 항상 일치하도록 한다.
          ohaengEvidence: JSON.parse(outcome.relationship.ohaengEvidence) as typeof judged.ohaengEvidence,
          mapSummary: { total: allRelationships.length, counts: rawCounts },
          // [Plan B — 복주머니 리퍼럴 보상] 프론트는 이 값을 "내 지도
          // 만들기" 버튼 URL에 ?ic={claimToken}으로 심는다. null이면
          // 레거시 재사용 경로(기존 멤버 idempotent 반환)이거나 발급
          // 실패 — 이 경우 버튼은 보상 없이 일반 설치 유도만 한다.
          claimToken: outcome.created ? outcome.claimToken : null,
        },
      },
      { status: outcome.created ? 201 : 200, headers: CORS_HEADERS }
    );
  } catch (e) {
    if (e instanceof Error && e.message === "ALREADY_USED_RACE") {
      return NextResponse.json(
        { success: false, error: "이미 사용된 링크예요.", code: "CLOSED" },
        { status: 410, headers: CORS_HEADERS }
      );
    }
    console.error("[POST /api/public/guinji/g/[token]/join] 실패:", e);
    return NextResponse.json(
      { success: false, error: "참여 처리 중 오류가 발생했습니다." },
      { status: 500, headers: CORS_HEADERS }
    );
  }
}

export async function OPTIONS() {
  return new NextResponse(null, { status: 200, headers: CORS_HEADERS_WITH_METHODS });
}
