/// [1000 복주머니 초대 보상 — 설치유도 클레임 토큰] admin_web의 초대장
/// (`/g/{token}` 귀인지도, `/gh/{token}` 궁합) 랜딩 페이지에서 "내 지도
/// 만들기" 버튼을 누르면, 서버가 이미 발급해 둔 `InviteRewardClaim.claimToken`
/// 을 URL 쿼리파라미터 `ic`로 붙여 이 앱(`https://sintong.kr/app/?ic={token}
/// #/guinji`)으로 돌려보낸다(admin_web `make-my-map-button.tsx`
/// `withClaimToken()` 참고 — 해시(`#`) 라우팅과 충돌하지 않도록 쿼리를
/// 해시보다 앞에 둔다).
///
/// 이 저장소는 그 토큰을 앱 부팅(스플래시) 시점에 1회 읽어 임시
/// 보관했다가, 실제 회원가입/소셜 신규가입이 성공하는 시점에 꺼내어
/// 서버로 `inviteClaimToken`으로 전달한다 — 이미 발급된 claim을
/// "소비"하는 것은 전적으로 서버(`auth/signup`, `auth/social-login`)의
/// 책임이며, 이 클래스는 단지 URL에서 화면 전환(회원가입 완료)까지
/// 토큰이 유실되지 않도록 중계만 한다.
///
/// [다른 Pending*Store와 동일한 최소 패턴] `PendingBokjuCouponStore` 등과
/// 완전히 동일한 static 클래스 + save/consume(1회성 read+clear)/clear
/// 구조를 그대로 따른다.
class PendingInviteRewardStore {
  PendingInviteRewardStore._();

  static String? _claimToken;

  static void save(String claimToken) {
    _claimToken = claimToken;
  }

  /// 저장된 클레임 토큰을 꺼내면서 동시에 비운다(1회성 소비 — 중복 전송
  /// 방지). 대기 중인 토큰이 없으면 null을 반환한다.
  static String? consume() {
    final token = _claimToken;
    _claimToken = null;
    return token;
  }

  static void clear() {
    _claimToken = null;
  }
}
