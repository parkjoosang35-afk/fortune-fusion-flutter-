// [귀인지도 Google Play Billing 실연동 — 2026-11-26] pouch_products 초기
// 시드. Flutter 쪽 pouch_pay_catalog.dart의 kPouchPacks 6종을 1:1 그대로
// 옮긴다(clientId를 기존 id와 동일하게 맞춰 Flutter 쪽 하위호환 유지).
// 이미 데이터가 있으면 아무것도 하지 않는다(중복 실행 안전).
import { prisma } from "../src/lib/db";

async function main() {
  const count = await prisma.pouchProduct.count();
  if (count > 0) {
    console.log(`이미 ${count}건 존재 — 시드 건너뜀`);
    return;
  }

  const packs = [
    { clientId: "p100", name: "한 줌", baseAmount: 100, bonusAmount: 0, priceKrw: 1000, tag: null, sortOrder: 1 },
    { clientId: "p300", name: "한 아름", baseAmount: 300, bonusAmount: 15, priceKrw: 3000, tag: null, sortOrder: 2 },
    { clientId: "p500", name: "한 바구니", baseAmount: 500, bonusAmount: 50, priceKrw: 5000, tag: null, sortOrder: 3 },
    { clientId: "p1000", name: "한 꾸러미", baseAmount: 1000, bonusAmount: 150, priceKrw: 10000, tag: "가장 많이 담아요", sortOrder: 4 },
    { clientId: "p3000", name: "한 궤짝", baseAmount: 3000, bonusAmount: 600, priceKrw: 30000, tag: null, sortOrder: 5 },
    { clientId: "p5000", name: "곳간 하나", baseAmount: 5000, bonusAmount: 1250, priceKrw: 50000, tag: "가장 넉넉해요", sortOrder: 6 },
  ];

  for (const p of packs) {
    await prisma.pouchProduct.create({
      data: { ...p, isActive: true, createdBy: "system_seed", updatedBy: "system_seed" },
    });
  }
  console.log(`${packs.length}건 시드 완료`);
}

main()
  .catch((e) => {
    console.error(e);
    process.exit(1);
  })
  .finally(() => prisma.$disconnect());
