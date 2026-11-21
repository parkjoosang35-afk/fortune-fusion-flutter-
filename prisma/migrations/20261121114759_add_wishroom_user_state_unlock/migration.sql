-- 열림(unlock) 상태 방 단위 → 사용자 단위 전환 — 대표님 4-B 후속 판정(CHECKLIST.md
-- "잠금은 사용자 단위, 새 소원에서도 유지"). 매핑표 00-C UNLOCK SPEC "새 소원을
-- 시작해도 이미 열린 기능은 다시 잠그지 않습니다".
-- WishRoom(방 단위)의 unlocked_json/last_unlock_ack_day는 그대로 두고(레거시 호환,
-- 데이터 삭제 금지 원칙), WishRoomUserState(사용자 단위)에 동일한 의미의 컬럼을
-- 새로 추가한다. 새 컬럼은 전부 NULL(= "아직 아무것도 ack한 적 없음")로 시작한다.
ALTER TABLE "wish_room_user_states" ADD COLUMN "unlocked_json" TEXT;
ALTER TABLE "wish_room_user_states" ADD COLUMN "last_unlock_ack_day" TEXT;
