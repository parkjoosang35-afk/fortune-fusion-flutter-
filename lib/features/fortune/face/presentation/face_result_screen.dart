import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/utils/load_state.dart';
import '../../../../core/web_ads/web_ad_config.dart';
import '../../../../core/web_ads/widgets/web_ad_banner.dart';
import '../../../../core/widgets/app_error_state.dart';
import '../../../../core/widgets/result_text_scale_overlay.dart';
import '../../guinji/theme/guinji_colors.dart';
import '../../guinji/theme/guinji_typography.dart';
import '../../guinji/widgets/guinji_button.dart';
import '../../guinji/widgets/guinji_screen_bg.dart';
import '../application/face_provider.dart';
import '../domain/face_model.dart';
import '../../shared/domain/reading_artifact.dart';
import '../../shared/domain/reading_artifact_builder.dart';
import '../../shared/presentation/reading_accordion_section.dart';
import '../../shared/presentation/reading_all_results_screen.dart';
import '../../shared/presentation/reading_disclosure_widgets.dart';
import '../../shared/presentation/reading_finish_flow.dart';
import '../../../../core/sound/guinji_sound_service.dart';

/// [관상·손금 남색 리디자인 v9 — F17 총결과] 관상 총결과 화면.
///
/// [README §3-F17 반영] 기존 `ResultCardStack`(사주/타로 공용 컴포넌트)
/// 기반 "세부 리포트 리스트 + CTA 6개" 구조를 버리고, 이 화면 전용의
/// 히어로(인장 64 + keyKo + 제목 + 특징 칩) + "부위별 풀이"/"주제별 풀이"
/// 두 아코디언 그룹 + 근거 스트립 + 고지문 + 단일 CTA("풀이 마치기")로
/// 재구성한다. `ResultCardStack` 자체는 사주/타로 등 다른 화면이 계속
/// 쓰므로 전혀 건드리지 않는다(기존 보호 원칙 유지) — 이 화면만 더 이상
/// 그 컴포넌트를 쓰지 않을 뿐이다.
///
/// 제거: 봉인 CTA · 보관하고 나가기 · 이미지로 저장 · 다시 분석 · 히스토리
/// · 다른 운세 비교 · 공유 아이콘 · "세부 리포트" 섹션 타이틀(README §3-F17
/// "제거" 목록). 유지: `ReadingArtifact` 빌드, `ReadingFunDisclaimer`,
/// `ReadingCiteCard`, 결과보기 게이트(이미 F08 진입 시점에 처리됨 — 이
/// 화면 도달 자체가 게이트 통과 후라는 뜻이므로 변경 없음).
class FaceResultScreen extends StatefulWidget {
  final String? resultId;
  const FaceResultScreen({super.key, this.resultId});

  @override
  State<FaceResultScreen> createState() => _FaceResultScreenState();
}

