import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../../core/api/api_result.dart';
import '../../../core/auth/auth_token_store.dart';
import '../../../core/config/env_config.dart';
import '../../../core/utils/email_validator.dart';
import '../domain/user_model.dart';

/// 06단계 §4.1 `/v1/auth`, `/v1/users` 대응 Repository
/// [로드맵④] 정공법 전환: Mock(SharedPreferences 로컬 저장)에서 admin_web의 공개
/// 인증 API(`/api/public/auth/*`)를 실제로 호출하는 방식으로 교체했다. 서버가
/// bcrypt 해싱 + JWT(Bearer, 30일 만료) 검증을 수행하며, AuthProvider 이상
/// 레이어는 이 클래스의 메서드 시그니처가 동일하게 유지되어 변경이 필요 없다
/// (07단계 아키텍처 원칙).
class AuthRepository {
  static String get _base => '${EnvConfig.adminApiBaseUrl}/api/public/auth';

  /// [인트로 전면 개편] 직전 emailSignup() 호출이 성공하면서 서버가 함께
  /// 내려준 회원가입 보상 정보(`{amount, balanceAfter}`). 가입 자체가 없거나
  /// 정책이 비활성(amount=0)이면 null. SignupRewardHandler가 이 값을 읽어
  /// 토스트 표시 + WalletProvider 갱신을 트리거한다.
  Map<String, dynamic>? lastSignupReward;

  /// [복주머니 정책표 §3 - 첫로그인10(1회)] 직전 emailLogin() 호출이 성공했을 때
  /// 서버가 함께 내려준 첫 로그인 보상 정보(`{amount, balanceAfter}`). 이미
  /// 로그인한 적이 있거나 정책이 비활성(amount=0)이면 null. login_screen.dart가
  /// signup_screen.dart의 SignupRewardHandler와 동일한 패턴으로 이 값을 읽어
  /// 토스트 표시 + WalletProvider 갱신을 트리거한다.
  Map<String, dynamic>? lastFirstLoginReward;

  /// [1000 복주머니 초대 보상] 직전 emailSignup()/socialLogin()(신규가입
  /// 분기) 호출이 성공하면서 서버가 함께 내려준 초대 보상 정보
  /// (`{amount, balanceAfter}`). `inviteClaimToken`을 보내지 않았거나,
  /// 보냈어도 토큰이 무효/만료/이미사용(ISSUED 아님)이면 null —
  /// `lastSignupReward`(가입 자체 보상)와는 완전히 별개 필드이며 둘 다
  /// 지급될 수 있다(합산 지급, 배타적이지 않음).
  Map<String, dynamic>? lastInviteReward;

