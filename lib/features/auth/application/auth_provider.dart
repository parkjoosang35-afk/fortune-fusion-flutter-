import 'package:flutter/foundation.dart';
import '../../../core/api/api_result.dart';
import '../../../core/data/my_fortune_record_store.dart';
import '../../../core/utils/load_state.dart';
import '../data/auth_repository.dart';
import '../data/grade_repository.dart';
import '../domain/grade_model.dart';
import '../domain/pending_invite_reward.dart';
import '../domain/user_model.dart';

/// 07단계 §2.1 앱 루트에 상시 등록되는 전역 Provider
/// Phase2-1: 04A §A-5 `user_grades` 연계 - 로그인/세션복원 시 등급 정보를 함께 로드한다.
class AuthProvider extends ChangeNotifier {
  final AuthRepository _repository;
  final GradeRepository _gradeRepository;
  AuthProvider(this._repository, [GradeRepository? gradeRepository])
    : _gradeRepository = gradeRepository ?? GradeRepository();

  LoadState<UserModel> _state = const LoadState.initial();
  LoadState<UserModel> get state => _state;

  GradeModel? _currentGrade;
  GradeModel? get currentGrade => _currentGrade;

  /// Wallet 적립 시 사용할 등급 배율(Phase2-1b에서 earn() 호출부에 연결 예정)
  double get pointEarnMultiplier => _currentGrade?.pointEarnMultiplier ?? 1.0;

  bool get isLoggedIn => _state.isSuccess && _state.data != null;
  UserModel? get currentUser => _state.data;

  /// [Stage2 결함수정 — 결함-A10-01] 로그아웃 시 AuthProvider 외 다른
  /// Provider(잔액/이력/미션/알림 등 개인정보를 담은 화면 상태)가 초기화되지
  /// 않고 그대로 남아있으면, 같은 기기에서 다른 계정으로 재로그인했을 때
  /// 새 계정 데이터가 로드되기 전 짧은 순간 이전 계정의 데이터가 화면에
  /// 노출될 위험이 있었다. AuthProvider는 다른 feature Provider를 직접
  /// 참조하지 않으므로(계층 분리 원칙), 대신 `app.dart`가 앱 시작 시 각
  /// Provider의 `clearOnLogout()`을 이 리스트에 등록해두면 [logout]이
  /// 호출될 때 자동으로 전부 실행되는 콜백 레지스트리 패턴을 사용한다.
  final List<VoidCallback> _onLogoutCallbacks = [];

  /// 다른 Provider가 자신의 `clearOnLogout()`을 등록한다(`app.dart`에서
  /// 각 Provider 생성 직후 1회 호출).
  void registerLogoutCallback(VoidCallback callback) {
    _onLogoutCallbacks.add(callback);
  }

  /// [인트로 전면 개편] 직전 signup() 성공 시 서버가 함께 내려준 회원가입
  /// 보상 정보(`{amount, balanceAfter}` 또는 null). signup_screen.dart의
  /// SignupRewardHandler가 이 값으로 토스트를 띄우고 WalletProvider를 갱신한다.
  Map<String, dynamic>? get lastSignupReward => _repository.lastSignupReward;

  /// [복주머니 정책표 §3] 직전 login() 성공 시 서버가 함께 내려준 첫 로그인
  /// 보상 정보(`{amount, balanceAfter}` 또는 null). login_screen.dart가 이 값으로
  /// 토스트를 띄우고 WalletProvider를 갱신한다(signup 패턴과 동일).
  Map<String, dynamic>? get lastFirstLoginReward =>
      _repository.lastFirstLoginReward;

  /// [1000 복주머니 초대 보상] 직전 signup()/loginWithSocial()(신규가입)
  /// 호출이 성공하면서 초대 클레임 토큰이 유효하게 소비됐을 때 서버가
  /// 함께 내려준 보상 정보(`{amount, balanceAfter}` 또는 null).
  Map<String, dynamic>? get lastInviteReward => _repository.lastInviteReward;

