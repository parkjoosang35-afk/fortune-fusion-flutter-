import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:kakao_flutter_sdk_user/kakao_flutter_sdk_user.dart';
import '../../../core/config/social_auth_config.dart';

/// [로드맵④] 카카오/구글 SDK 호출을 캡슐화한 서비스.
///
/// login_screen.dart는 이 클래스가 반환하는 (provider, accessToken) 쌍만
/// AuthProvider.loginWithSocial()로 전달하면 된다 — 실제 토큰을 서버에
/// 보내 검증하는 책임은 AuthRepository/서버(admin_web)에 있다(이 클래스는
/// "로그인 위조"를 할 수 없고, 각 사 SDK가 정상 발급한 토큰만 받아온다).
///
/// 반환값이 null이면 "사용자가 취소함"을 의미하며(에러 아님), 호출부는
/// 조용히 아무 것도 하지 않아야 한다. 그 외 예외는 그대로 던져 호출부가
/// 사용자에게 실패를 안내하게 한다.
class SocialAuthResult {
  final String provider; // 'google' | 'kakao' | 'naver'
  final String accessToken;
  // [웹 소셜로그인 활성화] 구글 토큰의 종류. Android(APK)는 idToken을,
  // Web은 accessToken을 담아 보낸다(아래 signInWithGoogle() 주석 참고).
  // 서버(admin_web)의 /social-login이 이 값을 보고 검증 엔드포인트를
  // 분기한다. 카카오는 항상 'id_token'이 아니지만 애초에 서버가 이 필드를
  // 카카오에는 사용하지 않으므로 기본값을 넣어도 무해하다.
  final String tokenType; // 'id_token' | 'access_token'
  // [네이버 간편가입 연동] provider == 'naver'일 때만 채워진다. 네이버는
  // accessToken 필드에 "액세스 토큰"이 아니라 "인가 코드(authorization
  // code)"를 담아 보낸다(Client Secret이 필요한 코드→토큰 교환을 서버가
  // 대신 수행하기 때문 — social-auth-verify.ts의 exchangeNaverCodeForToken()
  // 참고). 그 교환에는 코드를 발급받을 때 사용한 redirect_uri가 정확히
  // 일치해야 하므로 함께 전달한다.
  final String? redirectUri;
  const SocialAuthResult(
    this.provider,
    this.accessToken, {
    this.tokenType = 'id_token',
    this.redirectUri,
  });
}

class SocialAuthService {
  SocialAuthService._();

  // [웹 소셜로그인 활성화] google_sign_in_web(GIS SDK 기반)은 Android와
  // 파라미터 지원이 다르다:
  //   - serverClientId: 웹에서는 지원되지 않는다. google_sign_in_web의
  //     initWithParams()가 `assert(params.serverClientId == null, ...)`로
  //     명시적으로 거부하므로, 웹에서 이 값을 넘기면 초기화 자체가
  //     실패한다(디버그 모드에서 assert 크래시, 릴리스에서도 사실상 로그인
  //     불가). 대신 웹은 clientId를 사용한다(OAuth Client ID는 Android와
  //     동일한 프로젝트의 "웹 애플리케이션" 타입 클라이언트 ID를 쓴다 —
  //     현재 SocialAuthConfig.googleWebClientId가 바로 그 값이라 그대로
  //     재사용 가능하다).
  //   - Android는 반대로 serverClientId를 써야 서버가 검증 가능한 ID
  //     토큰을 발급받을 수 있다(구글 공식 문서의 Android 표준 사용법).
  static final GoogleSignIn _googleSignIn = GoogleSignIn(
    serverClientId: kIsWeb ? null : SocialAuthConfig.googleWebClientId,
    clientId: kIsWeb ? SocialAuthConfig.googleWebClientId : null,
  );

