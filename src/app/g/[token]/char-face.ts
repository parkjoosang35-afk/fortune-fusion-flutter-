// [2026-12, "전체교체" — 새 패키지(guinji_invite_nextjs) lib/types.js의
// `charFace()`/`bandOf()` 1:1 이식] 게스트가 폼에 입력한 성별+출생연도로
// 40장짜리(현재 20장 수급) 캐릭터 얼굴 이미지 중 하나를 결정론적으로
// 고른다 — 같은 이름/성별/출생연도 조합이면 항상 같은 얼굴이 나온다
// (Math.random 미사용, 새로고침해도 동일).
//
// [비식별 원칙] 이 유틸은 반드시 "본인이 지금 입력한" 성별/출생연도에만
// 쓴다 — 호스트(지도 주인)는 `/profile` 엔드포인트가 gender/birthYear를
// 내려주지 않으므로(비식별 원칙) 이 함수로 얼굴을 고를 수 없다. 호스트는
// 기존 `guinji-tp-map.tsx`의 이니셜 원형 노드를 그대로 쓴다 — 사진
// 아바타로 바꾸지 않는다.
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

/** 결정론적 해시 기반 캐릭터 얼굴 경로 선택. 필요한 정보가 없으면 중립
 * 기본값(f20_face.jpg)을 반환한다. */
export function charFace(p: CharFaceParams | null | undefined, base: string = CHAR_BASE): string {
  if (!p || !p.gender || !p.birthYear) return `${base}f20_face.jpg`;
  const genderKey = p.gender === "male" ? "M" : "F";
  const fileA = CHAR_FILE[genderKey + bandOf(p.birthYear)];
  let h = 0;
  for (const c of String(p.id || p.name || "")) h = (h * 31 + c.charCodeAt(0)) >>> 0;
  const id = h % 2 === 1 ? fileA.replace(/a$/, "") + "b" : fileA;
  return `${base}${id}_face.jpg`;
}
