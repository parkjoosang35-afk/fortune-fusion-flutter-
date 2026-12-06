import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/widgets/app_dialog.dart';
import '../../../core/widgets/app_toast.dart';
import '../../mypage/presentation/theme/mypage_v3_icons.dart';
import '../../mypage/presentation/theme/mypage_v3_theme.dart';
import '../../wallet/application/wallet_provider.dart';
import '../application/pass_provider.dart';
import '../domain/pass_model.dart';
import '../../ad_banner/presentation/ad_script_view.dart';
import 'pass_time_format.dart';

/// [마이페이지 v3 리뉴얼 — S02 프리패스 광고 시트]
///
/// `design_handoff_mypage_v3.zip` README §4 S02 스펙(위쪽 모서리 30, 배경
/// `#16285a → #0b1530` + 위 테두리 금색, 광고 영역 150px 점선 테두리 + 금색
/// 진행 막대, 금색 CTA)에 따른 신규 시트다. 직전 "미니멀(한지 크림)" 버전
/// (`coupang_pass_sheet.dart`)을 대체하며, 기존 파일은 프로젝트 관례에 따라
/// 삭제하지 않고 유지한다(다른 화면들—all_categories_screen.dart,
/// guinji_free_pass_bar.dart 등—은 여전히 기존 `showPassRequiredSheet()` →
/// `showCoupangPassSheet()`를 호출하며, 이번 작업 범위 밖이라 손대지 않는다.
/// 이 v3 시트는 마이페이지 v3(`my_screen_v3.dart`)의 호출부에서만 사용한다).
///
/// 상태 머신(`_Phase`: idle/waitingReturn/counting/success)·쿠팡 방문 URL
/// 오픈(`launchUrl`)·앱 복귀 감지(`WidgetsBindingObserver`)·폴백 타이머·
/// 카운트다운·`PassProvider.claimAd` 지급 API 호출 등 기능 로직은 원본
/// `coupang_pass_sheet.dart`와 단 한 줄도 다르지 않다 — 스킨(색상/폰트/
/// 레이아웃 톤)만 `MyPageColors` → `MpV3Colors`로 교체했다("로직은 그대로,
/// 스킨만 교체" 원칙).
Future<void> showCoupangPassSheetV3(
  BuildContext context, {
  String? categoryTitle,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    // v3는 그라데이션+테두리가 있는 커스텀 패널이라 시트 자체 배경은
    // 투명으로 두고, 내부 Container에서 그린다.
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x99000000),
    builder: (ctx) => _CoupangPassSheetV3(categoryTitle: categoryTitle),
  );
}

enum _Phase { idle, waitingReturn, counting, success }

class _CoupangPassSheetV3 extends StatefulWidget {
  const _CoupangPassSheetV3({this.categoryTitle});

  final String? categoryTitle;

  @override
  State<_CoupangPassSheetV3> createState() => _CoupangPassSheetV3State();
}