  /// 구글 로그인 실행. 성공 시 (구글이 발급한 토큰, 토큰 종류)를 담아
  /// 반환, 사용자가 취소하면 null.
  ///
  /// [플랫폼별 분기 — 웹 소셜로그인 활성화]
  /// Android/iOS: `signIn()` → `idToken`을 그대로 서버로 보낸다(기존 동작
  /// 100% 유지 — APK는 이미 정상 동작 확인됨).
  /// Web: google_sign_in_web(새 GIS SDK 기반 구현)은 `signIn()`이
  /// deprecated이고, 정책상 idToken을 안정적으로 반환하지 않는다(사용자가
  /// One-Tap/자동 로그인 흐름을 타지 않으면 People API로 만든 synthetic
  /// 응답만 오고 idToken 필드가 비어있다 — 패키지 소스
  /// google_sign_in_web/lib/src/gis_client.dart의 `_computeUserDataForLastToken()`
  /// 참고). 그래서 웹에서는 `signIn()` 이후 `account.authentication`
  /// 대신 `GoogleSignInPlatform.instance.getTokens()`로 얻는 oauth2
  /// accessToken을 사용한다 — 이 accessToken은 GIS SDK가 안정적으로
  /// 채워주는 값이다.
  static Future<SocialAuthResult?> signInWithGoogle() async {
    final account = await _googleSignIn.signIn();
    if (account == null) return null; // 사용자가 취소

    if (kIsWeb) {
      final tokens = await GoogleSignInPlatform.instance.getTokens(
        email: account.email,
      );
      final accessToken = tokens.accessToken;
      if (accessToken == null) {
        throw Exception('구글 로그인 토큰을 가져오지 못했습니다. 다시 시도해 주세요.');
      }
      return SocialAuthResult(
        'google',
        accessToken,
        tokenType: 'access_token',
      );
    }

    final auth = await account.authentication;
    final idToken = auth.idToken;
    if (idToken == null) {
      throw Exception('구글 로그인 토큰을 가져오지 못했습니다. 다시 시도해 주세요.');
    }
    return SocialAuthResult('google', idToken);
  }

