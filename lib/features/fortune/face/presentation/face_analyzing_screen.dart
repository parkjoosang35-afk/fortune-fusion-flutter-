import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../guinji/theme/guinji_colors.dart';
import '../../guinji/theme/guinji_typography.dart';
import '../../guinji/widgets/guinji_screen_bg.dart';
import '../application/face_provider.dart';

/// [관상·손금 귀인지도 "야명 등불" 리스킨 v2 — 2026-12] AI 관상 분석중(F09) 화면.
///
/// [핵심 원칙 - 실제 분석 중 표시] 스캔 애니메이션은 실제 [FaceProvider.analyze]
/// API 호출이 진행되는 동안 표시되어야 하며, "가짜 애니메이션을 먼저 재생한 뒤
/// 결과를 붙이는" 방식은 금지된다. 이 화면은 [_navigateOnResult]가
/// `provider.state.isSuccess || provider.state.isError`가 될 때까지 부위별
/// 하이라이트 사이클(_regionCycleDuration마다 순환)을 계속 반복하고, API가
/// 실제로 끝난 시점에만 결과 화면으로 이동한다 — 이 로직/상수값은 리스킨
/// 전과 전혀 변경하지 않았다.
///
/// [기존 시스템 유지 원칙] FaceProvider/analyze()/결과화면 라우팅
/// (`/ai-fortune/face/reading`)은 전혀 변경하지 않는다. 위젯 트리와
/// 색상/타이포/모티프만 디자인 핸드오프의 F09 "분석 로딩" 목업(남색 배경 +
/// 중앙 사진 + 회전 궤도 링 + 7개 부위 태그 + 진행률 숫자)으로 교체한다.
/// 방통선녀 마스코트/方通 한자 배지는 디자인 지시에 따라 제거한다
/// (매핑표 §F09 "방통 코치카드는 촬영안내 시연이 대체→제거 권장"과 동일
/// 취지를 로딩 화면에도 적용).
///
/// [매핑표 §F09 🔧추가개발 반영] "% 진행: 단계형(업로드20→랜드마크45→응답
/// 대기90까지 완만히→응답시100)" — 실제 네트워크 진행률을 알 수 없으므로
/// (API가 업로드/랜드마크 단계 진행률을 반환하지 않음) [_displayPercent]는
/// 경과 시간 기반의 **장식적** 점근 곡선(20→90%, 절대 100%에 먼저 도달하지
/// 않음)이며, 실제 응답이 도착한 순간에만 100%로 올린다 — "응답 오기 전에
/// 100%를 보여주지 않는다"는 원칙은 그대로 지킨다.
class FaceAnalyzingScreen extends StatefulWidget {
  const FaceAnalyzingScreen({super.key});

  @override
  State<FaceAnalyzingScreen> createState() => _FaceAnalyzingScreenState();
}

/// 7개 부위 태그(윤곽·이마·눈썹·눈·코·입·턱) — content_inventory.csv 인장
/// 매핑과 동일한 7개 키 집합(ReadingArtifactBuilder._faceChip)으로 맞춘다.
class _FaceRegion {
  const _FaceRegion(this.label);
  final String label;
}

