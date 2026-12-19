import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../auth/application/auth_provider.dart';
import '../../application/premium_saju_state.dart';
import '../../data/dowanyeo_report_api.dart';
import '../premium_saju_flow.dart';
import '../premium_saju_theme.dart';
import '../widgets/premium_saju_screen_scaffold.dart';
import '../widgets/premium_saju_widgets.dart';
import '../widgets/sigil_painter.dart';
import 'premium_saju_issued_screen.dart';
import 'premium_saju_library_screen.dart';
import 'premium_saju_progress_error_screen.dart';

/// README §5 "07 생성 진행" — 뒤로가기·하단바 없음, 기술 단계를 숨기고
/// 감성 문구 5단계만 보여 준다.
///
/// [Step 3 서버 연동] README "가짜 타이머로 넘기지 않습니다. SSE 또는 3초
/// 폴링으로 단계를 받습니다"를 실제로 구현한다. 서버(DowanyeoReportJob)는
/// "진행 단계(1~5)"를 내려주지 않고 pending/success/failed 3상태만
/// 가지므로, 5단계 감성 문구는 이 화면이 자체 타이머로 순환 표시하되
/// (문구가 다 돌면 마지막 문구에 머무르며 계속 폴링), 실제 화면 전환
/// (성공→09 발급완료 / 실패→07b 오류화면)만 서버 폴링 결과를 따른다.
class PremiumSajuProgressScreen extends StatefulWidget {
  const PremiumSajuProgressScreen({super.key});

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

  // 실제 생성(최대 10분, 실측 321초)보다 훨씬 긴 시간이 걸릴 수 있으므로,
  // 문구 전환 자체는 감성 연출용으로만 쓰고 마지막 문구(5단계)에서 멈춰
  // 폴링 결과를 기다린다(문구가 "끝났다가 처음부터 또 도는" 어색함 방지).
  static const _messageInterval = Duration(seconds: 3);
  static const _pollInterval = Duration(seconds: 3);

  final _api = DowanyeoReportApi();
  Timer? _messageTimer;
  Timer? _pollTimer;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    final state = context.read<PremiumSajuState>();
    state.jobStage = 1;
    state.jobStatus = PremiumSajuJobStatus.running;
    _scheduleNextMessage();
    _scheduleNextPoll();
  }

  void _scheduleNextMessage() {
    _messageTimer = Timer(_messageInterval, _advanceMessage);
  }

  void _advanceMessage() {
    if (!mounted) return;
    final state = context.read<PremiumSajuState>();
    final stage = state.jobStage ?? 1;
    if (stage >= _messages.length) return; // 마지막 문구에서 멈추고 폴링만 계속.
    setState(() => state.jobStage = stage + 1);
    _scheduleNextMessage();
  }

  void _scheduleNextPoll() {
    _pollTimer = Timer(_pollInterval, _poll);
  }

  Future<void> _poll() async {
    if (!mounted || _navigated) return;
    final state = context.read<PremiumSajuState>();
    final jobId = state.jobId;
    if (jobId == null) {
      // start 단계가 정상 통과했다면 발생할 수 없는 상태 — 방어적으로 오류
      // 화면으로 보낸다(복주머니는 start route.ts 단계에서 이미 성공했을
      // 때만 jobId가 생기므로, 여기 도달 자체가 비정상 상황).
      _goToError();
      return;
    }

    final result = await _api.status(jobId);
    if (!mounted || _navigated) return;

    if (!result.success) {
      // 네트워크 일시 오류 — 작업 자체가 실패한 것은 아니므로 계속 재시도한다.
      _scheduleNextPoll();
      return;
    }

    final status = result.data!;
    if (status.isPending) {
      _scheduleNextPoll();
      return;
    }

    if (status.isSuccess) {
      _navigated = true;
      state.jobStatus = PremiumSajuJobStatus.done;
      state.jobStage = _messages.length;
      state.reportId = jobId;
      state.reportResult = status.result == null
          ? null
          : jsonEncode(status.result);
      // [Task D2 — 앱 재시작 대응] 발급 완료 직후 로컬에 저장해 둔다 —
      // 09 이후 화면에서 앱이 종료돼도 다음 실행 시 보관함 등에서 복원.
      unawaited(state.persistJobState());
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const PremiumSajuIssuedScreen()),
      );
      return;
    }

    // status.isFailed
    _goToError();
  }

  void _goToError() {
    if (_navigated || !mounted) return;
    _navigated = true;
    final state = context.read<PremiumSajuState>();
    state.jobStatus = PremiumSajuJobStatus.failed;
    final stoppedStage = state.jobStage ?? 1;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) =>
            PremiumSajuProgressErrorScreen(stoppedStage: stoppedStage),
      ),
    );
  }

  @override
  void dispose() {
    _messageTimer?.cancel();
    _pollTimer?.cancel();
    super.dispose();
  }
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
                  const SizedBox(height: 28),
                  // [QA 수정 — "나가는 길이 없음" 버그] 화면 문구가 약속한
                  // "다른 일을 하셔도 괜찮아요"를 실제로 지키는 유일한 실행
                  // 버튼. 이 화면을 벗어나도 서버 작업(Job)은 그대로 계속
                  // 진행되며(이미 verify 단계에서 시작됨), jobId는
                  // PremiumSajuState에 영속 저장돼 있으므로 "나의 사주
                  // 보관함"의 기존 "이어서 확인하기" 카드가 동일 작업을
                  // 다시 폴링해 보여준다 — 새 메커니즘을 만들지 않고 기존
                  // 보관함 재진입 흐름을 그대로 재사용한다.
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () {
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(
                          builder: (_) => const PremiumSajuLibraryScreen(),
                        ),
                        (route) => route.isFirst,
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      child: Text(
                        '나중에 확인할게요 · 나가기',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: colors.gold,
                          decoration: TextDecoration.underline,
                          decorationColor: colors.gold,
                        ),
                      ),
                    ),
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
