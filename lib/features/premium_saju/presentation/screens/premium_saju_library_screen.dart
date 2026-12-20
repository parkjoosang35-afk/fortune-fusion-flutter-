import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../auth/application/auth_provider.dart';
import '../../application/premium_saju_state.dart';
import '../../data/dowanyeo_report_api.dart';
import '../premium_saju_flow.dart';
import '../premium_saju_theme.dart';
import '../widgets/mini_cover.dart';
import '../widgets/premium_saju_screen_scaffold.dart';
import '../widgets/premium_saju_widgets.dart';
import 'premium_saju_intro_screen.dart';
import 'premium_saju_progress_screen.dart';
import 'premium_saju_reading_screen.dart';
import 'premium_saju_refund_info_screen.dart';
import 'premium_saju_share_screen.dart';
import 'premium_saju_style_screen.dart';

/// README §5 "13 나의 사주 보관함".
///
/// [보관함 다건화 — 2026-12] 이전에는 [PremiumSajuState.reportId]로 "현재
/// 세션에서 방금 발급된 리포트 1건"만 표시했다(새 신청을 하면
/// `resetApplyFlow()`가 이 값을 지워 과거 리포트를 다시 볼 방법이 없었음
/// — "PDF 평생 소장 · 보관함에서 언제든 다시 열람"이라는 인트로 화면 안내
/// 문구와 실제 동작이 어긋나는 상태였다). 이제 서버
/// (`DowanyeoReportApi.list()` → admin_web `GET /dowanyeo-report/list`)가
/// 로그인 사용자의 전체 발급 이력(`DowanyeoReportJob`)을 내려주므로, 그
/// 목록을 그대로 렌더링한다 — 코드 주석이 예고했던 "Step 3: 데이터
/// 소스만 교체" 작업.
///
/// 목록 항목의 본문(9섹션 전체)은 목록 응답에 포함되지 않는다(용량 절약).
/// "열기"/"⇩ 저장"을 누르면 그 jobId로 [DowanyeoReportApi.status]를 1회
/// 호출해 [PremiumSajuState]에 채운 뒤, 기존 11(풀이 열람)/12(다운로드·
/// 공유) 화면을 그대로 재사용한다 — 새 화면/메커니즘을 만들지 않는다.
class PremiumSajuLibraryScreen extends StatefulWidget {
  const PremiumSajuLibraryScreen({super.key});

  @override
  State<PremiumSajuLibraryScreen> createState() =>
      _PremiumSajuLibraryScreenState();
}

