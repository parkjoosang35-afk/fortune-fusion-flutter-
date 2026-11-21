-- S5 경제 — "동일 결제 중복 처리 방지"(대표님 3차 판정). 맡기기(entrust)는 같은 걸
-- 여러 번 사는 게 정상 흐름이라 @@unique(userId,...) 제약으로 중복을 막을 수 없다 —
-- 버튼 연타/네트워크 재전송으로 인한 이중 결제를 막기 위해 클라이언트(pay_screen.dart
-- `_oid`)가 생성한 주문번호를 멱등키로 저장한다(app3/flow.js API.once(reqId,fn) 1:1
-- 설계, admin_web의 BokjuCouponRedemption.requestId/OpenPassAdRewardLog.idempotencyKey
-- 선례와 동일 패턴). 캐릭터/아이템/옷 보유 테이블에도 일관성 있게 같은 컬럼을 추가한다
-- (이미 @@unique([userId,...])가 있어 중복 적립 위험은 없지만, 재전송 시 에러 대신
-- 최초 성공 결과를 그대로 돌려주기 위함).
ALTER TABLE "wish_room_entrusts" ADD COLUMN "idempotency_key" TEXT;
CREATE UNIQUE INDEX "wish_room_entrusts_idempotency_key_key" ON "wish_room_entrusts"("idempotency_key");

ALTER TABLE "wish_room_characters_owned" ADD COLUMN "idempotency_key" TEXT;
CREATE UNIQUE INDEX "wish_room_characters_owned_idempotency_key_key" ON "wish_room_characters_owned"("idempotency_key");

ALTER TABLE "wish_room_items_owned" ADD COLUMN "idempotency_key" TEXT;
CREATE UNIQUE INDEX "wish_room_items_owned_idempotency_key_key" ON "wish_room_items_owned"("idempotency_key");

ALTER TABLE "wish_room_outfits_owned" ADD COLUMN "idempotency_key" TEXT;
CREATE UNIQUE INDEX "wish_room_outfits_owned_idempotency_key_key" ON "wish_room_outfits_owned"("idempotency_key");
