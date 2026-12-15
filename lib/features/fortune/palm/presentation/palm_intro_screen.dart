import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../guinji/theme/guinji_colors.dart';
import '../../guinji/theme/guinji_typography.dart';
import '../../guinji/widgets/guinji_button.dart';
import '../../guinji/widgets/guinji_guide_sheet.dart';
import '../../guinji/widgets/guinji_screen_bg.dart';
import '../../../pass/presentation/pass_gate_helper.dart';
import '../application/palm_provider.dart';
import '../domain/palm_model.dart';

/// [관상·손금 귀인지도 "야명 등불" 리스킨 v2 — 2026-12] 손금 입구 화면(P01).
///
/// 홈의 "관상/손금" 선택 바텀시트([showFacePalmSelectSheet])에서 "손금"을
/// 탭하면 기존에는 곧바로 [PalmCaptureScreen](P09/P10)으로 이동했지만,
/// 디자인 핸드오프 P01/P02 목업에 맞춰 "두 손의 의미"를 먼저 설명하고
/// 주로 쓰는 손을 미리 고르는 이 입구 화면을 새로 추가한다.
///
/// [⚠️ 보류 — 유지] P01 목업 CTA는 "양손 비추기"지만, 목업의 좌→우 순차
/// 2회 자동 촬영 플로우는 palm_capture_screen.dart 헤더 주석에 기록된 대로
/// 사용자 결정 보류 중이다. 1차에서는 여기서 고른 손(handSide)을
/// [PalmProvider.setHandSide]에 그대로 반영한 뒤, 기존 단일 촬영 화면
/// (P09/10 통합본)으로 이동한다 — CTA 라벨만 "손금 비추기"로 두어 실제
/// 동작(단일 촬영)과 문구가 어긋나지 않게 한다. 파이프라인/API는 완전히
/// 보존.
class PalmIntroScreen extends StatelessWidget {
  const PalmIntroScreen({super.key});

  void _openGuide(BuildContext context) {
    showGuinjiGuideSheet(
      context,
      chipLabel: '손금',
      title: '손금은 이렇게 봐요',
      subtitle: '손바닥의 큰 선 네 개로 살아온 길과 앞으로의 길을 읽어요.',
      steps: const [
        GuinjiGuideStep(title: '비추기', sub: '손바닥'),
        GuinjiGuideStep(title: '추적', sub: '선 4개'),
        GuinjiGuideStep(title: '대조', sub: '수상학'),
        GuinjiGuideStep(title: '풀이', sub: '선별 풀이', highlighted: true),
      ],
      details: const [
        GuinjiGuideDetail(
          title: '생명선',
          desc: '엄지를 감싸 도는 선. 기운과 건강의 흐름을 봐요.',
        ),
        GuinjiGuideDetail(
          title: '두뇌선',
          desc: '손바닥을 가로지르는 선. 생각의 결과 재능을 봐요.',
        ),
        GuinjiGuideDetail(
          title: '감정선',
          desc: '손가락 아래의 선. 마음과 인연을 봐요.',
        ),
        GuinjiGuideDetail(
          title: '운명선',
          desc: '손목에서 가운뎃손가락 쪽으로 오르는 선. 삶의 방향을 봐요.',
        ),
      ],
    );
  }

