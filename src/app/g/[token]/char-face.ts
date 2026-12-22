// [2026-12, "전체교체" — 새 패키지(guinji_invite_nextjs) lib/types.js의
// `charFace()`/`bandOf()` 1:1 이식] 게스트가 폼에 입력한 성별+출생연도로
// 40장짜리(현재 20장 수급) 캐릭터 얼굴 이미지 중 하나를 결정론적으로
// 고른다 — 같은 이름/성별/출생연도 조합이면 항상 같은 얼굴이 나온다
// (Math.random 미사용, 새로고침해도 동일).
//
// [2026-12 수정 — 중앙 얼굴 성별 고정 버그] 원래 이 유틸은 "본인이 지금
// 입력한" 성별/출생연도(게스트)에만 쓰고, 호스트(지도 주인)는 `/profile`
// 엔드포인트가 gender/birthYear를 전혀 내려주지 않아(완전 비식별 원칙)
// 항상 중립 기본값(f20_face.jpg, 외견상 여성 이미지)으로 고정 표시되는
// 문제가 있었다. 사용자 지시("초대한 사람에 성별로 가는게 맞는거지")에
// 따라 `/profile`이 이제 ownerGender만 예외적으로 공개하므로(birthYear는
// 여전히 비공개 — profile/route.ts 참고), 아래 charFace()는 gender만
// 있고 birthYear가 없는 경우에도 해당 성별의 기본 연령대(20대) 얼굴을
// 반환하도록 폴백 로직을 변경했다.
export const CHAR_BASE = "/chars/";

const CHAR_FILE: Record<string, string> = {
  F10: "f10",
  F20: "f20a",
  F30: "f30",
  F40: "f40",
  F60: "f60",
  M10: "m10",
  M20: "m20a",
  M30: "m30",
  M40: "m40",
  M60: "m60",
};

export function bandOf(birthYear: number, now: number = new Date().getFullYear()): string {
  const a = now - birthYear;
  if (a < 20) return "10";
  if (a < 30) return "20";
  if (a < 40) return "30";
  if (a < 60) return "40";
  return "60";
}

export interface CharFaceParams {
  id?: string;
  name?: string;
  gender?: "male" | "female" | null;
  birthYear?: number | null;
}

/** 결정론적 해시 기반 캐릭터 얼굴 경로 선택.
 *
 * [2026-12 변경] gender와 birthYear가 둘 다 있으면 기존과 동일하게
 * 정확한 연령대 밴드까지 반영한다(게스트 케이스 — 본인이 둘 다 입력).
 * gender만 있고 birthYear가 없으면(호스트 케이스 — 성별만 공개) 연령대는
 * 중립 기본값("20")으로 고정하고 그 성별의 얼굴을 반환한다 — 적어도
 * 성별만큼은 실제 값을 반영해 "항상 여성으로 고정" 문제를 해소한다.
 * gender조차 없으면(알 수 없음) 완전 중립 기본값을 반환한다. */
export function charFace(p: CharFaceParams | null | undefined, base: string = CHAR_BASE): string {
  if (!p || !p.gender) return `${base}f20_face.jpg`;
  const genderKey = p.gender === "male" ? "M" : "F";
  const band = p.birthYear ? bandOf(p.birthYear) : "20";
  const fileA = CHAR_FILE[genderKey + band];
  let h = 0;
  for (const c of String(p.id || p.name || "")) h = (h * 31 + c.charCodeAt(0)) >>> 0;
  const id = h % 2 === 1 ? fileA.replace(/a$/, "") + "b" : fileA;
  return `${base}${id}_face.jpg`;
}
