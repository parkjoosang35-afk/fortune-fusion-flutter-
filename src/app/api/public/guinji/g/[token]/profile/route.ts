// 귀인지도 초대 링크 — 로그인 없는 "호스트 프로필 미리보기" API.
//
// [배경 — 2026-10 초대장 리디자인 v2] 사용자가 경쟁 서비스 레퍼런스
// (예: "가을 큰나무형" 캐릭터 카드 + "나는 OOO님에게 어떤 사람일까?" 설명)를
// 보고 "이게 꼭 들어가면 좋겠다"고 명시적으로 요구했다. 기존
// `GET /guinji/g/{token}`은 `requireUser()`로 로그인을 강제해(바이럴
// 게스트는 비로그인 상태이므로) 제출 *전에는* 호스트 이름조차 알 수 없는
// 구조였다(이 제약은 `guinji_invitation_letter.dart` 상단 주석에 이미
// 기록돼 있음). 이 라우트는 그 제약을 깨지 않으면서(개인정보 비식별 원칙
// 유지) "초대장을 받은 사람이 제출 전에 보여도 되는 최소한의 호스트
// 정보"만 새로 노출한다.
//
// [Plan B — 1회용 초대 토큰, 2026-12] 이제 공유 링크는 매번 새로 발급되는
// 1회용 `GuinjiInvite.token`이다. 이 라우트는 익명(비로그인) 접근이라
// "참여 완료 여부"를 판정할 세션이 없으므로, 여기서는 티켓 사용 여부를
// 엄격히 차단하지 않는다 — 실제 1회성 보장은 `/join`(실제 참여/DB 기록
// 지점)에서 수행한다. 다만 "이미 사용된" 티켓이면 일관된 안내를 보여줄 수
// 있도록 status를 함께 내려준다(화면은 이 값을 참고해 "이미 답변한 링크"
// 안내로 분기할 수 있다 — 필수는 아님, 최종 차단은 항상 /join이 담당).
//
// [화이트리스트 원칙] 이 라우트가 반환하는 값은 아래 네 가지뿐이다:
//   1. ownerName — 이미 `GET /guinji/g/{token}`(로그인 필요)과
//      `POST .../join` 응답에도 포함되는 닉네임이라 노출 수준이 더
//      높아지지 않는다.
//   2. characterType — `guinji-character-type.ts`(기존에 이미 구현돼
//      있었으나 어떤 라우트에서도 사용되지 않고 있던 순수 매핑 함수)가
//      `GuinjiMap.ownerSajuParsed`의 오행 카운트에서 파생한 "캐릭터
//      유형"(예: "큰 나무형") — 생년월일 원본, 사주 8글자 등은 이
//      라우트에서 절대 반환하지 않는다.
//   3. inviteStatus — "active"|"used"|"expired"|"revoked"(Plan B 신규,
//      화면 분기용 비식별 메타데이터).
//   4. ownerGender — [2026-12, 사용자 지시 — "중앙 얼굴이 항상 여성으로
//      고정되는 문제 수정 / 초대한 사람에 성별로 가는게 맞는거지"]
//      초대장 중앙(지도 가운데)에 뜨는 호스트 캐릭터 얼굴을 실제 호스트
//      성별로 보여주기 위해 "male"|"female"|null만 추가로 노출한다.
//      기존에는 생년월일(birthYear)까지 포함해 완전히 비식별 처리했으나,
//      그 결과 `charFace()`가 항상 gender=null로 폴백해 중앙 얼굴이
//      실제 성별과 무관하게 고정된 기본 이미지(f20_face.jpg, 여성)로만
//      보이는 부작용이 있었다. 사용자가 명시적으로 "초대한 사람의
//      성별로 가는 게 맞다"고 확정했으므로, 생년월일(birthYear)·사주
//      8글자는 여전히 반환하지 않되 성별 단일 필드만 예외적으로
//      공개한다 — 성별 하나만으로는 개인 식별이 되지 않는 최소 공개
//      범위라고 판단(단일 비트 속성, 실명/생년월일 등과 달리 그 자체로
//      식별 정보가 되지 않음).
// `relation-summary/route.ts`와 동일한 비식별 경계를 따르되, 위 4번만
// 예외로 추가되었다.
//   5. ownerFacePath — [2026-12, 버그수정 — "초대장 호스트 얼굴이 지도
//      중앙 '나' 얼굴과 다른 사람으로 보인다"] Flutter가 지도 생성 시
//      해시로 구체적으로 1장 고정한 캐릭터 얼굴 자산 경로(예:
//      "assets/images/guinji/chars/m40b_face.jpg"). 위 4번(ownerGender)과
//      동일한 논리로, 이 값 자체는 "캐릭터 일러스트 자산 파일명"일 뿐
//      실제 사진·생년월일 등 식별 정보를 전혀 담지 않으므로 공개해도
//      비식별 원칙에 어긋나지 않는다. null이면(레거시 지도) 클라이언트가
//      기존처럼 ownerGender 기반 기본 얼굴로 폴백한다.
import { NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import type { GuinjiSajuInput } from "@/lib/guinji-relation-judger";
import { deriveCharacterType } from "@/lib/guinji-character-type";

export const dynamic = "force-dynamic";

const CORS_HEADERS = { "Access-Control-Allow-Origin": "*" };

export async function GET(
  _request: Request,
  { params }: { params: Promise<{ token: string }> }
) {
  const { token } = await params;

  try {
    const invite = await prisma.guinjiInvite.findUnique({
      where: { token },
      include: {
        map: {
          select: {
            deletedAt: true,
            status: true,
            ownerSajuParsed: true,
            // [2026-12, 중앙 얼굴 성별/캐릭터 반영] 아래 주석 "화이트리스트
            // 원칙 4·5번" 참고 — ownerGender/ownerFacePath를 추가로 조회한다.
            ownerGender: true,
            ownerFacePath: true,
            owner: { select: { nickname: true } },
          },
        },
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

    let characterType: {
      element: string;
      hanja: string;
      title: string;
      tagline: string;
      description: string;
      color: string;
    } | null = null;

    if (map.ownerSajuParsed) {
      try {
        const ownerSaju = JSON.parse(map.ownerSajuParsed) as GuinjiSajuInput;
        characterType = deriveCharacterType(ownerSaju.fiveElementsCount);
      } catch (e) {
        // [정직성 원칙] 파싱 실패 시 캐릭터 카드는 조용히 숨긴다(에러로
        // 전체 요청을 막지 않음) — ownerName만으로도 화면은 정상 동작한다.
        console.error("[GET /api/public/guinji/g/[token]/profile] ownerSajuParsed 파싱 실패:", e);
      }
    }

    // [Plan B 신규 — 비식별 메타데이터] 화면이 "이미 답변한 링크"
    // 안내로 분기할 수 있도록 참고용 상태만 내려준다(최종 차단은
    // /join이 담당 — 여기서 404/410을 던지지 않는다. 결과 페이지를 다시
    // 열어보는 등 "이미 사용된 링크를 다시 보는" 정상적인 경우가 있기
    // 때문).
    let inviteStatus: "active" | "used" | "expired" | "revoked" = "active";
    if (invite.status === "used") inviteStatus = "used";
    else if (invite.status === "revoked" || map.status !== "active") inviteStatus = "revoked";
    else if (invite.expiresAt != null && new Date() > invite.expiresAt) inviteStatus = "expired";

    // [2026-12, 중앙 얼굴 성별 반영] ownerGender는 "male"|"female"|null만
    // 허용되는 DB 값이지만(GuinjiMap.ownerGender 주석 참고), 혹시 모를
    // 예상 밖 값이 섞여 있어도 화이트리스트를 깨지 않도록 안전하게
    // 검증한다(정직성 원칙 — 모르는 값을 임의로 남성/여성 중 하나로
    // 단정하지 않고 null로 폴백).
    const ownerGender: "male" | "female" | null =
      map.ownerGender === "male" || map.ownerGender === "female" ? map.ownerGender : null;

    // [2026-12, 중앙 얼굴 캐릭터 반영] ownerFacePath는 Flutter 자산 경로
    // 관례(`assets/images/guinji/chars/{id}_face.jpg`)를 따르는 값만
    // 신뢰하고 내려준다 — 혹시 모를 이상 값이 섞여 있어도(정직성 원칙)
    // 형식이 안 맞으면 null로 폴백해 클라이언트의 성별 기반 기본 얼굴
    // 폴백 경로를 그대로 타게 한다.
    const ownerFacePath: string | null =
      typeof map.ownerFacePath === "string" &&
      /^assets\/images\/guinji\/chars\/[a-z0-9]+_face\.jpg$/.test(map.ownerFacePath)
        ? map.ownerFacePath
        : null;

    return NextResponse.json(
      {
        success: true,
        data: {
          ownerName: map.owner.nickname,
          characterType,
          inviteStatus,
          ownerGender,
          ownerFacePath,
        },
      },
      { headers: CORS_HEADERS }
    );
  } catch (e) {
    console.error("[GET /api/public/guinji/g/[token]/profile] 실패:", e);
    return NextResponse.json(
      { success: false, error: "호스트 정보 조회 중 오류가 발생했습니다." },
      { status: 500, headers: CORS_HEADERS }
    );
  }
}

export async function OPTIONS() {
  return new NextResponse(null, {
    status: 200,
    headers: { ...CORS_HEADERS, "Access-Control-Allow-Methods": "GET, OPTIONS" },
  });
}
