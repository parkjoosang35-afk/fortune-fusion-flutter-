// 귀인지도 멤버 추가(+즉시 관계 판정) API — Flutter GuinjiRepository.join() 대응.
// [귀인지도_최종_개발계획서_v2.0.md §6-3] `POST /guinji/maps/{mapId}/members`.
//
// [흐름] S9(지인 참여) 딥링크 진입 화면에서, 이미 초대 토큰으로 mapId를
// 알고 있는 지인(guest, 로그인 필요)이 자신의 생년월일 정보를 제출하면:
//   1) map_member 레코드 생성(joinedUserId=guest 본인)
//   2) RelationJudger로 owner↔guest 관계 즉시 계산 → relationship 캐시 저장
//   3) PointPolicy 'guinji_join'(+20P, 참여 1명당) 소유자에게 지급
//      (S8 확정 문구 "1명 참여 = 복주머니 20P")
// 전부 하나의 $transaction 안에서 처리한다(luckybag/open route.ts 패턴).
//
// [요청] { name, solarLunar('solar'|'lunar'), birthDate('YYYY-MM-DD'),
//   birthTime?('HH:mm'), saju: GuinjiSajuInput, inviteToken?: string }
// saju는 guest 본인의 사주 계산 결과(B안 — 클라이언트 산출값 그대로 신뢰).
//
// [Plan B — 1회용 초대 토큰, 2026-12]
// 앱 경로(GuestJoinScreen)는 먼저 `GET /guinji/g/{token}`으로 mapId를
// 얻고, 그 다음 이 라우트로 실제 참여를 완료한다 — 두 호출 사이에 토큰이
// 끊겨 있던 기존 계약을 깨지 않기 위해, 여기서는 그 `token` 값을
// `inviteToken`이라는 **선택(optional)** 필드로 새로 받는다(기존 클라이언트/
// 레거시 호출은 이 필드 없이도 계속 동작 — additive-only).
//   - inviteToken이 있고, 그 토큰이 이 mapId에 속하며 아직 active(미사용/
//     미만료/미중단)라면: 참여 완료와 동시에 그 티켓을 'used'로 잠근다
//     (이후 같은 토큰 재진입은 g/[token]/route.ts GET이 410 CLOSED).
//   - inviteToken이 없거나 유효하지 않으면(이미 사용/만료/다른 지도 소속):
//     잠금 로직을 조용히 건너뛸 뿐, 참여 자체는 막지 않는다.
//
// [복주머니 리퍼럴 보상 — 의도적으로 이 라우트에서는 발급하지 않음]
// 이 엔드포인트는 `requireUser()`로 로그인을 강제하므로, 호출 시점에
// 이미 "가입이 완료된 회원"이다 — 즉 "링크를 통한 설치+가입" 이벤트
// 자체가 이 호출 *이전*(회원가입 API)에서 이미 끝나 있다. InviteRewardClaim
// 발급/소비는 전부 "신규 가입 트랜잭션"(auth/signup, auth/social-login)
// 쪽에서만 일어나며, 이 라우트는 그 흐름과 무관하게 티켓을 잠그기만
// 한다(중복 보상 발급 방지 — 신규가입 시점에 이미 클레임이 처리됐거나
// 애초에 웹 익명 경로로 들어오지 않았다면 claimToken 자체가 없다).
//
// [에러 매핑] MAP_NOT_FOUND(404) / OWNER_SELF_JOIN(400, 본인 지도에는 참여
// 불가) / DUPLICATE_JOIN(409, S9 "중복 참여 → E3") / INVALID_SAJU(400).
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import {
  CORS_HEADERS,
  CORS_HEADERS_WITH_AUTH,
  parseGuinjiMapDbId,
  requireUser,
  toGuinjiMemberPublicId,
  unauthorizedResponse,
} from "../../../_shared";
import { GuinjiSajuInput, isValidGuinjiSajuInput } from "@/lib/guinji-relation-judger";
import { judgeGuinjiRelationV2 } from "@/lib/guinji-v2/judge";

