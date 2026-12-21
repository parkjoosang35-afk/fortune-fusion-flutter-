import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../auth/application/auth_provider.dart';
import '../../../home/domain/manseryeok/manseryeok_policy.dart';
import '../../application/premium_saju_state.dart';
import '../../data/dowanyeo_pdf_builder.dart';
import '../../data/dowanyeo_report_api.dart';
import '../../domain/premium_saju_report_data.dart';
import '../premium_saju_flow.dart';
import '../premium_saju_theme.dart';
import '../widgets/mini_cover.dart';
import '../widgets/premium_saju_screen_scaffold.dart';
import '../widgets/premium_saju_widgets.dart';

/// README §5 "12 다운로드 · 공유".
///
/// [Task D2 — PDF 생성/다운로드/공유 연동, 최초 구현] "⇩ 기기에 PDF 저장" /
/// "↗ 다른 앱으로 공유" 두 버튼이 더 이상 스낵바 스텁이 아니다.
///
/// [TodoWrite #11 — 서버 PDF 엔드포인트로 교체, 2026-12] 최초 구현은
/// `PremiumSajuState.reportResult`(9섹션 텍스트)를 [DowanyeoPdfBuilder]로
/// 기기에서 직접 렌더링했다. 이제 admin_web이 saju_engine facts/
/// categories69 + Playwright로 "진짜 A4 전문 레이아웃" PDF를 서버에서
/// 생성해 qa-check까지 통과시킨 뒤 토큰 기반으로 내려주는 파이프라인
/// (TodoWrite #9b/#9c/#9e)을 갖췄으므로, 이 화면은 **그 서버 PDF를
/// 우선 사용**한다:
///   1) [PremiumSajuState.jobId]로 `DowanyeoReportApi.status()` 호출 →
///      이미 `pdfStatus=="ready"`면 토큰을 바로 재사용(불필요한 재생성
///      방지 — 서버 route.ts의 idempotent 설계와 합을 맞춘 것).
///   2) 아직 아니면 `DowanyeoReportApi.requestPdf()`로 생성을 트리거한다
///      (서버가 Playwright 렌더 + qa-check까지 전부 수행 — 여기서는
///      그 결과만 기다린다).
///   3) 발급된 토큰으로 `DowanyeoReportApi.downloadPdfBytes()`를 호출해
///      실제 PDF 바이트를 받는다.
/// 서버 경로가 실패하면(jobId 없음 — 보관함 옛 이력, 네트워크 오류,
/// qa-check 불합격 등) [DowanyeoPdfBuilder] 클라이언트 렌더링으로
/// **조용히 폴백**한다 — "서버가 잠깐 불안정하다고 저장 버튼 자체가
/// 멈추면 안 된다"는 신뢰성 우선 원칙(사용자 표준 지시: 완전히 flawless할
/// 것) 때문에 기존 클라이언트 빌더를 삭제하지 않고 안전망으로 유지한다.
/// 저장/공유 UI(Printing.sharePdf/Share.shareXFiles 호출부)는 바이트
/// 출처가 서버든 클라이언트든 동일하게 동작하므로 변경하지 않는다.
///
/// - 저장: 모바일은 OS 저장 위치 선택 다이얼로그(`Printing.sharePdf`가
///   아니라 `Printing.layoutPdf`는 인쇄용이라, 저장은 공유 시트의
///   "파일에 저장"을 이용), 웹은 브라우저 다운로드(printing 웹 구현이
///   `<a download>` 클릭으로 처리).
/// - 공유: `Share.shareXFiles`에 메모리 바이트(`XFile.fromData`)로 직접
///   전달한다(프로젝트 관례 — `path_provider`는 Web 미지원이라 디스크
///   경유 없이 메모리 기반으로만 처리, `tarot_result_screen.dart`/
///   `share_service.dart`와 동일 패턴).
///
/// 두 계산 엔진·dowanyeo_v2 생성 로직은 전혀 건드리지 않는다 — 이미 만들어진
/// 결과를 PDF로 받아 전달하는 것만 담당한다.
class PremiumSajuShareScreen extends StatefulWidget {
  const PremiumSajuShareScreen({super.key});

  @override
  State<PremiumSajuShareScreen> createState() =>
      _PremiumSajuShareScreenState();
}

class _PremiumSajuShareScreenState extends State<PremiumSajuShareScreen> {
  bool _busy = false;