  /// 카카오 로그인 실행. 카카오톡 앱이 설치되어 있으면 카카오톡으로,
  /// 없으면 카카오계정(웹) 방식으로 자동 폴백한다. 성공 시 액세스 토큰을
  /// 반환, 사용자가 취소하면 null.
  ///
  /// [웹 로그인 실패 버그 수정 — sintong.kr/app 실사용자 재현]
  /// kakao_flutter_sdk_common의 웹 플러그인 구현(`isMobileDevice()`)은
  /// "카카오톡 앱이 실제로 설치되어 있는지"를 확인하는 게 아니라, 단순히
  /// User-Agent가 모바일 기기인지만 검사한다(kakao_flutter_sdk_plugin.dart
  /// `isKakaoTalkInstalled` case 참고). 그 결과 실제 모바일 브라우저에서는
  /// 카카오톡 미설치 여부와 무관하게 `isKakaoTalkInstalled()`가 항상
  /// `true`를 반환했고, 우리 코드가 이를 그대로 믿고
  /// `loginWithKakaoTalk()`(Android Intent로 카카오톡 앱을 직접 열어
  /// 앱→웹 콜백으로 돌아오는 네이티브 전용 흐름)를 호출했다. 이 흐름은
  /// 순수 웹 브라우저 탭 안에서는 앱이 콜백을 되돌려줄 경로가 없어
  /// 정상적으로 완료될 수 없고, 결국 "카카오 로그인 중 오류가
  /// 발생했습니다" 에러로 이어졌다(2026-09-10 sintong.kr/app 실사용자
  /// 재현 확인).
  ///
  /// [해결] 웹(kIsWeb)에서는 `isKakaoTalkInstalled()` 분기 자체를 건너뛰고
  /// 항상 `loginWithKakaoAccount()`(카카오 JS-SDK 팝업 방식,
  /// `CommonConstants.webAccountLoginRedirectUri = 'JS-SDK'`로 고정된
  /// redirectUri 사용)만 호출한다. 네이티브(Android/iOS) 앱은 기존 동작을
  /// 그대로 유지한다(이미 정상 동작 확인됨 — 건드리지 않음).
  ///
  /// [2차 수정 - 배포 빌드 캐시 문제] 위 수정 배포 후에도 동일 에러가
  /// 재현되어 추가 조사한 결과, 실제 원인은 `MissingPluginException`
  /// (getKaHeader on channel kakao_flutter_sdk_method_channel)이었다.
  /// `.dart_tool/flutter_build/`에 stale 캐시로 여러 개의
  /// `web_plugin_registrant.dart`가 존재했고, 그중 일부에 카카오 웹
  /// 플러그인 등록이 빠져 있어 최종 `main.dart.js`에 플러그인 코드 자체가
  /// 누락되었다. `.dart_tool` 전체 삭제 후 `flutter clean` → `pub get` →
  /// 클린 재빌드로 해결(2026-09-10). Playwright로 카카오 로그인 팝업이
  /// 실제 `accounts.kakao.com` 로그인 페이지까지 정상 도달함을 검증 완료.
  static Future<SocialAuthResult?> signInWithKakao() async {
    if (kIsWeb) {
      try {
        final token = await UserApi.instance.loginWithKakaoAccount();
        return SocialAuthResult('kakao', token.accessToken);
      } on KakaoClientException catch (e) {
        if (e.reason == ClientErrorCause.cancelled) return null; // 사용자가 취소
        rethrow;
      }
    }

    try {
      final installed = await isKakaoTalkInstalled();
      final OAuthToken token = installed
          ? await UserApi.instance.loginWithKakaoTalk()
          : await UserApi.instance.loginWithKakaoAccount();
      return SocialAuthResult('kakao', token.accessToken);
    } on KakaoClientException catch (e) {
      if (e.reason == ClientErrorCause.cancelled) return null; // 사용자가 취소
      rethrow;
    } on PlatformException catch (e) {
      // [폴백] 카카오톡 앱으로 로그인 도중 사용자가 카카오톡 내에서
      // 취소한 경우, 카카오계정(웹) 방식으로 한 번 더 시도한다(공식
      // SDK 문서 권장 패턴).
      if (e.code == 'CANCELED') return null;
      debugPrint('[SocialAuthService] 카카오톡 로그인 실패, 카카오계정으로 재시도 -> $e');
      try {
        final token = await UserApi.instance.loginWithKakaoAccount();
        return SocialAuthResult('kakao', token.accessToken);
      } on KakaoClientException catch (e2) {
        if (e2.reason == ClientErrorCause.cancelled) return null;
        rethrow;
      }
    }
  }