export const dynamic = "force-dynamic";

interface RequestBody {
  name?: string;
  solarLunar?: string;
  birthDate?: string;
  birthTime?: string | null;
  saju?: unknown;
  inviteToken?: string;
}

export async function POST(
  request: NextRequest,
  { params }: { params: Promise<{ mapId: string }> }
) {
  const auth = await requireUser(request);
  if (!auth) return unauthorizedResponse();

  const { mapId: mapIdParam } = await params;
  const mapDbId = parseGuinjiMapDbId(mapIdParam);
  if (mapDbId === null) {
    return NextResponse.json(
      { success: false, error: "mapId가 올바르지 않습니다." },
      { status: 400, headers: CORS_HEADERS }
    );
  }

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
  const solarLunar = body.solarLunar === "lunar" ? "lunar" : "solar";
  const birthDate = body.birthDate?.trim();
  const birthTime = body.birthTime?.trim() || null;

  if (!name || !birthDate || !/^\d{4}-\d{2}-\d{2}$/.test(birthDate)) {
    return NextResponse.json(
      { success: false, error: "name/birthDate가 올바르지 않습니다." },
      { status: 400, headers: CORS_HEADERS }
    );
  }
  if (!isValidGuinjiSajuInput(body.saju)) {
    return NextResponse.json(
      { success: false, error: "saju(사주 계산 결과)가 올바르지 않습니다." },
      { status: 400, headers: CORS_HEADERS }
    );
  }
  const guestSaju: GuinjiSajuInput = body.saju;
  const inviteToken = body.inviteToken?.trim() || null;

  try {
    const outcome = await prisma.$transaction(async (tx) => {
      const map = await tx.guinjiMap.findUnique({ where: { id: mapDbId } });
      if (!map || map.deletedAt != null || map.status !== "active") {
        throw new Error("MAP_NOT_FOUND");
      }
      if (map.ownerId === auth.userId) {
        throw new Error("OWNER_SELF_JOIN");
      }
      if (!map.ownerSajuParsed) {
        // 이론상 발생 불가(POST /guinji/maps 생성 시 항상 저장) — 방어적 처리.
        throw new Error("OWNER_SAJU_MISSING");
      }

      // 중복 참여 방지(S9 에러 연동 "중복 참여 → E3") — 동일 지도에 동일
      // 회원이 이미 활성 멤버로 존재하면 재참여를 막는다.
      const existingMember = await tx.guinjiMapMember.findFirst({
        where: { mapId: map.id, joinedUserId: auth.userId, status: "active" },
      });
      if (existingMember) {
        throw new Error("DUPLICATE_JOIN");
      }

      // [Plan B — 1회용 초대 토큰] inviteToken이 있으면 이 지도(mapId) 소속이고
      // 아직 active인지 확인한다 — 조건에 맞지 않으면(다른 지도 소속/이미
      // 사용됨/만료) 보상만 조용히 건너뛰고 참여 자체는 그대로 진행한다(보상은
      // 참여의 전제조건이 아님).
      let usableInvite: { id: number } | null = null;
      if (inviteToken) {
        const found = await tx.guinjiInvite.findUnique({
          where: { token: inviteToken },
          select: { id: true, mapId: true, status: true, expiresAt: true },
        });
        if (
          found &&
          found.mapId === map.id &&
          found.status === "active" &&
          (found.expiresAt == null || found.expiresAt > new Date())
        ) {
          usableInvite = { id: found.id };
        }
      }

      const ownerSaju = JSON.parse(map.ownerSajuParsed) as GuinjiSajuInput;
      // [V2 전환 — 4단계] 기존 12종 judgeGuinjiRelation() 대신 V2 6종
      // 엔진(computeRelation)을 어댑터(guinjiSajuInputToV2)로 감싼
      // judgeGuinjiRelationV2()를 사용한다. 반환 모양({relationType,
      // chemistryScore, ohaengEvidence})은 기존과 동일해 아래 저장 코드는
      // 변경 없이 그대로 쓸 수 있다.
      const judged = await judgeGuinjiRelationV2(ownerSaju, guestSaju, {
        other: name,
      });

      const member = await tx.guinjiMapMember.create({
        data: {
          mapId: map.id,
          joinedUserId: auth.userId,
          name,
          solarLunar,
          birthDate,
          birthTime,
          birthTimeMissing: birthTime == null,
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

      // [PointPolicy guinji_join] 참여 1명당 지도 소유자에게 포인트 지급.
      // 멱등키: sourceType='guinji_join' + sourceId=member.id(신규 생성된
      // 멤버 id는 재사용될 수 없으므로 자연히 1회만 지급됨).
      const policy = await tx.pointPolicy.findUnique({ where: { sourceType: "guinji_join" } });
      const rewardPoint = policy?.isActive ? policy.amount : 0;
      let ownerBalanceAfter: number | null = null;
      if (rewardPoint > 0) {
        let ownerWallet = await tx.wallet.findFirst({
          where: { userId: map.ownerId, currencyType: "POINT", deletedAt: null },
        });
        if (!ownerWallet) {
          ownerWallet = await tx.wallet.create({
            data: { userId: map.ownerId, currencyType: "POINT", balance: 0 },
          });
        }
        ownerBalanceAfter = ownerWallet.balance + rewardPoint;
        await tx.wallet.update({
          where: { id: ownerWallet.id },
          data: { balance: ownerBalanceAfter, balanceSyncedAt: new Date() },
        });
        await tx.pointHistory.create({
          data: {
            walletId: ownerWallet.id,
            userId: map.ownerId,
            amount: rewardPoint,
            type: "earn",
            sourceType: "guinji_join",
            sourceId: member.id,
            balanceAfter: ownerBalanceAfter,
            memo: `귀인지도 참여 (${name})`,
          },
        });
      }

      // [Plan B — 1회용 토큰 잠금] 유효한 티켓이었다면 참여 완료와 동시에
      // 잠가 이후 같은 링크로 재진입하면 g/[token]/route.ts(GET)가 410
      // CLOSED를 반환하게 한다(복주머니 보상 발급/소비는 이 라우트의
      // 책임이 아니다 — 상단 클래스 주석 참고).
      if (usableInvite) {
        await tx.guinjiInvite.update({
          where: { id: usableInvite.id },
          data: { status: "used", usedAt: new Date(), usedMemberId: member.id },
        });
      }

      return { member, relationship, rewardPoint, ownerBalanceAfter };
    });

    return NextResponse.json(
      {
        success: true,
        data: {
          memberId: toGuinjiMemberPublicId(outcome.member.id),
          relationship: {
            relationType: outcome.relationship.relationType,
            chemistryScore: outcome.relationship.chemistryScore,
            ohaengEvidence: JSON.parse(outcome.relationship.ohaengEvidence),
          },
        },
      },
      { status: 201, headers: CORS_HEADERS }
    );
  } catch (e) {
    const message = e instanceof Error ? e.message : "UNKNOWN";
    const errorMap: Record<string, { status: number; error: string }> = {
      MAP_NOT_FOUND: { status: 404, error: "지도를 찾을 수 없어요." },
      OWNER_SELF_JOIN: { status: 400, error: "내 지도에는 참여할 수 없어요." },
      OWNER_SAJU_MISSING: { status: 500, error: "지도 소유자 사주 정보가 없어요." },
      DUPLICATE_JOIN: { status: 409, error: "이미 참여한 지도예요." },
    };
    const mapped = errorMap[message];
    if (mapped) {
      return NextResponse.json(
        { success: false, error: mapped.error },
        { status: mapped.status, headers: CORS_HEADERS }
      );
    }
    console.error("[POST /api/public/guinji/maps/[mapId]/members] 실패:", e);
    return NextResponse.json(
      { success: false, error: "참여 처리 중 오류가 발생했습니다." },
      { status: 500, headers: CORS_HEADERS }
    );
  }
}

export async function OPTIONS() {
  return new NextResponse(null, { status: 200, headers: CORS_HEADERS_WITH_AUTH });
}
