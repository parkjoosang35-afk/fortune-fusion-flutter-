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
/// [P20 양손 비교 — 손금 왼손→오른손 순차 촬영 C안 반영, 2026-12] 왼손·
/// 오른손을 순차 촬영한 경우([PalmProvider.hasPairResult]) [extraBeforeAccordion]
/// 훅에 양손 비교 안내 카드([_PairSummaryCard])를 끼워 넣고,
/// [ReadingArtifactBuilder.fromPalmPair]로 두 결과를 병합한 아티팩트를
/// 쓴다. README가 제안한 "선별 별점 + 변화 ↑/=/↓" 같은 수치 지표는 여전히
/// 만들지 않는다 — `PalmResultModel`에는 점수/신뢰도가 전혀 없으므로(v7.2
/// 원칙), 병합 아티팩트는 같은 선(생명·두뇌·감정·운명)에 대해 엔진이 실제로
/// 적어준 왼손/오른손 텍스트를 나란히 보여주는 방식으로만 "비교"를
/// 제공한다. 단일 손만 분석한 경우(순차 모드가 아니었거나 히스토리에서
/// 단건 재열람하는 경우)는 기존처럼 [ReadingArtifactBuilder.fromPalm]을
/// 그대로 쓴다 — 회귀 없음.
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
                      LoadStatus.success => _buildResult(
                        context,
                        provider,
                        state.data!,
                      ),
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

  Widget _buildResult(
    BuildContext context,
    PalmProvider provider,
    PalmResultModel result,
  ) {
    // [C안] 왼손·오른손을 모두 순차 촬영했으면 두 결과를 병합한
    // 아티팩트를 쓴다 — 단일 손만 있으면(순차 모드가 아니었거나 히스토리
    // 단건 재열람) 기존과 동일하게 fromPalm 한 건만 쓴다.
    final hasPair = provider.hasPairResult;
    final artifact = hasPair
        ? ReadingArtifactBuilder.fromPalmPair(
            left: provider.leftResult!,
            right: provider.rightResult!,
          )
        : ReadingArtifactBuilder.fromPalm(
            result,
            // [보관함 라벨 구분] 지금 막 촬영→분석한 단일 손 경로(순차
            // 모드가 아니고, 히스토리 재열람도 아닌 경우)일 때만 현재
            // handSide 라벨을 붙인다. 히스토리 재열람(widget.resultId !=
            // null)은 당시 어느 손이었는지 추적할 길이 없으므로(구버전
            // PalmResultModel에 손 정보 없음) null로 남겨 기존처럼 라벨
            // 없이 보여준다.
            handsLabel: (provider.sequenceActive || widget.resultId != null)
                ? null
                : (provider.handSide == PalmHandSide.left ? '왼손' : '오른손'),
          );
    final partSteps = artifact.steps.where((s) => s.chip != '總').toList();
    final topicSteps = artifact.steps.where((s) => s.chip == '總').toList();

    return TotalResultBody(
      artifact: artifact,
      kind: ReadingKind.palm,
      partSteps: partSteps,
      topicSteps: topicSteps,
      extraBeforeAccordion: hasPair ? const _PairSummaryCard() : null,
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

/// [C안 — 양손 비교 안내] 총결과 히어로 아래, 아코디언 위에 끼워 넣는
/// 배지형 안내 카드 — "왼손(선천) + 오른손(후천) 결과를 함께 담았어요"만
/// 알려줄 뿐, 없는 별점/수치는 만들지 않는다(v7.2 원칙). 실제 선별 비교
/// 텍스트는 아래 "부위별 풀이" 아코디언 각 카드 본문에 이미 담겨 있다
/// (ReadingArtifactBuilder.fromPalmPair._pairedLineBody 참고).
class _PairSummaryCard extends StatelessWidget {
  const _PairSummaryCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: GuinjiColors.cardAccent,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: GuinjiColors.line),
      ),
      child: Row(
        children: [
          Icon(Icons.join_full_rounded, size: 18, color: GuinjiColors.glow),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '왼손(선천)과 오른손(후천)을 모두 비춰 두 운을 함께 담았어요.\n'
              '아래 부위별 풀이에서 손마다 다른 이야기를 비교해 보세요.',
              style: GuinjiType.bodySmall.copyWith(fontSize: 12),
            ),
          ),
        ],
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