class _PremiumSajuLibraryScreenState extends State<PremiumSajuLibraryScreen> {
  final _api = DowanyeoReportApi();
  List<DowanyeoReportListItem>? _items;
  String? _error;
  bool _loading = true;
  String? _openingJobId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await _api.list();
    if (!mounted) return;
    if (result.success) {
      setState(() {
        _items = result.data;
        _loading = false;
      });
    } else {
      setState(() {
        _error = result.errorMessage ?? '보관함을 불러오지 못했어요.';
        _loading = false;
      });
    }
  }

  /// [Task D2 — 앱 재시작 대응 재사용] 로컬에 영속 저장된 "방금 생성 중/
  /// 완료"인 작업이 있고, 그 jobId가 서버 목록에도 있다면(거의 항상
  /// 그렇다) 해당 카드에 상태 배지를 덧붙이기 위한 보조 판정.
  bool _isResumableJobId(PremiumSajuState state, String jobId) {
    return state.jobId == jobId &&
        state.reportId == null &&
        state.jobStatus != PremiumSajuJobStatus.failed;
  }

  /// 목록 항목의 9섹션 본문을 가져와 [PremiumSajuState]에 채운 뒤
  /// [onReady]를 호출한다(열람/저장 화면 진입 직전 공통 로직). 이미
  /// 로컬 상태의 reportId가 이 jobId와 같다면 재호출하지 않는다(현재
  /// 세션에서 방금 만든 리포트를 다시 여는 흔한 경우 — 불필요한 재요청
  /// 방지).
  Future<void> _openReport(
    DowanyeoReportListItem item,
    void Function(BuildContext context) onReady,
  ) async {
    final state = context.read<PremiumSajuState>();
    if (state.reportId == item.jobId && state.reportResult != null) {
      onReady(context);
      return;
    }
    setState(() => _openingJobId = item.jobId);
    final result = await _api.status(item.jobId);
    if (!mounted) return;
    setState(() => _openingJobId = null);
    if (!result.success || result.data?.isSuccess != true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.errorMessage ?? '풀이 내용을 불러오지 못했어요. 다시 시도해주세요.'),
        ),
      );
      return;
    }
    final status = result.data!;
    state.reportId = item.jobId;
    // PremiumSajuState.reportResult는 JSON 문자열을 기대한다
    // (progress_screen의 jsonEncode(status.result)와 동일한 포맷).
    state.reportResult = status.result == null
        ? null
        : jsonEncode(status.result);
    if (!mounted) return;
    onReady(context);
  }

  /// "다시 시도"/"이어서 확인하기" → 07 진행 화면으로 이동하기 전에 반드시
  /// 호출해야 한다. [PremiumSajuProgressScreen]은 생성자 파라미터가 아니라
  /// [PremiumSajuState.jobId](전역 공유 상태)를 읽어 그 작업을 폴링한다 —
  /// 보관함의 과거 항목(`item.jobId`)이 현재 세션의 `state.jobId`와 다를 수
  /// 있으므로(예: 다른 항목을 보던 중이거나 앱을 재시작한 경우), 여기서
  /// 먼저 `state.jobId`를 이 항목의 jobId로 맞춰 주지 않으면 진행 화면이
  /// 엉뚱한 작업을 폴링하거나(다른 과거 항목) jobId가 비어 있어 즉시 오류
  /// 화면으로 빠지는 버그가 생긴다.
  void _resume(BuildContext context, DowanyeoReportListItem item) {
    final state = context.read<PremiumSajuState>();
    state.jobId = item.jobId;
    state.jobStage = 1;
    state.jobStatus = item.isFailed
        ? PremiumSajuJobStatus.queued
        : PremiumSajuJobStatus.running;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const PremiumSajuProgressScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;
    final premiumState = context.watch<PremiumSajuState>();
    final name = user?.realName?.trim().isNotEmpty == true
        ? user!.realName!
        : (user?.nickname ?? '회원');

    return PremiumSajuScreenScaffold(
      screenId: PremiumSajuScreenId.library,
      child: Builder(
        builder: (context) {
          final colors = PremiumSajuTheme.of(context);
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: SajuHeaderBar(title: '나의 사주 보관함'),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _load,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SajuScreenTitle('나의 사주\n보관함'),
                        const SizedBox(height: 8),
                        SajuBodyText('발급된 풀이서는 언제든 다시 열고 내려받을 수 있어요.'),
                        const SizedBox(height: 16),
                        if (_loading)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 40),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        else if (_error != null)
                          SajuCard(
                            child: Column(
                              children: [
                                SajuBodyText(
                                  _error!,
                                  textAlign: TextAlign.center,
                                  color: kPremiumSajuWarning,
                                ),
                                const SizedBox(height: 12),
                                OutlinedButton(
                                  onPressed: _load,
                                  child: const Text('다시 시도'),
                                ),
                              ],
                            ),
                          )
                        else if ((_items ?? const []).isEmpty)
                          SajuCard(
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 24,
                                ),
                                child: SajuBodyText(
                                  '아직 발급된 정통종합사주가 없어요.',
                                  textAlign: TextAlign.center,
                                  color: colors.ivory2,
                                ),
                              ),
                            ),
                          )
                        else
                          ...(_items!.map(
                            (item) => Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _LibraryCard(
                                name: name,
                                item: item,
                                busy: _openingJobId == item.jobId,
                                isResumable: _isResumableJobId(
                                  premiumState,
                                  item.jobId,
                                ),
                                colors: colors,
                                onOpen: () => _openReport(
                                  item,
                                  (ctx) => Navigator.of(ctx).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          const PremiumSajuReadingScreen(),
                                    ),
                                  ),
                                ),
                                onSave: () => _openReport(
                                  item,
                                  (ctx) => Navigator.of(ctx).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          const PremiumSajuShareScreen(),
                                    ),
                                  ),
                                ),
                                onRestyle: () => _openReport(
                                  item,
                                  (ctx) => Navigator.of(ctx).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          const PremiumSajuStyleScreen(
                                            isRestyle: true,
                                          ),
                                    ),
                                  ),
                                ),
                                onResume: () => _resume(context, item),
                              ),
                            ),
                          )),
                        const SizedBox(height: 8),
                        GhostButton(
                          label: '+ 다른 사람의 종합사주 신청하기',
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const PremiumSajuIntroScreen(),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        GhostButton(
                          label: '환불 안내',
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  const PremiumSajuRefundInfoScreen(),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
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

class _LibraryCard extends StatelessWidget {
  const _LibraryCard({
    required this.name,
    required this.item,
    required this.colors,
    required this.busy,
    required this.isResumable,
    this.onOpen,
    this.onSave,
    this.onRestyle,
    this.onResume,
  });

  final String name;
  final DowanyeoReportListItem item;
  final PremiumSajuColors colors;
  final bool busy;
  final bool isResumable;
  final VoidCallback? onOpen;
  final VoidCallback? onSave;
  final VoidCallback? onRestyle;
  final VoidCallback? onResume;

  String _formatDate(DateTime d) {
    return '${d.year}.${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final createdLabel = _formatDate(item.createdAt);

    Widget statusArea;
    if (item.isFailed) {
      statusArea = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            item.refunded ? '● 생성 실패 · 복주머니 환불 완료' : '● 생성 실패',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 11.5,
              color: kPremiumSajuWarning,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 36,
            child: OutlinedButton(
              onPressed: onResume,
              child: const Text('다시 시도'),
            ),
          ),
        ],
      );
    } else if (item.isPending || isResumable) {
      statusArea = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '● 생성 중이에요 · 완성되면 알려 드려요',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 11.5,
              color: colors.gold,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 36,
            child: OutlinedButton(
              onPressed: onResume,
              child: const Text('이어서 확인하기'),
            ),
          ),
        ],
      );
    } else {
      // success
      statusArea = busy
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          : Wrap(
              spacing: 8,
              children: [
                _MiniAction(label: '열기', onTap: onOpen, colors: colors),
                _MiniAction(label: '⇩ 저장', onTap: onSave, colors: colors),
                _MiniAction(label: '◈ 다른 색', onTap: onRestyle, colors: colors),
              ],
            );
    }

    return SajuCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MiniCover(name: name, width: 64),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$name 님의 정통종합사주',
                  style: TextStyle(
                    fontFamily: PremiumSajuTokens.fontUi,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                    color: colors.ivory,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '발급일 $createdLabel',
                  style: TextStyle(
                    fontFamily: PremiumSajuTokens.fontUi,
                    fontSize: 11,
                    color: colors.ivory2.withValues(alpha: 0.75),
                  ),
                ),
                const SizedBox(height: 6),
                statusArea,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniAction extends StatelessWidget {
  const _MiniAction({
    required this.label,
    required this.onTap,
    required this.colors,
  });
  final String label;
  final VoidCallback? onTap;
  final PremiumSajuColors colors;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: colors.line2),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: PremiumSajuTokens.fontUi,
            fontWeight: FontWeight.w600,
            fontSize: 12,
            color: colors.ivory,
          ),
        ),
      ),
    );
  }
}
