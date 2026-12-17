/// 04A 도메인 A `users`+`user_profiles` 대응 Dart 모델(DTO)
///
/// [귀인지도 2단계 - 회원/운세 프로필 통합] isLeapMonth(윤달 여부)/
/// birthTimeUnknown(출생시간 모름 여부) 필드를 추가한다. 계산엔진
/// (ManseryeokCoreEngine, PHASE1~4)이 이미 지원하는 BirthInfo.isLeapMonth를
/// 그대로 연결하는 값이며, 계산 로직 자체는 전혀 변경하지 않는다.
/// - isLeapMonth: 음력(isLunar=true)일 때만 의미가 있고, 양력이면 항상
///   false로 취급한다(UI에서도 음력 선택 시에만 노출).
/// - birthTimeUnknown: true여도 계산엔진에는 기존과 동일하게 관례값(12:00)이
///   전달된다. 이 플래그는 결과 화면에서 "정확도가 낮을 수 있습니다" 안내
///   문구를 노출할지 판단하는 용도로만 사용한다.
///
/// [태어난 곳(birthPlace) 필드 삭제 — 2026-12] Python saju_engine
/// (saju_calculator.py calculate_saju())은 진태양시 보정을 longitude=126.98
/// (서울 고정값) 하드코딩으로만 적용하고, API 스키마(BirthInput/
/// BirthInputV3)에는 longitude/birth_place 필드 자체가 없어 클라이언트가
/// 어떤 값을 보내도 계산에 전혀 반영되지 않았다(확인 완료). 즉 사용자가
/// 어떤 지역을 선택하든 항상 서울 기준으로만 계산됐으므로, 이 필드는
/// 실제 계산 정확도에 영향을 주지 못하는 사실상 미사용 표시용 필드였다
/// — 사용자 요청으로 완전히 제거한다.
class UserModel {
  final String id;
  final String nickname;
  final String? email;
  // [신당(THE SHRINE) U12 어뷰징 방지 — 실명 필드] 닉네임과 별개의 실명.
  // 귀인지도는 가입 시 닉네임만 받고 실명을 받지 않았으므로(사용자 확정:
  // "실명으로 해야해"), 이 필드는 마이페이지에서 추가로 1회 입력받으면만
  // 채워진다(기존 회원은 null). 신당 ConnectScreen이 이 값이 없으면 "실명
  // 등록 필요" 안내로 분기한다.
  final String? realName;
  final String? birthDate; // YYYY-MM-DD
  final String? birthTime; // HH:mm, nullable
  final bool isLunar;
  final bool isLeapMonth;
  final bool birthTimeUnknown;
  // [정통종합사주 04 현실정보 "저장" 토글 — Stage 2] 회원이 04 화면에서
  // "다음에도 이 정보로 시작하기"를 켠 경우에만 서버(UserProfile)에
  // 보관되는 값. 전부 null(그리고 realityUpdatedAt도 null)이면 "저장
  // 안 함" 상태 — 04 화면은 이 경우 입력창을 비워 둔다.
  // PremiumSajuState.PremiumSajuRealityInfo와 필드 의미가 1:1 대응하지만,
  // 이쪽은 "서버에 영속 저장된 값"이고 그쪽은 "현재 신청 세션의 입력값"
  // 이라는 점이 다르다(세션 입력값의 초기값을 여기서 채워 넣는 용도).
  final String? realityMarriage;
  final String? realityKids;
  final String? realityJob;
  final String? realityLove;
  final List<String> realityInterest;
  final DateTime? realityUpdatedAt;
  final String? gender;
  final String grade; // user_grades 연계(향후)
  // [Phase C - 웰컴 리워드 팝업 1회성 노출] 서버 users.welcome_gift_claimed 값.
  // WelcomeRewardModal(회원가입 웰컴 리워드 팝업) CTA를 이미 탭했는지 여부를
  // 서버 기준으로 판별하기 위한 필드(클라이언트 로컬 저장소 대체).
  final bool welcomeGiftClaimed;
  // [마이페이지 — 가입 경로 표시, 2026-12] 서버 users.signup_channel 원본값.
  // "app"(이메일 가입)/"kakao"/"google". 과거 내부 점검용으로 생성된 계정 등
  // 알 수 없는 값이 올 수 있어 화면 표시는 signupChannelLabel 게터를 통해
  // 방어적으로 처리한다(원본 문자열은 그대로 보존).
  final String signupChannel;

  const UserModel({
    required this.id,
    required this.nickname,
    this.email,
    this.realName,
    this.birthDate,
    this.birthTime,
    this.isLunar = false,
    this.isLeapMonth = false,
    this.birthTimeUnknown = false,
    this.realityMarriage,
    this.realityKids,
    this.realityJob,
    this.realityLove,
    this.realityInterest = const [],
    this.realityUpdatedAt,
    this.gender,
    this.grade = 'normal',
    this.welcomeGiftClaimed = false,
    this.signupChannel = 'app',
  });

