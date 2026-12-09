// [콘텐츠 이용료 관리자 설정 — 2026-12 신설] content-price-meta.ts
// 화이트리스트에 등록된 콘텐츠 중 아직 point_policies에 없는 항목을
// 기본값(코드 하드코딩 fallback과 동일한 값)으로 최초 1회 생성한다.
// 특히 "gunghap_detail_unlock"(궁합지도 100P)과 "premium_saju_v3"
// (귀인지도 정통종합사주, 임시 990P)를 이 시드로 최초 등록한다.
//
// [실행] npx tsx prisma/seed_content_prices_init.ts
import "dotenv/config";
import { PrismaClient } from "../src/generated/prisma/client";
import { PrismaBetterSqlite3 } from "@prisma/adapter-better-sqlite3";
import { CONTENT_PRICE_META } from "../src/lib/content-price-meta";

const adapter = new PrismaBetterSqlite3({
  url: process.env.DATABASE_URL ?? "file:./prisma/dev.db",
});
const prisma = new PrismaClient({ adapter });

async function main() {
  console.log("=== [콘텐츠 이용료] point_policies 초기 시딩 시작 ===");
  let created = 0;
  let skipped = 0;
  for (const meta of CONTENT_PRICE_META) {
    const existing = await prisma.pointPolicy.findUnique({ where: { sourceType: meta.sourceType } });
    if (existing) {
      skipped++;
      continue;
    }
    await prisma.pointPolicy.create({
      data: {
        sourceType: meta.sourceType,
        amount: meta.defaultAmount,
        dailyLimit: meta.defaultDailyLimit,
        isActive: true,
        createdBy: "system_content_price_init",
        updatedBy: "system_content_price_init",
      },
    });
    created++;
    console.log(`  + 생성: ${meta.sourceType} (${meta.label}) = ${meta.defaultAmount}P`);
  }
  console.log(`=== 완료: ${created}건 생성, ${skipped}건 기존 skip ===`);
}

main()
  .catch((e) => {
    console.error(e);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