  /// [로그인 화면 "아이디 찾기" 버그수정 — 2026-09] 닉네임+생년월일 본인확인
  /// 후 마스킹된 이메일을 반환한다. 실패 시 null([lastError] 참고).
  String? get lastError => _repository.lastError;

  Future<String?> findEmail({
    required String nickname,
    required String birthDate,
  }) {
    return _repository.findEmail(nickname: nickname, birthDate: birthDate);
  }

  /// [회원가입·본인 사주정보 통합 흐름 전면 검수 지시서 §4] 이메일 중복확인.
  /// `SignupScreen`이 이메일 필드 blur 시점에 호출한다.
  Future<ApiResult<bool>> checkEmailAvailable(String email) {
    return _repository.checkEmailAvailable(email);
  }

  /// [로그인 화면 "비밀번호 찾기" 버그수정 — 2026-09] 이메일+닉네임+생년월일
  /// 3중 본인확인 후 즉시 새 비밀번호로 재설정한다.
  Future<bool> resetPassword({
    required String email,
    required String nickname,
    required String birthDate,
    required String newPassword,
  }) {
    return _repository.resetPassword(
      email: email,
      nickname: nickname,
      birthDate: birthDate,
      newPassword: newPassword,
    );
  }

  Future<void> _loadGrade(UserModel user) async {
    _currentGrade = await _gradeRepository.getGradeByCode(user.grade);
  }

  /// [MORE·08 버그 수정 개발지시서 2026-10-11 REQ-08 — 8절 Q2 기본안
  /// "기기 로컬 저장 후 로그인 시 히스토리로 이관(동기화)"]
  ///
  /// 로그인/회원가입/소셜로그인이 **성공**한 직후(= `_state`가
  /// `LoadState.success`로 바뀐 바로 다음) 호출해, 이 기기에 비로그인
  /// 상태로 저장돼 있던 사주 이야기 기록
  /// ([MyFortuneRecordStore]의 게스트 버킷)을 방금 로그인한 계정의 정식
  /// 히스토리로 옮긴다. 실패해도(예: SharedPreferences 접근 오류) 로그인
  /// 자체를 막아서는 안 되므로 예외를 삼키고 디버그 로그만 남긴다 —
  /// 저장/이관은 로그인 플로우의 필수 조건이 아닌 부가 기능이다.
  Future<void> _migrateGuestFortuneRecords() async {
    try {
      final migrated =
          await MyFortuneRecordStore.migrateGuestRecordsToAccount();
      if (kDebugMode && migrated > 0) {
        debugPrint('[AuthProvider] REQ-08: 게스트 사주 기록 $migrated건 이관 완료');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[AuthProvider] REQ-08: 게스트 기록 이관 실패(무시): $e');
      }
    }
  }

  Future<void> restoreSession() async {
    _state = const LoadState.loading();
    notifyListeners();
    final user = await _repository.restoreSession();
    if (user != null) {
      await _loadGrade(user);
      _state = LoadState.success(user);
    } else {
      _state = const LoadState.initial();
    }
    notifyListeners();
  }