  /// [네이버 간편가입 연동 — 2026-12, 2차 수정] 네이버 로그인 실행.
  ///
  /// 네이버는 카카오/구글과 달리 Flutter에서 바로 액세스 토큰을 얻을 수
  /// 있는 네이티브 SDK가 없다 — 표준 OAuth2 "인가 코드(authorization
  /// code)" 플로우만 지원한다. 그래서 흐름이 다르다:
  ///   1) flutter_web_auth_2로 네이버 로그인 페이지(브라우저/Custom Tab)를
  ///      열고, 사용자가 로그인을 마치면 등록해둔 콜백 URL로 리다이렉트된
  ///      URL 전체를 받는다.
  ///   2) 그 URL의 쿼리 파라미터에서 `code`(인가 코드)와 `state`(CSRF 방지용
  ///      랜덤 토큰, 우리가 보낸 값과 일치하는지 검증)를 추출한다.
  ///   3) `code`는 "액세스 토큰이 아니라 액세스 토큰으로 교환해야 하는
  ///      값"이다. 그 교환에는 Client Secret이 필요한데, Secret을 이
  ///      클라이언트(APK)에 넣으면 디컴파일로 유출될 수 있으므로, 이
  ///      교환은 절대 여기서 하지 않고 서버(admin_web)에 그대로
  ///      위임한다(SocialAuthResult.redirectUri에 교환용 redirect_uri를
  ///      함께 담아 보냄 — social-auth-verify.ts의
  ///      exchangeNaverCodeForToken() 참고).
  ///
  /// [2차 수정 — 커스텀 스킴 폐기, https 콜백 단일화]
  /// 1차 구현에서는 Android에 `com.fortunefusion.fortune.naver://callback`
  /// 커스텀 스킴을 쓰려 했으나, 네이버 개발자센터의 "Callback URL" 필드는
  /// **http(s) URL만 허용**한다(공식 가이드: "서비스 URL: http://로
  /// 시작되는 ... URL을 입력합니다" — naver.github.io/naver-openapi-guide/
  /// appregister.html). 커스텀 스킴을 등록하려던 시도가 네이버 콘솔의
  /// "로그인 오픈 API 서비스 환경" 전체를 깨뜨려 disp_stat=207 에러로
  /// 이어졌다(실제 재현 확인, 2026-12-16).
  ///
  /// 그래서 플랫폼 불문하고 redirect_uri를 **항상 `https://<이 앱의
  /// 오리진>/app/naver-callback.html` 하나로 통일**한다(파일명이
  /// 하이픈인 이유: 네이버 콘솔에 실제 등록된 Callback URL 값이
  /// `naver-callback.html`이었고, redirect_uri는 등록값과 문자 단위로
  /// 정확히 일치해야 하기 때문 — social_auth_config.dart
  /// naverHttpsCallbackPath 참고):
  ///   - Web: `web/naver-callback.html`이 postMessage/localStorage로
  ///     opener에게 콜백 URL을 돌려준다(기존과 동일).
  ///   - Android(APK): flutter_web_auth_2 5.x의 Android App Links(Auth Tab)
  ///     기능을 사용한다 — `callbackUrlScheme: 'https'` +
  ///     `FlutterWebAuth2Options(httpsHost: SocialAuthConfig.
  ///     naverHttpsCallbackHost, httpsPath: SocialAuthConfig.
  ///     naverHttpsCallbackPath)`을 넘기면, 네이버 인증이 끝나고 이
  ///     https URL로 리다이렉트되는 순간 Android가 (Digital Asset
  ///     Links로 소유권이 검증된) 우리 앱을 직접 열어 URL을 가로챈다 —
  ///     실제로 naver-callback.html 페이지가 브라우저에 열리지 않는다
  ///     (OS가 네트워크 요청 전에 가로챔). 이 방식이 동작하려면
  ///     `https://sintong.kr/.well-known/assetlinks.json`에
  ///     `com.fortunefusion.fortune`의 release keystore SHA256 지문이
  ///     등록되어 있어야 하며, 실제로 등록되어 있고 Google Digital Asset
  ///     Links API로 검증까지 통과함을 확인했다(2026-12-16,
  ///     digitalassetlinks.googleapis.com 응답에
  ///     98:85:8E:...:E1:3D 지문이 정확히 일치).
  ///   - AndroidManifest.xml의 `com.linusu.flutter_web_auth_2.
  ///     CallbackActivity`도 이에 맞춰 `android:scheme="https"
  ///     android:host="sintong.kr" android:path="/app/
  ///     naver-callback.html"` 형태의 intent-filter로 교체했다(커스텀
  ///     스킴 intent-filter는 제거).
  ///
  /// 결과적으로 네이버 개발자센터에는 **PC웹/모바일웹 Callback URL을
  /// `https://sintong.kr/app/naver-callback.html` 단 하나만** 등록하면
  /// 되고, 모바일 전용 커스텀 스킴은 더 이상 등록할 필요도, 등록해서도
  /// 안 된다.
  ///
  /// [로컬 테스트 주의] 네이버 콘솔에 `https://sintong.kr/app/
  /// naver-callback.html` 하나만 등록된 상태라면, 로컬 미리보기
  /// (`http://localhost:5060`)에서는 redirect_uri가 등록값과 달라
  /// 동일한 disp_stat=207 에러가 재현된다 — 로컬에서 실제 로그인을
  /// 끝까지 검증하려면 콘솔에 로컬 미리보기 Callback URL도 추가
  /// 등록하거나, 운영 도메인(sintong.kr)에 배포한 뒤 테스트해야 한다.
  static Future<SocialAuthResult?> signInWithNaver() async {
    if (SocialAuthConfig.naverClientId.isEmpty) {
      // ⚠️ 운영자가 아직 네이버 개발자센터 등록을 마치지 못해 Client ID가
      // 비어 있는 상태 — 가짜로 성공 처리하지 않고 정직하게 예외를 던진다.
      throw Exception('네이버 로그인이 아직 설정되지 않았습니다. 잠시 후 다시 시도해 주세요.');
    }

    // [https 콜백 단일화] 웹/네이티브 모두 동일한 https URL을 쓴다.
    // kIsWeb이면 현재 열려 있는 오리진(로컬 테스트 시 localhost:5060 등도
    // 허용되도록) 기준, 네이티브(APK)는 항상 운영 도메인 고정. 경로는
    // 두 분기 모두 naverHttpsCallbackPath(네이버 콘솔 등록값과 일치)를
    // 공유해 파일명이 어긋나는 사고를 재발 방지한다.
    final redirectUri = kIsWeb
        ? '${Uri.base.origin}${SocialAuthConfig.naverHttpsCallbackPath}'
        : 'https://${SocialAuthConfig.naverHttpsCallbackHost}${SocialAuthConfig.naverHttpsCallbackPath}';
    // [CSRF 방지] 네이버 공식 문서 권장: authorize 요청 시 보낸 state 값과
    // 콜백으로 돌아온 state 값이 일치하는지 반드시 확인해야 한다(그렇지
    // 않으면 공격자가 자신의 인가 코드를 피해자 세션에 주입하는 CSRF
    // 공격이 가능해진다).
    final state = DateTime.now().microsecondsSinceEpoch.toString();

    final authUrl = Uri.https('nid.naver.com', '/oauth2.0/authorize', {
      'response_type': 'code',
      'client_id': SocialAuthConfig.naverClientId,
      'redirect_uri': redirectUri,
      'state': state,
    });

    String result;
    try {
      result = await FlutterWebAuth2.authenticate(
        url: authUrl.toString(),
        // [https 콜백 단일화] 'https'로 고정 — Web에서는 web.dart가 이
        // 값을 쓰지 않고 origin 기준으로만 판별하므로 무해하며, Android
        // 에서는 AuthenticationManagementActivity.kt가
        // `callbackScheme == "https" && callbackHost != null &&
        // callbackPath != null`일 때 App Links(httpsHost/httpsPath)
        // 경로를 타도록 분기한다(패키지 소스 확인 완료).
        callbackUrlScheme: 'https',
        options: kIsWeb
            ? const FlutterWebAuth2Options()
            : FlutterWebAuth2Options(
                httpsHost: SocialAuthConfig.naverHttpsCallbackHost,
                httpsPath: SocialAuthConfig.naverHttpsCallbackPath,
              ),
      );
    } on PlatformException catch (e) {
      // flutter_web_auth_2는 사용자가 브라우저/Custom Tab을 그냥 닫아버린
      // 경우에도 PlatformException을 던진다 — "취소"로 간주하고 null 반환.
      if (e.code == 'CANCELED' || e.code == 'CANCELLED') return null;
      rethrow;
    }

    final callbackUri = Uri.parse(result);
    final returnedState = callbackUri.queryParameters['state'];
    final code = callbackUri.queryParameters['code'];
    final error = callbackUri.queryParameters['error'];

    if (error != null) {
      if (error == 'access_denied') return null; // 사용자가 동의 화면에서 취소
      throw Exception('네이버 로그인에 실패했습니다: $error');
    }
    if (returnedState != state) {
      throw Exception('네이버 로그인 상태값이 일치하지 않습니다. 다시 시도해 주세요.');
    }
    if (code == null || code.isEmpty) {
      throw Exception('네이버 로그인 인가 코드를 받지 못했습니다. 다시 시도해 주세요.');
    }

    return SocialAuthResult('naver', code, redirectUri: redirectUri);
  }
}