class _FaceResultScreenState extends State<FaceResultScreen> {
  @override
  void initState() {
    super.initState();
    if (widget.resultId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        context.read<FaceProvider>().selectFromHistory(widget.resultId!);
      });
    }
    // [귀인지도 사운드 배치 기획서 §5.2/§7.1] 결과 공개 화면 진입 =
    // "reveal" 덕킹. F17로 개편되어도 사운드 트리거 지점은 그대로 둔다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        context.read<GuinjiSoundService>().duckMomentary('reveal');
      } catch (_) {}
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FaceProvider>();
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
                    title: '관상 · 종결',
                    onBack: canGoBack
                        ? () => Navigator.of(context).pop()
                        : null,
                  ),
                  Expanded(
                    child: switch (state.status) {
                      LoadStatus.loading => const Center(
                        child: CircularProgressIndicator(),
                      ),
                      // [README §3-F17 에러 상태] `retry()`는 사진이 이미
                      // null이라 항상 실패하므로, 재시도는 촬영 화면으로
                      // 보낸다(provider.retry() 호출 안 함).
                      LoadStatus.error => AppErrorState(
                        message: state.errorMessage ?? '분석에 실패했습니다.',
                        onRetry: () => Navigator.of(
                          context,
                        ).pushReplacementNamed('/ai-fortune/face/capture'),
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

  Widget _buildResult(BuildContext context, FaceResultModel result) {
    final artifact = ReadingArtifactBuilder.fromFace(result);
    final partSteps = artifact.steps.where((s) => s.chip != '總').toList();
    final topicSteps = artifact.steps.where((s) => s.chip == '總').toList();

    return TotalResultBody(
      artifact: artifact,
      kind: ReadingKind.face,
      partSteps: partSteps,
      topicSteps: topicSteps,
      midAd: const WebAdBanner(surface: WebAdSurface.face, adSlot: ''),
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
        feature: 'face',
        otherLabel: '손금도 보기',
        otherRoute: '/ai-fortune/palm/intro',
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

/// [관상·손금 공용] F17/P20 본문 — 히어로 + 아코디언 2그룹 + 근거 스트립
/// + 고지문 + 단일 CTA. face/palm 두 결과 화면이 동일하게 쓴다(README가
/// 두 화면을 "동일 규칙 + 손금 특이사항"으로 명시 — §4 P11~P22).
class TotalResultBody extends StatelessWidget {
  const TotalResultBody({
    super.key,
    required this.artifact,
    required this.kind,
    required this.partSteps,
    required this.topicSteps,
    required this.onFinish,
    required this.onAllResults,
    this.midAd,
    this.extraBeforeAccordion,
  });

  final ReadingArtifact artifact;
  final ReadingKind kind;
  final List<ReadingStep> partSteps;
  final List<ReadingStep> topicSteps;
  final VoidCallback onFinish;
  final VoidCallback onAllResults;
  final Widget? midAd;

  /// 손금 총결과(P20)의 양손 비교표처럼, 부위별 아코디언 "위"에 끼워 넣을
  /// 추가 섹션(없으면 표시 안 함).
  final Widget? extraBeforeAccordion;

  @override
  Widget build(BuildContext context) {
    final total = artifact.total;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        _TotalHero(total: total),
        const SizedBox(height: 18),
        if (extraBeforeAccordion != null) ...[
          extraBeforeAccordion!,
          const SizedBox(height: 18),
        ],
        Text(
          '눌러서 하나씩 펼쳐보거나, 전체 결과 보기로 한 번에 읽어요',
          style: GuinjiType.caption.copyWith(fontSize: 11),
        ),
        const SizedBox(height: 10),
        if (partSteps.isNotEmpty)
          ReadingAccordionGroup(
            title: '◈ 부위별 풀이',
            steps: partSteps,
            kind: kind,
            trailing: AllResultsPillButton(onTap: onAllResults),
          ),
        if (topicSteps.isNotEmpty) ...[
          const SizedBox(height: 18),
          ReadingAccordionGroup(
            title: '◈ 주제별 풀이',
            steps: topicSteps,
            kind: kind,
          ),
        ],
        const SizedBox(height: 18),
        _EvidenceStrip(artifact: artifact),
        if (midAd != null) ...[const SizedBox(height: 16), midAd!],
        const SizedBox(height: 14),
        const ReadingFunDisclaimer(),
        const SizedBox(height: 20),
        GuinjiPrimaryButton(label: '풀이 마치기', onPressed: onFinish),
      ],
    );
  }
}

/// 히어로 — 인장 64 + keyKo + 제목 + 본문 + 특징 칩 3(있을 때만).
class _TotalHero extends StatelessWidget {
  const _TotalHero({required this.total});
  final ReadingTotal total;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 64,
              height: 64,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: GuinjiColors.accent,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: GuinjiColors.accent.withValues(alpha: 0.35),
                    blurRadius: 20,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: Icon(
                Icons.auto_awesome_rounded,
                size: 30,
                color: GuinjiColors.ctaInk,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('관상 · 종결', style: GuinjiType.eyebrow),
                  const SizedBox(height: 4),
                  Text(
                    total.keyKo,
                    style: GuinjiType.h2.copyWith(color: GuinjiColors.glow),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(total.title, style: GuinjiType.displayXl),
        const SizedBox(height: 10),
        Text(total.body, style: GuinjiType.bodyText),
        if (total.traits.isNotEmpty) ...[
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in total.traits)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: GuinjiColors.cardAccent,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: GuinjiColors.line),
                  ),
                  child: Text(
                    t,
                    style: GuinjiType.uiChip.copyWith(
                      fontSize: 12.5,
                      color: GuinjiColors.glow,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _EvidenceStrip extends StatelessWidget {
  const _EvidenceStrip({required this.artifact});
  final ReadingArtifact artifact;

  @override
  Widget build(BuildContext context) {
    final citeCount = artifact.steps.where((s) => s.cite != null).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '◈ 이 풀이의 근거',
          style: GuinjiType.monoSm.copyWith(
            color: GuinjiColors.crystal,
            fontSize: 9.5,
          ),
        ),
        const SizedBox(height: 8),
        ReadingProofStrip(
          items: [
            ('검출 부위', '${artifact.interpretedCount}'),
            ('관찰 항목', '${artifact.measuredCount}'),
            ('출전', '$citeCount건'),
          ],
        ),
        if (artifact.total.cite != null) ...[
          const SizedBox(height: 10),
          ReadingCiteCard(cite: artifact.total.cite!),
        ],
      ],
    );
  }
}
