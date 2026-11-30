// 궁합지도 초대 카톡 공유 OG 카드 — 동적 PNG 생성기.
//
// [궁합지도 초대장 OG + 공유 개발 — Phase 2] 귀인지도
// `api/public/og/guinji/buildOgPng.tsx`(결정 매모 D2/D6 — 2026-08-31)와
// 완전히 동일한 설계 원칙·레이아웃을 그대로 재사용한다(§6 "기존 귀인지도
// 엔진의 검증된 기능을 분석하여 재사용한다" 원칙) — 차이는 오직 ①브랜드
// 표시 문구 ②일러스트 소스(8분야 주제별 정사각 이미지 + 기본 한복 이미지)
// ③제목/태그라인에 주제(majorLabel)를 반영하는 로직뿐이다.
//
// [D2 조건 — 반드시 지킬 것, 절대 원칙 — 귀인지도와 동일]
//   1. 이미지 안에는 "초대한 사람 닉네임 + 궁합 주제(선택) + 일러스트 +
//      카드 카피"만 넣는다. 생년월일·사주 한자·오행 등은 **절대 넣지
//      않는다**(화이트리스트 원칙 — 아래 [OgCardData] 타입에 선언된 필드
//      외에는 이 함수에 어떤 값도 전달할 수 없는 구조로 강제한다).
//   2. 생년월일·이메일·전화번호는 절대 노출하지 않는다.
//   3. 이 함수가 던지는 예외는 호출부([token]/[shareCode]/route.ts)가
//      catch해 정적 PNG로 폴백한다 — 이 파일 안에서 실패를 숨기지 않는다.
import { ImageResponse } from "next/og";
import { readFile } from "fs/promises";
import path from "path";
import type { GunghapCategoryId } from "@/lib/gunghap/gunghap-category-rules";

/** [화이트리스트] 이 카드에 그릴 수 있는 값은 이 3개뿐이다. */
export type OgCardData = {
  /** 초대를 보낸 사람(지도를 만든 사람)의 닉네임. 25자를 넘으면 호출부에서 미리 잘라 전달할 것. */
  ownerName: string;
  /** 초대 생성 시 선택한 궁합 주제 ID(8분야 중 하나). 레거시(주제 미선택) 초대는 null. */
  majorId?: GunghapCategoryId | null;
  /** 한 줄 카피(기본값 있음, 필요시 교체 가능하되 25자 이내 유지). */
  tagline?: string;
};

/** gunghap_data.dart `ghMajors`의 name과 동일(참고 — 서버 단독 상수,
 * 순환 의존 회피를 위해 `gunghap-narrative.ts`의 CATEGORY_LABEL과 값만
 * 동일하게 로컬 복제했다 — 귀인지도 `guinji_share_kakao.dart`의
 * `_relationShortLabel` 로컬 복제 패턴과 동일 원칙). */
const CATEGORY_LABEL: Record<GunghapCategoryId, string> = {
  love: "연애 궁합",
  marriage: "결혼 궁합",
  intimacy: "속궁합",
  persona: "성격 궁합",
  wealth: "재물 궁합",
  business: "사업 궁합",
  friend: "친구 궁합",
  family: "가족 궁합",
};

const FONTS_DIR = path.join(process.cwd(), "public", "fonts");
const SQ_DIR = path.join(process.cwd(), "public", "gunghap", "sq");
/** 주제 미선택(레거시) 초대용 기본 일러스트 — `/gh/[token]` 랜딩페이지
 * 히어로 이미지와 동일(`hero-hanbok.png`)을 재사용해 톤을 통일한다. */
const DEFAULT_ILLUSTRATION_PATH = path.join(process.cwd(), "public", "images", "hero-hanbok.png");

let cachedFonts: { name: string; data: Buffer; weight: 400 | 700; style: "normal" }[] | null = null;
const cachedIllustrationDataUris = new Map<string, string>();

async function loadFonts() {
  if (cachedFonts) return cachedFonts;
  const [gowunRegular, gowunBold] = await Promise.all([
    readFile(path.join(FONTS_DIR, "GowunBatang-Regular.ttf")),
    readFile(path.join(FONTS_DIR, "GowunBatang-Bold.ttf")),
  ]);
  cachedFonts = [
    { name: "GowunBatang", data: gowunRegular, weight: 400, style: "normal" },
    { name: "GowunBatang", data: gowunBold, weight: 700, style: "normal" },
  ];
  return cachedFonts;
}

