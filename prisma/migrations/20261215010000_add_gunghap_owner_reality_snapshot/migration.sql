-- Stage 4: 궁합지도 서사 레이어 현실정보 반영 — 생성 시점 1회 스냅샷 컬럼 추가(ADD-only).
ALTER TABLE "gunghap_invite" ADD COLUMN "owner_reality_snapshot_json" TEXT;
ALTER TABLE "gunghap_pair_result" ADD COLUMN "owner_reality_snapshot_json" TEXT;
