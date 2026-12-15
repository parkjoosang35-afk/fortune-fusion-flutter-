// [F17/P20 총결과 — "부위별 풀이"/"◈ 주제별 풀이" 아코디언]
// README §3-F17: "부위별 풀이 아코디언(눌러서 펼침: 본문 · 근거 · 출전,
// 화면 이동 없음)" + "주제별 풀이(재물/애정/직업/건강) — 디자인 아코디언과
// 같은 스타일로 부위별 아래 별도 그룹 ◈ 주제별 풀이".
//
// [재사용] F17-1/P20-1 "전체 결과 보기" 화면과 F19/F20 보관함 상세에서도
// 같은 카드 스타일을 그대로 쓸 수 있도록 공개(public) 위젯으로 분리한다
// (README §3 v3 최종 변경: "같은 화면을 재사용 가능").
library;

import 'package:flutter/material.dart';
import '../../guinji/theme/guinji_colors.dart';
import '../../guinji/theme/guinji_typography.dart';
import '../domain/reading_artifact.dart';
import 'reading_disclosure_widgets.dart';
import 'reading_measure_spec.dart';

/// 그룹 제목(예: "◈ 부위별 풀이" / "◈ 주제별 풀이") + 아코디언 카드 목록.
class ReadingAccordionGroup extends StatefulWidget {
  const ReadingAccordionGroup({
    super.key,
    required this.title,
    required this.steps,
    required this.kind,
    this.trailing,
    this.initiallyExpandedIndex,
  });

  final String title;
  final List<ReadingStep> steps;
  final ReadingKind kind;

  /// README ★v3: "[전체 결과 보기 ›]" 필 버튼을 제목 오른쪽에 둔다.
  final Widget? trailing;

  final int? initiallyExpandedIndex;

  @override
  State<ReadingAccordionGroup> createState() => _ReadingAccordionGroupState();
}

class _ReadingAccordionGroupState extends State<ReadingAccordionGroup> {
  int? _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = widget.initiallyExpandedIndex;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                widget.title,
                style: GuinjiType.monoSm.copyWith(
                  color: GuinjiColors.crystal,
                  fontSize: 10.5,
                ),
              ),
            ),
            if (widget.trailing != null) widget.trailing!,
          ],
        ),
        const SizedBox(height: 10),
        for (int i = 0; i < widget.steps.length; i++) ...[
          ReadingAccordionCard(
            index: i + 1,
            step: widget.steps[i],
            kind: widget.kind,
            expanded: _expanded == i,
            onTap: () => setState(() => _expanded = _expanded == i ? null : i),
          ),
          if (i != widget.steps.length - 1) const SizedBox(height: 8),
        ],
      ],
    );
  }
}

/// 아코디언 카드 1개 — 번호 배지 + 제목(눌러서 펼침) / 펼침 시 본문 ·
/// 근거(측정 슬라이더) · 출전 카드를 표시한다.
class ReadingAccordionCard extends StatelessWidget {
  const ReadingAccordionCard({
    super.key,
    required this.index,
    required this.step,
    required this.kind,
    required this.expanded,
    required this.onTap,
  });

  final int index;
  final ReadingStep step;
  final ReadingKind kind;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: GuinjiColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: expanded
              ? GuinjiColors.accent.withValues(alpha: 0.5)
              : GuinjiColors.line,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: GuinjiColors.accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '$index',
                      style: GuinjiType.cardTitle.copyWith(
                        color: GuinjiColors.accent,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      step.title,
                      style: GuinjiType.cardTitle.copyWith(
                        fontSize: 14.5,
                        color: expanded ? GuinjiColors.glow : GuinjiColors.fg,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  AnimatedRotation(
                    turns: expanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 220),
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: GuinjiColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 220),
            crossFadeState: expanded
                ? CrossFadeState.showFirst
                : CrossFadeState.showSecond,
            firstChild: Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(step.body, style: GuinjiType.bodySmall),
                  const SizedBox(height: 10),
                  ReadingMeasureSliderBox(step: step, kind: kind),
                  if (step.cite != null) ReadingCiteCard(cite: step.cite!),
                ],
              ),
            ),
            secondChild: const SizedBox(width: double.infinity, height: 0),
          ),
        ],
      ),
    );
  }
}

/// README ★v3 "총결과 · 전체 결과 화면" 진입점 — "[전체 결과 보기 ›]"
/// h28 pill 버튼(card + 1px line).
class AllResultsPillButton extends StatelessWidget {
  const AllResultsPillButton({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        height: 28,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: GuinjiColors.card,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: GuinjiColors.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '전체 결과 보기',
              style: GuinjiType.uiChip.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: GuinjiColors.fg,
              ),
            ),
            const SizedBox(width: 2),
            Icon(
              Icons.chevron_right_rounded,
              size: 15,
              color: GuinjiColors.muted,
            ),
          ],
        ),
      ),
    );
  }
}