  /// Phase2-2: 이메일 회원가입(로그인과 분리된 절차)
  /// [6-7-4-B-4] 이용약관/개인정보처리방침 동의는 회원가입의 필수 요건이므로
  /// SignupScreen의 체크박스 상태를 그대로 전달받아 Repository로 넘긴다.
  /// [6-7-4-B-4 전면개정] 만14세 확인(필수)/마케팅 수신동의(선택)도 동일한
  /// 패턴으로 그대로 전달한다.
  Future<bool> signup(
    String email,
    String password,
    String nickname, {
    required bool termsAgreed,
    required bool privacyAgreed,
    required bool age14Confirmed,
    bool marketingAgreed = false,
  }) async {
    _state = const LoadState.loading();
    notifyListeners();
    // [1000 복주머니 초대 보상] 스플래시에서 저장해 둔 클레임 토큰이 있으면
    // 1회성으로 꺼내 함께 전송한다 — 없으면(초대 링크를 거치지 않은 통상
    // 가입) null이라 서버도 `inviteReward: null`로 응답하며 기존 동작과
    // 동일하다.
    final inviteClaimToken = PendingInviteRewardStore.consume();
    final result = await _repository.emailSignup(
      email,
      password,
      nickname,
      termsAgreed: termsAgreed,
      privacyAgreed: privacyAgreed,
      age14Confirmed: age14Confirmed,
      marketingAgreed: marketingAgreed,
      inviteClaimToken: inviteClaimToken,
    );
    if (result.success && result.data != null) {
      await _loadGrade(result.data!);
      _state = LoadState.success(result.data!);
      notifyListeners();
      await _migrateGuestFortuneRecords(); // [REQ-08]
      return true;
    }
    _state = LoadState.error(result.errorMessage ?? '회원가입에 실패했습니다.');
    notifyListeners();
    return false;
  }

  Future<bool> login(String email, String password) async {
    _state = const LoadState.loading();
    notifyListeners();
    final result = await _repository.emailLogin(email, password);
    if (result.success && result.data != null) {
      await _loadGrade(result.data!);
      _state = LoadState.success(result.data!);
      notifyListeners();
      await _migrateGuestFortuneRecords(); // [REQ-08]
      return true;
    }
    _state = LoadState.error(result.errorMessage ?? '로그인에 실패했습니다.');
    notifyListeners();
    return false;
  }

  /// [네이버 간편가입 연동] [redirectUri]는 provider == 'naver'일 때만
  /// 필요하다(인가코드 교환 시 서버가 네이버에 다시 제시해야 하는 값 —
  /// social_auth_service.dart의 signInWithNaver() 참고). 카카오/구글은
  /// 전달하지 않아도 된다.
  Future<bool> loginWithSocial(
    String provider,
    String accessToken, {
    String tokenType = 'id_token',
    String? redirectUri,
  }) async {
    _state = const LoadState.loading();
    notifyListeners();
    // [1000 복주머니 초대 보상] signup()과 동일하게 1회성으로 함께 전송한다.
    // 서버는 "신규가입" 분기에서만 실제로 소비하므로, 이미 계정이 있는
    // 사용자가 소셜 로그인을 하는 경우에는 서버가 조용히 무시한다.
    final inviteClaimToken = PendingInviteRewardStore.consume();
    final result = await _repository.socialLogin(
      provider,
      accessToken,
      tokenType: tokenType,
      inviteClaimToken: inviteClaimToken,
      redirectUri: redirectUri,
    );
    if (result.success && result.data != null) {
      await _loadGrade(result.data!);
      _state = LoadState.success(result.data!);
      notifyListeners();
      await _migrateGuestFortuneRecords(); // [REQ-08]
      return true;
    }
    _state = LoadState.error(result.errorMessage ?? '로그인에 실패했습니다.');
    notifyListeners();
    return false;
  }