  void _startCapture(BuildContext context) {
    navigateWithPassGate(
      context,
      title: '손금',
      route: '/ai-fortune/palm/capture',
      requiresPass: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palmProvider = context.watch<PalmProvider>();
    final handSide = palmProvider.handSide;

    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: GuinjiScreenBg()),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _TopNav(
                    title: 'PALM',
                    onBack: () => Navigator.of(context).pop(),
                    onHelp: () => _openGuide(context),
                  ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text('PALM READING', style: GuinjiType.eyebrow),
                          const SizedBox(height: 8),
                          Text(
                            '두 손에 담긴\n서로 다른 이야기',
                            style: GuinjiType.displayLg,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '한 손은 타고난 운을, 다른 손은\n살아오며 새긴 운을 보여줘요.',
                            style: GuinjiType.bodySmall,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 22),
                          Row(
                            children: [
                              Text('주로 쓰는 손', style: GuinjiType.caption),
                              const Spacer(),
                              _MiniHandToggle(
                                handSide: handSide,
                                onChanged: (side) => context
                                    .read<PalmProvider>()
                                    .setHandSide(side),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: _HandCard(
                                  label: '왼손',
                                  sub: '타고난 운 · 쓰지 않는 손',
                                  selected: handSide == PalmHandSide.left,
                                  onTap: () => context
                                      .read<PalmProvider>()
                                      .setHandSide(PalmHandSide.left),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _HandCard(
                                  label: '오른손',
                                  sub: '살아온 운 · 주로 쓰는 손',
                                  selected: handSide == PalmHandSide.right,
                                  onTap: () => context
                                      .read<PalmProvider>()
                                      .setHandSide(PalmHandSide.right),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          GestureDetector(
                            onTap: () => _openGuide(context),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Flexible(
                                  child: Text(
                                    '양손을 함께 보면 두 운의 차이까지 풀어드려요',
                                    style: GuinjiType.caption,
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  size: 16,
                                  color: GuinjiColors.muted,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  GuinjiPrimaryButton(
                    label: '손금 비추기',
                    icon: Icons.camera_alt_outlined,
                    onPressed: () => _startCapture(context),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniHandToggle extends StatelessWidget {
  final PalmHandSide handSide;
  final ValueChanged<PalmHandSide> onChanged;
  const _MiniHandToggle({required this.handSide, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: GuinjiColors.card,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: GuinjiColors.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _MiniHandOption(
            label: '왼손',
            selected: handSide == PalmHandSide.left,
            onTap: () => onChanged(PalmHandSide.left),
          ),
          _MiniHandOption(
            label: '오른손',
            selected: handSide == PalmHandSide.right,
            onTap: () => onChanged(PalmHandSide.right),
          ),
        ],
      ),
    );
  }
}

class _MiniHandOption extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _MiniHandOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? GuinjiColors.cta : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: GuinjiType.monoSm.copyWith(
            color: selected ? GuinjiColors.ctaInk : GuinjiColors.muted,
          ),
        ),
      ),
    );
  }
}

class _HandCard extends StatelessWidget {
  final String label;
  final String sub;
  final bool selected;
  final VoidCallback onTap;
  const _HandCard({
    required this.label,
    required this.sub,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? GuinjiColors.cardAccent : GuinjiColors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? GuinjiColors.glow : GuinjiColors.line,
            width: selected ? 1.6 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: GuinjiColors.glow.withValues(alpha: 0.22),
                    blurRadius: 16,
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.back_hand_outlined,
                  size: 20,
                  color: selected ? GuinjiColors.glow : GuinjiColors.muted,
                ),
                const Spacer(),
                if (selected)
                  Icon(
                    Icons.diamond_rounded,
                    size: 14,
                    color: GuinjiColors.glow,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(label, style: GuinjiType.cardTitle),
            const SizedBox(height: 2),
            Text(
              sub,
              style: GuinjiType.caption.copyWith(fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopNav extends StatelessWidget {
  final String title;
  final VoidCallback? onBack;
  final VoidCallback? onHelp;
  const _TopNav({required this.title, this.onBack, this.onHelp});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          _IconBtn(icon: Icons.arrow_back, onTap: onBack),
          Expanded(
            child: Center(child: Text(title, style: GuinjiType.monoSm)),
          ),
          _IconBtn(icon: Icons.help_outline_rounded, onTap: onHelp),
        ],
      ),
    );
  }
}

class _IconBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  const _IconBtn({required this.icon, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: GuinjiColors.card,
          border: Border.all(color: GuinjiColors.line),
        ),
        child: Icon(icon, size: 16, color: GuinjiColors.fg),
      ),
    );
  }
}