  /// 가입 경로 원본값("app"/"kakao"/"google")을 마이페이지 표시용 한글
  /// 라벨로 변환한다. 알 수 없는 값(레거시 내부 점검 계정 등)은 "기타"로
  /// 방어적으로 표기한다.
  String get signupChannelLabel {
    switch (signupChannel) {
      case 'kakao':
        return '카카오 로그인';
      case 'google':
        return '구글 로그인';
      case 'app':
        return '이메일 가입';
      default:
        return '기타';
    }
  }

  UserModel copyWith({
    String? nickname,
    String? email,
    String? realName,
    String? birthDate,
    String? birthTime,
    bool? isLunar,
    bool? isLeapMonth,
    bool? birthTimeUnknown,
    String? realityMarriage,
    String? realityKids,
    String? realityJob,
    String? realityLove,
    List<String>? realityInterest,
    DateTime? realityUpdatedAt,
    String? gender,
    bool? welcomeGiftClaimed,
  }) {
    return UserModel(
      id: id,
      nickname: nickname ?? this.nickname,
      email: email ?? this.email,
      realName: realName ?? this.realName,
      birthDate: birthDate ?? this.birthDate,
      birthTime: birthTime ?? this.birthTime,
      isLunar: isLunar ?? this.isLunar,
      isLeapMonth: isLeapMonth ?? this.isLeapMonth,
      birthTimeUnknown: birthTimeUnknown ?? this.birthTimeUnknown,
      realityMarriage: realityMarriage ?? this.realityMarriage,
      realityKids: realityKids ?? this.realityKids,
      realityJob: realityJob ?? this.realityJob,
      realityLove: realityLove ?? this.realityLove,
      realityInterest: realityInterest ?? this.realityInterest,
      realityUpdatedAt: realityUpdatedAt ?? this.realityUpdatedAt,
      gender: gender ?? this.gender,
      grade: grade,
      welcomeGiftClaimed: welcomeGiftClaimed ?? this.welcomeGiftClaimed,
      signupChannel: signupChannel,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'nickname': nickname,
    'email': email,
    'real_name': realName,
    'birth_date': birthDate,
    'birth_time': birthTime,
    'is_lunar': isLunar,
    'is_leap_month': isLeapMonth,
    'birth_time_unknown': birthTimeUnknown,
    'reality_marriage': realityMarriage,
    'reality_kids': realityKids,
    'reality_job': realityJob,
    'reality_love': realityLove,
    'reality_interest': realityInterest,
    'reality_updated_at': realityUpdatedAt?.toIso8601String(),
    'gender': gender,
    'grade': grade,
    'welcome_gift_claimed': welcomeGiftClaimed,
    'signup_channel': signupChannel,
  };

  factory UserModel.fromJson(Map<String, dynamic> json) => UserModel(
    id: json['id'] as String,
    nickname: json['nickname'] as String,
    email: json['email'] as String?,
    realName: json['real_name'] as String?,
    birthDate: json['birth_date'] as String?,
    birthTime: json['birth_time'] as String?,
    isLunar: json['is_lunar'] as bool? ?? false,
    isLeapMonth: json['is_leap_month'] as bool? ?? false,
    birthTimeUnknown: json['birth_time_unknown'] as bool? ?? false,
    realityMarriage: json['reality_marriage'] as String?,
    realityKids: json['reality_kids'] as String?,
    realityJob: json['reality_job'] as String?,
    realityLove: json['reality_love'] as String?,
    realityInterest:
        (json['reality_interest'] as List<dynamic>?)
            ?.whereType<String>()
            .toList() ??
        const [],
    realityUpdatedAt: json['reality_updated_at'] != null
        ? DateTime.tryParse(json['reality_updated_at'] as String)
        : null,
    gender: json['gender'] as String?,
    grade: json['grade'] as String? ?? 'normal',
    welcomeGiftClaimed: json['welcome_gift_claimed'] as bool? ?? false,
    signupChannel: json['signup_channel'] as String? ?? 'app',
  );

  /// 저장된 현실정보가 하나라도 있는지(04 화면이 "이전에 저장한 정보가
  /// 있어요" 안내/재확인을 보여줄지 판단하는 용도).
  bool get hasSavedReality =>
      (realityMarriage?.isNotEmpty ?? false) ||
      (realityKids?.isNotEmpty ?? false) ||
      (realityJob?.isNotEmpty ?? false) ||
      (realityLove?.isNotEmpty ?? false) ||
      realityInterest.isNotEmpty;
}
