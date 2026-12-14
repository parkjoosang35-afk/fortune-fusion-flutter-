// 귀인지도 초대 토큰 열람 API — Flutter GuestJoinScreen(S9) 딥링크 진입 대응.
// [귀인지도_최종_개발계획서_v2.0.md §6-4] `GET /guinji/g/{token}`.
//
// [Plan B — 1회용 초대 토큰, 2026-12] 기존에는 이 라우트가 영구 토큰
// (`GuinjiMap.token`)을 직접 조회했다. 이제 공유 링크는 매번 새로 발급되는
// 1회용 `GuinjiInvite.token`이므로, 이 라우트도 `GuinjiInvite`를 먼저
// 조회해 그 `mapId`로 실제 지도를 찾는다. GuinjiMap 자체(영구 컨테이너)의
// 조회/합류 로직은 바뀌지 않는다 — "어느 문(door)으로 들어왔는지"만
// 바뀐 것이다.
//
// [흐름] `sintong.app/g/{token}` 딥링크로 진입한 지인(guest, 로그인 필요)이
// 참여 폼(S9)을 보여주기 전에, 토큰이 유효한지·이미 참여했는지 확인한다.
//   - 토큰이 아예 없으면 → NOT_FOUND (E5 NoMapScreen)
//   - 지도가 삭제/비활성 상태면 → NOT_FOUND (E5, "지도 주인이 봉인을 거두었습니다")
//   - [Plan B] 본인이 아직 이 지도에 합류하지 않았는데 이 초대 티켓이 이미
//     다른 사람에 의해 사용됐다면 → CLOSED(410, "이미 사용된 링크")
//   - [Plan B] 발급 후 7일 경과(미사용) → CLOSED(410, "만료된 링크")
//   - 이미 활성 멤버로 참여했다면 joined=true를 반환(E3 "내 결과 보기"로
//     유도할 근거) — 이 판정은 본인이 이미 "이 지도"에 합류했는지를 보는
//     것이라, 자신이 사용한 적 없는 다른(이미 사용된) 초대 티켓 체크보다
//     항상 먼저 수행한다(v1.1 §06과 동일 순서 원칙).
//
// [응답] {mapId, ownerName, joined, expired}
// [에러 매핑] 410 CLOSED(사용됨/만료) / 403 REVOKED / 404 NOT_FOUND
//
// [주의 — 이 GET은 티켓을 "사용 처리(잠금)"하지 않는다] 실제 잠금은
// 참여가 완료되는 `POST /guinji/maps/{mapId}/members`(이 GET으로 얻은
// mapId + 원래의 token을 함께 보냄)에서만 일어난다 — 단순 조회로 티켓이
// 소모되면 새로고침만으로도 복주머니 보상 기회가 사라지는 억울한 상황이
// 생기므로, "실제 참여 완료" 시점에만 잠그는 것이 설계 원칙이다.
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import {
  CORS_HEADERS,
  CORS_HEADERS_WITH_AUTH,
  requireUser,
  toGuinjiMapPublicId,
  unauthorizedResponse,
} from "../../_shared";

export const dynamic = "force-dynamic";

export async function GET(
  request: NextRequest,
  { params }: { params: Promise<{ token: string }> }
) {
  const auth = await requireUser(request);
  if (!auth) return unauthorizedResponse();

  const { token } = await params;

  try {
    const invite = await prisma.guinjiInvite.findUnique({
      where: { token },
      include: {
        map: { include: { owner: { select: { nickname: true } } } },
      },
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

    // [순서 원칙] 본인이 "이 지도"에 이미 합류했는지가 항상 최우선이다
    // (다른 초대 티켓으로 합류했어도, 혹은 이 티켓으로 합류한 뒤 같은
    // 링크를 다시 열어봐도 joined=true가 나와야 한다 — 멱등).
    const existingMember = await prisma.guinjiMapMember.findFirst({
      where: { mapId: map.id, joinedUserId: auth.userId, status: "active" },
      select: { id: true },
    });

    if (existingMember == null) {
      if (invite.status === "used") {
        return NextResponse.json(
          { success: false, error: "이미 사용된 링크예요. 새 초대 링크를 요청해 주세요.", code: "CLOSED", reason: "used" },
          { status: 410, headers: CORS_HEADERS }
        );
      }
      if (invite.expiresAt != null && new Date() > invite.expiresAt) {
        return NextResponse.json(
          { success: false, error: "만료된 링크예요. 새 초대 링크를 요청해 주세요.", code: "CLOSED", reason: "expired" },
          { status: 410, headers: CORS_HEADERS }
        );
      }
      if (invite.status === "revoked" || map.inviteStatus === "revoked") {
        return NextResponse.json(
          { success: false, error: "지도 주인이 이 링크를 중단했어요.", code: "REVOKED" },
          { status: 403, headers: CORS_HEADERS }
        );
      }
    }

    return NextResponse.json(
      {
        success: true,
        data: {
          mapId: toGuinjiMapPublicId(map.id),
          ownerName: map.owner.nickname,
          joined: existingMember != null,
          expired: false,
        },
      },
      { headers: CORS_HEADERS }
    );
  } catch (e) {
    console.error("[GET /api/public/guinji/g/[token]] 실패:", e);
    return NextResponse.json(
      { success: false, error: "초대 링크 확인 중 오류가 발생했습니다." },
      { status: 500, headers: CORS_HEADERS }
    );
  }
}

export async function OPTIONS() {
  return new NextResponse(null, { status: 200, headers: CORS_HEADERS_WITH_AUTH });
}
