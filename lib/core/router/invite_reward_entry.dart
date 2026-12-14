import 'package:flutter/foundation.dart' show kIsWeb;

/// [1000 복주머니 초대 보상 — 설치유도 클레임 토큰]
///
/// admin_web 초대장 랜딩 페이지(`/g/{token}`, `/gh/{token}`)의 "내 지도
/// 만들기" 버튼은 `withClaimToken()`(admin_web `make-my-map-button.tsx`)을
/// 통해 `https://sintong.kr/app/?ic={claimToken}#/guinji` 형태로 이 앱을
/// 연다. 이 헬퍼는 그 `ic` 쿼리파라미터만 읽어 반환한다.
///
/// [왜 fragment가 아니라 query인가 — `web_share_entry.dart`와의 차이]
/// 이 앱은 hash 기반 라우팅을 쓰므로(`#/...`) 내부 네비게이션 경로는
/// fragment에 있다. 하지만 브라우저는 `?a=1#/b`처럼 쿼리를 해시보다
/// 앞에 둔 URL에서도 `Uri.base.queryParameters`로 쿼리를 정상적으로
/// 파싱한다 — 반대로 해시 "뒤"에 쿼리를 붙이면(`#/b?a=1`) 그 조각은
/// fragment 문자열의 일부로 흡수되어 `queryParameters`에 잡히지 않는다.
/// admin_web 쪽이 의도적으로 `ic`를 해시 앞에 두는 이유가 바로 이것이며
/// (`withClaimToken()` 주석 참고), 이 리더도 그 규약에 맞춰
/// `Uri.base.queryParameters['ic']`만 읽는다.
///
/// [저장 전용 — 네비게이션 목적지 아님] `webShareEntryRouteFromUrl()`은
/// 읽은 값을 "이동할 라우트"로 바로 쓰지만, 이 토큰은 라우트가 아니라
/// "나중(회원가입 성공 시점)에 쓸 데이터"이므로 `PendingInviteRewardStore`
/// 에 저장만 해 둔다(소비는 `auth_provider.dart`의 signup/loginWithSocial
/// 성공 분기).
///
/// [비웹 플랫폼 영향 없음] APK/iOS에서는 [kIsWeb] 가드로 항상 null —
/// 이 보상은 "앱을 설치해 가입"하는 설치유도 전제이므로 애초에 이미
/// 설치된 앱(네이티브)에서는 이 경로로 들어올 일이 없다.
String? inviteRewardClaimTokenFromUrl() {
  if (!kIsWeb) return null;
  final token = Uri.base.queryParameters['ic'];
  if (token == null || token.trim().isEmpty) return null;
  return token.trim();
}
