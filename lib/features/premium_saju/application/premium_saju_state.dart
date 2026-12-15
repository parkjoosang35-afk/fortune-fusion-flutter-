import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  /// [Stage 2 — 자동 불러오기 판단] 04 화면에 아직 아무 입력도 없는
  /// "최초 상태"인지(서버 저장값 자동 복원 여부 결정에 사용).
  bool get isEmpty =>
      (marriage == null || marriage!.isEmpty) &&
      (kids == null || kids!.isEmpty) &&
      (job == null || job!.isEmpty) &&
      (love == null || love!.isEmpty) &&
      interest.isEmpty &&
      question.isEmpty;
}

/// README §6-1 `jobStatus`.
enum PremiumSajuJobStatus { queued, running, done, failed }

/// [Step 3 서버 연동 / reportResult 연동] saju_engine dowanyeo_v2가 내려주는
/// 섹션 1건의 구조(`dowanyeo_service.generate_dowanyeo_section()` 반환
/// dict)를 그대로 포팅한 읽기 전용 모델. [PremiumSajuState.reportResult]
/// (전체 JSON 문자열)를 섹션 단위로 쪼개 화면에 바로 쓸 수 있게 한다.
///
/// [source 구분] "llm"이면 실제 LLM 생성 본문, "rule_fallback"이면 계산값
/// 나열 폴백 본문이다(서버 LLM 키 미설정 또는 QA 재생성까지 실패한 경우 —
/// saju_api.py 문서화에 따르면 이 경우에도 200 응답은 정상 반환된다).
/// Dart 쪽에서 null 단정 없이 안전 캐스팅(`as num?`/`as String?`)만 쓴다
/// (OPERATIONS_POLICY 및 본 프로젝트의 Firebase 데이터 타입 사고 사례와
/// 동일한 이유 — 백엔드 응답 타입을 단정하지 않는다).
class PremiumSajuSectionResult {
  const PremiumSajuSectionResult({
    required this.partNo,
    required this.pdfTitle,
    required this.source,
    required this.text,
  });

  /// 1~9. `kPremiumSajuStories`의 `no`와 1:1 대응
  /// (`dowanyeo_sections.py`의 `DOWANYEO_SECTIONS[*].part_no`).
  final int partNo;

  /// 서버가 내려준 한글 제목(`dowanyeo_sections.py`의 `pdf_title`) —
  /// 화면은 이미 `kPremiumSajuStories`에 동일한 제목을 로컬로도 갖고
  /// 있으므로 주로 교차 검증/디버그용으로만 보관한다.
  final String pdfTitle;

  /// "llm" | "rule_fallback".
  final String source;

  /// 실제 본문(LLM 생성 또는 폴백 텍스트). 서버가 섹션 생성에 완전히
  /// 실패한 극히 드문 경우 빈 문자열일 수 있다 — 화면에서 빈 문자열이면
  /// 정적 teaser로 대체 표시한다.
  final String text;

  bool get isFallback => source == 'rule_fallback';

  factory PremiumSajuSectionResult.fromJson(Map<String, dynamic> json) {
    return PremiumSajuSectionResult(
      partNo: (json['part_no'] as num?)?.toInt() ?? 0,
      pdfTitle: json['pdf_title'] as String? ?? '',
      source: json['source'] as String? ?? 'rule_fallback',
      text: json['text'] as String? ?? '',
    );
  }
}

class PremiumSajuState extends ChangeNotifier {
  /// README §5 02 "태어난 시간" — 02b 바텀시트에서 "시간 없이 진행하기"를
  /// 누르면 false로 바뀐다. 기본값은 회원 프로필의 `birthTimeUnknown`이
  /// 아닌 반대 의미이므로(이 필드는 "안다"는 뜻), 화면 쪽에서 초기값을
  /// `!user.birthTimeUnknown`로 셋업한다.
  bool timeKnown = true;

  /// README §5 04 — 모두 선택 사항인 현실정보.
  PremiumSajuRealityInfo reality = const PremiumSajuRealityInfo();

