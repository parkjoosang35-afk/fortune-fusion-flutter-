-- [귀인지도 Google Play Billing 실연동 — 2026-11-26]
-- ADD-only 수동 마이그레이션. 기존 테이블/컬럼은 전혀 변경하지 않는다.
-- 1) subscription_plans에 google_play_product_id(UNIQUE, nullable) 추가.
-- 2) pouch_products(복주머니 일회성 충전상품 카탈로그) 신규 테이블 생성.

ALTER TABLE "subscription_plans" ADD COLUMN "google_play_product_id" TEXT;
CREATE UNIQUE INDEX "subscription_plans_google_play_product_id_key" ON "subscription_plans"("google_play_product_id");

CREATE TABLE "pouch_products" (
    "id" INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    "client_id" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "base_amount" INTEGER NOT NULL,
    "bonus_amount" INTEGER NOT NULL DEFAULT 0,
    "price_krw" INTEGER NOT NULL,
    "tag" TEXT,
    "sort_order" INTEGER NOT NULL DEFAULT 0,
    "is_active" BOOLEAN NOT NULL DEFAULT true,
    "google_play_product_id" TEXT,
    "created_at" DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" DATETIME NOT NULL,
    "deleted_at" DATETIME,
    "created_by" TEXT,
    "updated_by" TEXT
);
CREATE UNIQUE INDEX "pouch_products_client_id_key" ON "pouch_products"("client_id");
CREATE UNIQUE INDEX "pouch_products_google_play_product_id_key" ON "pouch_products"("google_play_product_id");
CREATE INDEX "pouch_products_is_active_sort_order_idx" ON "pouch_products"("is_active", "sort_order");
