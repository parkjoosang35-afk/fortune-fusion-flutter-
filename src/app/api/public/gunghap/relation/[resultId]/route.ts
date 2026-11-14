// 궁합지도(Gunghap Map) 「인연지도」 — 별 탭 시 RelationSheet가 쓰는
// "오행 관계" FACT 조회 API.
// [디자인 핸드오프 — MAP_HOME_SPEC.md §4 "오행 관계도" / §5 데이터·API]
//
// [FACT 재사용 원칙] 오행 생극 판정(상생/상극/비화) 자체는 새로 계산하지
// 않는다 — `guinji-v2/constants.ts`의 `elementRelation()`(이미 검증된
// 고정 생극표 GENERATES/CONTROLS)을 그대로 호출한다. 이 파일이 새로
// 만드는 것은 "그 판정 결과를 사용자에게 보여줄 한 문단 해석 + 강점/
// 살펴볼 부분 문구"뿐이며, 판정 방향(out/in)별로 고정된 5가지 템플릿
// 중 하나를 결정론적으로 고른다 — 입력(두 사람의 일간 오행)이 같으면
// 항상 같은 문구가 나온다.
//
// [권한 — 결과 조회 API와 동일한 소유자 판별] :resultId는 "그 인물과
// 본 가장 최근 궁합 결과"의 공개 ID(gr_xxx)를 그대로 재사용한다(인연지도
// map API가 각 사람의 최신 결과 resultId를 이미 내려주므로 별도의
// personKey 매핑 테이블이 필요 없다). 소유자 검증은 results/[resultId]
// GET과 완전히 동일한 `resolveGunghapResultOwnerId()`를 재사용한다.
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import type { GunghapFactResult } from "@/lib/gunghap/gunghap-relation-fact";
import { elementRelation, ELEMENT_HANJA, type ElementKind } from "@/lib/guinji-v2/constants";
import {
  CORS_HEADERS,
  CORS_HEADERS_WITH_AUTH,
  parseGunghapResultDbId,
  requireUser,
  resolveGunghapResultOwnerId,
  unauthorizedResponse,
} from "../../_shared";

export const dynamic = "force-dynamic";

interface RelationTemplate {
  key: string;
  short: string; // 比 / 生 / 剋
  ko: string; // 비화 / 상생 / 상극
  label: string; // "같은 기운의 관계" 등
  arrow: string; // ⇆ / → / ←
  body: string;
  good: string[];
  care: string[];
}

/** 판정 종류(kind)+방향(direction) → 5가지 고정 해석 템플릿. */
function templateOf(kind: ElementKind, direction: "out" | "in" | null): RelationTemplate {
  if (kind === "비화") {
    return {
      key: "same",
      short: "比",
      ko: "비화",
      label: "같은 기운의 관계",
      arrow: "⇆",
      body: "같은 기운을 지닌 관계예요. 말하지 않아도 통하는 부분이 많고, 비슷한 속도로 걸어가요.",
      good: ["깊은 공감", "편안한 호흡"],
      care: ["고집이 부딪힐 때", "역할이 겹칠 때"],
    };
  }
  if (kind === "상생" && direction === "out") {
    return {
      key: "give",
      short: "生",
      ko: "상생",
      label: "내가 살려 주는 관계",
      arrow: "→",
      body: "내 기운이 상대를 키워 주는 관계예요. 함께 있으면 상대가 밝아지고, 나는 보람을 느껴요.",
      good: ["보살핌", "함께 성장"],
      care: ["내가 지치지 않게", "받는 마음도 표현하기"],
    };
  }
  if (kind === "상생" && direction === "in") {
    return {
      key: "take",
      short: "生",
      ko: "상생",
      label: "나를 살려 주는 관계",
      arrow: "←",
      body: "상대의 기운이 나를 받쳐 주는 관계예요. 곁에 있으면 마음이 든든하고 생각이 맑아져요.",
      good: ["든든한 지지", "안정감"],
      care: ["기대기만 하지 않기", "고마움을 말로 꺼내기"],
    };
  }
  if (kind === "상극" && direction === "out") {
    return {
      key: "lead",
      short: "剋",
      ko: "상극",
      label: "내가 이끄는 관계",
      arrow: "→",
      body: "내가 상대를 이끌고 다듬는 관계예요. 함께 방향을 정할 때 힘이 나고 결과가 분명해져요.",
      good: ["추진력", "분명한 역할"],
      care: ["통제로 느껴지지 않게", "상대의 속도 존중"],
    };
  }
  // 상극 + in (혹은 이론상 도달 불가능한 '무관' 폴백도 여기로)
  return {
    key: "shape",
    short: "剋",
    ko: "상극",
    label: "나를 단련하는 관계",
    arrow: "←",
    body: "상대가 나를 단단하게 다듬어 주는 관계예요. 긴장감 속에서 서로를 성장시켜요.",
    good: ["자극과 성장", "서로의 단련"],
    care: ["말의 온도 조절", "쉬어 가는 시간"],
  };
}

export async function GET(
  request: NextRequest,
  { params }: { params: Promise<{ resultId: string }> },
) {
  const auth = await requireUser(request);
  if (!auth) return unauthorizedResponse();

  const { resultId } = await params;
  const dbId = parseGunghapResultDbId(resultId);
  if (dbId === null) {
    return NextResponse.json(
      { success: false, error: "resultId가 올바르지 않습니다." },
      { status: 400, headers: CORS_HEADERS },
    );
  }

  try {
    const result = await prisma.gunghapPairResult.findUnique({
      where: { id: dbId },
      include: { invite: { select: { ownerId: true } } },
    });
    if (!result || result.deletedAt != null) {
      return NextResponse.json(
        { success: false, error: "결과를 찾을 수 없어요.", code: "NOT_FOUND" },
        { status: 404, headers: CORS_HEADERS },
      );
    }
    const resolvedOwnerId = resolveGunghapResultOwnerId(result);
    if (resolvedOwnerId !== auth.userId) {
      return NextResponse.json(
        { success: false, error: "내가 만든 궁합 결과만 볼 수 있어요.", code: "FORBIDDEN" },
        { status: 403, headers: CORS_HEADERS },
      );
    }

    const fact = JSON.parse(result.factTrace) as GunghapFactResult;
    const ownerElement = fact.owner.dayMasterElement; // '목'|'화'|'토'|'금'|'수'
    const memberElement = fact.member.dayMasterElement;
    const { kind, direction } = elementRelation(ownerElement, memberElement);
    const tpl = templateOf(kind, direction);

    const hanja =
      kind === "비화"
        ? "比和"
        : `${ELEMENT_HANJA[ownerElement]}${tpl.short}${ELEMENT_HANJA[memberElement]}`;

    return NextResponse.json(
      {
        success: true,
        data: {
          relation: {
            key: tpl.key,
            short: tpl.short,
            hanja,
            ko: tpl.ko,
            label: tpl.label,
            arrow: tpl.arrow,
          },
          body: tpl.body,
          good: tpl.good,
          care: tpl.care,
        },
      },
      { headers: CORS_HEADERS },
    );
  } catch (e) {
    console.error("[GET /api/public/gunghap/relation/[resultId]] 실패:", e);
    return NextResponse.json(
      { success: false, error: "관계 정보를 불러오지 못했습니다." },
      { status: 500, headers: CORS_HEADERS },
    );
  }
}

export async function OPTIONS() {
  return new NextResponse(null, { status: 200, headers: CORS_HEADERS_WITH_AUTH });
}