class _CoupangPassSheetV3State extends State<_CoupangPassSheetV3>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  _Phase _phase = _Phase.idle;
  int _secondsLeft = 0;
  Timer? _countdownTimer;
  bool _launchedAd = false;
  bool _claiming = false;
  late final AnimationController _glowController;

  Timer? _waitingReturnFallbackTimer;
  static const Duration _waitingReturnFallbackDelay = Duration(seconds: 7);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<PassProvider>().load();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _countdownTimer?.cancel();
    _waitingReturnFallbackTimer?.cancel();
    _glowController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _launchedAd &&
        _phase == _Phase.waitingReturn) {
      final policy = _adPolicy;
      if (policy != null) _startCountdown(policy);
    }
  }

  PassPolicyModel? get _adPolicy {
    final pass = context.read<PassProvider>();
    for (final p in pass.policies) {
      if (p.passType == PassType.ad) return p;
    }
    return null;
  }

  Future<void> _handleVisit(PassPolicyModel policy) async {
    final targetUrl = policy.linkUrl;
    if (targetUrl == null || targetUrl.isEmpty) {
      AppToast.show(context, '아직 쿠팡 파트너스 광고가 설정되지 않았어요.', isError: true);
      return;
    }
    final uri = Uri.tryParse(targetUrl);
    if (uri == null) {
      AppToast.show(context, '광고 링크가 올바르지 않아요.', isError: true);
      return;
    }

    bool launched = false;
    try {
      launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      launched = false;
    }

    if (!mounted) return;

    if (!launched) {
      setState(() => _phase = _Phase.idle);
      AppToast.show(context, '쿠팡 페이지를 열 수 없어요. 잠시 후 다시 시도해주세요.', isError: true);
      return;
    }

    setState(() {
      _phase = _Phase.waitingReturn;
      _launchedAd = true;
    });

    _waitingReturnFallbackTimer?.cancel();
    _waitingReturnFallbackTimer = Timer(_waitingReturnFallbackDelay, () {
      if (!mounted) return;
      if (_phase == _Phase.waitingReturn) {
        _startCountdown(policy);
      }
    });
  }

  void _startCountdown(PassPolicyModel policy) {
    if (_phase == _Phase.counting || _phase == _Phase.success) return;
    _waitingReturnFallbackTimer?.cancel();
    setState(() {
      _phase = _Phase.counting;
      _secondsLeft = policy.adWaitSeconds;
    });
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsLeft <= 1) {
        timer.cancel();
        _claimPass(policy);
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  Future<void> _claimPass(PassPolicyModel policy) async {
    if (_claiming) return;
    _claiming = true;
    final pass = context.read<PassProvider>();
    final ok = await pass.claimAd(policyId: policy.id);
    if (!mounted) return;

    if (ok) {
      await context.read<WalletProvider>().load();
      if (!mounted) return;
      setState(() => _phase = _Phase.success);
      await Future.delayed(const Duration(milliseconds: 1400));
      if (mounted) Navigator.of(context).pop();
    } else {
      _claiming = false;
      setState(() => _phase = _Phase.idle);
      AppToast.show(
        context,
        pass.lastError ?? '프리패스 발급에 실패했습니다. 다시 시도해주세요.',
        isError: true,
      );
    }
  }

  static const _defaultHelpMessage =
      '쿠팡 파트너스 활동을 통해 일정 수수료를 지급받는 제휴 광고예요.\n'
      '쿠팡 방문 후 앱으로 돌아오면 잠시 후 자동으로 프리패스가 지급됩니다.';

  void _showHelp(PassPolicyModel? policy) {
    showAppInfoDialog(
      context,
      title: '프리패스 안내',
      message: policy?.adHelpMessage?.isNotEmpty == true
          ? policy!.adHelpMessage!
          : _defaultHelpMessage,
    );
  }

  @override
  Widget build(BuildContext context) {
    final pass = context.watch<PassProvider>();
    final policy = () {
      for (final p in pass.policies) {
        if (p.passType == PassType.ad) return p;
      }
      return null;
    }();

    // README §4-S02: 위쪽 모서리 30, 배경 #16285a→#0b1530, 위 테두리 금색.
    return Container(
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(MpV3Radius.sheet),
        ),
        border: const Border(top: BorderSide(color: MpV3Colors.gold, width: 1)),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF16285A), Color(0xFF0B1530)],
        ),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.only(
              left: MpV3Spacing.subX,
              right: MpV3Spacing.subX,
              top: 12,
              bottom: 40 + MediaQuery.of(context).viewInsets.bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _buildHandle(),
                _buildHeaderRow(policy),
                const SizedBox(height: 4),
                if (policy == null)
                  _buildEmptyState(pass.isLoading)
                else if (_phase == _Phase.success)
                  CoupangPassSheetV3SuccessCelebration(
                    title: '프리패스가 발급되었어요!',
                    subtitle: policy.grantCount != null
                        ? '결과보기 ${_passAmountLabel(policy)}가 지급되었어요'
                        : '${_passAmountLabel(policy)} 동안 모든 콘텐츠를 자유롭게 이용하세요',
                  )
                else
                  _buildContent(policy),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // README §4-S02: 그랩바 40×4.
  Widget _buildHandle() {
    return Container(
      width: 40,
      height: 4,
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: MpV3Colors.hair,
        borderRadius: BorderRadius.circular(MpV3Radius.pill),
      ),
    );
  }

  // README §4-S02: 우상단 닫기 `x`.
  Widget _buildHeaderRow(PassPolicyModel? policy) {
    return Row(
      children: [
        IconButton(
          onPressed: () => _showHelp(policy),
          icon: const Icon(Icons.help_outline_rounded, color: MpV3Colors.ink3),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
          iconSize: 22,
        ),
        const Spacer(),
        SizedBox(
          width: 36,
          height: 36,
          child: InkWell(
            onTap: () => Navigator.of(context).pop(),
            customBorder: const CircleBorder(),
            child: const Center(child: MpV3Icon('x', size: 20, color: MpV3Colors.ink3)),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState(bool isLoading) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Text(
            '프리패스가\n필요하신가요',
            style: TextStyle(
              fontFamily: MpV3Fonts.ui,
              fontWeight: FontWeight.w800,
              fontSize: 21,
              height: 1.3,
              color: MpV3Colors.ink,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 10),
          if (isLoading)
            const Center(
              child: CircularProgressIndicator(color: MpV3Colors.gold),
            )
          else
            const Text(
              '아직 프리패스 광고가 준비되지 않았어요. 잠시 후 다시 시도해주세요.',
              style: MpV3TextStyles.body,
              textAlign: TextAlign.center,
            ),
        ],
      ),
    );
  }

  String _passAmountLabel(PassPolicyModel policy) {
    final grantCount = policy.grantCount;
    if (grantCount != null && grantCount > 0) return formatPassGrantCount(grantCount);
    return '지급 준비 중';
  }

  Widget _buildContent(PassPolicyModel policy) {
    if (policy.grantCount == null || policy.grantCount! <= 0) {
      return _buildEmptyState(false);
    }
    final durationLabel = _passAmountLabel(policy);
    final isCounting = _phase == _Phase.counting;
    final isWaitingReturn = _phase == _Phase.waitingReturn;

    final guideTitle = policy.adGuideTitle?.isNotEmpty == true
        ? policy.adGuideTitle!
        : (widget.categoryTitle != null
              ? '"${widget.categoryTitle}"는\n프리패스로 열람할 수 있어요'
              : '프리패스가\n필요하신가요');
    final guideText = policy.adGuideText?.isNotEmpty == true
        ? policy.adGuideText!
        : '짧은 광고를 끝까지 보면 결과보기 $durationLabel를\n무료로 쓸 수 있어요.';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // README §4-S02: 제목 21px/800 2줄.
        Text(
          guideTitle,
          style: const TextStyle(
            fontFamily: MpV3Fonts.ui,
            fontWeight: FontWeight.w800,
            fontSize: 21,
            height: 1.3,
            color: MpV3Colors.ink,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 10),
        Text(guideText, style: MpV3TextStyles.body, textAlign: TextAlign.center),
        const SizedBox(height: 18),

        // README §4-S02: 광고 영역 150px, 점선 테두리 + 아래 금색 진행 막대.
        _buildAdMedia(policy, isCounting: isCounting),
        const SizedBox(height: 14),

        InkWell(
          onTap: isCounting || _claiming ? null : () => _handleVisit(policy),
          borderRadius: BorderRadius.circular(MpV3Radius.btn),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.open_in_new_rounded, size: 18, color: MpV3Colors.gold2),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    '쿠팡 방문하기',
                    overflow: TextOverflow.ellipsis,
                    style: MpV3TextStyles.row.copyWith(
                      fontWeight: FontWeight.w700,
                      color: MpV3Colors.gold2,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const Text(
          '파트너스 활동을 통해 일정액의 수수료를 지급받을 수 있어요',
          style: MpV3TextStyles.caption,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 18),

        if (isWaitingReturn) _buildWaitingBanner(policy),
        if (isCounting) _buildCountingBanner(),

        _buildDurationPill(durationLabel),
        const SizedBox(height: 8),
        const Text(
          '⏰ 오늘 받은 프리패스는 사용하지 않으면 하루(자정)가 지나면 사라져요',
          style: TextStyle(
            fontFamily: MpV3Fonts.ui,
            fontWeight: FontWeight.w500,
            fontSize: 12.5,
            color: MpV3Colors.ink3,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 18),

        _buildMainCta(policy, durationLabel),

        const SizedBox(height: 8),
        TextButton(
          onPressed: (isCounting || _claiming) ? null : () => Navigator.of(context).pop(),
          child: const Text('나중에 할게요', style: MpV3TextStyles.caption),
        ),
      ],
    );
  }

  Widget _buildAdMedia(PassPolicyModel policy, {required bool isCounting}) {
    const height = 150.0;
    final progress = isCounting && policy.adWaitSeconds > 0
        ? (policy.adWaitSeconds - _secondsLeft) / policy.adWaitSeconds
        : 0.0;

    Widget media;
    if (policy.adType == 'script' &&
        policy.adScript != null &&
        policy.adScript!.isNotEmpty) {
      media = SizedBox(
        height: height,
        width: double.infinity,
        child: buildAdScriptView(policy.adScript!, height: height),
      );
    } else if (policy.bannerImageUrl != null && policy.bannerImageUrl!.isNotEmpty) {
      media = Image.network(
        policy.bannerImageUrl!,
        height: height,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _adPlaceholder(height),
      );
    } else {
      media = _adPlaceholder(height);
    }

    return CoupangPassSheetV3DashedBox(
      radius: MpV3Radius.btn,
      height: height,
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(MpV3Radius.btn - 1),
            child: media,
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(MpV3Radius.btn - 1),
              ),
              child: SizedBox(
                height: 3,
                child: LinearProgressIndicator(
                  value: progress.clamp(0.0, 1.0),
                  minHeight: 3,
                  backgroundColor: Colors.transparent,
                  color: MpV3Colors.gold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _adPlaceholder(double height) {
    return Container(
      height: height,
      width: double.infinity,
      color: MpV3Colors.surface,
      alignment: Alignment.center,
      child: const MpV3Icon('ticket', size: 36, color: MpV3Colors.ink3),
    );
  }

  Widget _buildWaitingBanner(PassPolicyModel policy) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: MpV3Colors.surface,
        borderRadius: BorderRadius.circular(MpV3Radius.btn),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2, color: MpV3Colors.gold),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              '쿠팡 페이지를 확인하셨다면 아래 버튼을 눌러주세요.\n잠시 기다리면 자동으로도 진행돼요.',
              style: MpV3TextStyles.caption,
              textAlign: TextAlign.center,
            ),
          ),
          TextButton(
            onPressed: () => _startCountdown(policy),
            style: TextButton.styleFrom(foregroundColor: MpV3Colors.gold2),
            child: const Text('돌아왔어요'),
          ),
        ],
      ),
    );
  }

  Widget _buildCountingBanner() {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0x24D9B45A),
        borderRadius: BorderRadius.circular(MpV3Radius.btn),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              valueColor: AlwaysStoppedAnimation(MpV3Colors.gold),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '광고 재생 중... $_secondsLeft초 후 자동 지급',
              style: const TextStyle(
                fontFamily: MpV3Fonts.ui,
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
                color: MpV3Colors.gold2,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDurationPill(String durationLabel) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: MpV3Colors.surface,
        borderRadius: BorderRadius.circular(MpV3Radius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.confirmation_num_outlined, size: 16, color: MpV3Colors.ink2),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              '프리패스 지급 · $durationLabel',
              style: MpV3TextStyles.caption,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMainCta(PassPolicyModel policy, String durationLabel) {
    final isCounting = _phase == _Phase.counting;
    final disabled = isCounting || _claiming;

    String label;
    switch (_phase) {
      case _Phase.idle:
        label = '프리패스 $durationLabel 받기';
        break;
      case _Phase.waitingReturn:
        label = '쿠팡 확인했어요, 프리패스 받기';
        break;
      case _Phase.counting:
        label = '광고 재생 중... $_secondsLeft초';
        break;
      case _Phase.success:
        label = '지급 완료';
        break;
    }

    final onTap = disabled
        ? null
        : () {
            if (_phase == _Phase.waitingReturn) {
              _startCountdown(policy);
            } else {
              _handleVisit(policy);
            }
          };

    return AnimatedBuilder(
      animation: _glowController,
      builder: (context, child) {
        final glow = disabled ? 0.0 : 0.15 + (_glowController.value * 0.25);
        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(MpV3Radius.pill),
            boxShadow: glow > 0
                ? [
                    BoxShadow(
                      color: MpV3Colors.gold.withValues(alpha: glow),
                      blurRadius: 18,
                      spreadRadius: 1,
                    ),
                  ]
                : null,
          ),
          child: child,
        );
      },
      child: SizedBox(
        width: double.infinity,
        height: 52,
        child: ElevatedButton(
          onPressed: onTap,
          style: ElevatedButton.styleFrom(
            backgroundColor: MpV3Colors.gold,
            disabledBackgroundColor: const Color(0x4DF6EEDB),
            foregroundColor: MpV3Colors.onGold,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(MpV3Radius.pill),
            ),
          ),
          child: Text(
            label,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
        ),
      ),
    );
  }
}