  /// [TodoWrite #11] 진행 중 안내 문구(서버 PDF 생성은 Playwright 렌더가
  /// 포함돼 수 초~수십 초 걸릴 수 있어, 버튼 스피너만으로는 "멈춘 것
  /// 같다"는 오해를 줄 수 있다 — 단계별 문구로 진행 상황을 알린다).
  String? _busyMessage;

  final _reportApi = DowanyeoReportApi();

  String _resolveName(BuildContext context) {
    final user = context.read<AuthProvider>().currentUser;
    return user?.realName?.trim().isNotEmpty == true
        ? user!.realName!
        : (user?.nickname ?? '회원');
  }

  String _resolveBirthSummary(BuildContext context) {
    final user = context.read<AuthProvider>().currentUser;
    final premiumState = context.read<PremiumSajuState>();
    final date = user?.birthDate ?? '생년월일 비공개';
    final calendar = user?.isLunar == true ? '음력' : '양력';
    final sex = switch (user?.gender) {
      'male' || 'M' || '남' || '남성' => '남성',
      'female' || 'F' || '여' || '여성' => '여성',
      _ => '비공개',
    };
    final time = premiumState.timeKnown
        ? (user?.birthTime ?? '시간 비공개')
        : '시간 모름';
    return '$date($calendar) · $sex · $time';
  }

  /// [PremiumSajuPreviewScreen]과 동일한 출생정보 파싱 패턴으로
  /// [PremiumSajuReportData]를 1회 계산한다. 회원 생년월일이 없거나
  /// 파싱에 실패하면(= 무료 미리보기 화면과 동일한 예외 상황) null을
  /// 반환해 호출부가 "본문 텍스트만" 폴백 경로로 PDF를 만들 수 있게 한다
  /// (README "엔진 데이터를 만들면 된다"는 전제는 생년월일이 확보된
  /// 경우에만 성립 — 값이 없는 경우까지 숨기지 않고 그대로 실패를 알린다).
  PremiumSajuReportData? _buildReportData(BuildContext context) {
    final user = context.read<AuthProvider>().currentUser;
    final premiumState = context.read<PremiumSajuState>();
    final timeKnown = premiumState.timeKnown;
    if (user?.birthDate == null) return null;
    final parts = user!.birthDate!.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    var hh = 12, mm = 0;
    if (timeKnown && (user.birthTime?.isNotEmpty ?? false)) {
      final tp = user.birthTime!.split(':');
      if (tp.length == 2) {
        hh = int.tryParse(tp[0]) ?? 12;
        mm = int.tryParse(tp[1]) ?? 0;
      }
    }
    try {
      return PremiumSajuReportDataBuilder.build(
        year: y,
        month: m,
        day: d,
        hour: hh,
        minute: mm,
        gender: user.gender ?? 'unknown',
        calendarType: user.isLunar
            ? CalendarInputType.lunar
            : CalendarInputType.solar,
        isLeapMonth: user.isLeapMonth,
      );
    } catch (_) {
      return null;
    }
  }

