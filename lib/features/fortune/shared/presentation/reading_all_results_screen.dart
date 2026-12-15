// [F17-1/P20-1 "전체 결과 보기" — README ★v3 최종 변경 §4]
// 총결과 화면의 아코디언(눌러서 하나씩 펼침)과 별개로, 모든 부위별/주제별
// 풀이를 한 화면에서 이어 읽을 수 있는 오버레이 화면. 데이터는 총결과와
// 완전히 동일(ReadingArtifact.steps/total) — 추가 API 호출 없음.
//
// [등장] 아래에서 위로 슬라이드 0.55s cubic-bezier(.22,1,.36,1) —
// 호출부(face/palm_result_screen.dart)의 PageRouteBuilder가 애니메이션을
// 담당하고, 이 화면 내부 콘텐츠는 "등장 애니메이션 없이 즉시 전부 표시"
// (README 명시) — 그래서 내부에는 타이핑/페이드 효과를 넣지 않는다.
library;

import 'package:flutter/material.dart';
import '../../guinji/theme/guinji_colors.dart';
import '../../guinji/theme/guinji_typography.dart';
import '../../guinji/widgets/guinji_button.dart';
import '../../guinji/widgets/guinji_screen_bg.dart';
import '../domain/reading_artifact.dart';
import 'reading_disclosure_widgets.dart';
import 'reading_measure_spec.dart';

class ReadingAllResultsScreen extends StatelessWidget {
  const ReadingAllResultsScreen({
    super.key,
    required this.artifact,
    required this.partSteps,
    required this.topicSteps,
  });

  final ReadingArtifact artifact;
  final List<ReadingStep> partSteps;
  final List<ReadingStep> topicSteps;

  @override
  Widget build(BuildContext context) {
    final kind = artifact.kind;
    return PopScope(
      canPop: true,
      child: Scaffold(
        body: Stack(
          children: [
            const Positioned.fill(child: GuinjiScreenBg()),
            SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: Row(
                      children: [
                        InkWell(
                          onTap: () => Navigator.of(context).pop(),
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
                            child: Icon(
                              Icons.arrow_back_rounded,
                              size: 18,
                              color: GuinjiColors.fg,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Center(
                            child: Text(
                              '${kind.label} · 전체 결과',
                              style: GuinjiType.monoSm,
                            ),
                          ),
                        ),
                        const SizedBox(width: 36),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                      children: [
                        Text(artifact.total.keyKo, style: GuinjiType.eyebrow),
                        const SizedBox(height: 6),
                        Text(artifact.total.title, style: GuinjiType.displayXl),
                        const SizedBox(height: 10),
                        Text(artifact.total.body, style: GuinjiType.bodyText),
                        if (artifact.total.traits.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final t in artifact.total.traits)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: GuinjiColors.cardAccent,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: GuinjiColors.line,
                                    ),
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
                        if (partSteps.isNotEmpty) ...[
                          const SizedBox(height: 22),
                          Text(
                            '◈ 부위별 풀이',
                            style: GuinjiType.monoSm.copyWith(
                              color: GuinjiColors.crystal,
                              fontSize: 10.5,
                            ),
                          ),
                          const SizedBox(height: 10),
                          for (int i = 0; i < partSteps.length; i++) ...[
                            _AllResultsCard(
                              index: i + 1,
                              step: partSteps[i],
                              kind: kind,
                            ),
                            if (i != partSteps.length - 1)
                              const SizedBox(height: 10),
                          ],
                        ],
                        if (topicSteps.isNotEmpty) ...[
                          const SizedBox(height: 22),
                          Text(
                            '◈ 주제별 풀이',
                            style: GuinjiType.monoSm.copyWith(
                              color: GuinjiColors.crystal,
                              fontSize: 10.5,
                            ),
                          ),
                          const SizedBox(height: 10),
                          for (int i = 0; i < topicSteps.length; i++) ...[
                            _AllResultsCard(
                              index: i + 1,
                              step: topicSteps[i],
                              kind: kind,
                            ),
                            if (i != topicSteps.length - 1)
                              const SizedBox(height: 10),
                          ],
                        ],
                        if (artifact.total.cite != null) ...[
                          const SizedBox(height: 18),
                          ReadingCiteCard(cite: artifact.total.cite!),
                        ],
                        const SizedBox(height: 14),
                        const ReadingFunDisclaimer(),
                        const SizedBox(height: 22),
                        GuinjiGhostButton(
                          label: '총결과로 돌아가기',
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// README §3 "카드: card r14 · padding 14 · 번호 배지 24(인장 빨강 16%) ·
/// 부제(부위·궁 이름) · 제목 700 15 · 본문 13 lh1.72 · 측정값 · 출전".
class _AllResultsCard extends StatelessWidget {
  const _AllResultsCard({
    required this.index,
    required this.step,
    required this.kind,
  });
  final int index;
  final ReadingStep step;
  final ReadingKind kind;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: GuinjiColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: GuinjiColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: GuinjiColors.accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  '$index',
                  style: GuinjiType.cardTitle.copyWith(
                    color: GuinjiColors.accent,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  step.title,
                  style: GuinjiType.cardTitle.copyWith(fontSize: 15),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(step.body, style: GuinjiType.bodySmall),
          const SizedBox(height: 10),
          ReadingMeasureSliderBox(step: step, kind: kind),
          if (step.cite != null) ...[
            const SizedBox(height: 10),
            ReadingCiteCard(cite: step.cite!),
          ],
        ],
      ),
    );
  }
}
