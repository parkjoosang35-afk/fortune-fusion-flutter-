// [Stage 4 — 궁합지도 서사 레이어 현실정보 반영] gunghap-reality-fields.ts
// 순수 함수(buildOwnerRealitySnapshotJson / buildGunghapRealityDigestEntries /
// getRealityFieldsForCategory) 단위 검증 스크립트. DB/서버 기동 불필요 —
// 전부 메모리 내 순수 함수 호출만으로 검증한다("완전 무결하게...테스트도
// 해보고" 지시 이행).
//
// 검증 목표:
//   1) 프로필이 null/전부 공란이면 스냅샷은 null(= "현실정보 없이 생성"을
//      명확히 구분).
//   2) 일부 필드만 채워져 있어도 정상적으로 JSON 스냅샷 생성.
//   3) realityInterest가 깨진 JSON이어도 크래시 없이 안전하게 무시.
//   4) 8개 분야 전부에 대해 화이트리스트가 정확히 적용되는지(love/marriage/
//      wealth/business/family는 엔트리 반환, intimacy/persona/friend는
//      항상 빈 배열).
//   5) interest 다중 선택 중 분야와 무관한 항목은 걸러지는지(INTEREST_RELEVANCE).
//   6) 스냅샷 JSON이 깨져 있어도(JSON.parse 실패) buildGunghapRealityDigestEntries가
//      크래시 없이 빈 배열을 반환하는지(어뷰징/오염 데이터 방어).
//   7) snapshotJson이 null/undefined면 즉시 빈 배열([])을 반환하는지(현실정보
//      없이 생성된 궁합은 프롬프트에 REALITY 섹션 자체가 안 붙는다는 것의 보증).
//
// 실행: npx tsx scripts/dev-test-gunghap-reality-fields.ts
import {
  buildOwnerRealitySnapshotJson,
  buildGunghapRealityDigestEntries,
  getRealityFieldsForCategory,
  GUNGHAP_REALITY_WHITELIST,
} from "../src/lib/gunghap/gunghap-reality-fields";
import { GUNGHAP_CATEGORY_ORDER, type GunghapCategoryId } from "../src/lib/gunghap/gunghap-category-rules";

let failed = false;
function assert(cond: boolean, msg: string) {
  if (cond) {
    console.log(`  ✅ ${msg}`);
  } else {
    console.error(`  ❌ ${msg}`);
    failed = true;
  }
}

