-- [귀인지도 1회용 초대 토큰 + 복주머니 리퍼럴 보상 — Plan B, 2026-12]
--
-- [배경] 이 프로젝트는 기존에도 마이그레이션 이력과 dev.db 실제 스키마
-- 사이에 광범위한 drift가 있다(20261210010000_add_pouch_purchase_lot,
-- 20261211010000_add_dowanyeo_report_job와 동일 사례). `prisma migrate dev`가
-- "SQLite 개발 DB 전체 리셋 필요"를 요구하여 reset 대신 수기 마이그레이션
-- 작성 + 수동 적용 + `prisma migrate resolve --applied`로 이력만 기록하는
-- 전례를 그대로 따른다 — 기존 테이블/데이터는 전혀 건드리지 않고 신규
-- 테이블만 ADD ONLY 한다.
--
-- [내용]
-- 1) guinji_invite — 귀인지도 영구 지도(guinji_map)의 "1회용 공유 티켓"
--    레이어. 소유자가 공유할 때마다 새 토큰 발급, 게스트 참여 완료 시
--    status=used로 잠김(궁합지도 gunghap_invite와 동일 설계 철학).
-- 2) invite_reward_claims — "초대 링크를 통한 설치+가입"에만 지급되는
--    복주머니 1000개 리퍼럴 보상 클레임(귀인지도/궁합지도 공용, 다형성
--    source_type/source_id 참조라 FK 없음).

CREATE TABLE "guinji_invite" (
    "id" INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    "map_id" INTEGER NOT NULL,
    "token" TEXT NOT NULL,
    "status" TEXT NOT NULL DEFAULT 'active',
    "token_issued_at" DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "used_at" DATETIME,
    "revoked_at" DATETIME,
    "expires_at" DATETIME,
    "created_at" DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" DATETIME NOT NULL,
    CONSTRAINT "guinji_invite_map_id_fkey" FOREIGN KEY ("map_id") REFERENCES "guinji_map" ("id") ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE UNIQUE INDEX "guinji_invite_token_key" ON "guinji_invite"("token");
CREATE INDEX "guinji_invite_map_id_status_idx" ON "guinji_invite"("map_id", "status");

CREATE TABLE "invite_reward_claims" (
    "id" INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    "claim_token" TEXT NOT NULL,
    "source_type" TEXT NOT NULL,
    "source_id" INTEGER NOT NULL,
    "inviter_user_id" INTEGER NOT NULL,
    "reward_amount" INTEGER NOT NULL DEFAULT 1000,
    "status" TEXT NOT NULL DEFAULT 'ISSUED',
    "issued_at" DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "expires_at" DATETIME NOT NULL,
    "claimed_at" DATETIME,
    "claimed_user_id" INTEGER,
    "issued_ip" TEXT,
    "claimed_ip" TEXT,
    "created_at" DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" DATETIME NOT NULL
);

CREATE UNIQUE INDEX "invite_reward_claims_claim_token_key" ON "invite_reward_claims"("claim_token");
CREATE INDEX "invite_reward_claims_inviter_user_id_status_idx" ON "invite_reward_claims"("inviter_user_id", "status");
CREATE INDEX "invite_reward_claims_claimed_user_id_idx" ON "invite_reward_claims"("claimed_user_id");
CREATE INDEX "invite_reward_claims_source_type_source_id_idx" ON "invite_reward_claims"("source_type", "source_id");
