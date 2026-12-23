// 내 귀인지도 조회 API — Flutter GuinjiRepository.fetchMyMap() 대응.
// [귀인지도_최종_개발계획서_v2.0.md §6-2] `GET /guinji/maps/me`.
//
// [응답] { map, members, relationships } — S4(빈 지도)/S5(지도 메인) 화면이
// 이 하나의 응답으로 분기한다(members.length === 0 → 빈 지도).
// [M4 확정안] birthTime은 이 응답에서 소유자 본인 조회이므로 그대로
// 노출한다(소유자에게만 공유 원칙 — 요청자가 곧 소유자이기 때문).
// 반대로 S9(지인 참여) 쪽 GET /guinji/g/{token}에서는 노출하지 않는다
// (별도 라우트, 이번 Phase 범위 밖).
//
// [§11 "매일 첫 /guinji 방문 → 출석 적립"] 지도가 있는 사용자가 오늘(KST) 처음
// 이 API를 호출하면 PointPolicy('guinji_daily_visit', 3P/1일1회)를 지급한다.
// fortune/daily route.ts의 "첫 열람 보너스" 패턴과 동일하게 checkPolicyEligibility
// (scope:'daily')로 중복 지급을 방지하고, earnLuckPouch()로 일일 총 상한 클리핑까지
// 함께 적용한다(§ 단일 소스 원칙 — 이 파일에서 직접 지급 로직을 재구현하지 않음).
// 지도가 없는 사용자(맵 미생성)는 방문 보상 대상이 아니다(온보딩 전이므로).
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import { earnLuckPouch, checkPolicyEligibility } from "@/lib/luck-pouch-engine";
import { CORS_HEADERS, CORS_HEADERS_WITH_AUTH, requireUser, toGuinjiMapPublicId, toGuinjiMemberPublicId, todayKstDateKey, unauthorizedResponse } from "../../_shared";

// [Design D — 2026-12 "광고 보고도 또 막히면..." 광고 시청 낭비 방지]
// unlocks/route.ts와 동일한 기본값(해당 PointPolicy가 아직 seed되지
// 않은 극초기 상태에서만 쓰이는 방어값) — 단일 소스로 상수를 두 파일에
// 중복 유지하는 대신 여기서도 동일 값을 선언한다(공용 lib로 뽑기엔
// 이 파일 하나와 unlocks/route.ts 둘뿐이라 과한 추상화 방지).
const GUINJI_UNLOCK_DAILY_LIMIT_DEFAULT = 5;

export const dynamic = "force-dynamic";

