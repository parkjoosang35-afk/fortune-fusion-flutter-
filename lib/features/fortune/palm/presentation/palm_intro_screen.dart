import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../guinji/theme/guinji_colors.dart';
import '../../guinji/theme/guinji_typography.dart';
import '../../guinji/widgets/guinji_button.dart';
import '../../guinji/widgets/guinji_guide_sheet.dart';
import '../../guinji/widgets/guinji_screen_bg.dart';
import '../application/palm_provider.dart';

/// [관상·손금 귀인지도 "야명 등불" 리스킨 v2 — 2026-12] 손금 입구 화면(P01).
///
/// 홈의 "관상/손금" 선택 바텀시트([showFacePalmSelectSheet])에서 "손금"을
/// 탭하면 기존에는 곧바로 [PalmCaptureScreen](P09/P10)으로 이동했지만,
/// 디자인 핸드오프 P01/P02 목업에 맞춰 "두 손의 의미"를 먼저 설명하는
/// 이 입구 화면을 새로 추가한다.
///
/// [손금 왼손→오른손 순차 촬영 — 사용자 결정 C안, 2026-12 확정] P01 목업의
/// CTA "양손 비추기"를 그대로 구현한다: 더 이상 "손 1개를 미리 골라 단일
/// 촬영"하지 않고, [PalmProvider.startHandSequence]로 왼손→오른손 순차
/// 촬영 모드를 켠 뒤 [PalmCaptureScreen]으로 보낸다. 결제는 왼손/오른손
/// 분석 각각에 대해 게이트가 2번 뜨는 방식으로 처리되며(서버에 새 API를
/// 만들지 않고 "1 과금 = 1 analyze() 호출" 원칙을 지키는 C안), 그 로직은
/// palm_capture_screen.dart에 있다 — 이 화면은 순차 모드를 "시작"만 한다.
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
        GuinjiGuideDetail(title: '생명선', desc: '엄지를 감싸 도는 선. 기운과 건강의 흐름을 봐요.'),
        GuinjiGuideDetail(title: '두뇌선', desc: '손바닥을 가로지르는 선. 생각의 결과 재능을 봐요.'),
        GuinjiGuideDetail(title: '감정선', desc: '손가락 아래의 선. 마음과 인연을 봐요.'),
        GuinjiGuideDetail(
          title: '운명선',
          desc: '손목에서 가운뎃손가락 쪽으로 오르는 선. 삶의 방향을 봐요.',
        ),
      ],
    );
  }

  // [C안] "양손 비추기" CTA — 왼손부터 시작하는 순차 촬영 모드를 켠다.
  // [결과보기 통합 권한 시스템 v1.0] 사진 촬영 진입 자체는 게이트 없이
  // 자유이므로(과거 navigateWithPassGate의 requiresPass 분기와 동일하게
  // 실질적으로 프리패스 체크 없이 곧장 이동), 여기서는 곧바로 라우팅만
  // 하고 실제 결제 게이트는 palm_capture_screen.dart의 "분석 시작하기"
  // 시점에만 (왼손/오른손 각각) 뜬다.
  void _startCapture(BuildContext context) {
    context.read<PalmProvider>().startHandSequence();
    Navigator.of(context).pushNamed('/ai-fortune/palm/capture');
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
                          // [C안] 손을 미리 고르지 않는다 — 양손을 왼손→
                          // 오른손 순서로 자동 순차 촬영하므로, 두 카드는
                          // 선택지가 아니라 "이번에 두 손 모두 본다"는
                          // 안내용 정보 카드다(비활성 스타일).
                          Row(
                            children: const [
                              Expanded(
                                child: _HandInfoCard(
                                  order: '1',
                                  label: '왼손',
                                  sub: '타고난 운 · 선천',
                                ),
                              ),
                              SizedBox(width: 10),
                              Expanded(
                                child: _HandInfoCard(
                                  order: '2',
                                  label: '오른손',
                                  sub: '살아온 운 · 후천',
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
                                    '두 손을 차례로 비추면 두 운의 차이까지 풀어드려요',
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
                    label: '양손 비추기',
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

/// [C안] P01 "이번에 볼 두 손" 안내 카드 — 선택지가 아니라 순서(①/②)를
/// 보여주는 정적 정보 카드. 과거 _HandCard(선택 가능)의 시각 스타일을
/// 재사용하되 onTap/selected 분기를 제거했다.
class _HandInfoCard extends StatelessWidget {
  final String order;
  final String label;
  final String sub;
  const _HandInfoCard({
    required this.order,
    required this.label,
    required this.sub,
  });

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
              Icon(
                Icons.back_hand_outlined,
                size: 20,
                color: GuinjiColors.muted,
              ),
              const Spacer(),
              Container(
                width: 18,
                height: 18,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: GuinjiColors.glow.withValues(alpha: 0.16),
                ),
                child: Text(
                  order,
                  style: GuinjiType.caption.copyWith(
                    fontSize: 10,
                    color: GuinjiColors.glow,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(label, style: GuinjiType.cardTitle),
          const SizedBox(height: 2),
          Text(sub, style: GuinjiType.caption.copyWith(fontSize: 10)),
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