  /// [정통종합사주 04 현실정보 "저장" 토글 — Stage 2] 04 화면 "다음에도 이
  /// 정보로 시작하기" 스위치 값. true면 05→06g 진행 시 [reality]의 5개
  /// 값을 서버(UserProfile)에 저장하고, false면 서버에 저장된 값을
  /// 비운다(신규 회원/저장 이력 없음은 기본 false로 시작).
  bool saveReality = false;

  /// [Stage 2] 04 화면 진입 시 "이전에 저장한 정보를 불러왔어요" 재확인
  /// 안내를 이미 보여줬는지(세션 1회만 표시 — 화면을 오가며 재진입해도
  /// 중복으로 다시 묻지 않는다).
  bool realityRestorePrompted = false;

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

  /// [reportResult 연동] `reportResult`를 `part_no`(1~9) 키의 맵으로 파싱해
  /// 캐시한다. `reportResult`가 바뀔 때마다(발급 직후, 재시도 등) 자동으로
  /// 다시 파싱하고, JSON 형태가 기대와 다르면(서버 응답 스키마가 바뀌었거나
  /// 네트워크 중간에 손상된 극히 드문 경우) 조용히 빈 맵으로 폴백한다 —
  /// 화면은 이 경우 정적 teaser로 자연스럽게 대체 표시되므로 크래시보다
  /// 안전하다(§Firebase 데이터 타입 안전 캐스팅 원칙과 동일한 방어 패턴).
  Map<int, PremiumSajuSectionResult> get sections {
    final raw = reportResult;
    if (raw == null || raw.isEmpty) return const {};
    if (_sectionsCache != null && _sectionsCacheSource == raw) {
      return _sectionsCache!;
    }
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final list = decoded['sections'] as List<dynamic>?;
      if (list == null) {
        _sectionsCache = const {};
      } else {
        final map = <int, PremiumSajuSectionResult>{};
        for (final item in list) {
          if (item is! Map<String, dynamic>) continue;
          final section = PremiumSajuSectionResult.fromJson(item);
          if (section.partNo > 0) map[section.partNo] = section;
        }
        _sectionsCache = map;
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[PremiumSajuState] reportResult 파싱 실패: $e');
      }
      _sectionsCache = const {};
    }
    _sectionsCacheSource = raw;
    return _sectionsCache!;
  }

  Map<int, PremiumSajuSectionResult>? _sectionsCache;
  String? _sectionsCacheSource;

  /// 이야기 번호(1~9)로 섹션 본문을 바로 찾는 헬퍼. 아직 발급 전이거나
  /// 해당 섹션이 응답에 없으면 null(화면이 정적 teaser로 대체 표시).
  PremiumSajuSectionResult? sectionByNo(int no) => sections[no];

  void setTimeKnown(bool value) {
    timeKnown = value;
    notifyListeners();
  }

  void setReality(PremiumSajuRealityInfo value) {
    reality = value;
    notifyListeners();
  }

  void setSaveReality(bool value) {
    saveReality = value;
    notifyListeners();
  }

  void markRealityRestorePrompted() {
    realityRestorePrompted = true;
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
    saveReality = false;
    realityRestorePrompted = false;
    pickedPack = null;
    reportTheme = appTheme;
    jobId = null;
    jobStage = null;
    jobStatus = null;
    reportId = null;
    reportResult = null;
    notifyListeners();
    unawaited(_clearPersistedJob());
  }

  /// [계정 격리 원칙] 로그아웃 시 이전 계정의 입력값이 다음 계정 화면에
  /// 잔존하지 않도록 전부 초기화한다.
  void clearOnLogout() {
    timeKnown = true;
    reality = const PremiumSajuRealityInfo();
    saveReality = false;
    realityRestorePrompted = false;
    pickedPack = null;
    reportTheme = PremiumSajuThemeId.sintong;
    appTheme = PremiumSajuThemeId.sintong;
    jobId = null;
    jobStage = null;
    jobStatus = null;
    reportId = null;
    reportResult = null;
    notifyListeners();
    unawaited(_clearPersistedJob());
  }

  // ── [Task D2 — 앱 재시작 대응] jobId/reportId/reportResult 로컬 영속화 ──
  //
  // 기존에는 이 상태가 순수 메모리에만 보관되어, 생성 중(07 진행 화면)이나
  // 발급 직후(09~13 화면)에 앱이 종료되면(백그라운드 OS 강제 종료, 브라우저
  // 새로고침 등) jobId/reportResult를 전부 잃어버려 복구할 방법이 없었다.
  // SharedPreferences에 최소 필드만 저장해, 다음 실행 때
  // [restorePersistedJob]으로 복원할 수 있게 한다. 계정 전환 시 다른 계정의
  // 값이 섞이지 않도록 [clearOnLogout]/[resetApplyFlow] 둘 다 저장소도
  // 함께 비운다.
  static const _prefsKeyJobId = 'premium_saju_job_id_v1';
  static const _prefsKeyReportId = 'premium_saju_report_id_v1';
  static const _prefsKeyReportResult = 'premium_saju_report_result_v1';
  static const _prefsKeyReportTheme = 'premium_saju_report_theme_v1';
  static const _prefsKeyJobStatus = 'premium_saju_job_status_v1';

  /// 현재 jobId/reportId/reportResult/reportTheme/jobStatus를 로컬에
  /// 저장한다. [jobId]가 생성 직후(06g 복주머니 확인 통과)일 때와
  /// [reportResult]가 발급 완료되었을 때(07 진행 화면 성공) 각각 호출한다.
  Future<void> persistJobState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (jobId == null) {
        await prefs.remove(_prefsKeyJobId);
      } else {
        await prefs.setString(_prefsKeyJobId, jobId!);
      }
      if (reportId == null) {
        await prefs.remove(_prefsKeyReportId);
      } else {
        await prefs.setString(_prefsKeyReportId, reportId!);
      }
      if (reportResult == null) {
        await prefs.remove(_prefsKeyReportResult);
      } else {
        await prefs.setString(_prefsKeyReportResult, reportResult!);
      }
      await prefs.setString(_prefsKeyReportTheme, reportTheme.apiKey);
      if (jobStatus == null) {
        await prefs.remove(_prefsKeyJobStatus);
      } else {
        await prefs.setString(_prefsKeyJobStatus, jobStatus!.name);
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[PremiumSajuState] persistJobState 실패: $e');
      }
    }
  }

  /// 앱 시작 시(로그인 성공 직후 등) 저장된 작업 상태를 복원한다. 저장된
  /// 값이 없으면 아무 것도 하지 않는다. 복원된 [jobStatus]가 `running`이면
  /// 호출부(예: 홈/보관함 진입 시점)가 [DowanyeoReportApi.status]로 폴링을
  /// 재개할지 판단할 수 있다 — 이 메서드 자체는 네트워크 호출을 하지 않는다.
  Future<void> restorePersistedJob() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final storedJobId = prefs.getString(_prefsKeyJobId);
      if (storedJobId == null) return; // 복원할 진행 중/완료 작업이 없음.
      jobId = storedJobId;
      reportId = prefs.getString(_prefsKeyReportId);
      reportResult = prefs.getString(_prefsKeyReportResult);
      reportTheme = PremiumSajuThemeIdLabel.fromApiKey(
        prefs.getString(_prefsKeyReportTheme),
      );
      final statusName = prefs.getString(_prefsKeyJobStatus);
      jobStatus = PremiumSajuJobStatus.values
          .where((e) => e.name == statusName)
          .cast<PremiumSajuJobStatus?>()
          .firstWhere((e) => e != null, orElse: () => null);
      notifyListeners();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[PremiumSajuState] restorePersistedJob 실패: $e');
      }
    }
  }

  Future<void> _clearPersistedJob() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefsKeyJobId);
      await prefs.remove(_prefsKeyReportId);
      await prefs.remove(_prefsKeyReportResult);
      await prefs.remove(_prefsKeyReportTheme);
      await prefs.remove(_prefsKeyJobStatus);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[PremiumSajuState] _clearPersistedJob 실패: $e');
      }
    }
  }
}