/**
 * [일러스트 선택] majorId가 8분야 중 하나면 해당 주제 전용 정사각 이미지
 * (`public/gunghap/sq/{majorId}.jpg`)를, 없으면(레거시) 기본 한복 이미지를
 * 쓴다. 두 소스 모두 JPEG 실바이트 — `data:image/jpeg`로 통일.
 */
async function loadIllustrationDataUri(majorId: GunghapCategoryId | null | undefined) {
  const key = majorId ?? "__default__";
  const cached = cachedIllustrationDataUris.get(key);
  if (cached) return cached;

  const filePath = majorId
    ? path.join(SQ_DIR, `${majorId}.jpg`)
    : DEFAULT_ILLUSTRATION_PATH;
  const buffer = await readFile(filePath);
  const isJpeg = buffer[0] === 0xff && buffer[1] === 0xd8;
  const mime = isJpeg ? "image/jpeg" : "image/png";
  const dataUri = `data:${mime};base64,${buffer.toString("base64")}`;
  cachedIllustrationDataUris.set(key, dataUri);
  return dataUri;
}

// [카톡 카드 텍스트 잘림 방지 — 함정표] 애초에 25자 이내로 쓴다(말줄임표로
// 어색하게 끊기지 않도록 — clampLine은 최후 안전망일 뿐, 기본값은 이미
// 여유 있게 짧다).
const DEFAULT_TAGLINE = "이름과 생일만 넣으면 바로 나와요";

/** 카톡 카드 한 줄 텍스트 잘림 방지 — 완료 판정: 25자 이내. */
function clampLine(text: string, maxLength = 25): string {
  if (text.length <= maxLength) return text;
  return `${text.slice(0, maxLength - 1)}…`;
}

/**
 * 궁합지도 초대 OG 카드 PNG를 생성한다(1200x630).
 *
 * [실패 시] 이 함수는 폰트/이미지 파일을 못 읽거나 렌더링 중 에러가 나면
 * 그대로 throw한다 — 호출부가 정적 PNG로 폴백하는 것을 전제로 한다(D2 조건 3).
 */
export async function buildOgPng(data: OgCardData): Promise<ImageResponse> {
  const [fonts, illustrationDataUri] = await Promise.all([
    loadFonts(),
    loadIllustrationDataUri(data.majorId),
  ]);

  const majorLabel = data.majorId ? CATEGORY_LABEL[data.majorId] : null;

  // [화이트리스트 원칙] 여기서 실제로 화면에 그리는 텍스트는 아래 2줄뿐이다.
  const title = clampLine(
    majorLabel
      ? `${data.ownerName}님의 ${majorLabel}`
      : `${data.ownerName}님과 나의 궁합지도`
  );
  const tagline = clampLine(
    data.tagline ?? (majorLabel ? `${majorLabel}, 지금 바로 확인해요` : DEFAULT_TAGLINE)
  );

  return new ImageResponse(
    (
      <div
        style={{
          width: "1200px",
          height: "630px",
          display: "flex",
          alignItems: "center",
          justifyContent: "space-between",
          backgroundColor: "#FAF3E0",
          padding: "72px 64px",
          fontFamily: "GowunBatang",
        }}
      >
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            justifyContent: "center",
            maxWidth: "620px",
          }}
        >
          <div
            style={{
              fontSize: "28px",
              fontWeight: 700,
              letterSpacing: "4px",
              color: "#D97941",
              marginBottom: "28px",
            }}
          >
            귀인지도 · 궁합지도
          </div>
          <div
            style={{
              fontSize: "68px",
              fontWeight: 700,
              lineHeight: 1.25,
              color: "#2A1F14",
              marginBottom: "24px",
              wordBreak: "keep-all",
            }}
          >
            {title}
          </div>
          <div
            style={{
              fontSize: "30px",
              fontWeight: 400,
              lineHeight: 1.5,
              color: "#5A4A38",
            }}
          >
            {tagline}
          </div>
        </div>
        <img
          src={illustrationDataUri}
          width={380}
          height={380}
          style={{ display: "flex", objectFit: "cover", borderRadius: "24px" }}
        />
      </div>
    ),
    {
      width: 1200,
      height: 630,
      fonts,
    }
  );
}
