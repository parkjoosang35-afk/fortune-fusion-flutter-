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
import '../application/face_provider.dart';
import '../../../../core/sound/sound_route_trigger.dart';

/// [관상·손금 귀인지도 "야명 등불" 리스킨 v2 — 2026-12] AI 관상 촬영 화면(F08).
///
/// 기존 로직(image_picker 기반 2단계 플로우: 사진 선택 → 미리보기 →
/// "분석 시작" 버튼 → FaceProvider.analyze() → analyzing 라우트 이동)은
/// 전혀 변경하지 않는다. 위젯 트리와 색상/타이포/모티프만 디자인 핸드오프의
/// F08 "얼굴 비추기" 목업(남색 배경 + 타원 가이드 프레임 + 정적 체크칩
/// "정면·밝기·거리" + 하단 셔터형 버튼)으로 교체한다.
///
/// [2차 범위 — 보류] 목업의 실시간 자동 인식/자동 촬영(AUTO, 체크칩
/// 실시간 토글)은 camera 패키지 + MLKit 연동이 필요한 2차 개발 항목이다
/// (매핑표 §F08 "🔧추가개발"). 1차에서는 체크칩을 정적 장식 요소로만
/// 표시하고, 촬영은 기존 image_picker(카메라/갤러리) 버튼을 그대로 쓴다.
///
/// "촬영한 사진은 분석 즉시 파기되며 저장되지 않습니다" 개인정보 안내
/// 문구는 신뢰에 중요하므로 그대로 하단 캡션으로 유지한다.
class FaceCaptureScreen extends StatefulWidget {
  const FaceCaptureScreen({super.key});

  @override
  State<FaceCaptureScreen> createState() => _FaceCaptureScreenState();
}

class _FaceCaptureScreenState extends State<FaceCaptureScreen> {
  final ImagePicker _picker = ImagePicker();
  bool _isPicking = false;