/// S02/S04 공용 — README §4 "광고 영역 150px, radius 16, 1px dashed" 점선
/// 테두리 박스의 v3 버전(색상만 `MpV3Colors.ink3`로 교체, 원본
/// `mypage_dashed_border.dart`와 동일한 CustomPainter 알고리즘).
class CoupangPassSheetV3DashedBox extends StatelessWidget {
  const CoupangPassSheetV3DashedBox({
    super.key,
    required this.child,
    required this.radius,
    required this.height,
  });

  final Widget child;
  final double radius;
  final double height;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: CoupangPassSheetV3DashedRRectPainter(radius: radius),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Padding(padding: const EdgeInsets.all(1), child: child),
      ),
    );
  }
}

class CoupangPassSheetV3DashedRRectPainter extends CustomPainter {
  CoupangPassSheetV3DashedRRectPainter({required this.radius});

  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius));
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..color = MpV3Colors.ink3
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    const dashWidth = 5.0;
    const dashGap = 4.0;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = distance + dashWidth;
        canvas.drawPath(
          metric.extractPath(distance, next.clamp(0, metric.length)),
          paint,
        );
        distance = next + dashGap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CoupangPassSheetV3DashedRRectPainter oldDelegate) =>
      oldDelegate.radius != radius;
}

