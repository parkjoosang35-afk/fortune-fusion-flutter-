// 궁합지도(Gunghap Map) 게스트 참여 API — 초대받은 사람이 본인 사주정보를
// 직접 입력하면, 서버가 사주를 계산하고 3개 엔진(FACT/등급/서술)을 연결해
// 실제 궁합 결과를 생성·저장한다.
// [신통방통 궁합지도 개발 지시서 §1-2, §2 "게스트 입력", 개발 승인(API 단계)]
//
// [절대 원칙 — 초대자는 상대방 생년월일을 모른다] 이 라우트는 로그인을
// 요구하지 않는다(귀인지도 `guinji/g/[token]/join/route.ts`의 익명 웹
// 참여 흐름과 동일 설계). 초대자(owner)는 이 요청에 전혀 관여하지 않고,
// 오직 초대받은 사람이 링크를 열어 자신의 정보를 입력한다.
//
// [서버 계산 원칙] "사주 계산은 서버에서 처리합니다" — 게스트는 이름/
// 생년월일/성별/시간만 보내고, 서버가 `calculateSaju()`(귀인지도와 완전히
// 동일한 만세력 엔진)로 사주를 계산한다. 초대자의 사주(`ownerSajuParsed`)는
// 초대 생성 시 이미 클라이언트가 계산해 저장해 둔 값을 그대로 쓴다(서버가
// 재계산하지 않음 — "B안" 비대칭 신뢰 모델, 초대 생성 단계와 동일 설계).
//
// [중복 제출 방지 — 1초대 1결과] `GunghapPairResult.@@unique([inviteId])`
// 로 스키마 수준에서 "초대 1건당 응답 1건"을 강제한다. 이미 결과가 있는
// 초대에 다시 요청이 오면(동일인 재제출이든 동시 요청 경쟁이든) 새로
// 계산/저장하지 않고 **기존 저장된 결과를 그대로 반환**한다(created:false).
// 동시 요청 경쟁 상황은 트랜잭션 내 create → P2002 캐치 → 기존 레코드
// 재조회로 안전하게 처리한다(아래 핵심 로직 참고).
//
// [3개 엔진 연결] computeGunghapFact() → gradeAllCategories() →
// narrateAllCategories() 순서로 연결한다(지시서 §1-3 "궁합 결과").
//
// [2026-12 "게스트도 상세 보고서를 무료로 본다" 설계 변경 — 절대 원칙 수정]
// 기존에는 이 응답(join 직후)이 분야별 등급(grade)만 노출하고 4요소 서술은
// 포함하지 않았다("무료/유료 분리", 소유자만 100P로 상세 해금). 사용자
// 명시 요청에 따라 이 원칙을 다음과 같이 바꾼다:
//   - 초대를 "받은" 게스트: 사주 입력 즉시, 상세 보고서(7단계 서술)를
//     **결제 없이 전부** 볼 수 있다(웹에서 완결 원칙 강화 — 공짜 선물).
//   - 초대를 "보낸" 소유자: 기존 그대로 앱에서 100 복주머니로 잠금해제해야
//     상세를 본다(이 파일은 건드리지 않음, unlock/route.ts 그대로 유지).
// 상세 생성은 `gunghap-detail-generation.ts`(unlock과 공유하는 공용 모듈)를
// 그대로 호출한다 — "게스트가 본 것"과 "소유자가 나중에 100P로 보는 것"이
// 완전히 동일한 콘텐츠가 되도록(캐시 1회 생성 재사용, 중복 LLM 비용 없음).
//
// [개인정보 최소 저장] joinedUserId는 항상 null로 저장한다(귀인지도 익명
// 참여와 동일 — 로그인 세션을 조회/연결하지 않는다). 게스트 상세 열람은
// "이 초대 토큰으로 막 결과를 만든 바로 그 사람"에게만 응답 본문으로 1회
// 내려주는 것이며, 별도 인증/식별 정보를 추가로 보관하지 않는다.
import { NextRequest, NextResponse } from "next/server";
import { randomBytes } from "crypto";
import { prisma } from "@/lib/db";
import { GuinjiSajuInput } from "@/lib/guinji-relation-judger";
import { guinjiSajuInputToV2 } from "@/lib/guinji-v2/adapter";
import { calculateSajuViaPython, type SajuViaPythonResult } from "@/lib/saju-manseryeok-engine";
import type { GunghapFactResult } from "@/lib/gunghap/gunghap-relation-fact";
import {
  computeGunghapResult,
  toFreeCategoryView,
  type StoredCategoryResult,
} from "@/lib/gunghap/gunghap-compute-helper";
import {
  resolveGunghapDetail,
  serializeGunghapDetailList,
} from "@/lib/gunghap/gunghap-detail-generation";
import {
  CORS_HEADERS,
  CORS_HEADERS_WITH_AUTH,
  getGunghapUnlockAmount,
  toGunghapResultPublicId,
} from "../../../_shared";

