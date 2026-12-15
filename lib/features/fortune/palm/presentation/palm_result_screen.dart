import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/utils/load_state.dart';
import '../../../../core/web_ads/web_ad_config.dart';
import '../../../../core/web_ads/widgets/web_ad_banner.dart';
import '../../../../core/widgets/app_error_state.dart';
import '../../../../core/widgets/result_text_scale_overlay.dart';
import '../../guinji/theme/guinji_colors.dart';
import '../../guinji/theme/guinji_typography.dart';
import '../../guinji/widgets/guinji_screen_bg.dart';
import '../application/palm_provider.dart';
import '../domain/palm_model.dart';
import '../../shared/domain/reading_artifact.dart';
import '../../shared/domain/reading_artifact_builder.dart';
import '../../shared/presentation/reading_all_results_screen.dart';
import '../../shared/presentation/reading_finish_flow.dart';
import '../../../../core/sound/guinji_sound_service.dart';
import '../../face/presentation/face_result_screen.dart' show TotalResultBody;

/// [관상·손금 남색 리디자인 v9 — P20 총결과] 손금 총결과 화면.
///
/// [face_result_screen.dart와 동일 구조] 공용 [TotalResultBody]를 그대로
/// 재사용한다(README §4 "관상과 동일 규칙 + 손금 특이사항").
///
/// [P20 양손 비교표 — 설계 결정 기록] README는 先天→後天 비교표(선별
/// 별점 + 변화 ↑/=/↓)를 요구하지만, 현재 `PalmResultModel`은 단일
/// `lines: Map<String,String>`만 가지고 있어 "양손"을 구분할 데이터 자체가
/// 없다(한 손만 촬영하는 현재 파이프라인 — `palm_capture_screen.dart`
/// 헤더 주석 참고, P09/P10 순차 양손 촬영은 사용자 결정 보류 중 · API
/// 2회 과금 여부 미정). 없는 비교 데이터를 꾸며내지 않는다는 v7.2 원칙에
/// 따라, 이 비교표는 **양손 데이터가 실제로 존재할 때만** 추가하기로 하고
/// 지금은 생략한다(README §5 "없을 때" 폴백 규칙과 동일한 논리 적용) —
/// 양손 촬영 결정이 내려지면 `extraBeforeAccordion`에 비교표 위젯을
/// 끼워 넣으면 된다(이미 그 훅을 열어 두었음).
class PalmResultScreen extends StatefulWidget {
  final String? resultId;
  const PalmResultScreen({super.key, this.resultId});

  @override
  State<PalmResultScreen> createState() => _PalmResultScreenState();
}

class _PalmResultScreenState extends State<PalmResultScreen> {
  @override
  void initState() {
    super.initState();
    if (widget.resultId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        context.read<PalmProvider>().selectFromHistory(widget.resultId!);
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        context.read<GuinjiSoundService>().duckMomentary('reveal');
      } catch (_) {}
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PalmProvider>();
    final state = provider.state;
    final canGoBack = Navigator.canPop(context);

    return ResultTextScaleOverlay(
      child: Scaffold(
        body: Stack(
          children: [
            const Positioned.fill(child: GuinjiScreenBg()),
            SafeArea(
              child: Column(
                children: [
                  _TotalTopBar(
                    title: '손금 · 종결',
                    onBack: canGoBack
                        ? () => Navigator.of(context).pop()
                        : null,
                  ),
                  Expanded(
                    child: switch (state.status) {
                      LoadStatus.loading => const Center(
                        child: CircularProgressIndicator(),
                      ),
                      LoadStatus.error => AppErrorState(
                        message: state.errorMessage ?? '분석에 실패했습니다.',
                        onRetry: () => Navigator.of(
                          context,
                        ).pushReplacementNamed('/ai-fortune/palm/capture'),
                      ),
                      LoadStatus.success => _buildResult(context, state.data!),
                      LoadStatus.initial => const AppErrorState(
                        message: '입력 정보가 없습니다.',
                      ),
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResult(BuildContext context, PalmResultModel result) {
    final artifact = ReadingArtifactBuilder.fromPalm(result);
    final partSteps = artifact.steps.where((s) => s.chip != '總').toList();
    final topicSteps = artifact.steps.where((s) => s.chip == '總').toList();

    return TotalResultBody(
      artifact: artifact,
      kind: ReadingKind.palm,
      partSteps: partSteps,
      topicSteps: topicSteps,
      midAd: const WebAdBanner(surface: WebAdSurface.palm, adSlot: ''),
      onAllResults: () => Navigator.of(context).push(
        PageRouteBuilder(
          opaque: false,
          barrierColor: Colors.transparent,
          transitionDuration: const Duration(milliseconds: 550),
          reverseTransitionDuration: const Duration(milliseconds: 420),
          pageBuilder: (_, __, ___) => ReadingAllResultsScreen(
            artifact: artifact,
            partSteps: partSteps,
            topicSteps: topicSteps,
          ),
          transitionsBuilder: (_, anim, __, child) {
            final curved = CurvedAnimation(
              parent: anim,
              curve: const Cubic(0.22, 1, 0.36, 1),
            );
            return SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 1),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            );
          },
        ),
      ),
      onFinish: () => finishReading(
        context,
        artifact: artifact,
        feature: 'palm',
        otherLabel: '관상도 보기',
        otherRoute: '/ai-fortune/face/intro',
      ),
    );
  }
}

class _TotalTopBar extends StatelessWidget {
  const _TotalTopBar({required this.title, this.onBack});
  final String title;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Row(
        children: [
          if (onBack != null)
            _CircleIconButton(icon: Icons.arrow_back_rounded, onTap: onBack!)
          else
            const SizedBox(width: 36),
          Expanded(
            child: Center(child: Text(title, style: GuinjiType.monoSm)),
          ),
          const SizedBox(width: 36),
        ],
      ),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: GuinjiColors.card,
          border: Border.all(color: GuinjiColors.line),
        ),
        child: Icon(icon, size: 18, color: GuinjiColors.fg),
      ),
    );
  }
}
