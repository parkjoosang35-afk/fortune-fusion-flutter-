import 'package:flutter/material.dart';

import '../../guinji/theme/guinji_colors.dart';
import '../../guinji/theme/guinji_typography.dart';
import '../../guinji/widgets/guinji_button.dart';
import '../../guinji/widgets/guinji_guide_sheet.dart';
import '../../guinji/widgets/guinji_screen_bg.dart';
import '../../../pass/presentation/pass_gate_helper.dart';

/// [관상·손금 귀인지도 "야명 등불" 리스킨 v2 — 2026-12] 관상 입구 화면(F01).
///
/// 홈의 "관상/손금" 선택 바텀시트([showFacePalmSelectSheet])에서 "오늘의
/// 관상"을 탭하면 기존에는 곧바로 [FaceCaptureScreen](F08)으로 이동했지만,
/// 디자인 핸드오프 F01/F02 목업에 맞춰 "무엇을 보는 기능인지" 먼저 설명하는
/// 이 입구 화면을 새로 추가하고, 여기서 "얼굴 비추기" CTA를 눌러야 비로소
/// 촬영 화면으로 이동한다.
///
/// 이 화면은 순수 신규 추가 레이어다 — 촬영/분석/결과 파이프라인,
/// [navigateWithPassGate] 게이트 체크, 민감정보 동의창(여전히 F08
/// 진입 시 그대로 트리거됨) 등은 전혀 변경하지 않는다.
class FaceIntroScreen extends StatelessWidget {
  const FaceIntroScreen({super.key});

  void _openGuide(BuildContext context) {
    showGuinjiGuideSheet(
      context,
      chipLabel: '관상',
      title: '관상은 이렇게 봐요',
      subtitle: '얼굴의 생김과 비율로 타고난 결을 읽어요.',
      steps: const [
        GuinjiGuideStep(title: '비추기', sub: '정면 사진'),
        GuinjiGuideStep(title: '측정', sub: '68점 측정'),
        GuinjiGuideStep(title: '대조', sub: '고전 상법'),
        GuinjiGuideStep(title: '풀이', sub: '부위별 풀이', highlighted: true),
      ],
      details: const [
        GuinjiGuideDetail(
          title: '삼정',
          desc: '이마·코·턱 비율로 초년·중년·말년의 흐름을 봐요.',
        ),
        GuinjiGuideDetail(
          title: '오관',
          desc: '눈썹·눈·코·입·귀의 모양과 크기, 기울기를 하나씩 짚어요.',
        ),
        GuinjiGuideDetail(
          title: '윤곽',
          desc: '얼굴형과 하관의 각도로 전체적인 기운을 읽어요.',
        ),
      ],
    );
  }

  void _startCapture(BuildContext context) {
    navigateWithPassGate(
      context,
      title: '오늘의 관상',
      route: '/ai-fortune/face/capture',
      requiresPass: true,
    );
  }

  @override
  Widget build(BuildContext context) {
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
                    title: 'FACE',
                    onBack: () => Navigator.of(context).pop(),
                    onHelp: () => _openGuide(context),
                  ),
                  const SizedBox(height: 18),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const _FaceSanjeongDial(),
                          const SizedBox(height: 22),
                          Text('FACE READING', style: GuinjiType.eyebrow),
                          const SizedBox(height: 8),
                          Text(
                            '얼굴에 새겨진 지도를 읽어요',
                            style: GuinjiType.displayLg,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 20),
                          const _InfoRow(
                            label: '삼정',
                            desc: '이마·코·턱으로 나눈 초년·중년·말년',
                          ),
                          const SizedBox(height: 8),
                          const _InfoRow(
                            label: '오관',
                            desc: '눈썹·눈·코·입·귀, 다섯 자리의 생김',
                          ),
                          const SizedBox(height: 18),
                          GestureDetector(
                            onTap: () => _openGuide(context),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  '시작 전에 사진 이용 동의를 여쭤볼게요',
                                  style: GuinjiType.caption,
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
                    label: '얼굴 비추기',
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

/// F01 목업의 중앙 오벌 심볼 — "관상" 글자 + 상/중/하(삼정) 라벨.
class _FaceSanjeongDial extends StatelessWidget {
  const _FaceSanjeongDial();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 220,
      height: 220,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 170,
            height: 210,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: GuinjiColors.glow, width: 2.5),
              boxShadow: [
                BoxShadow(
                  color: GuinjiColors.glow.withValues(alpha: 0.3),
                  blurRadius: 28,
                  spreadRadius: 2,
                ),
              ],
            ),
            alignment: Alignment.center,
            child: Text(
              '관상',
              style: GuinjiType.h1.copyWith(
                fontSize: 22,
                color: GuinjiColors.glow,
              ),
            ),
          ),
          Positioned(
            right: 4,
            top: 18,
            child: _SanjeongLabel(label: '상', sub: '초년'),
          ),
          Positioned(
            right: -6,
            child: _SanjeongLabel(label: '중', sub: '중년'),
          ),
          Positioned(
            right: 4,
            bottom: 18,
            child: _SanjeongLabel(label: '하', sub: '말년'),
          ),
        ],
      ),
    );
  }
}

class _SanjeongLabel extends StatelessWidget {
  final String label;
  final String sub;
  const _SanjeongLabel({required this.label, required this.sub});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: GuinjiColors.scrim,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: GuinjiColors.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: GuinjiType.monoSm.copyWith(color: GuinjiColors.glow),
          ),
          const SizedBox(width: 4),
          Text(sub, style: GuinjiType.monoSm),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String desc;
  const _InfoRow({required this.label, required this.desc});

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
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: GuinjiColors.cardAccent,
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: GuinjiType.monoSm.copyWith(
                color: GuinjiColors.glow,
                fontSize: 10,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              desc,
              style: GuinjiType.bodySmall.copyWith(fontSize: 12),
            ),
          ),
        ],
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