  /// [TodoWrite #11] 서버가 이미 발급해 둔(또는 지금 새로 발급하는)
  /// "진짜" A4 전문 PDF 바이트를 받아온다. 아래 세 경우 모두 null을
  /// 반환해 호출부가 클라이언트 폴백으로 넘어가게 한다:
  /// - `PremiumSajuState.jobId`가 없음(보관함의 과거 세션 복원 등으로
  ///   현재 jobId를 모르는 매우 드문 경우)
  /// - status/requestPdf/downloadPdfBytes 중 하나라도 실패(네트워크
  ///   오류, qa-check 불합격 등)
  /// - 성공했지만 바이트가 비정상적으로 작음(0바이트 등 방어적 점검)
  ///
  /// [진행 안내] 서버 Playwright 렌더가 새로 필요한 경우 수십 초가 걸릴
  /// 수 있어, 각 단계마다 [_busyMessage]를 갱신해 화면에 노출한다(버튼
  /// 스피너만으로는 "멈춘 것 같다"는 오인 방지).
  Future<Uint8List?> _fetchServerPdfBytes(BuildContext context) async {
    final premiumState = context.read<PremiumSajuState>();
    final jobId = premiumState.jobId ?? premiumState.reportId;
    if (jobId == null) {
      debugPrint('[PremiumSajuShareScreen] jobId 없음 — 서버 PDF 스킵');
      return null;
    }

    // 1) 이미 ready인지 먼저 확인(불필요한 재생성 방지 — route.ts의
    // idempotent 설계와 합을 맞춤). reportResult는 이미 메모리에 있으므로
    // status 호출 자체가 비싸지 않다(짧은 타임아웃 10초).
    if (mounted) setState(() => _busyMessage = '파일 준비 상태를 확인하고 있어요…');
    final statusResult = await _reportApi.status(jobId);
    if (!context.mounted) return null;

    String? token;
    if (statusResult.success && statusResult.data!.isPdfReady) {
      token = statusResult.data!.pdfDownloadToken;
    } else {
      // 2) 아직 준비 안 됨 — 생성을 트리거한다(서버가 Playwright 렌더 +
      // qa-check까지 전부 수행, 최대 수십 초).
      if (mounted) {
        setState(() => _busyMessage = '전문 PDF를 만들고 있어요 · 잠시만 기다려주세요…');
      }
      final pdfResult = await _reportApi.requestPdf(jobId);
      if (!context.mounted) return null;
      if (!pdfResult.success) {
        debugPrint(
          '[PremiumSajuShareScreen] requestPdf 실패 -> '
          '${pdfResult.errorMessage} — 클라이언트 폴백으로 전환',
        );
        return null;
      }
      token = pdfResult.data!.pdfDownloadToken;
    }
    if (token == null) {
      // 방어적 분기 — isPdfReady가 이미 pdfDownloadToken != null을
      // 보장하고 requestPdf 성공 응답도 항상 토큰을 포함하므로 정상
      // 경로에서는 도달할 수 없다(§발명 금지 — null 단정 대신 안전
      // 분기만 둔다).
      debugPrint('[PremiumSajuShareScreen] 토큰 없음(비정상) — 클라이언트 폴백으로 전환');
      return null;
    }

    // 3) 토큰으로 실제 바이트 다운로드.
    if (mounted) setState(() => _busyMessage = '파일을 내려받고 있어요…');
    final downloadResult = await _reportApi.downloadPdfBytes(
      jobId: jobId,
      token: token,
    );
    if (!context.mounted) return null;
    if (!downloadResult.success) {
      debugPrint(
        '[PremiumSajuShareScreen] downloadPdfBytes 실패 -> '
        '${downloadResult.errorMessage} — 클라이언트 폴백으로 전환',
      );
      return null;
    }
    final bytes = downloadResult.data!;
    if (bytes.isEmpty) {
      debugPrint('[PremiumSajuShareScreen] 서버 PDF가 0바이트 — 클라이언트 폴백으로 전환');
      return null;
    }
    return bytes;
  }