  /// [정통종합사주 04 현실정보 "저장" 토글 — Stage 2] [realitySave]가
  /// null(기본값)이면 서버에 저장된 현실정보를 건드리지 않는다 — 다른
  /// 화면(02 기본정보 등)에서 호출하는 기존 흐름은 그대로 동작한다.
  /// true/false를 넘기면 [realityMarriage] 등 5개 값을 저장하거나
  /// 서버 보관값을 지운다.
  Future<bool> updateProfile({
    String? birthDate,
    String? birthTime,
    bool? isLunar,
    bool? isLeapMonth,
    bool? birthTimeUnknown,
    String? birthPlace,
    String? gender,
    String? nickname,
    String? realName,
    bool? realitySave,
    String? realityMarriage,
    String? realityKids,
    String? realityJob,
    String? realityLove,
    List<String>? realityInterest,
  }) async {
    final user = currentUser;
    if (user == null) {
      // [버그 수정 — "출생정보 저장안됨" 원인] 이전에는 비로그인(게스트)
      // 상태에서 호출되면 에러 메시지를 설정하지 않고 그냥 false만
      // 반환해, 02 화면이 "출생정보를 저장하지 못했습니다. 다시
      // 시도해주세요" 라는 원인을 알 수 없는 폴백 문구만 보여줬다.
      // saju_renewal_home_screen._start()에 로그인 게이트를 추가해 이
      // 경로로는 보통 도달하지 않지만, 혹시 다른 진입점(딥링크 등)으로
      // 비로그인 상태에 02 화면에 도달하더라도 정확한 원인을 보여주기
      // 위한 방어선으로 남겨둔다.
      _lastProfileUpdateError = '로그인 후 이용할 수 있어요';
      notifyListeners();
      return false;
    }
    final updated = user.copyWith(
      birthDate: birthDate,
      birthTime: birthTime,
      isLunar: isLunar,
      isLeapMonth: isLeapMonth,
      birthTimeUnknown: birthTimeUnknown,
      birthPlace: birthPlace,
      gender: gender,
      nickname: nickname,
      realName: realName,
      realityMarriage: realityMarriage,
      realityKids: realityKids,
      realityJob: realityJob,
      realityLove: realityLove,
      realityInterest: realityInterest,
    );
    final result = await _repository.updateProfile(
      updated,
      realitySave: realitySave,
    );
    if (result.success && result.data != null) {
      _state = LoadState.success(result.data!);
      _lastProfileUpdateError = null;
      notifyListeners();
      return true;
    }
    // [버그 수정 — 프로필 저장 실패 방치] 이전에는 실패해도 아무 상태 변화가
    // 없어(그리고 호출부도 반환값을 확인하지 않아) 실패 원인을 사용자에게
    // 보여줄 방법이 없었다. isLoggedIn은 `_state.isSuccess` 기준이므로 여기서
    // `_state`를 error로 바꾸면 로그인 자체가 풀린 것처럼 보이는 부작용이
    // 생긴다 — 그래서 로그인 상태(`_state`)는 그대로 유지하고, 별도의
    // 경량 필드에만 실패 메시지를 보관한다.
    _lastProfileUpdateError = result.errorMessage ?? '프로필 수정에 실패했습니다.';
    notifyListeners();
    return false;
  }

  /// 직전 [updateProfile] 호출이 실패했을 때의 서버 에러 메시지(성공 시 null).
  String? _lastProfileUpdateError;
  String? get lastProfileUpdateError => _lastProfileUpdateError;

  Future<void> logout() async {
    await _repository.logout();
    _state = const LoadState.initial();
    _currentGrade = null;
    notifyListeners();
    // [결함-A10-01 수정] 등록된 다른 모든 Provider의 캐시도 함께 초기화한다.
    for (final callback in _onLogoutCallbacks) {
      callback();
    }
  }

  /// [Phase C - 웰컴 리워드 팝업 1회성 노출] WelcomeRewardModal CTA 탭 시 호출.
  /// 서버에 클레임을 기록하는 동시에, 현재 세션의 UserModel도 즉시 갱신해
  /// (재조회 없이) `welcomeGiftClaimed == true`가 바로 반영되도록 한다.
  Future<void> claimWelcomeGift() async {
    final user = currentUser;
    if (user == null || user.welcomeGiftClaimed) return;
    _state = LoadState.success(user.copyWith(welcomeGiftClaimed: true));
    notifyListeners();
    await _repository.claimWelcomeGift();
  }

  /// Phase2-3: 회원탈퇴(소프트삭제) - 02번 §1.1
  Future<bool> withdraw() async {
    final email = currentUser?.email;
    final result = await _repository.withdrawAccount(email);
    if (result.success) {
      _state = const LoadState.initial();
      _currentGrade = null;
      notifyListeners();
      return true;
    }
    return false;
  }
}
