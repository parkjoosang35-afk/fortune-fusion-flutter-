import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../core/api/api_result.dart';
import '../../../core/auth/auth_token_store.dart';
import '../../../core/config/env_config.dart';

/// admin_web `POST /api/public/premium-saju/dowanyeo-report/start` 응답.
class DowanyeoReportStartResult {
  const DowanyeoReportStartResult({required this.jobId});

  final String jobId;
}

/// admin_web `GET /api/public/premium-saju/dowanyeo-report/status/[jobId]` 응답.
///
/// [status]는 서버의 `pending`/`success`/`failed` 세 값 중 하나를 그대로
/// 전달한다(진행 "단계"는 서버가 내려주지 않는다 — 5단계 감성 문구는
/// progress_screen이 자체 타이머로 순환 표시하고, 이 결과는 최종
/// 성공/실패 판정에만 쓰인다).
///
/// [TodoWrite #11 — 서버 PDF 연동] admin_web TodoWrite #9e가 status 응답에
/// 추가한 `pdfStatus`/`pdfDownloadToken`/`pdfExpiresAt` 3개 필드를 그대로
/// 옮겨 담는다. `pdfDownloadToken`/`pdfExpiresAt`은 서버가 `pdfStatus ==
/// "ready"`일 때만 채워 보낸다(그 외에는 항상 null — 서버 쪽
/// `pdfReady` 판정과 동일 — 토큰 미노출로 보안 유지). `pdfStatus` 자체는
/// null일 수 없지만(서버가 항상 `job.pdfStatus` 문자열을 내려줌), 과거
/// 버전 서버/네트워크 파손 등 예외적 상황에 대비해 안전 캐스팅 +
/// 기본값('pending')을 쓴다(§Firebase 데이터 타입 안전 캐스팅 원칙과
/// 동일한 방어 패턴).
class DowanyeoReportStatusResult {
  const DowanyeoReportStatusResult({
    required this.jobId,
    required this.status,
    required this.result,
    required this.errorMessage,
    required this.refunded,
    required this.pdfStatus,
    required this.pdfDownloadToken,
    required this.pdfExpiresAt,
  });

  final String jobId;
  final String status; // pending | success | failed
  final Map<String, dynamic>? result;
  final String? errorMessage;
  final bool refunded;

  /// pending | generating | ready | expired | failed(PDF 생성 자체 상태 —
  /// [status]의 리포트 생성 상태와는 별개 상태기계).
  final String pdfStatus;

  /// [pdfStatus]가 "ready"일 때만 값이 있다 — 다운로드 URL 조립에 사용.
  final String? pdfDownloadToken;

  /// [pdfStatus]가 "ready"일 때만 값이 있다.
  final DateTime? pdfExpiresAt;

  bool get isPending => status == 'pending';
  bool get isSuccess => status == 'success';
  bool get isFailed => status == 'failed';

  /// 서버가 이미 PDF를 발급해 두었고 즉시 다운로드 가능한 상태인지.
  bool get isPdfReady => pdfStatus == 'ready' && pdfDownloadToken != null;
}

/// [보관함 다건화 — 2026-12] admin_web `GET
/// /api/public/premium-saju/dowanyeo-report/list` 응답의 항목 1건.
///
/// 목록 화면(13 보관함)에 필요한 최소 필드만 담는다 — 9섹션 전체 본문
/// (result/resultJson)은 용량이 커서 목록에 포함되지 않으며, 상세 열람은
/// 기존 [DowanyeoReportApi.status]가 그대로 담당한다(새 메커니즘을 만들지
/// 않는다).
class DowanyeoReportListItem {
  const DowanyeoReportListItem({
    required this.jobId,
    required this.status,
    required this.createdAt,
    required this.completedAt,
    required this.refunded,
  });

  final String jobId;

  /// pending | success | failed.
  final String status;
  final DateTime createdAt;
  final DateTime? completedAt;
  final bool refunded;

  bool get isPending => status == 'pending';
  bool get isSuccess => status == 'success';
  bool get isFailed => status == 'failed';