  @override
  void initState() {
    super.initState();
    // [6-7-4-B-4 전면개정] 얼굴관상 기능 진입 시 1회성 민감정보(얼굴 사진)
    // 처리 동의를 확인한다. 거부하면 해당 기능만 제한(이 화면을 벗어남).
    WidgetsBinding.instance.addPostFrameCallback((_) => _ensureConsent());
    // [쿠팡 복귀 임시 사진 캐시 — kill 복구] 이 화면에 진입할 때마다
    // 복구할 캐시가 있는지 1회 확인한다. 평소(정상 플로우로 들어온 경우)는
    // 캐시가 없으므로 아무 일도 일어나지 않는다. 쿠팡 이동 중 프로세스가
    // kill되어 앱이 재시작된 뒤 스플래시가 이 화면으로 돌아왔을 때만
    // 실제로 사진이 복원된다.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _tryRestorePendingPhoto(),
    );
  }

  Future<void> _tryRestorePendingPhoto() async {
    final restored = await FacePalmPendingPhotoCache.consume('face');
    if (restored == null || !mounted) return;
    context.read<FaceProvider>().setSelectedImage(restored.$1);
    if (!mounted) return;
    AppToast.show(context, '쿠팡에서 돌아왔어요. 찍어둔 사진을 그대로 이어서 쓸게요');
  }

  Future<void> _ensureConsent() async {
    if (!mounted) return;
    final agreed = await SensitivePhotoConsentDialog.ensureConsent(
      context,
      feature: 'face',
      featureLabel: '관상',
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
      // 일부 모바일 브라우저(안드로이드 WebView 계열)는 파일 선택 취소(cancel)
      // 이벤트가 제대로 발생하지 않아 Future가 영원히 대기 상태로 멈추는
      // 경우가 있다. 30초 타임아웃으로 버튼이 무한 로딩되는 현상을 방지한다.
      final XFile? picked = await _picker
          .pickImage(source: source, imageQuality: 90, maxWidth: 1600)
          .timeout(const Duration(seconds: 30));
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      context.read<FaceProvider>().setSelectedImage(bytes);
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
  // [§7 예외 — 쿠팡 복귀 임시 캐시로 완화] 얼굴 사진(개인정보)은 여전히
  // 기존 §7 상태 복원(userInputForRestore)의 대상에 포함하지 않는다 —
  // 이 게이트 시트 자체는 사진을 모른 채로 열린다. 다만 "쿠팡 이동 중
  // 프로세스가 kill되면 재촬영해야 한다"는 불편을 줄이기 위해, 게이트를
  // 열기 직전 사진을 암호화해 잠깐 캐시해 둔다
  // (FacePalmPendingPhotoCache, 아래 주석 참고) — 정상적으로 돌아오면
  // 즉시 캐시를 지우고, kill됐다가 재시작된 경우에만 이 화면 재진입 시
  // 복원된다(_tryRestorePendingPhoto).
  Future<void> _startAnalysis(BuildContext context) async {
    final provider = context.read<FaceProvider>();
    final imageBytes = provider.selectedImageBytes;
    if (imageBytes != null) {
      await FacePalmPendingPhotoCache.save('face', imageBytes);
    }
    if (!context.mounted) return;

    final beginResult = await showResultAccessGateSheet(
      context,
      contentType: 'face',
      categoryKey: 'face',
      contentTitle: '관상',
      returnRoute: '/ai-fortune/face/capture',
    );
    // 이 지점에 도달했다는 것 자체가 프로세스가 살아서 돌아왔다는 뜻이므로
    // (kill 시나리오라면 이 줄 자체가 실행되지 않는다) 더 이상 필요 없는
    // 임시 캐시를 즉시 정리한다.
    await FacePalmPendingPhotoCache.clear('face');
    if (!context.mounted || beginResult == null) return;

    provider.analyze(
      paymentMethod: beginResult.paymentMethod.code,
      transactionId: beginResult.transactionId,
    );
    Navigator.of(context).pushNamed('/ai-fortune/face/analyzing');
  }

  @override
  Widget build(BuildContext context) {
    final selectedImageBytes = context.watch<FaceProvider>().selectedImageBytes;
    final hasImage = selectedImageBytes != null;

    // [귀인지도 사운드 배치 개발 기획서 §5.1] face 라우트 BGM(06_face_E)
    // 트리거(앰비언스 없음).
    return SoundRouteTrigger(
      routeKey: 'face',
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
                    // [웹 일반 AdSense 전체 확장 — 관상] 이 화면이 관상 기능의
                    // 진입점이므로 Vignette(페이지 전환형) 1회 트리거. 레이아웃
                    // 공간을 차지하지 않아 촬영/분석 버튼과 전혀 겹치지 않는다.
                    const WebAdVignette(surface: WebAdSurface.face),
                    _TopNav(
                      title: 'FACE',
                      onBack: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      hasImage ? '좋아요, 그대로 계세요' : '얼굴을 보여주세요',
                      style: GuinjiType.displayLg,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      hasImage ? '이 모습으로 분석을 시작할게요' : '빛이 한 바퀴 돌면 담겨요',
                      style: GuinjiType.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 14),

                    // 가이드 영역 — 사진 없을 땐 타원 가이드 프레임, 있을 땐 실제 미리보기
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
                                            .read<FaceProvider>()
                                            .clearSelectedImage(),
                                      ),
                                    ),
                                  ],
                                )
                              : const _FaceOvalGuide(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    if (!hasImage)
                      Column(
                        children: const [
                          _StepRow(num: '1', text: '밝은 곳에서 정면을 바라봐요'),
                          SizedBox(height: 8),
                          _StepRow(num: '2', text: '앞머리와 안경은 잠시 벗어주세요'),
                          SizedBox(height: 8),
                          _StepRow(num: '3', text: '표정은 자연스럽게 두어요'),
                        ],
                      ),

                    const SizedBox(height: 10),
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

/// F08 목업의 타원 촬영 가이드 — 금빛 타원 프레임 + 정적 체크칩("정면·밝기·
/// 거리") + AUTO 셔터 원. 1차 범위에서는 전부 정적 장식(실시간 인식 없음).
class _FaceOvalGuide extends StatelessWidget {
  const _FaceOvalGuide();

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Center(
          child: FractionallySizedBox(
            widthFactor: 0.62,
            heightFactor: 0.78,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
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
            children: const [
              _CheckChip(label: '정면'),
              _CheckChip(label: '밝기'),
              _CheckChip(label: '거리'),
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

class _StepRow extends StatelessWidget {
  final String num;
  final String text;
  const _StepRow({required this.num, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: GuinjiColors.card,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: GuinjiColors.line),
      ),
      child: Row(
        children: [
          Container(
            width: 22,
            height: 22,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: GuinjiColors.accent,
            ),
            alignment: Alignment.center,
            child: Text(
              num,
              style: TextStyle(
                fontFamily: GuinjiType.display,
                fontWeight: FontWeight.w900,
                fontSize: 12,
                color: const Color(0xFFFFF9E8),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: GuinjiType.bodySmall.copyWith(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}
