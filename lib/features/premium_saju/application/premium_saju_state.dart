import 'package:flutter/foundation.dart';

import '../presentation/premium_saju_theme.dart';

/// README §6-1 `ApplyState`의 Dart 포팅 — 정통종합사주 28화면이 공유하는
/// 신청 흐름 전용 상태. 서버 연동(Step 3, `/premium-saju/*`)이 아직
/// 없으므로 현재는 세션 메모리에만 보관하는 순수 로컬 상태다. Step 3에서
/// 실 API를 붙일 때도 이 클래스의 필드 구조는 그대로 재사용하고, 내부
/// 메서드(`submitOrder()` 등)만 실제 네트워크 호출로 교체할 수 있도록
/// 설계한다.
///
/// [계정 격리 원칙] 다른 전역 Provider(WalletProvider 등)와 동일하게
/// `clearOnLogout()`을 제공해 `app.dart`의 로그아웃 콜백 레지스트리에
/// 등록할 수 있다(이 파일 자체에서 등록하지 않음 — app.dart가 담당).
class PremiumSajuRealityInfo {
  const PremiumSajuRealityInfo({
    this.marriage,
    this.kids,
    this.job,
    this.love,
    this.interest = const [],
    this.question = '',
  });

  /// 결혼 상태(미혼 · 기혼 · 별거 중 · 이혼 · 사별 · 재혼 · 비공개).
  final String? marriage;

  /// 자녀 여부(있음 · 없음 · 비공개).
  final String? kids;

  /// 직업 상태(직장인 · 사업자 · 프리랜서 · 무직 · 은퇴 · 기타).
  final String? job;

  /// 연애 상태(솔로 · 연애 중 · 결혼생활 중 · 비공개).
  final String? love;

  /// 관심 분야 — 여러 개 선택 가능(재물 · 사업 · 직업 · 결혼 · 가족 ·
  /// 건강 · 평생운).
  final List<String> interest;

  /// 자유 질문(500자 제한 권장).
  final String question;

  PremiumSajuRealityInfo copyWith({
    String? marriage,
    String? kids,
    String? job,
    String? love,
    List<String>? interest,
    String? question,
  }) {
    return PremiumSajuRealityInfo(
      marriage: marriage ?? this.marriage,
      kids: kids ?? this.kids,
      job: job ?? this.job,
      love: love ?? this.love,
      interest: interest ?? this.interest,
      question: question ?? this.question,
    );
  }
}

/// README §6-1 `jobStatus`.
enum PremiumSajuJobStatus { queued, running, done, failed }

class PremiumSajuState extends ChangeNotifier {
  /// README §5 02 "태어난 시간" — 02b 바텀시트에서 "시간 없이 진행하기"를
  /// 누르면 false로 바뀐다. 기본값은 회원 프로필의 `birthTimeUnknown`이
  /// 아닌 반대 의미이므로(이 필드는 "안다"는 뜻), 화면 쪽에서 초기값을
  /// `!user.birthTimeUnknown`로 셋업한다.
  bool timeKnown = true;

  /// README §5 04 — 모두 선택 사항인 현실정보.
  PremiumSajuRealityInfo reality = const PremiumSajuRealityInfo();

  /// README §6-1 `pickedPack` — p100~p5000 | s390 | s990 | s1990.
  String? pickedPack;

  /// README §6-1 `reportTheme`/`appTheme` — 06h/13c 색상 선택.
  PremiumSajuThemeId reportTheme = PremiumSajuThemeId.sintong;
  PremiumSajuThemeId appTheme = PremiumSajuThemeId.sintong;

  /// README §6-1 생성 진행 상태(Step 3 서버 연동 전까지는 로컬 더미값).
  String? jobId;
  int? jobStage; // 1~5
  PremiumSajuJobStatus? jobStatus;

  /// README §6-1 `reportId` — 09 발급완료 이후 생성된 보고서 식별자.
  /// [Step 3 서버 연동] 이제 `DowanyeoReportJob.id`(= jobId)를 그대로 쓴다.
  String? reportId;

  /// [Step 3 서버 연동] admin_web status API가 success 시 내려주는 saju_engine
  /// `/saju/v3/dowanyeo-report` 응답 전체(9섹션 JSON)를 문자열로 보관한다.
  /// 요약/풀이 열람 화면(10/11)이 아직 이 필드를 소비하도록 연결되지는
  /// 않았다(현재는 kPremiumSajuStories 정적 메타데이터만 표시) — 추후 실제
  /// 생성 본문을 화면에 반영할 때 이 필드를 파싱해 사용하면 된다.
  String? reportResult;

  void setTimeKnown(bool value) {
    timeKnown = value;
    notifyListeners();
  }

  void setReality(PremiumSajuRealityInfo value) {
    reality = value;
    notifyListeners();
  }

  void setPickedPack(String? value) {
    pickedPack = value;
    notifyListeners();
  }

  void setReportTheme(PremiumSajuThemeId value) {
    reportTheme = value;
    notifyListeners();
  }

  void setAppTheme(PremiumSajuThemeId value) {
    appTheme = value;
    notifyListeners();
  }

  /// 신청 흐름을 처음부터 다시 시작할 때(예: 새 신청) 입력값만 리셋한다.
  /// 테마 선택(appTheme)은 사용자가 이미 고른 전역 취향이라 유지한다.
  void resetApplyFlow() {
    timeKnown = true;
    reality = const PremiumSajuRealityInfo();
    pickedPack = null;
    reportTheme = appTheme;
    jobId = null;
    jobStage = null;
    jobStatus = null;
    reportId = null;
    reportResult = null;
    notifyListeners();
  }

  /// [계정 격리 원칙] 로그아웃 시 이전 계정의 입력값이 다음 계정 화면에
  /// 잔존하지 않도록 전부 초기화한다.
  void clearOnLogout() {
    timeKnown = true;
    reality = const PremiumSajuRealityInfo();
    pickedPack = null;
    reportTheme = PremiumSajuThemeId.sintong;
    appTheme = PremiumSajuThemeId.sintong;
    jobId = null;
    jobStage = null;
    jobStatus = null;
    reportId = null;
    reportResult = null;
    notifyListeners();
  }
}
