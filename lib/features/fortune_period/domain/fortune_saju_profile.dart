/// [기간별 운세 — 사주정보 완전 여부/표시 헬퍼]
///
/// [프로필 완전성 판정 통합, 2026-12] 판정 로직 자체는
/// `../../auth/domain/saju_profile_completeness.dart`의
/// `isSajuProfileComplete()`로 일원화됐다 — 이 파일의 `isFortuneSajuComplete`는
/// 기존 호출부(로그인/회원가입/귀인지도 등)를 전혀 바꾸지 않기 위한
/// 하위호환 wrapper로 남겨둔다(출생지 조건 없이 공용 함수를 그대로
/// 호출). 서버 저장 모델(`UserModel`)은 여러 기능이 공유하지만, "이 화면
/// 기준 완전 여부"는 기능별로 다를 수 있어(정통사주 메인만 출생지 추가
/// 요구) 공용 함수가 `requireBirthPlace` 옵션으로 그 차이를 흡수한다.
library;

import '../../auth/domain/saju_profile_completeness.dart';
import '../../auth/domain/user_model.dart';
import '../../../core/widgets/birthday_picker/birthday_picker_types.dart';

/// 기간별 운세 기준 "사주정보가 등록되어 있는지" 판정.
/// (하위호환 wrapper — 실제 판정은 [isSajuProfileComplete] 참고.)
bool isFortuneSajuComplete(UserModel? user) => isSajuProfileComplete(user);

/// `UserModel.birthTime`("HH:mm")에서 시(hour)를 뽑아 대응하는 12지신
/// 항목을 찾는다. `birth_input_screen.dart`의 `_zhiTimeForHour()`와
/// 동일한 로직.
BirthdayZhiTime? zhiTimeForBirthTime(String? birthTime) {
  if (birthTime == null || birthTime.isEmpty) return null;
  final parts = birthTime.split(':');
  if (parts.isEmpty) return null;
  final hour = int.tryParse(parts[0]);
  if (hour == null) return null;
  for (final z in kBirthdayZhiTimes) {
    if (z.rangeStart == hour) return z;
  }
  return null;
}

/// 생년월일시 요약 한 줄(마이페이지/프로필바에서 사용).
/// 예: "1992.03.14 양력 · 자시 · 여"
String formatFortuneSajuSummary(UserModel user) {
  final date = user.birthDate ?? '';
  final ymd = date.replaceAll('-', '.');
  final cal = user.isLunar ? '음력${user.isLeapMonth ? '(윤)' : ''}' : '양력';
  final zhi = zhiTimeForBirthTime(user.birthTime);
  final timeLabel = user.birthTimeUnknown
      ? '시 모름'
      : (zhi != null ? zhi.label : '시 모름');
  final genderLabel = user.gender == 'female' ? '여' : '남';
  return '$ymd $cal · $timeLabel · $genderLabel';
}
