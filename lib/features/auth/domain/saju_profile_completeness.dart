/// [프로필 완전성 판정 — 단일 소스 통합, 2026-12]
///
/// 그동안 `fortune_saju_profile.dart`의 `isFortuneSajuComplete()`와
/// `saju_renewal_home_screen.dart`의 private `_isProfileComplete()`가
/// 거의 동일한 로직(생년월일 + 성별 + 시간정보(입력 또는 "모름" 명시))을
/// 각자 따로 구현하고 있었다.
///
/// 이 파일이 그 하나의 소스다. 기존 두 함수는 동작을 전혀 바꾸지 않고
/// (회귀 없음) 이 함수에 위임하도록 리팩터링한다 — 호출부(로그인 화면,
/// 회원가입 화면, 기간별 운세, 귀인지도, 정통사주 등)는 전혀 건드리지
/// 않는다.
///
/// [requireBirthPlace 옵션 제거 — 2026-12] 과거에는 정통사주 메인 화면
/// ([SajuRenewalHomeScreen])만 출생지(birthPlace) 보유까지 추가로 요구하는
/// `requireBirthPlace` 옵션이 있었다. birthPlace 필드 자체가 계산에 전혀
/// 영향을 주지 않아(Python saju_engine이 longitude를 서울 고정값으로만
/// 하드코딩) 사용자 요청으로 완전히 삭제되면서, 이 옵션도 함께 제거한다.
library;

import 'user_model.dart';

/// 공용 사주 프로필 완전성 판정.
///
/// 기준(모든 사주 소비 화면 공통): 생년월일 + 성별(male/female) +
/// (시간 입력 또는 "모름" 명시).
bool isSajuProfileComplete(UserModel? user) {
  if (user == null) return false;
  if (user.birthDate == null || user.birthDate!.isEmpty) return false;
  if (user.gender != 'male' && user.gender != 'female') return false;
  final timeExplicit =
      user.birthTimeUnknown ||
      (user.birthTime != null && user.birthTime!.isNotEmpty);
  return timeExplicit;
}
