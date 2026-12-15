import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../auth/application/auth_provider.dart';
import '../../../home/domain/manseryeok/manseryeok_policy.dart';
import '../../application/premium_saju_state.dart';
import '../../data/dowanyeo_pdf_builder.dart';
import '../../domain/premium_saju_report_data.dart';
import '../premium_saju_flow.dart';
import '../premium_saju_theme.dart';
import '../widgets/mini_cover.dart';
import '../widgets/premium_saju_screen_scaffold.dart';
import '../widgets/premium_saju_widgets.dart';

/// README §5 "12 다운로드 · 공유".
///
/// [Task D2 — PDF 생성/다운로드/공유 연동] "⇩ 기기에 PDF 저장" / "↗ 다른
/// 앱으로 공유" 두 버튼이 더 이상 스낵바 스텁이 아니라, saju_engine이
/// 이미 생성해 둔 `PremiumSajuState.reportResult`(9섹션)를
/// [DowanyeoPdfBuilder]로 실제 PDF 바이트로 렌더링한 뒤:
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
/// 텍스트를 PDF로 포장해 전달하는 것만 담당한다.
class PremiumSajuShareScreen extends StatefulWidget {
  const PremiumSajuShareScreen({super.key});

  @override
  State<PremiumSajuShareScreen> createState() =>
      _PremiumSajuShareScreenState();
}

class _PremiumSajuShareScreenState extends State<PremiumSajuShareScreen> {
  bool _busy = false;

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

  /// PDF 바이트를 1회 생성해 반환한다(저장/공유가 매번 다시 만들지 않도록
  /// 호출부에서 캐시하지 않고 단순히 공유 직전에 1회 생성 — 9섹션 텍스트
  /// 조립은 밀리초 단위라 재생성 비용이 낮다).
  Future<Uint8List?> _generatePdf(BuildContext context) async {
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
    return DowanyeoPdfBuilder.build(
      sections: sections,
      name: name,
      birthSummary: birthSummary,
      themeId: premiumState.reportTheme,
      reportData: reportData,
      timeKnown: premiumState.timeKnown,
    );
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
      if (mounted) setState(() => _busy = false);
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
      if (mounted) setState(() => _busy = false);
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
