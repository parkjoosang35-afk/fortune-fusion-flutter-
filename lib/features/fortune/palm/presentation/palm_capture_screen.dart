import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../../core/web_ads/web_ad_config.dart';
import '../../../../core/web_ads/widgets/web_ad_vignette.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../result_access/domain/result_access_model.dart';
import '../../../result_access/presentation/result_access_gate_sheet.dart';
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
/// 기존 로직(image_picker 기반 2단계 플로우: 사진 선택 → 미리보기 →
/// "분석 시작" 버튼 → PalmProvider.analyze() → analyzing 라우트 이동)은
/// 전혀 변경하지 않는다. 위젯 트리와 색상/타이포/모티프만 디자인 핸드오프의
/// P09/P10 "비추기" 목업(남색 배경 + 사각 라운드 가이드 프레임 + 정적
/// 체크칩 "손바닥 펼침·밝기·{손}" + 하단 셔터형 버튼)으로 교체한다.
///
/// [⚠️ 보류 — 사용자 확인 필요] 목업 P09/P10은 왼손→오른손 "순차 2회 촬영"
/// (한 플로우 안에서 좌/우를 자동으로 이어 찍는 구조, 하단에 완료된 손의
/// 작은 썸네일 표시)을 전제로 한다. 이를 그대로 구현하려면 PalmProvider.
/// analyze()를 2회 호출하거나 새 pair API가 필요해 "로직/API 변경 금지"
/// 원칙과 충돌한다(매핑표 §P09-10 "결정필요" 태그). 1차 범위에서는 기존
/// 단일 analyze() 흐름을 유지하고, 왼손/오른손은 기존처럼 이 화면 안에서
/// 토글로 선택하는 방식을 유지한다(색상/타이포/가이드 프레임만 신규
/// 디자인화). 순차 2회 촬영 플로우는 사용자 결정(분석 API 2회 과금 여부
/// 등) 후 별도로 작업한다.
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
  // [§7 예외] 손바닥 사진(개인정보)은 쿠팡 이동 복원 대상에 포함하지
  // 않는다(face와 동일 원칙) — 프로세스가 kill되면 사용자가 다시
  // 촬영해야 한다.
  Future<void> _startAnalysis(BuildContext context) async {
    final beginResult = await showResultAccessGateSheet(
      context,
      contentType: 'palm',
      categoryKey: 'palm',
      contentTitle: '손금',
      returnRoute: '/ai-fortune/palm/capture',
    );
    if (!context.mounted || beginResult == null) return;

    context.read<PalmProvider>().analyze(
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
                  const SizedBox(height: 10),
                  Text(
                    hasImage ? '좋아요, 그대로 계세요' : '손바닥을 펼쳐주세요',
                    style: GuinjiType.displayLg,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    hasImage ? '이 손금으로 분석을 시작할게요' : '빛이 한 바퀴 돌면 담겨요',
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

                  // [귀인지도 리스킨] 손 선택 토글 — 분석 전에만 변경 가능
                  if (!hasImage) ...[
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