  /// 02번 §1.1 "이메일 가입" — 로그인과 분리된 신규 가입 절차.
  /// 서버 응답이 성공하면 JWT를 [AuthTokenStore]에 저장한다.
  ///
  /// [6-7-4-B-4] admin_web `/api/public/auth/signup`이 이용약관/개인정보처리방침
  /// 동의를 필수 요건으로 검증하도록 변경됨에 따라(미동의 시 400/TERMS_NOT_AGREED),
  /// 클라이언트도 이 두 값을 함께 전송한다. 상위 레이어(AuthProvider/SignupScreen)가
  /// 체크박스 상태를 그대로 전달하므로 여기서는 값 검증만 하고 통과시킨다.
  /// [6-7-4-B-4 전면개정] 만14세 확인(필수)과 마케팅 수신동의(선택, 기본값 false)도
  /// 같은 패턴으로 추가했다. 만14세 미확인 시 서버와 동일한 AGE14_NOT_CONFIRMED 코드로
  /// 클라이언트에서도 선제 차단한다(네트워크 왕더 방지).
  Future<ApiResult<UserModel>> emailSignup(
    String email,
    String password,
    String nickname, {
    required bool termsAgreed,
    required bool privacyAgreed,
    required bool age14Confirmed,
    bool marketingAgreed = false,
    String? inviteClaimToken,
  }) async {
    if (email.isEmpty || password.isEmpty || nickname.isEmpty) {
      return ApiResult.fail('필수 정보를 모두 입력해 주세요.');
    }
    // [이메일 회원가입 오류 수정 지시서] 서버 왕복 전에 선제적으로 형식을
    // 차단한다(네트워크 왕복 낭비 방지 — age14Confirmed 체크와 동일 패턴).
    // 최종 방어선은 서버(signup/route.ts)에도 동일하게 추가되어 있다.
    if (!EmailValidator.isValid(email)) {
      return ApiResult.fail(EmailValidator.errorMessage, code: 'INVALID_EMAIL');
    }
    if (password.length < 8) {
      return ApiResult.fail('비밀번호는 8자 이상이어야 합니다.');
    }
    if (!termsAgreed || !privacyAgreed) {
      return ApiResult.fail(
        '이용약관 및 개인정보처리방침에 동의해야 가입할 수 있습니다.',
        code: 'TERMS_NOT_AGREED',
      );
    }
    if (!age14Confirmed) {
      return ApiResult.fail(
        '만 14세 이상만 가입할 수 있습니다.',
        code: 'AGE14_NOT_CONFIRMED',
      );
    }
    final uri = Uri.parse('$_base/signup');
    try {
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'email': email,
              'password': password,
              'nickname': nickname,
              'termsAgreed': termsAgreed,
              'privacyAgreed': privacyAgreed,
              'age14Confirmed': age14Confirmed,
              'marketingAgreed': marketingAgreed,
              if (inviteClaimToken != null && inviteClaimToken.isNotEmpty)
                'inviteClaimToken': inviteClaimToken,
            }),
          )
          .timeout(const Duration(seconds: 10));
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200 || decoded['success'] != true) {
        return ApiResult.fail(
          decoded['error'] as String? ?? '회원가입에 실패했습니다.',
          code: decoded['code'] as String?,
        );
      }
      final data = decoded['data'] as Map<String, dynamic>;
      final user = UserModel.fromJson(data['user'] as Map<String, dynamic>);
      await _persistSession(user, data['token'] as String);
      // [인트로 전면 개편] 서버가 함께 내려준 회원가입 보상 정보를 보관해둔다
      // (없으면 null — 정책 비활성/amount=0 케이스).
      lastSignupReward = data['signupReward'] as Map<String, dynamic>?;
      // [1000 복주머니 초대 보상] 위와 별개 필드 — 초대 클레임이 유효하게
      // 소비됐을 때만 채워진다.
      lastInviteReward = data['inviteReward'] as Map<String, dynamic>?;
      return ApiResult.ok(user);
    } catch (e) {
      debugPrint('[AuthRepository] [emailSignup] 예외 -> $e');
      return ApiResult.fail('회원가입 중 오류가 발생했습니다: $e');
    }
  }

  /// [회원가입·본인 사주정보 통합 흐름 전면 검수 지시서 §4] 이메일 입력란
  /// blur 시점에 중복 여부를 선제 확인한다 — README.md "이메일 blur 시
  /// 중복 확인 → 상태 문구: 확인하고 있어요… / 사용할 수 있는 이메일이에요 /
  /// 이미 가입된 이메일이에요. 로그인해 주세요. / 이메일 형식을 확인해
  /// 주세요" 스펙 대응. 서버 `GET /api/public/auth/email-check`를 호출하며,
  /// 형식이 유효하지 않으면 서버 왕복 없이 바로 INVALID_EMAIL을 반환한다.
  ///
  /// [주의] 이 결과는 "제출 시점"의 최종 방어선이 아니다 — 실제 가입
  /// (emailSignup)은 여전히 서버 UNIQUE 제약(P2002)으로 한 번 더 검증되며,
  /// blur 체크와 제출 사이에 다른 사용자가 같은 이메일로 먼저 가입하는
  /// 경쟁 상황도 그 쪽에서 최종적으로 걸러진다.
  Future<ApiResult<bool>> checkEmailAvailable(String email) async {
    final trimmed = email.trim();
    if (trimmed.isEmpty) {
      return ApiResult.fail('이메일을 입력해 주세요.', code: 'EMAIL_REQUIRED');
    }
    if (!EmailValidator.isValid(trimmed)) {
      return ApiResult.fail(EmailValidator.errorMessage, code: 'INVALID_EMAIL');
    }
    final uri = Uri.parse(
      '$_base/email-check',
    ).replace(queryParameters: {'email': trimmed});
    try {
      final response = await http.get(uri).timeout(const Duration(seconds: 8));
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200 || decoded['success'] != true) {
        return ApiResult.fail(
          decoded['error'] as String? ?? '이메일 확인 중 오류가 발생했습니다.',
          code: decoded['code'] as String?,
        );
      }
      final data = decoded['data'] as Map<String, dynamic>;
      return ApiResult.ok(data['available'] as bool);
    } catch (e) {
      debugPrint('[AuthRepository] [checkEmailAvailable] 예외 -> $e');
      return ApiResult.fail('이메일 확인 중 오류가 발생했습니다: $e');
    }
  }

  Future<ApiResult<UserModel>> emailLogin(String email, String password) async {
    if (email.isEmpty || password.isEmpty) {
      return ApiResult.fail('이메일과 비밀번호를 입력해 주세요.');
    }
    final uri = Uri.parse('$_base/login');
    try {
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'email': email, 'password': password}),
          )
          .timeout(const Duration(seconds: 10));
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200 || decoded['success'] != true) {
        return ApiResult.fail(
          decoded['error'] as String? ?? '로그인에 실패했습니다.',
          code: decoded['code'] as String?,
        );
      }
      final data = decoded['data'] as Map<String, dynamic>;
      final user = UserModel.fromJson(data['user'] as Map<String, dynamic>);
      await _persistSession(user, data['token'] as String);
      // [복주머니 정책표 §3] 서버가 함께 내려준 첫 로그인 보상 정보를 보관해둔다
      // (없으면 null — 이미 로그인한 적 있음/정책 비활성 케이스).
      lastFirstLoginReward = data['firstLoginReward'] as Map<String, dynamic>?;
      return ApiResult.ok(user);
    } catch (e) {
      debugPrint('[AuthRepository] [emailLogin] 예외 -> $e');
      return ApiResult.fail('로그인 중 오류가 발생했습니다: $e');
    }
  }

  /// [로그인 화면 "아이디 찾기" 버그수정 — 2026-09] 닉네임+생년월일 본인확인
  /// 후 마스킹된 이메일을 반환한다(서버 `/api/public/auth/find-email`).
  /// [정직성 원칙] 이 환경에는 이메일/SMS 발송 인프라가 없어 "메일 발송"
  /// 방식 대신, 서버가 보유한 데이터로 즉시 본인확인 후 결과를 보여주는
  /// 정공법으로 구현했다(가짜 성공 안내 금지).
  ///
  /// 반환: 성공 시 마스킹된 이메일 문자열(예: "ab***@example.com"),
  /// 실패 시 null(에러 메시지는 [lastError] 참고).
  String? lastError;

  Future<String?> findEmail({
    required String nickname,
    required String birthDate, // 'YYYY-MM-DD'
  }) async {
    lastError = null;
    final uri = Uri.parse('$_base/find-email');
    try {
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'nickname': nickname, 'birthDate': birthDate}),
          )
          .timeout(const Duration(seconds: 10));
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200 || decoded['success'] != true) {
        lastError = decoded['error'] as String? ?? '아이디를 찾을 수 없습니다.';
        return null;
      }
      final data = decoded['data'] as Map<String, dynamic>;
      return data['maskedEmail'] as String?;
    } catch (e) {
      debugPrint('[AuthRepository] [findEmail] 예외 -> $e');
      lastError = '아이디 찾기 중 오류가 발생했습니다: $e';
      return null;
    }
  }

  /// [로그인 화면 "비밀번호 찾기" 버그수정 — 2026-09] 이메일+닉네임+생년월일
  /// 3중 본인확인 후 즉시 새 비밀번호로 재설정한다
  /// (서버 `/api/public/auth/reset-password`). [findEmail]과 동일한 정직성
  /// 원칙 — 실제로 서버 DB의 비밀번호를 변경하는 정공법이다.
  ///
  /// 반환: 성공 시 true, 실패 시 false([lastError] 참고).
  Future<bool> resetPassword({
    required String email,
    required String nickname,
    required String birthDate, // 'YYYY-MM-DD'
    required String newPassword,
  }) async {
    lastError = null;
    final uri = Uri.parse('$_base/reset-password');
    try {
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'email': email,
              'nickname': nickname,
              'birthDate': birthDate,
              'newPassword': newPassword,
            }),
          )
          .timeout(const Duration(seconds: 10));
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200 || decoded['success'] != true) {
        lastError = decoded['error'] as String? ?? '비밀번호 재설정에 실패했습니다.';
        return false;
      }
      return true;
    } catch (e) {
      debugPrint('[AuthRepository] [resetPassword] 예외 -> $e');
      lastError = '비밀번호 재설정 중 오류가 발생했습니다: $e';
      return false;
    }
  }

  /// [로드맵⑤] 실제 카카오/구글/네이버 OAuth SDK 연동 완료.
  /// [provider]는 'kakao'/'google'/'naver', [accessToken]은 각 SDK가 발급한
  /// 액세스 토큰(카카오)/ID 토큰(구글)이다. 서버(admin_web)가 이 토큰을 다시
  /// 각 사(카카오/구글/네이버) API로 검증하므로, 클라이언트가 위조한 값으로는
  /// 로그인이 성립하지 않는다(가짜 성공 처리 금지 원칙 유지).
  /// [redirectUri]는 네이버에만 필요하다(인가코드→액세스토큰 교환 시 코드를
  /// 발급받을 때 사용한 redirect_uri와 정확히 일치해야 네이버 서버가 교환을
  /// 허용한다 — OAuth2 표준 보안 요구사항). 카카오/구글은 무시된다.
  Future<ApiResult<UserModel>> socialLogin(
    String provider,
    String accessToken, {
    String tokenType = 'id_token',
    String? inviteClaimToken,
    String? redirectUri,
  }) async {
    final uri = Uri.parse('$_base/social-login');
    try {
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'provider': provider,
              'accessToken': accessToken,
              // [웹 소셜로그인 활성화] 구글 웹은 idToken 대신 accessToken을
              // 보내므로 서버가 검증 엔드포인트를 구분할 수 있게 표시한다.
              'tokenType': tokenType,
              // [1000 복주머니 초대 보상] 서버는 "신규가입" 분기에서만 이
              // 값을 소비한다 — 기존 사용자의 통상 로그인에는 영향이 없다.
              if (inviteClaimToken != null && inviteClaimToken.isNotEmpty)
                'inviteClaimToken': inviteClaimToken,
              // [네이버 간편가입 연동] provider == 'naver'일 때만 서버가
              // 사용한다(인가코드 교환용).
              if (redirectUri != null && redirectUri.isNotEmpty)
                'redirectUri': redirectUri,
            }),
          )
          .timeout(const Duration(seconds: 10));
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200 || decoded['success'] != true) {
        return ApiResult.fail(
          decoded['error'] as String? ?? '$provider 로그인에 실패했습니다.',
          code: decoded['code'] as String?,
        );
      }
      final data = decoded['data'] as Map<String, dynamic>;
      final user = UserModel.fromJson(data['user'] as Map<String, dynamic>);
      await _persistSession(user, data['token'] as String);
      lastFirstLoginReward = data['firstLoginReward'] as Map<String, dynamic>?;
      lastInviteReward = data['inviteReward'] as Map<String, dynamic>?;
      return ApiResult.ok(user);
    } catch (e) {
      debugPrint('[AuthRepository] [socialLogin] 예외 -> $e');
      return ApiResult.fail('$provider 로그인 중 오류가 발생했습니다: $e');
    }
  }

  /// [정통종합사주 04 현실정보 "저장" 토글 — Stage 2] [realitySave]를
  /// 명시적으로 넘기지 않으면(기본 null) 서버에 저장된 현실정보를 전혀
  /// 건드리지 않는다(기존 마이페이지 수정 흐름과 100% 동일 동작).
  /// true면 [updated]의 reality* 필드를 그대로 저장, false면 서버에
  /// 저장된 값을 전부 지운다("저장 안 함" 전환).
  Future<ApiResult<UserModel>> updateProfile(
    UserModel updated, {
    bool? realitySave,
  }) async {
    final token = await AuthTokenStore.getToken();
    if (token == null) {
      return ApiResult.fail('로그인이 필요합니다.');
    }
    final uri = Uri.parse('$_base/profile');
    try {
      final response = await http
          .patch(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'nickname': updated.nickname,
              'real_name': updated.realName,
              'birth_date': updated.birthDate,
              'birth_time': updated.birthTime,
              'is_lunar': updated.isLunar,
              // [귀인지도 2단계] 음력이 아니면 항상 false로 전송(양력에서는
              // 윤달 개념을 사용하지 않는다는 원칙을 서버 전송 시점에도 지킨다).
              'is_leap_month': updated.isLunar ? updated.isLeapMonth : false,
              'birth_time_unknown': updated.birthTimeUnknown,
              'birth_place': updated.birthPlace,
              'gender': updated.gender,
              if (realitySave != null) ...{
                'reality_save': realitySave,
                'reality_marriage': updated.realityMarriage,
                'reality_kids': updated.realityKids,
                'reality_job': updated.realityJob,
                'reality_love': updated.realityLove,
                'reality_interest': updated.realityInterest,
              },
            }),
          )
          .timeout(const Duration(seconds: 10));
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200 || decoded['success'] != true) {
        return ApiResult.fail(
          decoded['error'] as String? ?? '프로필 수정에 실패했습니다.',
          code: decoded['code'] as String?,
        );
      }
      final data = decoded['data'] as Map<String, dynamic>;
      final user = UserModel.fromJson(data['user'] as Map<String, dynamic>);
      return ApiResult.ok(user);
    } catch (e) {
      debugPrint('[AuthRepository] [updateProfile] 예외 -> $e');
      return ApiResult.fail('프로필 수정 중 오류가 발생했습니다: $e');
    }
  }

  /// 앱 부팅 시 저장된 JWT로 `/api/public/auth/me`를 호출해 세션을 복원한다.
  /// 토큰이 없거나 만료/무효(401)면 null을 반환(로그인 화면으로 이동).
  Future<UserModel?> restoreSession() async {
    final token = await AuthTokenStore.getToken();
    if (token == null) return null;
    final uri = Uri.parse('$_base/me');
    try {
      final response = await http
          .get(uri, headers: {'Authorization': 'Bearer $token'})
          .timeout(const Duration(seconds: 10));
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200 || decoded['success'] != true) {
        // 토큰 만료/무효 — 로컬 세션도 함께 정리한다.
        await AuthTokenStore.clear();
        return null;
      }
      final data = decoded['data'] as Map<String, dynamic>;
      return UserModel.fromJson(data['user'] as Map<String, dynamic>);
    } catch (e) {
      debugPrint('[AuthRepository] [restoreSession] 예외 -> $e');
      return null;
    }
  }

  Future<void> logout() async {
    await AuthTokenStore.clear();
  }

  /// Phase2-3: 02번 §1.1 "회원탈퇴(소프트 삭제)" — 서버가 `users.status='withdrawn'`
  /// 전환 + `user_withdrawal_logs` 기록을 수행한다. [email] 파라미터는 더 이상
  /// 사용하지 않지만(토큰으로 사용자를 식별) 상위 레이어 호환을 위해 시그니처를 유지한다.
  Future<ApiResult<void>> withdrawAccount(String? email) async {
    final token = await AuthTokenStore.getToken();
    if (token == null) {
      return ApiResult.fail('로그인이 필요합니다.');
    }
    final uri = Uri.parse('$_base/withdraw');
    try {
      final response = await http
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({}),
          )
          .timeout(const Duration(seconds: 10));
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200 || decoded['success'] != true) {
        return ApiResult.fail(decoded['error'] as String? ?? '탈퇴 처리에 실패했습니다.');
      }
      await AuthTokenStore.clear();
      return ApiResult.ok(null);
    } catch (e) {
      debugPrint('[AuthRepository] [withdrawAccount] 예외 -> $e');
      return ApiResult.fail('탈퇴 처리 중 오류가 발생했습니다: $e');
    }
  }

  Future<void> _persistSession(UserModel user, String token) async {
    await AuthTokenStore.save(token: token, userId: int.parse(user.id));
  }

  /// [Phase C - 웰컴 리워드 팝업 1회성 노출] WelcomeRewardModal의 CTA("복주머니
  /// 받기") 탭 시 호출. 서버 `users.welcome_gift_claimed`를 true로 갱신해
  /// 이후 세션 복원/재로그인 시 팝업이 다시 뜨지 않도록 한다. 실패해도(네트워크
  /// 오류 등) 팝업 자체는 이미 닫힌 뒤이므로 조용히 무시한다(사용자 경험을
  /// 막지 않음 — 다음 세션에서 재시도될 수 있음을 감수).
  Future<void> claimWelcomeGift() async {
    final token = await AuthTokenStore.getToken();
    if (token == null) return;
    final uri = Uri.parse('$_base/welcome-gift/claim');
    try {
      await http
          .post(uri, headers: {'Authorization': 'Bearer $token'})
          .timeout(const Duration(seconds: 10));
    } catch (e) {
      debugPrint('[AuthRepository] [claimWelcomeGift] 예외 -> $e');
    }
  }
}