export const dynamic = "force-dynamic";

// [1000 복주머니 리퍼럴 보상 — 2026-12, guinji/g/[token]/join/route.ts와
// 동일 설계] 초대를 통해 "처음으로" 결과가 생성되는 순간(= created===true,
// 게스트가 이 링크로 최초 응답을 완료한 순간)에만 InviteRewardClaim을
// 발급한다. 이미 결과가 있던 초대(멱등 재조회/동시요청 경쟁)에서는 새로
// 만들지 않고, 그때 발급됐던(혹은 발급 실패로 없을 수도 있는) 기존 클레임을
// 조회해 그대로 내려준다 — 그래야 같은 링크를 다시 열어도 동일한
// claimToken을 받아 설치 유도 문구/버튼이 일관되게 동작한다.
const CLAIM_EXPIRY_HOURS = 48;
const CLAIM_REWARD_AMOUNT = 1000;

function generateClaimToken(): string {
  return randomBytes(16).toString("base64url");
}

// 이미 종료된(결과가 존재하는) 초대에 대해 과거 발급된 클레임을 조회한다.
// 클레임 자체가 없었을 수도 있고(발급 당시 실패), 있어도 이미 소비/만료
// 됐을 수 있다 — 그 경우 null을 반환해 "보상 없음"으로 안내한다.
async function findReusableClaimToken(inviteId: number): Promise<string | null> {
  const claim = await prisma.inviteRewardClaim.findFirst({
    where: { sourceType: "gunghap", sourceId: inviteId },
  });
  if (!claim) return null;
  if (claim.status !== "ISSUED") return null;
  if (claim.expiresAt.getTime() < Date.now()) return null;
  return claim.claimToken;
}

interface RequestBody {
  name?: string;
  birthDate?: string; // 'YYYY-MM-DD'
  calendarType?: string; // 'solar' | 'lunar', 기본 solar
  isLeapMonth?: boolean; // 음력 + 윤달일 때만 true (양력이면 무시)
  birthTime?: string | null; // 'HH:mm', null/미입력이면 시간모름
  gender?: string; // 'male' | 'female'
  agreePolicy?: boolean;
  agreeAge14?: boolean;
}

