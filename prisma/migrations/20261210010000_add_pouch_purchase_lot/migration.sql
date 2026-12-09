-- [귀인지도 유료/무료 복주머니 분리 — 2026-12]
--
-- [배경] 이 프로젝트는 기존에도 마이그레이션 이력과 dev.db 실제 스키마
-- 사이에 광범위한 drift가 있다(schema.prisma의 LuckPouchWallet/
-- LuckPouchHistory 모델 위 주석 및 20261118090000 마이그레이션 주석에
-- 동일 사례 기록됨 — `prisma migrate dev`가 "SQLite 개발 DB 전체 리셋
-- 필요"를 요구하여 reset 대신 수기 마이그레이션 작성 + 수동 적용 +
-- `prisma migrate resolve --applied`로 이력만 기록하는 전례가 있다).
-- 이번 신규 테이블 추가도 동일한 안전한 방식을 따른다 — 기존 테이블/
-- 데이터는 전혀 건드리지 않고 신규 테이블만 ADD ONLY 한다.
--
-- [내용] PouchPurchaseLot — 복주머니 구매 건(lot)별 잔량 추적 테이블.
-- 구매(iap_pack_purchase)/구독지급(iap_sub_grant) 시 1건씩 생성되고,
-- spendLuckPouch가 유료분을 차감할 때 remaining_amount가 줄어든다.
-- purchased_at + 7일 = expires_at(환불 가능 기한)이며, 기존 데이터
-- 이관은 하지 않는다(미출시 상태 전제, 대표 승인 완료).
CREATE TABLE "pouch_purchase_lots" (
    "id" INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    "user_id" INTEGER NOT NULL,
    "payment_id" INTEGER,
    "source_type" TEXT NOT NULL,
    "purchased_amount" INTEGER NOT NULL,
    "remaining_amount" INTEGER NOT NULL,
    "purchased_at" DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "expires_at" DATETIME NOT NULL,
    "created_at" DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" DATETIME NOT NULL,
    CONSTRAINT "pouch_purchase_lots_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users" ("id") ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT "pouch_purchase_lots_payment_id_fkey" FOREIGN KEY ("payment_id") REFERENCES "payments" ("id") ON DELETE SET NULL ON UPDATE CASCADE
);

CREATE INDEX "pouch_purchase_lots_user_id_expires_at_idx" ON "pouch_purchase_lots"("user_id", "expires_at");
CREATE INDEX "pouch_purchase_lots_payment_id_idx" ON "pouch_purchase_lots"("payment_id");