export async function GET(request: NextRequest) {
  const auth = await requireUser(request);
  if (!auth) return unauthorizedResponse();

  try {
    const map = await prisma.guinjiMap.findUnique({
      where: { ownerId: auth.userId },
      include: {
        members: {
          where: { status: "active" },
          orderBy: { createdAt: "asc" },
          // [해금 상태 영속화 — 2026-09 버그수정] 앱을 재시작하거나 화면을
          // 나갔다 다시 들어오면 "한번 열어본 스페셜 해설"이 다시 잠긴
          // 것처럼 보인다는 리포트("한번 열어본거 계속 열려야됨")를 해결
          // 하기 위해, 멤버별 해금 기록 존재 여부를 함께 내려준다. 클라이언트
          // 로컬 state(_specialUnlocked=false 초기화)만으로는 서버에 이미
          // 저장된 해금 사실을 알 수 없었던 것이 근본 원인이었다.
          include: { unlockRecords: { select: { id: true }, take: 1 } },
        },
        relationships: true,
      },
    });

    if (!map || map.deletedAt != null || map.status !== "active") {
      return NextResponse.json(
        { success: true, data: null },
        { headers: CORS_HEADERS }
      );
    }

    // [§11 매일 첫 방문 보상] 조회 자체는 GET(부수효과 없어야 정상)이지만, 기존
    // fortune/daily 패턴과 동일하게 "오늘 첫 조회"를 방문으로 간주해 트랜잭션으로
    // 지급한다(멱등: PointHistory에 오늘자 guinji_daily_visit 기록이 있으면 스킵).
    await prisma.$transaction(async (tx) => {
      const eligibility = await checkPolicyEligibility(tx, auth.userId, "guinji_daily_visit", {
        scope: "daily",
      });
      if (!eligibility.eligible) return;
      const policy = await tx.pointPolicy.findUnique({ where: { sourceType: "guinji_daily_visit" } });
      const amount = policy?.isActive === false ? 0 : policy?.amount ?? 3;
      if (amount <= 0) return;
      await earnLuckPouch(tx, {
        userId: auth.userId,
        amount,
        sourceType: "guinji_daily_visit",
        memo: "귀인지도 오늘 첫 방문",
      });
    });

    // [친구 초대 "N명 모으면 축하 이벤트" 실제 기능화 — 2026-09]
    // [배경] 기존 Flutter 공유 화면(`guinji_map_share_screen.dart`)의
    // "3명 모으면 축하 이벤트가 열려요" 배너는 실제로는 아무 기능도 연결되어
    // 있지 않은 순수 장식 문구였다(사용자 지적: "도대체 뭐야? 이벤트를
    // 기획해서 기능을 넣어주던지"). 여기서는 활성 멤버 수가 마일스톤
    // (3명)에 도달한 "그 순간"에 지도 소유자에게 1회성 보너스 복주머니를
    // 지급하고, 그 사실을 응답에 실어 클라이언트가 축하 화면을 보여줄 수
    // 있게 한다. 절대원칙(모든 지급은 PointPolicy 등록)에 따라
    // `guinji_milestone_3` 정책을 사용하며, dailyLimit=1 + scope:'lifetime'
    // 조합(=평생 1회)으로 checkPolicyEligibility가 중복 지급을 막는다.
    const GUINJI_MILESTONE_GOAL = 3;
    const activeMemberCount = map.members.length;
    let milestoneJustReached = false;
    let milestoneRewardPoint = 0;
    if (activeMemberCount >= GUINJI_MILESTONE_GOAL) {
      milestoneJustReached = await prisma.$transaction(async (tx) => {
        const eligibility = await checkPolicyEligibility(tx, auth.userId, "guinji_milestone_3", {
          scope: "lifetime",
        });
        if (!eligibility.eligible) return false;
        const policy = await tx.pointPolicy.findUnique({ where: { sourceType: "guinji_milestone_3" } });
        const amount = policy?.isActive === false ? 0 : policy?.amount ?? 30;
        if (amount <= 0) return false;
        milestoneRewardPoint = amount;
        await earnLuckPouch(tx, {
          userId: auth.userId,
          amount,
          sourceType: "guinji_milestone_3",
          memo: `귀인지도 친구 ${GUINJI_MILESTONE_GOAL}명 참여 축하`,
        });
        return true;
      });
    }

    const relationshipByMemberId = new Map(map.relationships.map((r) => [r.memberId, r]));

    // [Design D — 2026-12 "광고 보고도 한도 초과로 막히면 광고 시청이
    // 낭비된다" 사용자 지시] 06 결제 시트가 광고/프리패스/복주머니 버튼을
    // 누르기 "전에" 오늘 남은 해금 횟수를 미리 알 수 있도록, unlocks
    // POST와 동일한 계산을 이 조회 응답에도 포함한다. 기존에는 이 숫자를
    // POST 시도 후 429 에러로만 알 수 있었다 — 특히 method="ad"는 광고를
    // 다 본 "뒤" 서버가 LIMIT_REACHED로 거부해, 사용자가 시간과 주의를
    // 들여 시청한 광고가 완전히 헛수고가 되는 문제가 있었다.
    // [2026-12 버그수정 — "프리패스/복주머니도 막힌다"] 기존에는 이
    // 집계(unlockTodayCount)가 method 구분 없이 전체 해금 건수를 셌다.
    // 클라이언트(`_SpecialLockedCard`)는 이 값(`unlockRemainingToday`)이
    // 0이면 "오늘 광고 횟수는 다 썼어요" 안내와 함께 광고 옵션만 숨기고
    // 프리패스/복주머니는 계속 노출하는데, 전체 건수로 집계하면 유료
    // 결제(프리패스/복주머니)만으로도 광고 한도가 소진된 것처럼 잘못
    // 표시됐다 — 아래 unlocks/route.ts의 수정과 동일하게 "ad" 건수만
    // 집계한다(이 한도는 애초에 "광고 무료 해금 어뷰징 방지" 목적).
    const unlockPolicy = await prisma.pointPolicy.findUnique({
      where: { sourceType: "guinji_unlock_special" },
    });
    const unlockDailyLimit = unlockPolicy?.dailyLimit ?? GUINJI_UNLOCK_DAILY_LIMIT_DEFAULT;
    const unlockTodayAdCount = await prisma.guinjiUnlockRecord.count({
      where: { userId: auth.userId, dateKey: todayKstDateKey(), method: "ad" },
    });
    const unlockRemainingToday = Math.max(0, unlockDailyLimit - unlockTodayAdCount);

    return NextResponse.json(
      {
        success: true,
        data: {
          map: {
            mapId: toGuinjiMapPublicId(map.id),
            name: map.name,
            token: map.token,
            createdAt: map.createdAt.toISOString(),
            // [친구 초대 마일스톤] 공유 화면(S)이 진행률 배너를 실제 값으로
            // 그릴 수 있도록 목표/현재 인원과, 방금 이번 요청에서 막 달성해
            // 보상이 지급됐는지(축하 화면 트리거용)를 함께 내려준다.
            milestoneGoal: GUINJI_MILESTONE_GOAL,
            milestoneReached: activeMemberCount >= GUINJI_MILESTONE_GOAL,
            milestoneJustReached,
            milestoneRewardPoint: milestoneJustReached ? milestoneRewardPoint : 0,
            // [Design D] 06 결제 시트가 광고 버튼을 비활성화할지 미리
            // 판단할 수 있는 오늘 남은 해금 가능 횟수.
            unlockRemainingToday,
            // [2026-12 신규 — 소유자(본인) 원본 생년월일] PATCH
            // .../owner로 "본인 정보 수정" 화면을 미리 채우기 위한 원본
            // 값. 이 지도가 마이그레이션 이전에 생성됐다면 전부 null일
            // 수 있다 — 그 경우 클라이언트가 로그인 회원의 일반 프로필
            // (UserModel)로 최초 1회 보완해 채운다.
            ownerGender: map.ownerGender ?? null,
            // [2026-12 버그수정 백필 — "초대장 호스트 얼굴이 지도 중앙
            // '나' 얼굴과 다른 사람으로 보인다"] 이 수정 이전에 생성된
            // 레거시 지도는 owner_face_path가 null이다. 클라이언트가
            // 자신의 로컬 SharedPreferences 캐시(실제 구체 얼굴)를 갖고
            // 있으면서 서버 값이 null일 때 자동으로 1회 백필하도록,
            // 현재 서버 저장값을 그대로 알려준다(클라이언트가 "서버에
            // 아직 없다"를 판단하는 기준).
            ownerFacePath: map.ownerFacePath ?? null,
            ownerSolarLunar: map.ownerSolarLunar ?? null,
            ownerBirthDate: map.ownerBirthDate ?? null,
            ownerBirthTime: map.ownerBirthTime ?? null,
            ownerBirthTimeMissing: map.ownerBirthTimeMissing,
            ownerIsLeapMonth: map.ownerIsLeapMonth,
          },
          members: map.members.map((m) => ({
            memberId: toGuinjiMemberPublicId(m.id),
            name: m.name,
            // [2026-11 성별 캐릭터 저장 오류 수정] 레거시 멤버(마이그레이션
            // 이전 생성분)는 gender가 null일 수 있다. 클라이언트
            // (GuinjiPerson.fromServerJson)는 null을 이미 정상적으로
            // 처리하도록 구현되어 있으므로 그대로 전달한다.
            gender: m.gender ?? null,
            solarLunar: m.solarLunar,
            birthDate: m.birthDate,
            birthTime: m.birthTime,
            birthTimeMissing: m.birthTimeMissing,
            joined: m.joinedUserId != null,
            // [해금 상태 영속화] 이 멤버에 대한 unlock_record가 하나라도
            // 있으면(광고 시청 또는 포인트 결제로 해금 완료) true.
            unlocked: m.unlockRecords.length > 0,
          })),
          relationships: map.members
            .map((m) => relationshipByMemberId.get(m.id))
            .filter((r): r is NonNullable<typeof r> => r != null)
            .map((r) => ({
              memberId: toGuinjiMemberPublicId(r.memberId),
              relationType: r.relationType,
              chemistryScore: r.chemistryScore,
              ohaengEvidence: JSON.parse(r.ohaengEvidence),
              // [2026-12 귀인지도 LLM 상세 해석] 이미 해금 때 생성/캐시된
              // 10장 풀이 중 LLM 담당 7개 필드가 있으면 함께 내려준다 —
              // 앱을 나갔다 재진입해도(=unlocks POST 응답을 다시 받지
              // 못해도) 캐시된 LLM 해석을 그대로 보여주기 위함. 아직
              // 해금 전/생성 전이면 null.
              llmDetail: r.llmDetailJson ? JSON.parse(r.llmDetailJson) : null,
              llmSource: r.llmSource ?? null,
            })),
        },
      },
      { headers: CORS_HEADERS }
    );
  } catch (e) {
    console.error("[GET /api/public/guinji/maps/me] 실패:", e);
    return NextResponse.json(
      { success: false, error: "지도 조회 중 오류가 발생했습니다." },
      { status: 500, headers: CORS_HEADERS }
    );
  }
}

export async function OPTIONS() {
  return new NextResponse(null, { status: 200, headers: CORS_HEADERS_WITH_AUTH });
}