export async function POST(
  request: NextRequest,
  { params }: { params: Promise<{ token: string }> },
) {
  const { token } = await params;

  let body: RequestBody;
  try {
    body = await request.json();
  } catch {
    return NextResponse.json(
      { success: false, error: "요청 본문이 올바르지 않습니다." },
      { status: 400, headers: CORS_HEADERS },
    );
  }

  const name = body.name?.trim();
  if (!name || name.length > 20) {
    return NextResponse.json(
      { success: false, error: "이름을 입력해 주세요(1~20자)." },
      { status: 400, headers: CORS_HEADERS },
    );
  }
  if (body.agreePolicy !== true || body.agreeAge14 !== true) {
    return NextResponse.json(
      { success: false, error: "개인정보처리방침 동의와 14세 이상 확인이 필요해요." },
      { status: 400, headers: CORS_HEADERS },
    );
  }

  const birthDate = body.birthDate?.trim();
  if (!birthDate || !/^\d{4}-\d{2}-\d{2}$/.test(birthDate)) {
    return NextResponse.json(
      { success: false, error: "생년월일을 YYYY-MM-DD 형식으로 입력해 주세요." },
      { status: 400, headers: CORS_HEADERS },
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
        { status: 400, headers: CORS_HEADERS },
      );
    }
  } else if (m < 1 || m > 12 || d < 1 || d > 30) {
    return NextResponse.json(
      { success: false, error: "생년월일을 다시 확인해 주세요." },
      { status: 400, headers: CORS_HEADERS },
    );
  }
  // [윤달 — 양력이면 무시] 지시서 §2 "양력·음력·윤달·출생시간 모름을
  // 지원합니다". isLunar=false일 때 isLeapMonth를 무시하는 것은
  // calculateSaju() 자체의 절대 규칙(saju-manseryeok-engine.ts 주석 참고)과
  // 동일하게 이 라우트에서도 명시적으로 보장한다.
  const isLeapMonth = isLunar && body.isLeapMonth === true;

  // [2026-11 귀인지도 버그 재발 방지 — 성별 암묵 기본값 금지] 값이 없거나
  // 'male'/'female'이 아니면 명시적으로 400 거부한다.
  if (body.gender !== "male" && body.gender !== "female") {
    return NextResponse.json(
      { success: false, error: "성별을 선택해 주세요." },
      { status: 400, headers: CORS_HEADERS },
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
    const invite = await prisma.gunghapInvite.findUnique({
      where: { token },
      include: {
        owner: { select: { nickname: true } },
        result: true,
      },
    });

    if (!invite || invite.deletedAt != null || invite.status !== "active") {
      return NextResponse.json(
        { success: false, error: "초대 링크를 찾을 수 없어요.", code: "NOT_FOUND" },
        { status: 404, headers: CORS_HEADERS },
      );
    }

    // [중복 제출 방지 — 1초대 1결과] 이미 결과가 있으면 재계산하지 않고
    // 기존 저장값을 그대로 반환한다(idempotent). 동일인 재제출이든, 다른
    // 사람이 같은 링크에 또 입력을 시도하는 경우든 동일하게 처리한다 —
    // 스키마 설계(1:1) 자체가 "초대 1건당 응답 1건"이기 때문이다.
    if (invite.result != null) {
      const reusedClaimToken = await findReusableClaimToken(invite.id);
      return await buildJoinResponse(invite.result, invite.ownerId, invite.owner.nickname, invite.ownerName, false, invite.majorId, invite.subName, undefined, reusedClaimToken);
    }
    if (invite.revokedAt != null) {
      return NextResponse.json(
        { success: false, error: "초대한 사람이 이 링크를 중단했어요.", code: "REVOKED" },
        { status: 403, headers: CORS_HEADERS },
      );
    }
    // [2026-11 궁합 주제 반영 지시서 — Section 3] 7일 만료 체크. completed
    // 분기(위 invite.result != null)보다 뒤에 있으므로 이미 응답 완료된
    // 초대는 이 체크에 영향받지 않는다(확정 기준 "완료된 궁합 결과는 보존").
    if (invite.expiresAt != null && invite.expiresAt.getTime() < Date.now()) {
      return NextResponse.json(
        { success: false, error: "초대 링크가 만료되었어요(발급 후 7일이 지났어요).", code: "EXPIRED" },
        { status: 410, headers: CORS_HEADERS },
      );
    }
    if (!invite.ownerSajuParsed) {
      return NextResponse.json(
        { success: false, error: "초대자 사주 정보가 없어요." },
        { status: 500, headers: CORS_HEADERS },
      );
    }

    // [서버 사주 계산] 게스트의 사주는 반드시 서버가 계산한다(클라이언트
    // 신뢰 없음 — 초대 생성(owner) 경로와 반대되는 신뢰 모델). [엔진 통일
    // 2단계] 기존 TS 자체계산(calculateSaju) 대신 Python "신통방통 사주
    // 엔진"(calculateSajuViaPython)을 쓴다. 익명 참여라 userId는 넘기지 않는다.
    let guestSajuResult: SajuViaPythonResult;
    try {
      guestSajuResult = await calculateSajuViaPython({
        year: y, month: m, day: d,
        hour, minute,
        gender,
        isLunar,
        timeUnknown,
        isLeapMonth,
      });
    } catch {
      return NextResponse.json(
        { success: false, error: "생년월일을 다시 확인해 주세요(달력상 존재하지 않는 날짜일 수 있어요)." },
        { status: 400, headers: CORS_HEADERS },
      );
    }

    const guestSaju: GuinjiSajuInput = guestSajuResult.guinjiSajuInput;
    const ownerSaju = JSON.parse(invite.ownerSajuParsed) as GuinjiSajuInput;

    const ownerPersonInput = guinjiSajuInputToV2(ownerSaju, invite.ownerName ?? invite.owner.nickname);
    const guestPersonInput = guinjiSajuInputToV2(guestSaju, name);

    // [3개 엔진 연결 — Phase 3에서 gunghap-compute-helper.ts로 추출,
    // 로직 자체는 완전히 동일] FACT → 등급 → 서술 순서로 연결해 8개
    // 분야의 실제 결과를 생성한다. 어느 단계도 임의 수치를 넣지 않는다
    // (모든 값은 fact에서 결정론적으로 파생).
    const { fact, stored, engineVersion, ruleVersion } = await computeGunghapResult(
      ownerPersonInput,
      guestPersonInput,
    );

    const outcome = await prisma.$transaction(async (tx) => {
      try {
        const created = await tx.gunghapPairResult.create({
          data: {
            inviteId: invite.id,
            joinedUserId: null, // [개인정보 최소 저장] 익명 — 로그인 세션 연결 안 함.
            guestName: name,
            guestGender: gender,
            guestSolarLunar: isLunar ? "lunar" : "solar",
            guestBirthDate: birthDate,
            guestBirthTime: timeUnknown ? null : (birthTime ?? null),
            guestBirthTimeMissing: timeUnknown,
            guestIsLeapMonth: isLeapMonth,
            guestSajuParsed: JSON.stringify(guestSaju),
            factTrace: JSON.stringify(fact),
            categoryResults: JSON.stringify(stored),
            engineVersion,
            ruleVersion,
            // [2026-11 궁합 주제 반영 지시서 — Section 1/2] 초대 생성 시
            // 저장된 주제를 결과에도 복사한다(게스트는 join 시점에 주제를
            // 다시 선택하지 않음 — 초대자가 고른 주제를 그대로 따른다).
            majorId: invite.majorId ?? null,
            subName: invite.subName ?? null,
            // [Stage 4] 초대 생성 시점에 이미 얼려 둔 소유자 현실정보
            // 스냅샷을 결과로 그대로 복사한다(join 시점에 다시 조회하지
            // 않음 — gunghap-reality-fields.ts 어뷰징 차단 원칙 참고).
            ownerRealitySnapshotJson: invite.ownerRealitySnapshotJson ?? null,
          },
        });

        // [1000 복주머니 리퍼럴 보상 — 최초 완료 시 1회 발급] 실패해도(드문
        // 경합/DB 오류) 궁합 결과 생성 자체를 막지 않도록 try/catch로 감싼다
        // — 보상 발급은 부가 기능이지 참여의 전제조건이 아니다.
        let claimToken: string | null = null;
        try {
          const claim = await tx.inviteRewardClaim.create({
            data: {
              claimToken: generateClaimToken(),
              sourceType: "gunghap",
              sourceId: invite.id,
              inviterUserId: invite.ownerId,
              rewardAmount: CLAIM_REWARD_AMOUNT,
              expiresAt: new Date(Date.now() + CLAIM_EXPIRY_HOURS * 60 * 60 * 1000),
            },
          });
          claimToken = claim.claimToken;
        } catch (claimErr) {
          console.error("[gunghap/join] InviteRewardClaim 발급 실패(참여는 정상 진행):", claimErr);
        }

        return { result: created, created: true, claimToken };
      } catch (e) {
        const code = (e as { code?: string }).code;
        if (code !== "P2002") throw e;
        // [동시 요청 경쟁 처리] 거의 동시에 두 요청이 들어와 하나가 먼저
        // 커밋되면, 나중 요청은 unique 제약(P2002)으로 걸린다 — 이 경우
        // 새로 만들지 않고 먼저 저장된 결과를 그대로 반환한다(중복 생성
        // 0건 보장). 보상도 이미 먼저 커밋된 요청 쪽에서 발급됐을 것이므로
        // 여기서는 새로 만들지 않고 기존 클레임을 조회한다.
        const existing = await tx.gunghapPairResult.findUnique({ where: { inviteId: invite.id } });
        if (!existing) throw e;
        const existingClaim = await tx.inviteRewardClaim.findFirst({
          where: { sourceType: "gunghap", sourceId: invite.id },
        });
        const claimToken =
          existingClaim && existingClaim.status === "ISSUED" && existingClaim.expiresAt.getTime() > Date.now()
            ? existingClaim.claimToken
            : null;
        return { result: existing, created: false, claimToken };
      }
    });

    return await buildJoinResponse(outcome.result, invite.ownerId, invite.owner.nickname, invite.ownerName, outcome.created, invite.majorId, invite.subName, guestSajuResult, outcome.claimToken);
  } catch (e) {
    console.error("[POST /api/public/gunghap/g/[token]/join] 실패:", e);
    return NextResponse.json(
      { success: false, error: "참여 처리 중 오류가 발생했습니다." },
      { status: 500, headers: CORS_HEADERS },
    );
  }
}

