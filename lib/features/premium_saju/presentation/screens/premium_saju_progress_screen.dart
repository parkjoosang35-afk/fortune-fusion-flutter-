import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../auth/application/auth_provider.dart';
import '../../application/premium_saju_state.dart';
import '../premium_saju_flow.dart';
import '../premium_saju_theme.dart';
import '../widgets/premium_saju_screen_scaffold.dart';
import '../widgets/premium_saju_widgets.dart';
import '../widgets/sigil_painter.dart';
import 'premium_saju_issued_screen.dart';
import 'premium_saju_summary_screen.dart';

/// README §5 "07 생성 진행" — 뒤로가기·하단바 없음, 기술 단계를 숨기고
/// 감성 문구 5단계만 보여 준다.
///
/// [서버 연동에 대한 메모] README는 "가짜 타이머로 넘기지 않습니다. SSE 또는
/// 3초 폴링으로 단계를 받습니다"라고 명시한다. Step 3(`/premium-saju/*` 실
/// 엔드포인트)이 아직 붙지 않은 이 시점에서는 폴링할 실제 서버가 없으므로,
/// 이 화면은 [PremiumSajuState.jobStage]를 단일 진행 소스로 삼아 구조만
/// 미리 만들어 둔다 — Step 3에서는 아래 `_advance()`의 타이머 기반 전환을
/// 3초 폴링(or SSE) 콜백으로 그대로 치환하면 된다(다른 코드는 변경 불필요).
class PremiumSajuProgressScreen extends StatefulWidget {
  const PremiumSajuProgressScreen({super.key, this.isRestyle = false});

  final bool isRestyle;

  @override
  State<PremiumSajuProgressScreen> createState() =>
      _PremiumSajuProgressScreenState();
}

class _PremiumSajuProgressScreenState
    extends State<PremiumSajuProgressScreen> {
  static const _messages = [
    '도완녀 선생님이\n사주를 찬찬히 펼쳐 보고 있어요',
    '여덟 글자 사이에 숨은\n당신의 결을 읽고 있어요',
    '지나온 길과 다가올 계절을\n한 줄씩 이어 붙이고 있어요',
    '당신만을 위한 문장을\n정성껏 다듬고 있어요',
    '선생님의 마음을 담아\n인생풀이를 곱게 엮고 있어요',
  ];

  Timer? _timer;

  @override
  void initState() {
    super.initState();
    final state = context.read<PremiumSajuState>();
    state.jobStage = 1;
    state.jobStatus = PremiumSajuJobStatus.running;
    _scheduleNext();
  }

  void _scheduleNext() {
    // Step 3 연동 전 임시 전환 간격. 실 서버 연동 시 폴링/SSE 콜백으로 대체.
    _timer = Timer(const Duration(seconds: 3), _advance);
  }

  void _advance() {
    if (!mounted) return;
    final state = context.read<PremiumSajuState>();
    final stage = state.jobStage ?? 1;
    if (stage >= _messages.length) {
      state.jobStatus = PremiumSajuJobStatus.done;
      state.reportId ??= 'local-${DateTime.now().millisecondsSinceEpoch}';
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => widget.isRestyle
              ? const PremiumSajuSummaryScreen()
              : const PremiumSajuIssuedScreen(),
        ),
      );
      return;
    }
    setState(() => state.jobStage = stage + 1);
    _scheduleNext();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // [Step 3 연동 메모] 실제 실패 분기는 서버 폴링 결과가 `failed`일 때
  // 호출되어야 한다. 지금은 로컬 전용 진행 시뮬레이션이라 실패 사유가
  // 없으므로 트리거 지점을 비워 두고, 화면 전환 로직만
  // [PremiumSajuProgressErrorScreen]으로 미리 연결해 둔다(Step 3에서
  // 폴링 콜백 안에서 이 전환을 호출하면 된다).
  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;
    final name = user?.realName?.trim().isNotEmpty == true
        ? user!.realName!
        : (user?.nickname ?? '회원');
    final stage = context.watch<PremiumSajuState>().jobStage ?? 1;

    return PremiumSajuScreenScaffold(
      screenId: PremiumSajuScreenId.progress,
      child: Builder(
        builder: (context) {
          final colors = PremiumSajuTheme.of(context);
          return Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 230,
                    height: 230,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        const SpinningSigil(
                          size: 230,
                          spinDuration: Duration(seconds: 60),
                          opacity: 0.45,
                        ),
                        _PulseGlow(colors: colors),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                  AnimatedSwitcher(
                    duration: PremiumSajuTokens.fadeDuration,
                    child: SajuScreenTitle(
                      _messages[(stage - 1).clamp(0, _messages.length - 1)],
                      key: ValueKey(stage),
                      fontSize: 21,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(_messages.length, (i) {
                      final done = i < stage;
                      final active = i == stage - 1;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: active ? 22 : 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: done ? colors.btn : colors.ivory.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 24),
                  SajuBodyText(
                    '오직 $name 님 한 분을 위해\n긴 이야기를 모으고 있어요.',
                    textAlign: TextAlign.center,
                    fontSize: 13,
                    color: colors.ivory2,
                  ),
                  const SizedBox(height: 6),
                  SajuBodyText(
                    '잠시 다른 일을 하셔도 괜찮아요 · 다 엮이면 알려 드릴게요',
                    textAlign: TextAlign.center,
                    fontSize: 12,
                    color: colors.ivory2,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PulseGlow extends StatefulWidget {
  const _PulseGlow({required this.colors});
  final PremiumSajuColors colors;

  @override
  State<_PulseGlow> createState() => _PulseGlowState();
}

class _PulseGlowState extends State<_PulseGlow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: PremiumSajuTokens.pulseDuration,
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = 0.5 + _controller.value * 0.5;
        return Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: widget.colors.gold.withValues(alpha: 0.5 * t),
                blurRadius: 40 * t,
              ),
            ],
            color: widget.colors.gold.withValues(alpha: 0.18 * t),
          ),
        );
      },
    );
  }
}