  factory DowanyeoReportListItem.fromJson(Map<String, dynamic> json) {
    final createdRaw = json['createdAt'] as String?;
    final completedRaw = json['completedAt'] as String?;
    return DowanyeoReportListItem(
      jobId: json['jobId'].toString(),
      status: json['status'] as String? ?? 'pending',
      createdAt: createdRaw != null
          ? (DateTime.tryParse(createdRaw) ?? DateTime.now())
          : DateTime.now(),
      completedAt: completedRaw != null
          ? DateTime.tryParse(completedRaw)
          : null,
      refunded: json['refunded'] as bool? ?? false,
    );
  }
}

/// README §5 \"06g 복주머니 확인\" → \"07 생성 진행\"의 실 서버 연동 전용
/// Repository. admin_web이 (1) 지갑 990개 원자적 차감 + Job 생성,
/// (2) saju_engine `/saju/v3/dowanyeo-report` 호출(최대 10분, 실측 321초),
/// (3) 실패 시 자동 환불까지 전부 처리하므로, 이 클래스는 start/status 두
/// HTTP 호출만 담당한다 — 복주머니 차감 로직 자체(WalletProvider/
/// WalletRepository)는 여기서 다시 구현하지 않는다(서버가 단일 진실원).
class DowanyeoReportApi {
  /// POST /dowanyeo-report/start — 로그인한 사용자의 등록된 생년월일시로
  /// 생성을 신청한다. [question]은 README §5 04 \"현실정보\"의 자유 질문
  /// (PremiumSajuRealityInfo.question)을 그대로 전달한다.
  ///
  /// [marriage]/[kids]/[job]/[love]/[interest]는 2026-12 추가된 "현실정보"
  /// 5개 구조화 필드(PremiumSajuRealityInfo와 1:1 대응)로, admin_web
  /// route.ts의 parseReality() → saju_engine DowanyeoReportRequestV3의
  /// 동일 이름 필드로 그대로 전달된다. 전부 선택값 — 생략 시 기존 동작과
  /// 100% 동일하다(하위 호환).
  Future<ApiResult<DowanyeoReportStartResult>> start({
    String? question,
    String? marriage,
    String? kids,
    String? job,
    String? love,
    List<String>? interest,
  }) async {
    final uri = Uri.parse(
      '${EnvConfig.adminApiBaseUrl}/api/public/premium-saju/dowanyeo-report/start',
    );
    debugPrint('[DowanyeoReportApi] [start] 요청 시작');

    try {
      final headers = {
        'Content-Type': 'application/json',
        ...await AuthTokenStore.authHeader(),
      };
      final response = await http
          .post(
            uri,
            headers: headers,
            body: jsonEncode({
              if (question != null) 'question': question,
              if (marriage != null) 'marriage': marriage,
              if (kids != null) 'kids': kids,
              if (job != null) 'job': job,
              if (love != null) 'love': love,
              if (interest != null) 'interest': interest,
            }),
          )
          .timeout(const Duration(seconds: 15));

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200 || decoded['success'] != true) {
        final error = decoded['error'] as String? ?? '신청에 실패했습니다.';
        debugPrint('[DowanyeoReportApi] [start] 실패 -> $error');
        return ApiResult.fail(error, code: decoded['code'] as String?);
      }

      final data = decoded['data'] as Map<String, dynamic>;
      final jobId = data['jobId'].toString();
      debugPrint('[DowanyeoReportApi] [start] 성공 -> jobId=$jobId');
      return ApiResult.ok(DowanyeoReportStartResult(jobId: jobId));
    } catch (e) {
      debugPrint('[DowanyeoReportApi] [start] 예외 -> $e');
      return ApiResult.fail('신청 중 오류가 발생했습니다: $e');
    }
  }

  /// GET /dowanyeo-report/list — 로그인한 사용자의 전체 발급 이력을
  /// createdAt desc로 반환한다(13 보관함 전용). [README §5 "13 나의 사주
  /// 보관함"] "여러 건의 발급 이력을 보관하는 서버 목록 API"가 바로 이
  /// 메서드다 — 이전에는 서버 API가 없어 [PremiumSajuState.reportId]
  /// (세션 메모리의 "방금 발급된 1건")만 화면에 보여줄 수 있었다.
  Future<ApiResult<List<DowanyeoReportListItem>>> list() async {
    final uri = Uri.parse(
      '${EnvConfig.adminApiBaseUrl}/api/public/premium-saju/dowanyeo-report/list',
    );

    try {
      final headers = {
        'Accept': 'application/json',
        ...await AuthTokenStore.authHeader(),
      };
      final response = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 10));

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200 || decoded['success'] != true) {
        final error = decoded['error'] as String? ?? '보관함을 불러오지 못했습니다.';
        debugPrint('[DowanyeoReportApi] [list] 실패 -> $error');
        return ApiResult.fail(error, code: decoded['code'] as String?);
      }

      final data = decoded['data'] as Map<String, dynamic>;
      final rawJobs = data['jobs'] as List<dynamic>? ?? const [];
      final items = rawJobs
          .whereType<Map<String, dynamic>>()
          .map(DowanyeoReportListItem.fromJson)
          .toList();
      return ApiResult.ok(items);
    } catch (e) {
      debugPrint('[DowanyeoReportApi] [list] 예외 -> $e');
      return ApiResult.fail('보관함을 불러오는 중 오류가 발생했습니다: $e');
    }
  }

  /// GET /dowanyeo-report/status/[jobId] — 3초 간격 폴링 전용(progress_screen).
  /// [보관함 다건화] 목록에서 "열기"를 누른 특정 리포트의 전체 9섹션 본문을
  /// 가져올 때도 그대로 재사용한다(이미 완료된 jobId를 넣으면 즉시
  /// isSuccess와 함께 result가 내려온다 — 폴링 전용이 아님).
  Future<ApiResult<DowanyeoReportStatusResult>> status(String jobId) async {
    final uri = Uri.parse(
      '${EnvConfig.adminApiBaseUrl}/api/public/premium-saju/dowanyeo-report/status/$jobId',
    );

    try {
      final headers = {
        'Accept': 'application/json',
        ...await AuthTokenStore.authHeader(),
      };
      final response = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 10));

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200 || decoded['success'] != true) {
        final error = decoded['error'] as String? ?? '진행 상태를 불러오지 못했습니다.';
        debugPrint('[DowanyeoReportApi] [status] 실패 -> $error');
        return ApiResult.fail(error, code: decoded['code'] as String?);
      }

      final data = decoded['data'] as Map<String, dynamic>;
      final pdfExpiresRaw = data['pdfExpiresAt'] as String?;
      return ApiResult.ok(
        DowanyeoReportStatusResult(
          jobId: data['jobId'].toString(),
          status: data['status'] as String,
          result: data['result'] as Map<String, dynamic>?,
          errorMessage: data['errorMessage'] as String?,
          refunded: data['refunded'] as bool? ?? false,
          pdfStatus: data['pdfStatus'] as String? ?? 'pending',
          pdfDownloadToken: data['pdfDownloadToken'] as String?,
          pdfExpiresAt: pdfExpiresRaw != null
              ? DateTime.tryParse(pdfExpiresRaw)
              : null,
        ),
      );
    } catch (e) {
      debugPrint('[DowanyeoReportApi] [status] 예외 -> $e');
      return ApiResult.fail('진행 상태 조회 중 오류가 발생했습니다: $e');
    }
  }

  /// POST /dowanyeo-report/pdf/[jobId] — admin_web TodoWrite #9b가 만든
  /// 서버 PDF 생성 트리거. 이미 `pdfStatus=="ready"`인 Job이면 서버가
  /// Playwright 렌더를 다시 돌리지 않고 기존 토큰/만료일을 그대로
  /// idempotent하게 돌려준다(route.ts 주석 참고) — 이 메서드를 "먼저
  /// status로 ready를 확인한 뒤에만 호출"하도록 제한할 필요가 없다.
  ///
  /// saju_engine facts/categories69 재호출 + Playwright A4 렌더가 포함돼
  /// 수 초~수십 초가 걸릴 수 있으므로 타임아웃을 60초로 길게 둔다(다른
  /// 메서드들의 10~15초보다 김 — 실측 기준 재조정 가능).
  Future<ApiResult<DowanyeoReportPdfResult>> requestPdf(String jobId) async {
    final uri = Uri.parse(
      '${EnvConfig.adminApiBaseUrl}/api/public/premium-saju/dowanyeo-report/pdf/$jobId',
    );
    debugPrint('[DowanyeoReportApi] [requestPdf] 요청 시작 jobId=$jobId');

    try {
      final headers = {
        'Content-Type': 'application/json',
        ...await AuthTokenStore.authHeader(),
      };
      final response = await http
          .post(uri, headers: headers)
          .timeout(const Duration(seconds: 60));

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200 || decoded['success'] != true) {
        final error = decoded['error'] as String? ?? 'PDF 생성에 실패했습니다.';
        debugPrint('[DowanyeoReportApi] [requestPdf] 실패 -> $error');
        return ApiResult.fail(error, code: decoded['code'] as String?);
      }

      final data = decoded['data'] as Map<String, dynamic>;
      final pdfExpiresRaw = data['pdfExpiresAt'] as String?;
      debugPrint('[DowanyeoReportApi] [requestPdf] 성공 -> jobId=$jobId');
      return ApiResult.ok(
        DowanyeoReportPdfResult(
          jobId: data['jobId'].toString(),
          pdfStatus: data['pdfStatus'] as String? ?? 'ready',
          pdfDownloadToken: data['pdfDownloadToken'] as String,
          pdfExpiresAt: pdfExpiresRaw != null
              ? DateTime.tryParse(pdfExpiresRaw)
              : null,
        ),
      );
    } catch (e) {
      debugPrint('[DowanyeoReportApi] [requestPdf] 예외 -> $e');
      return ApiResult.fail('PDF 생성 중 오류가 발생했습니다: $e');
    }
  }

  /// GET /dowanyeo-report/pdf/[jobId]/download?token=... — admin_web
  /// TodoWrite #9c가 만든 토큰 검증 다운로드 라우트에서 실제 PDF 바이트를
  /// 받아온다. 이 라우트는 의도적으로 JWT를 요구하지 않는다(Flutter가
  /// webview/브라우저 다운로드로도 쓸 수 있도록 토큰 자체가 자격증명 —
  /// route.ts 주석 참고)이므로 여기서도 Authorization 헤더를 붙이지
  /// 않는다. Playwright가 이미 렌더해 저장해 둔 완성 파일을 그대로
  /// 내려받는 것뿐이라 짧은 타임아웃(20초)으로 충분하다.
  Future<ApiResult<Uint8List>> downloadPdfBytes({
    required String jobId,
    required String token,
  }) async {
    final uri = Uri.parse(
      '${EnvConfig.adminApiBaseUrl}/api/public/premium-saju/dowanyeo-report/pdf/$jobId/download',
    ).replace(queryParameters: {'token': token});
    debugPrint('[DowanyeoReportApi] [downloadPdfBytes] 요청 시작 jobId=$jobId');

    try {
      final response = await http.get(uri).timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) {
        String error = 'PDF 다운로드에 실패했습니다.';
        try {
          final decoded = jsonDecode(response.body) as Map<String, dynamic>;
          if (decoded['code'] == 'EXPIRED') {
            error = decoded['error'] as String? ??
                '다운로드 유효기간(발급 후 3개월)이 지났습니다. 리포트 화면에서 PDF를 다시 받아주세요.';
          } else if (decoded['error'] is String) {
            error = decoded['error'] as String;
          }
        } catch (_) {
          // 바디가 JSON이 아닐 수 있음(예상치 못한 프록시 오류 페이지 등) —
          // 그런 경우 위 기본 메시지를 그대로 사용한다.
        }
        debugPrint(
          '[DowanyeoReportApi] [downloadPdfBytes] 실패 '
          '-> ${response.statusCode} $error',
        );
        return ApiResult.fail(
          error,
          code: response.statusCode == 410 ? 'EXPIRED' : 'DOWNLOAD_FAILED',
        );
      }
      debugPrint(
        '[DowanyeoReportApi] [downloadPdfBytes] 성공 '
        '-> ${response.bodyBytes.length} bytes',
      );
      return ApiResult.ok(response.bodyBytes);
    } catch (e) {
      debugPrint('[DowanyeoReportApi] [downloadPdfBytes] 예외 -> $e');
      return ApiResult.fail('PDF 다운로드 중 오류가 발생했습니다: $e');
    }
  }
}

/// admin_web `POST /api/public/premium-saju/dowanyeo-report/pdf/[jobId]` 응답.
class DowanyeoReportPdfResult {
  const DowanyeoReportPdfResult({
    required this.jobId,
    required this.pdfStatus,
    required this.pdfDownloadToken,
    required this.pdfExpiresAt,
  });

  final String jobId;
  final String pdfStatus; // 성공 응답에서는 항상 "ready".
  final String pdfDownloadToken;
  final DateTime? pdfExpiresAt;
}
