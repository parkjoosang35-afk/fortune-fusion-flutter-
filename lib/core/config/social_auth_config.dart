/// [카카오/구글 간편로그인] Firebase/카카오 디벨로퍼스 콘솔에서 발급받은
/// 앱 식별 키 모음.
///
/// [배경] admob_ad_ids.dart와 동일한 패턴으로, 콘솔에서 발급된 고정 값들을
/// 한곳에 모아 관리한다. 이 값들은 "비밀키"가 아니라 클라이언트(앱)에
/// 공개적으로 포함되는 식별자들이다(실제 인증/검증은 서버(admin_web)가
/// 액세스 토큰/ID 토큰을 다시 각 사(구글/카카오) API로 검증하는 방식이라,
/// 이 키들만으로 로그인이 위조되지 않는다).
///
/// [운영 전환 시] 배포용 keystore(release-key.jks)가 바뀌면 SHA-1도 바뀌므로,
/// 구글 Firebase 콘솔 + 카카오 디벨로퍼스 콘솔 양쪽에 새 SHA-1/키 해시를
/// 다시 등록하고 google-services.json도 재다운로드해야 한다.
class SocialAuthConfig {
  SocialAuthConfig._();

  /// 구글 로그인 Web Client ID (Firebase 콘솔 > google-services.json의
  /// oauth_client 중 client_type: 3 항목). google_sign_in 패키지가
  /// 서버 인증용 ID 토큰을 발급받으려면 serverClientId로 이 값이 필요하다.
  static const String googleWebClientId =
      '29545196276-5udpd2jkpdvu2jetj0tjc5bb81e8alg6.apps.googleusercontent.com';

  /// 카카오 네이티브 앱 키(카카오 디벨로퍼스 > 앱 > 플랫폼 키 > 네이티브
  /// 앱 키). kakao_flutter_sdk_user 초기화 및 AndroidManifest.xml의
  /// 리다이렉트 스킴(kakao{네이티브앱키}://oauth)에 사용된다.
  static const String kakaoNativeAppKey = '6372a58baa9ce5d09bcc7edf0d38fc75';

  /// [웹 소셜로그인 활성화] 카카오 JavaScript 키(카카오 디벨로퍼스 > 앱 >
  /// 플랫폼 키 > JavaScript 키). 네이티브 앱 키와는 별개의 값이며,
  /// kakao_flutter_sdk_common의 `KakaoSdk.appKey`는 웹 플랫폼에서 이 값을
  /// 사용한다(kIsWeb ? javaScriptAppKey : nativeAppKey).
  ///
  /// 카카오 디벨로퍼스 > 귀인지도(App ID 1571801) > 플랫폼 키 > JavaScript
  /// 키(Default JS Key)에서 발급받은 값. Web 플랫폼(사이트 도메인
  /// `https://sintong.kr`) 등록 후 발급됨.
  ///
  /// ⚠️ TODO(운영자 조치 필요): 카카오 로그인 > Redirect URI에
  /// `https://sintong.kr/app/`(또는 실제 배포 경로)가 등록되어 있는지
  /// 별도로 확인이 필요하다(카카오계정 로그인 팝업 완료 후 리다이렉트에
  /// 필요할 수 있음).
  static const String kakaoJavaScriptAppKey =
      '76a00e4de08a24efb9a944d81ad9f19f';

  /// [네이버 간편가입 연동 — 2026-12] 네이버 개발자센터(developers.naver.com)
  /// > 내 애플리케이션 > 귀인지도 > 개요 탭에서 발급받는 Client ID.
  /// Client Secret은 절대 여기(클라이언트 코드)에 두지 않는다 — APK를
  /// 디컴파일하면 이 파일 안의 상수는 누구나 볼 수 있으므로, 인가코드→
  /// 액세스토큰 교환에 필요한 Secret은 서버(admin_web .env의
  /// NAVER_CLIENT_SECRET)에만 존재한다. 이 ID 값 자체는 OAuth 흐름을
  /// "시작"하는 데만 쓰이고(authorize URL의 client_id 파라미터), 그 자체로
  /// 로그인을 위조할 수 없다(구글/카카오 키들과 동일한 성격 — 클래스
  /// 상단 주석 참고).
  ///
  /// [2026-12 발급 완료] 네이버 개발자센터 > 귀인지도 애플리케이션 >
  /// 개요 탭에서 발급받은 실제 Client ID.
  static const String naverClientId = 'xOGs6ZWk_1S78jQapFOp';

  /// [네이버 간편가입 연동 — 2차 수정, 커스텀 스킴 폐기] 네이버 개발자센터의
  /// Callback URL 필드는 http(s) URL만 허용한다(커스텀 스킴 등록 시도가
  /// disp_stat=207 에러를 유발함을 실제로 확인 — social_auth_service.dart
  /// signInWithNaver() 주석 참고). 그래서 Android에서도 커스텀 스킴 대신
  /// Android App Links(Digital Asset Links로 검증된 https 리다이렉트를
  /// Auth Tab이 가로채는 방식)를 사용한다. 이 두 값은
  /// `https://sintong.kr/.well-known/assetlinks.json`에 등록된
  /// com.fortunefusion.fortune 패키지 매핑과 AndroidManifest.xml의
  /// flutter_web_auth_2 CallbackActivity intent-filter(android:host /
  /// android:pathPrefix)에 정확히 일치해야 한다.
  static const String naverHttpsCallbackHost = 'sintong.kr';
  static const String naverHttpsCallbackPath = '/app/naver-callback.html';
}