  /// PDF 바이트를 1회 생성해 반환한다. [TodoWrite #11]부터는 서버가 만든
  /// "진짜" 전문 PDF([_fetchServerPdfBytes])를 우선 시도하고, 서버 경로가
  /// 어떤 이유로든 실패하면 기기에서 즉시 만들 수 있는
  /// [DowanyeoPdfBuilder] 클라이언트 렌더링으로 조용히 폴백한다 — 저장/
  /// 공유 버튼이 서버 상태에 따라 완전히 막히는 일이 없도록 하기 위함
  /// (사용자 표준 지시: 완전히 flawless할 것 — 폴백 없이 서버 장애 시
  /// 버튼이 그냥 죽는 것은 이 원칙 위반).
  Future<Uint8List?> _generatePdf(BuildContext context) async {
    final serverBytes = await _fetchServerPdfBytes(context);
    if (serverBytes != null) {
      if (mounted) setState(() => _busyMessage = null);
      return serverBytes;
    }
    if (!context.mounted) return null;

    if (mounted) setState(() => _busyMessage = '기기에서 PDF를 만들고 있어요…');
    final premiumState = context.read<PremiumSajuState>();
    final sections = premiumState.sections;
    if (sections.isEmpty) {
      if (!context.mounted) return null;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('아직 풀이 내용을 불러오지 못했어요. 잠시 후 다시 시도해주세요.')),
      );
      return null;
    }
    final name = _resolveName(context);
    final birthSummary = _resolveBirthSummary(context);
    final reportData = _buildReportData(context);
    final bytes = await DowanyeoPdfBuilder.build(
      sections: sections,
      name: name,
      birthSummary: birthSummary,
      themeId: premiumState.reportTheme,
      reportData: reportData,
      timeKnown: premiumState.timeKnown,
    );
    if (mounted) setState(() => _busyMessage = null);
    return bytes;
  }

  Future<void> _handleSave(BuildContext context) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await _generatePdf(context);
      if (bytes == null || !context.mounted) return;
      final name = _resolveName(context);
      final ok = await Printing.sharePdf(
        bytes: bytes,
        filename: '${name}_정통종합사주.pdf',
      );
      if (!context.mounted) return;
      if (!ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('PDF 저장을 완료하지 못했어요. 다시 시도해주세요.')),
        );
      } else if (kIsWeb) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('PDF 파일을 다운로드했어요.')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('PDF 저장 중 오류가 발생했어요. 다시 시도해주세요.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _busyMessage = null;
        });
      }
    }
  }

  Future<void> _handleShare(BuildContext context) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (kIsWeb) {
        // [Web 공유 한계] `share_plus`의 웹 구현은 파일 첨부 공유를
        // 지원하지 않는 브라우저가 많고(`safe_share.dart` 문서 참고),
        // PDF 바이너리 첨부가 필요한 이 화면은 "다른 앱으로 공유" 대신
        // 바로 다운로드로 유도한다 — 거짓으로 공유 성공을 표시하지 않는다.
        await _handleSave(context);
        return;
      }
      final bytes = await _generatePdf(context);
      if (bytes == null || !context.mounted) return;
      final name = _resolveName(context);
      final result = await Share.shareXFiles(
        [
          XFile.fromData(
            bytes,
            name: '${name}_정통종합사주.pdf',
            mimeType: 'application/pdf',
          ),
        ],
        text: '$name 님의 정통종합사주 · 귀인지도',
        subject: '정통종합사주 결과 · 귀인지도',
      );
      if (!context.mounted) return;
      if (result.status == ShareResultStatus.unavailable) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('공유할 앱을 찾지 못했어요. PDF를 먼저 저장해주세요.')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('공유 중 오류가 발생했어요. 다시 시도해주세요.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _busyMessage = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;
    final name = user?.realName?.trim().isNotEmpty == true
        ? user!.realName!
        : (user?.nickname ?? '회원');

    return PremiumSajuScreenScaffold(
      screenId: PremiumSajuScreenId.share,
      child: Builder(
        builder: (context) {
          final colors = PremiumSajuTheme.of(context);
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: SajuHeaderBar(title: '다운로드 · 공유'),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: Column(
                    children: [
                      SajuCard(
                        child: Row(
                          children: [
                            MiniCover(name: name, width: 64),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${name}_정통종합사주.pdf',
                                    style: TextStyle(
                                      fontFamily: PremiumSajuTokens.fontUi,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5,
                                      color: colors.ivory,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'A4 · 전체 풀이 · 한글 폰트 포함',
                                    style: TextStyle(
                                      fontFamily: PremiumSajuTokens.fontUi,
                                      fontSize: 11.5,
                                      color: colors.ivory2,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      GoldButton(
                        label: '⇩ 기기에 PDF 저장',
                        busy: _busy,
                        onPressed: _busy ? null : () => _handleSave(context),
                      ),
                      const SizedBox(height: 8),
                      GhostButton(
                        label: kIsWeb ? '⇩ PDF 다운로드' : '↗ 다른 앱으로 공유',
                        onPressed: _busy ? null : () => _handleShare(context),
                      ),
                      // [TodoWrite #11] 서버 PDF 생성/다운로드 단계별 진행
                      // 안내 — 수십 초가 걸릴 수 있는 서버 Playwright 렌더
                      // 중에 버튼 스피너만으로는 "멈춘 것 같다"는 오해를
                      // 줄 수 있어 단계 문구를 보여준다.
                      if (_busy && _busyMessage != null) ...[
                        const SizedBox(height: 10),
                        SajuBodyText(
                          _busyMessage!,
                          textAlign: TextAlign.center,
                          fontSize: 12,
                          color: colors.gold,
                        ),
                      ],
                      const SizedBox(height: 16),
                      SajuBodyText(
                        '파일에는 구매자 정보가 은은하게 새겨져 있어요. '
                        '개인 소장용으로 이용해 주세요.',
                        textAlign: TextAlign.center,
                        fontSize: 12.5,
                        color: colors.ivory2,
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