type GunghapPairResultRow = NonNullable<
  Awaited<ReturnType<typeof prisma.gunghapPairResult.findUnique>>
>;

async function buildJoinResponse(
  result: GunghapPairResultRow,
  ownerId: number,
  ownerNickname: string,
  ownerName: string | null,
  created: boolean,
  majorId?: string | null,
  subName?: string | null,
  guestSajuResult?: SajuViaPythonResult,
  claimToken?: string | null,
) {
  const fact = JSON.parse(result.factTrace) as GunghapFactResult;
  const stored = JSON.parse(result.categoryResults) as StoredCategoryResult[];
  const memberDayMasterKr = guestSajuResult ? guestSajuResult.dayMaster.kr : fact.member.dayMaster;
  const memberDayMasterElement = guestSajuResult
    ? guestSajuResult.dayMaster.element
    : fact.member.dayMasterElement;

  // [2026-12 "게스트도 상세 보고서를 무료로 본다"] unlock/route.ts와 완전히
  // 동일한 공용 모듈을 호출해 상세(7단계 서술)를 생성/캐시 재사용한다.
  // 게스트는 결제를 전혀 모르므로 — 여기서는 금액/환불 개념이 없고, 그냥
  // "콘텐츠를 만들어서 보여준다"만 수행한다. 실패해도(LLM 장애 등) 무료
  // 등급 뷰까지는 이미 확보돼 있으므로, 상세 생성 실패는 이 응답 전체를
  // 막지 않고 상세 없이(categories 등급만) 내려준다 — 게스트 경험이 끊기지
  // 않도록 방어적으로 처리한다.
  let detailPayload: ReturnType<typeof serializeGunghapDetailList> | null = null;
  try {
    const detailOutcome = await resolveGunghapDetail(result, ownerId, ownerName ?? ownerNickname);
    detailPayload = serializeGunghapDetailList(detailOutcome.llmDetailList);
  } catch (e) {
    console.error("[gunghap/join] 게스트 상세 보고서 생성 실패(등급만 응답):", e);
  }

  return NextResponse.json(
    {
      success: true,
      data: {
        resultId: toGunghapResultPublicId(result.id),
        ownerName: ownerName ?? ownerNickname,
        guestName: result.guestName,
        relationType: fact.base.relationType,
        relationTypeLabel: fact.base.relationTypeLabel,
        relationTypeDesc: fact.base.relationTypeDesc,
        chemistryScore: fact.base.chemistryScore,
        grade: fact.base.grade,
        gradeCode: fact.base.gradeCode,
        timeUnknown: guestSajuResult ? guestSajuResult.timeUnknown : result.guestBirthTimeMissing,
        dayMasterKr: memberDayMasterKr,
        dayMasterElement: memberDayMasterElement,
        majorId: majorId ?? result.majorId ?? null,
        subName: subName ?? result.subName ?? null,
        categories: toFreeCategoryView(stored, majorId ?? result.majorId),
        // [게스트 전용 신규 필드 — 상세 보고서 무료 제공] majorId가 있는
        // 결과(주제 선택)만 7단계 상세가 채워진다. 레거시(majorId=null)
        // 결과는 템플릿 기반 8분야 서술이 그대로 내려간다(하위 호환).
        detail: detailPayload,
        unlockCost: await getGunghapUnlockAmount(),
        joined: true,
        // [1000 복주머니 리퍼럴 보상] 이 토큰으로 설치+회원가입을 완료하면
        // 리퍼럴 보상을 받을 수 있다 — 발급 실패/만료/이미 소비됐으면 null
        // (프런트는 null이면 보상 안내 UI를 숨긴다).
        claimToken: claimToken ?? null,
        // [궁합지도 핸드오프 v4 §4 — PersonPair/ElementBars 지원] 기존
        // top-level 필드(dayMasterKr/dayMasterElement 등)는 그대로 두고,
        // 두 사람 모두의 일간·오행 개수를 담은 하위호환 신규 필드만
        // 추가한다(기존 클라이언트는 이 필드를 몰라도 전혀 영향 없음).
        // fact.owner/fact.member는 이미 서버가 계산해 factTrace에 저장해
        // 둔 SajuSummary이므로 재계산 없이 그대로 노출한다.
        owner: {
          dayMasterKr: fact.owner.dayMaster,
          dayMasterElement: fact.owner.dayMasterElement,
          elementCounts: fact.owner.elementCounts,
        },
        member: {
          dayMasterKr: memberDayMasterKr,
          dayMasterElement: memberDayMasterElement,
          elementCounts: fact.member.elementCounts,
        },
      },
    },
    { status: created ? 201 : 200, headers: CORS_HEADERS },
  );
}

export async function OPTIONS() {
  return new NextResponse(null, { status: 200, headers: CORS_HEADERS_WITH_AUTH });
}