function main() {
  console.log("=== gunghap-reality-fields.ts 순수함수 단위 검증 ===\n");

  // ─────────────────────────────────────────────────────────
  // TEST 1: null/undefined/빈 프로필 → 스냅샷 null
  // ─────────────────────────────────────────────────────────
  console.log("TEST 1: null/빈 프로필 → 스냅샷 null (= 현실정보 없이 생성)");
  assert(buildOwnerRealitySnapshotJson(null) === null, "profile=null → null");
  assert(buildOwnerRealitySnapshotJson(undefined) === null, "profile=undefined → null");
  assert(
    buildOwnerRealitySnapshotJson({
      realityMarriage: null,
      realityKids: null,
      realityJob: null,
      realityLove: null,
      realityInterest: null,
    }) === null,
    "모든 필드 null → null",
  );
  assert(
    buildOwnerRealitySnapshotJson({
      realityMarriage: "   ",
      realityKids: "",
      realityJob: undefined,
      realityLove: null,
      realityInterest: "[]",
    }) === null,
    "공백/빈 문자열/빈 배열만 있는 경우도 → null(실질적으로 값 없음 취급)",
  );

  // ─────────────────────────────────────────────────────────
  // TEST 2: 일부 필드만 채워진 프로필 → 정상 스냅샷
  // ─────────────────────────────────────────────────────────
  console.log("\nTEST 2: 일부 필드만 채워진 프로필 → 정상 JSON 스냅샷 생성");
  const snap1 = buildOwnerRealitySnapshotJson({
    realityMarriage: null,
    realityKids: null,
    realityJob: "재직 중(정규직)",
    realityLove: null,
    realityInterest: JSON.stringify(["재물", "사업"]),
  });
  assert(typeof snap1 === "string", "job + interest만 있어도 스냅샷 생성됨(not null)");
  const parsed1 = JSON.parse(snap1 ?? "{}");
  assert(parsed1.job === "재직 중(정규직)", `job 값 정확히 보존 (실제: ${parsed1.job})`);
  assert(parsed1.marriage === null, "채워지지 않은 marriage는 null로 보존");
  assert(
    Array.isArray(parsed1.interest) && parsed1.interest.length === 2,
    `interest 배열 2건 파싱됨 (실제: ${JSON.stringify(parsed1.interest)})`,
  );

  // ─────────────────────────────────────────────────────────
  // TEST 3: 깨진 realityInterest JSON → 크래시 없이 안전 무시
  // ─────────────────────────────────────────────────────────
  console.log("\nTEST 3: realityInterest가 깨진 JSON이어도 크래시 없이 안전 처리");
  const snap2 = buildOwnerRealitySnapshotJson({
    realityMarriage: "기혼",
    realityKids: null,
    realityJob: null,
    realityLove: null,
    realityInterest: "{not-valid-json",
  });
  assert(typeof snap2 === "string", "깨진 interest JSON이어도 marriage가 있으므로 스냅샷은 생성됨");
  const parsed2 = JSON.parse(snap2 ?? "{}");
  assert(parsed2.marriage === "기혼", "marriage는 정상 보존");
  assert(parsed2.interest === null, "깨진 interest JSON은 안전하게 null 처리(크래시 없음)");

  // interest가 문자열 배열이 아닌 경우(예: 숫자 배열)도 안전 필터링
  const snap2b = buildOwnerRealitySnapshotJson({
    realityMarriage: null,
    realityKids: null,
    realityJob: null,
    realityLove: null,
    realityInterest: JSON.stringify([1, 2, "재물", "", "   "]),
  });
  const parsed2b = JSON.parse(snap2b ?? "{}");
  assert(
    Array.isArray(parsed2b.interest) && parsed2b.interest.length === 1 && parsed2b.interest[0] === "재물",
    `숫자/빈 문자열 섞인 interest 배열에서 유효한 문자열만 필터링 (실제: ${JSON.stringify(parsed2b.interest)})`,
  );

  // ─────────────────────────────────────────────────────────
  // TEST 4: 8개 분야 화이트리스트 — love/marriage/wealth/business/family는
  // 엔트리 반환, intimacy/persona/friend는 항상 빈 배열
  // ─────────────────────────────────────────────────────────
  console.log("\nTEST 4: 8개 분야 화이트리스트 적용 검증");
  const fullProfile = {
    realityMarriage: "기혼 3년차",
    realityKids: "자녀 1명",
    realityJob: "자영업",
    realityLove: "연애 중",
    realityInterest: JSON.stringify(["결혼", "재물", "사업", "가족", "건강"]),
  };
  const fullSnapshotJson = buildOwnerRealitySnapshotJson(fullProfile);
  assert(typeof fullSnapshotJson === "string", "풀 프로필 → 스냅샷 정상 생성");

  const NO_REFLECTION: GunghapCategoryId[] = ["intimacy", "persona", "friend"];
  const HAS_REFLECTION: GunghapCategoryId[] = ["love", "marriage", "wealth", "business", "family"];

  for (const cat of GUNGHAP_CATEGORY_ORDER) {
    const entries = buildGunghapRealityDigestEntries(fullSnapshotJson, cat);
    if (NO_REFLECTION.includes(cat)) {
      assert(entries.length === 0, `[${cat}] 반영 없음 분야는 항상 빈 배열 (실제 ${entries.length}건)`);
    } else if (HAS_REFLECTION.includes(cat)) {
      assert(entries.length > 0, `[${cat}] 반영 대상 분야는 풀 프로필일 때 엔트리 1건 이상 (실제 ${entries.length}건)`);
    }
  }

  // love 분야 — "연애 상태" 라벨만 포함되고 marriage/kids는 절대 섞이지 않음
  const loveEntries = buildGunghapRealityDigestEntries(fullSnapshotJson, "love");
  assert(
    loveEntries.length === 1 && loveEntries[0].label === "연애 상태" && loveEntries[0].value === "연애 중",
    `love 분야는 오직 "연애 상태" 1건만 (실제: ${JSON.stringify(loveEntries)})`,
  );
  assert(
    !loveEntries.some((e) => e.label === "결혼 상태" || e.label === "자녀 여부"),
    "love 분야에 marriage/kids 라벨이 절대 섞이지 않음(모순 방지 원칙)",
  );

  // family 분야 — marriage + kids + interest(가족/건강 관련만)
  const familyEntries = buildGunghapRealityDigestEntries(fullSnapshotJson, "family");
  const familyLabels = familyEntries.map((e) => e.label).sort();
  assert(
    JSON.stringify(familyLabels) === JSON.stringify(["결혼 상태", "관심 분야", "자녀 여부"].sort()),
    `family 분야는 결혼/자녀/관심분야 3종 (실제: ${JSON.stringify(familyLabels)})`,
  );
  const familyInterestEntry = familyEntries.find((e) => e.label === "관심 분야");
  assert(
    familyInterestEntry?.value === "가족, 건강",
    `family의 interest는 "가족","건강"만 (재물/사업/결혼은 무관하므로 제외) (실제: ${familyInterestEntry?.value})`,
  );

  // ─────────────────────────────────────────────────────────
  // TEST 5: interest 연관성 필터링(INTEREST_RELEVANCE) — 분야와 무관한
  // 관심사는 그 분야 프롬프트에 노출되지 않음
  // ─────────────────────────────────────────────────────────
  console.log("\nTEST 5: 관심분야(interest) 연관성 필터링 검증");
  const wealthEntries = buildGunghapRealityDigestEntries(fullSnapshotJson, "wealth");
  const wealthInterest = wealthEntries.find((e) => e.label === "관심 분야");
  assert(
    wealthInterest?.value === "재물",
    `wealth 분야 interest는 "재물"만 남음(결혼/사업/가족/건강은 무관하므로 제외) (실제: ${wealthInterest?.value})`,
  );

  const businessEntries = buildGunghapRealityDigestEntries(fullSnapshotJson, "business");
  const businessInterest = businessEntries.find((e) => e.label === "관심 분야");
  assert(
    businessInterest?.value === "사업",
    `business 분야 interest는 "사업"만 남음 (실제: ${businessInterest?.value})`,
  );

  // interest가 연관성 없는 항목만 체크된 경우 → "관심 분야" 엔트리 자체가 안 붙음
  const irrelevantInterestOnlySnapshot = buildOwnerRealitySnapshotJson({
    realityMarriage: null,
    realityKids: null,
    realityJob: "재직 중",
    realityLove: null,
    realityInterest: JSON.stringify(["건강"]), // wealth/business와 무관
  });
  const wealthEntries2 = buildGunghapRealityDigestEntries(irrelevantInterestOnlySnapshot, "wealth");
  assert(
    !wealthEntries2.some((e) => e.label === "관심 분야"),
    "wealth와 무관한 관심사(건강)만 있으면 '관심 분야' 엔트리 자체가 생략됨",
  );
  assert(
    wealthEntries2.some((e) => e.label === "직업 상태"),
    "job 필드는 interest와 무관하게 그대로 반영됨",
  );

  // ─────────────────────────────────────────────────────────
  // TEST 6: 스냅샷 JSON 자체가 깨져 있어도(오염 데이터) 크래시 없이 []
  // ─────────────────────────────────────────────────────────
  console.log("\nTEST 6: 스냅샷 JSON 파싱 실패 시 크래시 없이 빈 배열 반환(오염 데이터 방어)");
  const brokenEntries = buildGunghapRealityDigestEntries("{this is not json}", "love");
  assert(Array.isArray(brokenEntries) && brokenEntries.length === 0, "깨진 JSON → 빈 배열(크래시 없음)");

  // ─────────────────────────────────────────────────────────
  // TEST 7: snapshotJson이 null/undefined → 즉시 빈 배열
  // ─────────────────────────────────────────────────────────
  console.log("\nTEST 7: snapshotJson 자체가 null/undefined면 즉시 빈 배열([])");
  assert(buildGunghapRealityDigestEntries(null, "love").length === 0, "snapshotJson=null → []");
  assert(buildGunghapRealityDigestEntries(undefined, "marriage").length === 0, "snapshotJson=undefined → []");

  // ─────────────────────────────────────────────────────────
  // TEST 8: getRealityFieldsForCategory 일관성 — GUNGHAP_REALITY_WHITELIST와 동일
  // ─────────────────────────────────────────────────────────
  console.log("\nTEST 8: getRealityFieldsForCategory()가 화이트리스트 원본과 1:1 일치");
  for (const cat of GUNGHAP_CATEGORY_ORDER) {
    const viaFn = getRealityFieldsForCategory(cat);
    const viaMap = GUNGHAP_REALITY_WHITELIST[cat];
    assert(
      JSON.stringify(viaFn) === JSON.stringify(viaMap),
      `[${cat}] getRealityFieldsForCategory() === GUNGHAP_REALITY_WHITELIST[${cat}]`,
    );
  }
  // 8개 분야가 전부 화이트리스트에 정의되어 있는지(누락 분야 없음)
  assert(
    GUNGHAP_CATEGORY_ORDER.every((cat) => Array.isArray(GUNGHAP_REALITY_WHITELIST[cat])),
    "8개 분야 전부 화이트리스트에 정의됨(undefined 누락 없음)",
  );

  // ─────────────────────────────────────────────────────────
  // 결과 요약
  // ─────────────────────────────────────────────────────────
  console.log("\n=== 테스트 종료 ===");
  if (failed) {
    console.error("❌ 일부 테스트 실패");
    process.exitCode = 1;
  } else {
    console.log("✅ 전체 테스트 통과");
  }
}

main();
