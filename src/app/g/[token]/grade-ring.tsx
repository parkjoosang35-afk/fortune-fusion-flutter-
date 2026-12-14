// [2026-12, "전체교체" — 점수 비노출 원칙(디자인 검토 확정 "1.응")을 결과
// 화면의 시각 요소에도 동일하게 적용] 새 패키지(guinji_invite_nextjs)
// `components/parts.jsx`의 `ScoreRing`은 SVG 링 가운데에 원점수 숫자
// (예: "87")를 그대로 그려 넣는다 — 이걸 그대로 가져오면 "점수 비노출"
// 결정이 결과 카드 텍스트에서만 지켜지고 시각 요소에서는 깨지는 모순이
// 생긴다. 이 컴포넌트는 그 자리를 대체한다: 원점수 대신 `gradeOf()`
// (이미 `relation-narrative.ts`에 있는 단일 소스)가 산출한 등급 글자
// (S/A/B/C/D)만 링 중앙에 표시한다 — 숫자는 어디에도 노출하지 않는다.
import { gradeOf } from "./relation-narrative";
import { GM } from "./guinji-gm-theme";

/** 등급별 링 색 — S/A는 골드 계열로 강조, B는 무난한 민트, C/D는 경고톤
 * 없이 차분한 색으로(부정적 낙인 대신 "그렇구나" 정도의 톤). */
const GRADE_COLOR: Record<string, string> = {
  S: GM.gold,
  A: GM.goldTop,
  B: "#6FD3A0",
  C: "#8DBFD6",
  D: "#B59CF0",
};

export function GradeRing({ score, size = 112 }: { score: number; size?: number }) {
  const grade = gradeOf(score);
  const color = GRADE_COLOR[grade] ?? GM.gold;
  const stroke = 8;
  const r = (size - stroke) / 2;
  const c = size / 2;
  const circumference = 2 * Math.PI * r;
  // [점수 비노출] 링의 "채워진 비율"은 점수 숫자 대신 등급 순위(S>A>B>C>D)
  // 5단계를 균등 분할한 근사치로만 표현한다 — 87점/84점처럼 미세한 숫자
  // 차이가 링 길이로 역산되지 않도록, 같은 등급이면 항상 같은 채움량이다.
  const GRADE_FILL: Record<string, number> = { S: 1, A: 0.82, B: 0.64, C: 0.46, D: 0.28 };
  const fill = GRADE_FILL[grade] ?? 0.5;
  const dash = circumference * fill;

  return (
    <div className="relative mx-auto" style={{ width: size, height: size }}>
      <svg width={size} height={size} viewBox={`0 0 ${size} ${size}`} role="img" aria-label={`궁합 등급 ${grade}`}>
        <circle cx={c} cy={c} r={r} fill="none" stroke={GM.hair} strokeWidth={stroke} />
        <circle
          cx={c}
          cy={c}
          r={r}
          fill="none"
          stroke={color}
          strokeWidth={stroke}
          strokeLinecap="round"
          strokeDasharray={`${dash} ${circumference - dash}`}
          transform={`rotate(-90 ${c} ${c})`}
          style={{ transition: "stroke-dasharray 600ms ease-out" }}
        />
      </svg>
      <div className="absolute inset-0 flex flex-col items-center justify-center">
        <span style={{ color, fontFamily: "'Noto Serif KR', serif" }} className="text-[34px] font-black leading-none">
          {grade}
        </span>
        <span className="mt-1 text-[10px] font-semibold" style={{ color: GM.dim }}>
          등급
        </span>
      </div>
    </div>
  );
}
