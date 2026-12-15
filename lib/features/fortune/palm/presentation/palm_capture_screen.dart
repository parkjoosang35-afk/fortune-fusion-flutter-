import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../../core/web_ads/web_ad_config.dart';
import '../../../../core/web_ads/widgets/web_ad_vignette.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../result_access/domain/result_access_model.dart';
import '../../../result_access/presentation/result_access_gate_sheet.dart';
import '../../shared/data/face_palm_pending_photo_cache.dart';
import '../../shared/presentation/sensitive_photo_consent_dialog.dart';
import '../../guinji/theme/guinji_colors.dart';
import '../../guinji/theme/guinji_typography.dart';
import '../../guinji/widgets/guinji_button.dart';
import '../../guinji/widgets/guinji_screen_bg.dart';
import '../application/palm_provider.dart';
import '../domain/palm_model.dart';
import '../../../../core/sound/sound_route_trigger.dart';

/// [관상·손금 귀인지도 "야명 등불" 리스킨 v2 — 2026-12] AI 손금 촬영 화면
/// (P09/P10 단일 화면 버전).
///
/// [손금 왼손→오른손 순차 촬영 — 사용자 결정 C안, 2026-12 확정] 서버에
/// 새 "pair" API를 만들 수 없고(이 샌드박스에는 백엔드 코드 자체가 없음),
/// "1 과금 = 1 analyze() 호출" 서버 불변 원칙도 지켜야 하므로, 결제
/// 게이트를 "왼손 분석"과 "오른손 분석" 각각에 대해 **2회** 띄우는 방식
/// (C안)으로 구현했다.
///
/// 이 화면은 [PalmIntroScreen]의 "양손 비추기" CTA가
/// [PalmProvider.startHandSequence]를 호출한 뒤 들어오는 경우
/// (`provider.sequenceActive == true`) 왼손→오른손 2회 순환으로 쓰이고,
/// 그 외 경로(예: 히스토리 화면의 "손금 보러 가기"처럼 이 화면에 직접
/// 진입하는 기존 진입점)로 들어오면 `sequenceActive == false`라 기존과
/// 100% 동일한 "단일 손 촬영 → 1회 과금 → 결과" 흐름을 그대로 유지한다
/// (기존 analyze()/게이트 호출부는 1바이트도 바뀌지 않았다 — 이 화면이
/// 몇 번 그 함수를 부르는지만 provider 상태에 따라 달라질 뿐).
class PalmCaptureScreen extends StatefulWidget {
  const PalmCaptureScreen({super.key});

  @override
  State<PalmCaptureScreen> createState() => _PalmCaptureScreenState();
}

class _PalmCaptureScreenState extends State<PalmCaptureScreen> {
  final ImagePicker _picker = ImagePicker();
  bool _isPicking = false;

