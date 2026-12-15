// ═══════════════════════════════════════════════════════════════
// FILE: guinji_guide_sheet.dart
// PURPOSE: F02(관상 안내)/P02(손금 안내) 공용 바텀시트 셸
//
// [관상·손금 귀인지도 리스킨 v2 — 2026-12] 관상 입구(F01)와 손금 입구(P01)의
// "?" 버튼으로 여는 상세 안내 모달. 두 화면 모두 "칩+닫기 → 제목/부제 →
// 4단계 프로세스 바 → ◆ 무엇을 보나요 상세 행 → 확인 CTA" 레이아웃이
// 완전히 동일하므로 콘텐츠만 파라미터로 받는 공용 위젯으로 추출한다.
// 순수 안내용 모달이며 기존 촬영/분석/결과 파이프라인에는 전혀 관여하지
// 않는다(닫으면 그대로 입구 화면으로 복귀).
// ═══════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';
import '../theme/guinji_colors.dart';
import '../theme/guinji_typography.dart';
import 'guinji_button.dart';

/// 안내 모달의 4단계 프로세스 바 한 칸.
class GuinjiGuideStep {
  final String title;
  final String sub;
  final bool highlighted;
  const GuinjiGuideStep({
    required this.title,
    required this.sub,
    this.highlighted = false,
  });
}

/// 안내 모달의 "◆ 무엇을 보나요" 상세 행 한 줄.
class GuinjiGuideDetail {
  final String title;
  final String desc;
  const GuinjiGuideDetail({required this.title, required this.desc});
}

/// F02/P02 공용 안내 바텀시트 노출 함수.
Future<void> showGuinjiGuideSheet(
  BuildContext context, {
  required String chipLabel,
  required String title,
  required String subtitle,
  required List<GuinjiGuideStep> steps,
  required List<GuinjiGuideDetail> details,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(ctx).height * 0.86,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: GuinjiColors.stageBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            border: Border.all(color: GuinjiColors.line),
          ),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: GuinjiColors.cardAccent,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: GuinjiColors.glow.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Text(
                        chipLabel,
                        style: GuinjiType.monoSm.copyWith(
                          color: GuinjiColors.glow,
                        ),
                      ),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => Navigator.of(ctx).pop(),
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: GuinjiColors.card,
                          border: Border.all(color: GuinjiColors.line),
                        ),
                        child: Icon(
                          Icons.close_rounded,
                          size: 15,
                          color: GuinjiColors.fg,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(title, style: GuinjiType.h1),
                const SizedBox(height: 6),
                Text(subtitle, style: GuinjiType.bodySmall),
                const SizedBox(height: 20),
                _StepBar(steps: steps),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Icon(
                      Icons.diamond_outlined,
                      size: 12,
                      color: GuinjiColors.glow,
                    ),
                    const SizedBox(width: 6),
                    Text('무엇을 보나요', style: GuinjiType.eyebrow),
                  ],
                ),
                const SizedBox(height: 10),
                ...details.map(
                  (d) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _DetailRow(detail: d),
                  ),
                ),
                const SizedBox(height: 10),
                GuinjiPrimaryButton(
                  label: '확인했어요',
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _StepBar extends StatelessWidget {
  final List<GuinjiGuideStep> steps;
  const _StepBar({required this.steps});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(steps.length, (i) {
        final step = steps[i];
        final isLast = i == steps.length - 1;
        return Expanded(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: step.highlighted
                            ? GuinjiColors.accent
                            : GuinjiColors.card,
                        border: Border.all(
                          color: step.highlighted
                              ? GuinjiColors.accent
                              : GuinjiColors.line,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '${i + 1}',
                        style: TextStyle(
                          fontFamily: GuinjiType.display,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                          color: step.highlighted
                              ? const Color(0xFFFFF4F1)
                              : GuinjiColors.fg,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      step.title,
                      style: GuinjiType.caption.copyWith(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: GuinjiColors.fg,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      step.sub,
                      style: GuinjiType.caption.copyWith(fontSize: 9),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (!isLast)
                Padding(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: SizedBox(
                    width: 10,
                    child: Divider(color: GuinjiColors.line, height: 1),
                  ),
                ),
            ],
          ),
        );
      }),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final GuinjiGuideDetail detail;
  const _DetailRow({required this.detail});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: GuinjiColors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: GuinjiColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            detail.title,
            style: GuinjiType.cardTitle.copyWith(fontSize: 13),
          ),
          const SizedBox(height: 4),
          Text(
            detail.desc,
            style: GuinjiType.bodySmall.copyWith(fontSize: 12),
          ),
        ],
      ),
    );
  }
}