class _FaceAnalyzingScreenState extends State<FaceAnalyzingScreen>
    with TickerProviderStateMixin {
  late final AnimationController _scanController;
  late final AnimationController _pulseController;
  late final AnimationController _percentController;

  bool _navigated = false;
  bool _reachedFull = false;

  static const _regions = [
    _FaceRegion('윤곽'),
    _FaceRegion('이마'),
    _FaceRegion('눈썹'),
    _FaceRegion('눈'),
    _FaceRegion('코'),
    _FaceRegion('입'),
    _FaceRegion('턱'),
  ];

  // [기존 시스템 유지 원칙] 이 상수값은 리스킨 전과 동일하게 유지한다 —
  // 궤도 링 회전 + 부위 하이라이트가 한 사이클(4200ms)마다 순환하며,
  // API가 아직 끝나지 않았으면 repeat()로 자연스럽게 계속 순환한다.
  static const _regionCycleDuration = Duration(milliseconds: 4200);

  @override
  void initState() {
    super.initState();
    _scanController = AnimationController(
      vsync: this,
      duration: _regionCycleDuration,
    )..repeat();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    // 장식적 진행률 곡선용 — 15초에 걸쳐 0→1로 1회만 진행(반복 없음).
    // 응답이 더 늦어져도 1에서 멈춰 있을 뿐 100%로 보이지 않는다
    // (_displayPercent가 0.9 상한을 적용하므로).
    _percentController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 15),
    )..forward();
  }

  @override
  void dispose() {
    _scanController.dispose();
    _pulseController.dispose();
    _percentController.dispose();
    super.dispose();
  }

  void _navigateOnResult(FaceProvider provider) {
    if (_navigated) return;
    if (provider.state.isError) {
      _navigated = true;
      if (!_reachedFull) setState(() => _reachedFull = true);
      Future.delayed(const Duration(milliseconds: 450), () {
        if (!mounted) return;
        Navigator.of(context).pushReplacementNamed(
          '/ai-fortune/face/result',
          arguments: provider.state.data?.id,
        );
      });
      return;
    }
    if (provider.state.isSuccess) {
      _navigated = true;
      if (!_reachedFull) setState(() => _reachedFull = true);
      // [v7 통합 — Option B] 분석 성공 직후에는 기존처럼 결과 화면으로
      // 바로 보내지 않고, 부위별 타이핑 리딩 화면(ReadingTimelineScreen)을
      // 먼저 거친다. 히스토리에서 재열람하는 경로(FaceHistoryScreen →
      // selectFromHistory)는 이 analyzing 화면을 거치지 않으므로 영향 없다.
      Future.delayed(const Duration(milliseconds: 450), () {
        if (!mounted) return;
        Navigator.of(context).pushReplacementNamed('/ai-fortune/face/reading');
      });
    }
  }

  /// 현재 스캔 진행률(0.0~1.0)에 대응하는 현재 부위 인덱스.
  int _currentRegionIndex(double t) {
    final index = (t * _regions.length).floor();
    return index.clamp(0, _regions.length - 1);
  }

  /// 장식적 진행률(%) — 실제 응답 전까지는 20→90 사이에서 점근, 응답 도착
  /// 즉시 100으로 올린다. 업로드/네트워크 진행 바이트 수 등 엔진이 주지
  /// 않는 값을 새로 만들어내지 않는다(시간 기반 연출일 뿐).
  int get _displayPercent {
    if (_reachedFull) return 100;
    final t = _percentController.value;
    final pct = 20 + 70 * (1 - math.exp(-4 * t));
    return pct.round().clamp(20, 90);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FaceProvider>();
    _navigateOnResult(provider);
    final imageBytes = provider.selectedImageBytes;

    // [로딩 중 뒤로가기 — 2026-12] 이 화면에 들어왔다는 것 자체가 이미
    // 결제(프리패스/복주머니/광고)가 확정된 뒤라서(촬영 화면의
    // showResultAccessGateSheet 성공 이후에만 pushNamed됨), 뒤로가기를
    // 허용해 분석을 중단시켜도 이미 쓴 결제를 되돌릴 방법이 없다. 게다가
    // analyze()는 Provider에서 계속 진행되므로, 화면만 나가면 응답이
    // 도착해도 받아줄 화면이 없어 "결제는 끝났는데 결과를 못 보는" 더 나쁜
    // 상황이 된다. 그래서 "멈출지 물어보는 확인 시트" 대신, 분석이 끝날
    // 때까지 뒤로가기 자체를 막고 짧은 안내 토스트만 보여준다(§10 "로딩
    // 중 뒤로가기"의 취지—"analyze가 끝나기 전에는 이 화면을 벗어나면 안
    // 된다"—를 확인 UI 없이 더 안전하게 만족시킨다). 분석이 끝나면
    // _navigateOnResult가 pushReplacementNamed로 이 화면 자체를 스택에서
    // 제거하므로, 그 이후(결과 화면)에서 뒤로가기를 눌러도 이 화면으로
    // 돌아올 일이 없다.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        AppToast.show(context, '결과를 보는 중이에요. 잠시만 기다려주세요');
      },
      child: Scaffold(
        body: Stack(
          children: [
            const Positioned.fill(child: GuinjiScreenBg()),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'FACE',
                      style: GuinjiType.monoSm.copyWith(
                        color: GuinjiColors.muted,
                      ),
                    ),
                    const SizedBox(height: 18),

                    AnimatedBuilder(
                      animation: Listenable.merge([
                        _scanController,
                        _pulseController,
                      ]),
                      builder: (context, _) {
                        final t = _scanController.value;
                        final regionIndex = _currentRegionIndex(t);
                        return _FaceCompassDial(
                          imageBytes: imageBytes,
                          rotation: t * 2 * math.pi,
                          regions: _regions,
                          activeRegionIndex: regionIndex,
                          pulseValue: _pulseController.value,
                        );
                      },
                    ),
                    const SizedBox(height: 22),

                    AnimatedBuilder(
                      animation: _percentController,
                      builder: (context, _) => Text(
                        '$_displayPercent%',
                        style: GuinjiType.displayXl.copyWith(
                          fontSize: 34,
                          color: GuinjiColors.glow,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '얼굴의 결을 읽고 있어요',
                      style: GuinjiType.displayLg.copyWith(fontSize: 20),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    AnimatedBuilder(
                      animation: _scanController,
                      builder: (context, _) {
                        final regionIndex = _currentRegionIndex(
                          _scanController.value,
                        );
                        return AnimatedSwitcher(
                          duration: const Duration(milliseconds: 300),
                          switchInCurve: Curves.easeInOutCubic,
                          switchOutCurve: Curves.easeInOutCubic,
                          transitionBuilder: (child, animation) =>
                              FadeTransition(
                                opacity: animation,
                                child: SlideTransition(
                                  position: Tween<Offset>(
                                    begin: const Offset(0, 0.15),
                                    end: Offset.zero,
                                  ).animate(animation),
                                  child: child,
                                ),
                              ),
                          child: Text(
                            '고전 상법과 대조하는 중',
                            key: ValueKey(regionIndex),
                            style: GuinjiType.bodySmall.copyWith(
                              color: GuinjiColors.muted,
                              fontSize: 13,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 20),

                    Text(
                      '"얼굴은 마음이 머무는 집이다"',
                      style: GuinjiType.caption.copyWith(
                        fontStyle: FontStyle.italic,
                      ),
                      textAlign: TextAlign.center,
                    ),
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

/// F09 목업의 원형 콤파스 다이어그램 — 중앙 사진(또는 안전망 아이콘) +
/// 장식 랜드마크 점 + 회전 궤도 링 + 둘레에 배치된 7개 부위 태그.
/// 실제 좌표/신뢰도는 엔진이 제공하지 않으므로(Option B, 파일 상단 주석
/// 참고) 모든 점/태그 위치는 고정 장식이며, 사진 자체만 실제 업로드본이다.
class _FaceCompassDial extends StatelessWidget {
  const _FaceCompassDial({
    required this.imageBytes,
    required this.rotation,
    required this.regions,
    required this.activeRegionIndex,
    required this.pulseValue,
  });

  final dynamic imageBytes;
  final double rotation;
  final List<_FaceRegion> regions;
  final int activeRegionIndex;
  final double pulseValue;

  static const double _dialSize = 260;
  static const double _photoSize = 148;

  // 사진 위에 얹는 장식용 랜드마크 점(오관 위치 근사치 — 실측 좌표 아님).
  static const _landmarkDots = [
    Offset(0.50, 0.20), // 이마 중앙
    Offset(0.35, 0.42), Offset(0.65, 0.42), // 눈
    Offset(0.50, 0.58), // 코끝
    Offset(0.40, 0.74), Offset(0.60, 0.74), // 입꼬리
  ];

  @override
  Widget build(BuildContext context) {
    final glowOpacity = 0.4 + (0.3 * pulseValue);
    return SizedBox(
      width: _dialSize,
      height: _dialSize,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // 바깥 궤도 장식 링(정적, 옅은 점선 느낌).
          Container(
            width: _dialSize,
            height: _dialSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: GuinjiColors.lineDashed, width: 1),
            ),
          ),
          // 회전하는 금빛 호(弧) — "작업 진행 중"을 시각화.
          Transform.rotate(
            angle: rotation,
            child: SizedBox(
              width: _dialSize - 8,
              height: _dialSize - 8,
              child: CustomPaint(
                painter: _ArcPainter(
                  color: GuinjiColors.glow,
                  opacity: glowOpacity + 0.3,
                ),
              ),
            ),
          ),

          // 중앙 사진(원형 클립) + 랜드마크 점.
          ClipOval(
            child: SizedBox(
              width: _photoSize,
              height: _photoSize,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (imageBytes != null)
                    Image.memory(imageBytes, fit: BoxFit.cover)
                  else
                    Container(
                      color: GuinjiColors.card,
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.face_retouching_natural_rounded,
                        size: 56,
                        color: GuinjiColors.muted,
                      ),
                    ),
                  for (final dot in _landmarkDots)
                    Positioned(
                      left: _photoSize * dot.dx - 2.5,
                      top: _photoSize * dot.dy - 2.5,
                      child: Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: GuinjiColors.glow.withValues(alpha: 0.9),
                          boxShadow: [
                            BoxShadow(
                              color: GuinjiColors.glow.withValues(alpha: 0.6),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // 둘레 7개 부위 태그.
          for (var i = 0; i < regions.length; i++)
            _buildRegionTag(i, i == activeRegionIndex),
        ],
      ),
    );
  }

  Widget _buildRegionTag(int index, bool active) {
    final angle = (-90 + (360 / regions.length) * index) * math.pi / 180;
    const radius = _dialSize / 2 + 6;
    final dx = radius * math.cos(angle);
    final dy = radius * math.sin(angle);
    return Transform.translate(
      offset: Offset(dx, dy),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? GuinjiColors.accent : GuinjiColors.scrim,
          borderRadius: BorderRadius.circular(999),
          border: active
              ? null
              : Border.all(color: GuinjiColors.line, width: 1),
        ),
        child: Text(
          regions[index].label,
          style: GuinjiType.monoSm.copyWith(
            color: active ? const Color(0xFFFAF3E0) : GuinjiColors.muted,
            fontSize: 10,
          ),
        ),
      ),
    );
  }
}

/// 짧은 호(弧) 1개를 그리는 페인터 — 회전 궤도 링의 "진행 중" 느낌을 낸다.
class _ArcPainter extends CustomPainter {
  const _ArcPainter({required this.color, required this.opacity});
  final Color color;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..color = color.withValues(alpha: opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect.deflate(1), -math.pi / 2, math.pi * 0.55, false, paint);
  }

  @override
  bool shouldRepaint(covariant _ArcPainter oldDelegate) =>
      oldDelegate.opacity != opacity || oldDelegate.color != color;
}