  @override
  void initState() {
    super.initState();
    // [6-7-4-B-4 전면개정] 손금 기능 진입 시 1회성 민감정보(손바닥 사진)
    // 처리 동의를 확인한다. 거부하면 해당 기능만 제한(이 화면을 벗어남).
    WidgetsBinding.instance.addPostFrameCallback((_) => _ensureConsent());
    // [C안 안전장치] 이전에 완료된 양손 묵은 상태가 남아 있으면 정리한다
    // (palm_provider.dart의 resetStaleCompletedSequence 주석 참고).
    context.read<PalmProvider>().resetStaleCompletedSequence();
    // [쿠팡 복귀 임시 사진 캐시 — kill 복구] face_capture_screen.dart와
    // 동일한 패턴. 손 방향(meta['hand'])도 함께 복원해 사용자가 찍던
    // 손이 바뀌어 보이지 않게 한다.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _tryRestorePendingPhoto(),
    );
  }

  Future<void> _tryRestorePendingPhoto() async {
    final restored = await FacePalmPendingPhotoCache.consume('palm');
    if (restored == null || !mounted) return;
    final (bytes, meta) = restored;
    final provider = context.read<PalmProvider>();
    final handStr = meta?['hand'] as String?;
    if (handStr == 'left') {
      provider.setHandSide(PalmHandSide.left);
    } else if (handStr == 'right') {
      provider.setHandSide(PalmHandSide.right);
    }
    provider.setSelectedImage(bytes);
    if (!mounted) return;
    AppToast.show(context, '쿠팡에서 돌아왔어요. 찍어둔 사진을 그대로 이어서 쓸게요');
  }

  Future<void> _ensureConsent() async {
    if (!mounted) return;
    final agreed = await SensitivePhotoConsentDialog.ensureConsent(
      context,
      feature: 'palm',
      featureLabel: '손금',
    );
    if (!mounted) return;
    if (!agreed) {
      Navigator.of(context).maybePop();
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    if (_isPicking) return;
    setState(() => _isPicking = true);
    try {
      final XFile? picked = await _picker
          .pickImage(source: source, imageQuality: 90, maxWidth: 1600)
          .timeout(const Duration(seconds: 30));
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      context.read<PalmProvider>().setSelectedImage(bytes);
    } catch (e) {
      if (!mounted) return;
      final isCamera = source == ImageSource.camera;
      AppToast.show(
        context,
        isCamera
            ? '카메라를 사용할 수 없습니다 ($e)\n브라우저 앱의 카메라 권한을 확인하거나 갤러리에서 선택해주세요.'
            : '사진을 불러오지 못했습니다 ($e)',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  // [결과보기 통합 권한 시스템 v1.0, §6/§8.5] 사진 촬영/선택까지는 자유
  // 이용(P1/P2)이므로 게이트 없이 진행하고, "분석 시작하기" 버튼(=곧
  // 결과보기로 이어지는 지점)을 누른 이 시점에만 3택 게이트를 띄운다.
  // [§7 예외 — 쿠팡 복귀 임시 캐시로 완화] face와 동일 원칙(상세 설명은
  // face_capture_screen.dart 참고) — 게이트 직전 사진+손 방향을 암호화해
  // 잠깐 캐시해 둔다. 정상 복귀 시 즉시 지우고, kill 후 재진입 시에만
  // 복원된다.
  //
  // [C안] 왼손→오른손 순차 촬영 중이면(sequenceActive) 지금 찍은 손이
  // 몇 번째인지와 무관하게 매번 게이트를 새로 띄운다 — "1 과금 = 1
  // analyze() 호출" 원칙을 지키기 위해 왼손 1회·오른손 1회, 총 2회
  // 과금한다. contentTitle에 손 구분을 넣어 사용자가 지금 무엇에 대한
  // 결제인지 헷갈리지 않게 한다. 비순차(단일) 경로는 기존과 완전히
  // 동일하게 1회만 게이트가 뜬다.
  Future<void> _startAnalysis(BuildContext context) async {
    final provider = context.read<PalmProvider>();
    final handLabel = provider.handSide == PalmHandSide.left ? '왼손' : '오른손';
    final gateTitle = provider.sequenceActive ? '손금 · $handLabel' : '손금';

    final imageBytes = provider.selectedImageBytes;
    if (imageBytes != null) {
      await FacePalmPendingPhotoCache.save(
        'palm',
        imageBytes,
        meta: {'hand': provider.handSide.apiValue},
      );
    }
    if (!context.mounted) return;

    final beginResult = await showResultAccessGateSheet(
      context,
      contentType: 'palm',
      categoryKey: 'palm',
      contentTitle: gateTitle,
      returnRoute: '/ai-fortune/palm/capture',
    );
    await FacePalmPendingPhotoCache.clear('palm');
    if (!context.mounted || beginResult == null) return;

    provider.analyze(
      paymentMethod: beginResult.paymentMethod.code,
      transactionId: beginResult.transactionId,
    );
    Navigator.of(context).pushNamed('/ai-fortune/palm/analyzing');
  }

  @override
  Widget build(BuildContext context) {
    final palmProvider = context.watch<PalmProvider>();
    final selectedImageBytes = palmProvider.selectedImageBytes;
    final hasImage = selectedImageBytes != null;
    final handSide = palmProvider.handSide;
    final isSequence = palmProvider.sequenceActive;
    final isSecondHand = isSequence && handSide == PalmHandSide.right;
    final handLabel = handSide == PalmHandSide.left ? '왼손' : '오른손';

    final String heroTitle;
    final String heroSub;
    if (hasImage) {
      heroTitle = '좋아요, 그대로 계세요';
      heroSub = '이 손금으로 분석을 시작할게요';
    } else if (isSequence) {
      heroTitle = isSecondHand
          ? '이제 $handLabel을 비춰주세요'
          : '먼저 $handLabel을 비춰주세요';
      heroSub = '빛이 한 바퀴 돌면 담겨요';
    } else {
      heroTitle = '손바닥을 펼쳐주세요';
      heroSub = '빛이 한 바퀴 돌면 담겨요';
    }

    // [귀인지도 사운드 배치 개발 기획서 §5.1] palm 라우트 BGM(07_palm_E)
    // 트리거(앰비언스 없음).
    return SoundRouteTrigger(
      routeKey: 'palm',
      child: Scaffold(
        body: Stack(
          children: [
            const Positioned.fill(child: GuinjiScreenBg()),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // [웹 일반 AdSense 전체 확장 — 손금] 손금 기능 진입점
                    // 화면이므로 Vignette 1회 트리거. 레이아웃 공간을 차지하지
                    // 않아 촬영/분석 버튼과 전혀 겹치지 않는다.
                    const WebAdVignette(surface: WebAdSurface.palm),
                    _TopNav(
                      title: 'PALM',
                      onBack: () => Navigator.of(context).pop(),
                    ),
                    if (isSequence) ...[
                      const SizedBox(height: 8),
                      _SequenceStepBar(onSecondHand: isSecondHand),
                    ],
                    const SizedBox(height: 10),
                    Text(
                      heroTitle,
                      style: GuinjiType.displayLg,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      heroSub,
                      style: GuinjiType.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 14),

                    Expanded(
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                GuinjiColors.glow.withValues(alpha: 0.08),
                                GuinjiColors.accent.withValues(alpha: 0.04),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: GuinjiColors.line),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: hasImage
                              ? Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    Image.memory(
                                      selectedImageBytes,
                                      fit: BoxFit.cover,
                                    ),
                                    Positioned(
                                      right: 10,
                                      bottom: 10,
                                      child: _RetakeChip(
                                        onTap: () => context
                                            .read<PalmProvider>()
                                            .clearSelectedImage(),
                                      ),
                                    ),
                                  ],
                                )
                              : _PalmGuideFrame(handSide: handSide),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // [귀인지도 리스킨] 손 선택 토글 — 분석 전에만 변경 가능.
                    // [C안] 양손 순차 촬영 중에는 지금 찍을 손이 자동으로
                    // 정해지므로(왼손→오른손 고정 순서) 토글을 숨긴다 —
                    // 토글을 그대로 두면 사용자가 중간에 손을 바꿔 같은 손을
                    // 두 번 찍는 혼란을 줄 수 있다.
                    if (!hasImage && !isSequence) ...[
                      Row(
                        children: [
                          Expanded(
                            child: _HandToggle(
                              label: '오른손',
                              sub: '현재 · 후천',
                              selected: handSide == PalmHandSide.right,
                              onTap: () => context
                                  .read<PalmProvider>()
                                  .setHandSide(PalmHandSide.right),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _HandToggle(
                              label: '왼손',
                              sub: '과거 · 선천',
                              selected: handSide == PalmHandSide.left,
                              onTap: () => context
                                  .read<PalmProvider>()
                                  .setHandSide(PalmHandSide.left),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                    ],

                    Text(
                      '촬영한 사진은 분석 즉시 파기되며 저장되지 않습니다',
                      style: GuinjiType.caption,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 14),

                    if (hasImage)
                      GuinjiPrimaryButton(
                        label: '분석 시작하기',
                        icon: Icons.auto_awesome_rounded,
                        onPressed: () => _startAnalysis(context),
                      )
                    else ...[
                      GuinjiPrimaryButton(
                        label: '촬영 시작하기',
                        icon: Icons.camera_alt_outlined,
                        onPressed: _isPicking
                            ? null
                            : () => _pickImage(ImageSource.camera),
                      ),
                      const SizedBox(height: 10),
                      GuinjiGhostButton(
                        label: '갤러리에서 불러오기',
                        icon: Icons.photo_library_outlined,
                        onPressed: _isPicking
                            ? null
                            : () => _pickImage(ImageSource.gallery),
                      ),
                    ],
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// P09/P10 목업의 손바닥 촬영 가이드 — 금빛 라운드 사각 프레임 + 정적
/// 체크칩("손바닥 펼침·밝기·{현재 선택된 손}"). 1차 범위에서는 전부 정적
/// 장식(실시간 인식 없음) — 위 클래스 주석의 보류 사항 참고.
/// [C안] 왼손→오른손 순차 촬영 진행 표시 — "① 왼손 ──── ② 오른손" 2단계
/// 스텝 바. 과금은 별개로 각 단계 진입 시마다 발생하지만, 이 바는 순수
/// 시각적 진행 안내일 뿐 과금/분석 로직에는 관여하지 않는다.
class _SequenceStepBar extends StatelessWidget {
  final bool onSecondHand;
  const _SequenceStepBar({required this.onSecondHand});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _StepDot(label: '왼손', active: !onSecondHand, done: onSecondHand),
        Expanded(
          child: Container(
            height: 1.5,
            margin: const EdgeInsets.symmetric(horizontal: 6),
            color: onSecondHand
                ? GuinjiColors.glow.withValues(alpha: 0.6)
                : GuinjiColors.line,
          ),
        ),
        _StepDot(label: '오른손', active: onSecondHand, done: false),
      ],
    );
  }
}

class _StepDot extends StatelessWidget {
  final String label;
  final bool active;
  final bool done;
  const _StepDot({
    required this.label,
    required this.active,
    required this.done,
  });

  @override
  Widget build(BuildContext context) {
    final color = active || done ? GuinjiColors.glow : GuinjiColors.muted;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 18,
          height: 18,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: active || done
                ? GuinjiColors.glow.withValues(alpha: 0.18)
                : Colors.transparent,
            border: Border.all(color: color, width: 1.3),
          ),
          child: done
              ? Icon(Icons.check_rounded, size: 11, color: color)
              : null,
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: GuinjiType.caption.copyWith(fontSize: 10.5, color: color),
        ),
      ],
    );
  }
}

class _PalmGuideFrame extends StatelessWidget {
  final PalmHandSide handSide;
  const _PalmGuideFrame({required this.handSide});

  @override
  Widget build(BuildContext context) {
    final handLabel = handSide == PalmHandSide.right ? '오른손' : '왼손';
    return Stack(
      alignment: Alignment.center,
      children: [
        Center(
          child: FractionallySizedBox(
            widthFactor: 0.78,
            heightFactor: 0.86,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: GuinjiColors.glow, width: 2.5),
                boxShadow: [
                  BoxShadow(
                    color: GuinjiColors.glow.withValues(alpha: 0.35),
                    blurRadius: 24,
                    spreadRadius: 1,
                  ),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          bottom: 14,
          child: Wrap(
            spacing: 8,
            children: [
              const _CheckChip(label: '손바닥 펼침'),
              const _CheckChip(label: '밝기'),
              _CheckChip(label: handLabel),
            ],
          ),
        ),
      ],
    );
  }
}

class _CheckChip extends StatelessWidget {
  final String label;
  const _CheckChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: GuinjiColors.scrim,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: GuinjiColors.glow.withValues(alpha: 0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.diamond_outlined, size: 11, color: GuinjiColors.glow),
          const SizedBox(width: 4),
          Text(
            label,
            style: GuinjiType.monoSm.copyWith(color: GuinjiColors.glow),
          ),
        ],
      ),
    );
  }
}

class _RetakeChip extends StatelessWidget {
  final VoidCallback onTap;
  const _RetakeChip({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.refresh_rounded, size: 14, color: Colors.white),
            const SizedBox(width: 4),
            Text(
              '다시 선택',
              style: GuinjiType.monoSm.copyWith(color: Colors.white),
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
  const _TopNav({required this.title, this.onBack});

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
          const SizedBox(width: 36),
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

/// [귀인지도 리스킨] 왼손/오른손 선택 토글 칩.
class _HandToggle extends StatelessWidget {
  final String label;
  final String sub;
  final bool selected;
  final VoidCallback onTap;

  const _HandToggle({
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
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? GuinjiColors.card : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? GuinjiColors.accent : GuinjiColors.line,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Text(
              selected ? '◉' : '○',
              style: TextStyle(
                fontSize: 16,
                color: selected ? GuinjiColors.accent : GuinjiColors.muted,
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: GuinjiType.cardTitle),
                Text(sub, style: GuinjiType.caption.copyWith(fontSize: 10)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
