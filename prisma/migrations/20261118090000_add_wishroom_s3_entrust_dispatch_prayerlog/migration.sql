-- [귀인지도 소원방 v5 S1/S2/S3 — 커밋 1738749a 포팅분]
--
-- [배경] 커밋 1738749a(2026-11-18)가 schema.prisma에 WishRoom.visitPolicy/
-- prayerStreak/unlockedJson/lastUnlockAckDay 필드와 신규 모델
-- WishRoomEntrust/WishRoomDispatch/WishRoomPrayerLog를 추가하고 로컬
-- 개발 DB(dev.db)에는 `prisma db push`로 즉시 반영했으나, 정식
-- `prisma migrate dev`를 거치지 않아 migrations/ 디렉터리에 이 변경사항을
-- 기록하는 마이그레이션 파일이 누락되어 있었다(2026-10-01
-- 20261001090000_add_wishroom_v26_tables 마이그레이션과 동일한 유형의
-- 누락 — 그때와 동일하게, 로컬 dev.db에 실제 적용되어 있는 CREATE TABLE/
-- ALTER TABLE/INDEX DDL을 그대로 캡처하여 운영에도 동일한 스키마가
-- 적용되도록 한다). 이 마이그레이션 이후 커밋들(f6b20531/fbadcc5b 등)이
-- 이 3개 테이블이 이미 존재한다는 전제로 컬럼을 추가하므로, 반드시 그
-- 전에 적용되어야 한다 — 기존 테이블/데이터는 전혀 건드리지 않는다
-- (ADD ONLY 원칙, wish_rooms는 컬럼 4개 추가만, 나머지는 신규 테이블).

-- ── wish_rooms: S1(기도 전환)·S2(날짜별 열림)·S3(방문정책) 컬럼 추가 ──
ALTER TABLE "wish_rooms" ADD COLUMN "visit_policy" TEXT NOT NULL DEFAULT 'ask';
ALTER TABLE "wish_rooms" ADD COLUMN "prayer_streak" INTEGER NOT NULL DEFAULT 0;
ALTER TABLE "wish_rooms" ADD COLUMN "unlocked_json" TEXT;
ALTER TABLE "wish_rooms" ADD COLUMN "last_unlock_ack_day" TEXT;

-- ── S3 신규: 수호자에게 맡기기(代願) ──
CREATE TABLE IF NOT EXISTS "wish_room_entrusts" (
    "id" INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    "room_id" INTEGER NOT NULL,
    "user_id" INTEGER NOT NULL,
    "guardian" TEXT NOT NULL,
    "days" INTEGER NOT NULL,
    "price" INTEGER NOT NULL,
    "start_day" INTEGER NOT NULL,
    "end_day" INTEGER NOT NULL,
    "status" TEXT NOT NULL DEFAULT 'active',
    "cancel_day" INTEGER,
    "refund" INTEGER,
    "acked_at" DATETIME,
    "created_at" DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" DATETIME NOT NULL,
    CONSTRAINT "wish_room_entrusts_room_id_fkey" FOREIGN KEY ("room_id") REFERENCES "wish_rooms" ("id") ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT "wish_room_entrusts_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users" ("id") ON DELETE RESTRICT ON UPDATE CASCADE
);
CREATE INDEX "wish_room_entrusts_room_id_status_idx" ON "wish_room_entrusts"("room_id", "status");
CREATE INDEX "wish_room_entrusts_user_id_status_idx" ON "wish_room_entrusts"("user_id", "status");

-- ── S3 신규: 찾아온 수호자 / 수호자 보내기(대신 기도) ──
CREATE TABLE IF NOT EXISTS "wish_room_dispatches" (
    "id" INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    "sender_user_id" INTEGER NOT NULL,
    "guardian" TEXT NOT NULL,
    "outfit" TEXT,
    "room_id" INTEGER NOT NULL,
    "days" INTEGER NOT NULL DEFAULT 1,
    "price" INTEGER NOT NULL DEFAULT 0,
    "start_day" INTEGER NOT NULL,
    "end_day" INTEGER NOT NULL,
    "status" TEXT NOT NULL DEFAULT 'praying',
    "anon" BOOLEAN NOT NULL DEFAULT false,
    "word" TEXT,
    "is_auto" BOOLEAN NOT NULL DEFAULT false,
    "is_reply" BOOLEAN NOT NULL DEFAULT false,
    "refund" INTEGER,
    "thanked_at" DATETIME,
    "sent_back_at" DATETIME,
    "acked_at" DATETIME,
    "created_at" DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" DATETIME NOT NULL,
    CONSTRAINT "wish_room_dispatches_sender_user_id_fkey" FOREIGN KEY ("sender_user_id") REFERENCES "users" ("id") ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT "wish_room_dispatches_room_id_fkey" FOREIGN KEY ("room_id") REFERENCES "wish_rooms" ("id") ON DELETE RESTRICT ON UPDATE CASCADE
);
CREATE INDEX "wish_room_dispatches_sender_user_id_start_day_idx" ON "wish_room_dispatches"("sender_user_id", "start_day");
CREATE INDEX "wish_room_dispatches_room_id_created_at_idx" ON "wish_room_dispatches"("room_id", "created_at");
CREATE INDEX "wish_room_dispatches_guardian_status_idx" ON "wish_room_dispatches"("guardian", "status");

-- ── S3 신규: 기도 일지(날짜별 기록) ──
CREATE TABLE IF NOT EXISTS "wish_room_prayer_logs" (
    "id" INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    "room_id" INTEGER NOT NULL,
    "day_idx" INTEGER NOT NULL,
    "date_key" TEXT NOT NULL,
    "who_prayed" TEXT NOT NULL,
    "created_at" DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "wish_room_prayer_logs_room_id_fkey" FOREIGN KEY ("room_id") REFERENCES "wish_rooms" ("id") ON DELETE RESTRICT ON UPDATE CASCADE
);
CREATE INDEX "wish_room_prayer_logs_room_id_date_key_idx" ON "wish_room_prayer_logs"("room_id", "date_key");
CREATE UNIQUE INDEX "wish_room_prayer_logs_room_id_day_idx_key" ON "wish_room_prayer_logs"("room_id", "day_idx");