/// S02/S04 공용 성공 연출의 v3 버전 — 체크 아이콘 스케일-인 + 금빛 반짝임.
class CoupangPassSheetV3SuccessCelebration extends StatefulWidget {
  const CoupangPassSheetV3SuccessCelebration({
    super.key,
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  State<CoupangPassSheetV3SuccessCelebration> createState() => CoupangPassSheetV3SuccessCelebrationState();
}

class CoupangPassSheetV3SuccessCelebrationState extends State<CoupangPassSheetV3SuccessCelebration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  static const _sparkles = [
    Offset(-42, -30),
    Offset(38, -34),
    Offset(-46, 22),
    Offset(44, 26),
    Offset(0, -48),
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scale = CurvedAnimation(parent: _controller, curve: Curves.elasticOut);
    final fade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.5, curve: Curves.easeOut),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 96,
            height: 96,
            child: Stack(
              alignment: Alignment.center,
              children: [
                ..._sparkles.map(
                  (offset) => AnimatedBuilder(
                    animation: _controller,
                    builder: (context, child) {
                      final t = Curves.easeOut.transform(_controller.value);
                      return Positioned(
                        left: 48 + offset.dx * t - 7,
                        top: 48 + offset.dy * t - 7,
                        child: Opacity(
                          opacity: (1 - t).clamp(0.0, 1.0),
                          child: const Icon(
                            Icons.auto_awesome_rounded,
                            size: 14,
                            color: MpV3Colors.gold,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                ScaleTransition(
                  scale: scale,
                  child: FadeTransition(
                    opacity: fade,
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: const BoxDecoration(
                        gradient: MpV3Colors.goldGrad,
                        shape: BoxShape.circle,
                      ),
                      child: const MpV3Icon('check', size: 36, color: MpV3Colors.onGold),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          FadeTransition(
            opacity: fade,
            child: Text(
              widget.title,
              style: const TextStyle(
                fontFamily: MpV3Fonts.ui,
                fontWeight: FontWeight.w800,
                fontSize: 18,
                color: MpV3Colors.ink,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 4),
          FadeTransition(
            opacity: fade,
            child: Text(
              widget.subtitle,
              style: MpV3TextStyles.caption,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}
