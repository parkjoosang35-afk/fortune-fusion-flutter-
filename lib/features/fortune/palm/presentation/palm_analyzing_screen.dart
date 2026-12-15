import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../guinji/theme/guinji_colors.dart';
import '../../guinji/theme/guinji_typography.dart';
import '../../guinji/widgets/guinji_screen_bg.dart';
import '../application/palm_provider.dart';
import '../domain/palm_model.dart';

/// [관상·손금 귀인지도 "야명 등불" 리스킨 v2 — 2026-12] AI 손금 분석중(P11) 화면.
///
/// [핵심 원칙 - 실제 분석 중 표시] FaceAnalyzingScreen과 동일하게, 스캔
/// 애니메이션은 실제 [PalmProvider.analyze] API 호출이 진행되는 동안
/// 표시되어야 하며, "가짜 애니메이션을 먼저 재생한 뒤 결과를 붙이는" 방식은
/// 금지된다. 이 화면은 [_navigateOnResult]가 `provider.state.isSuccess ||
/// provider.state.isError`가 될 때까지 손금선별 하이라이트 사이클
/// (_lineCycleDuration마다 순환)을 계속 반복하고, API가 실제로 끝난 시점에만
/// 결과 화면으로 이동한다 — 이 로직/상수값은 리스킨 전과 전혀 변경하지
/// 않았다.
///
/// [기존 시스템 유지 원칙] PalmProvider/analyze()/결과화면 라우팅
/// (`/ai-fortune/palm/reading`)은 전혀 변경하지 않는다. 위젯 트리와
/// 색상/타이포/모티프만 디자인 핸드오프의 P11 "분석 로딩" 목업(남색 배경 +
/// 중앙 손 사진 + 회전 궤도 링 + 4개 손금선 태그 + 진행률 숫자)으로
/// 교체한다. 방통선녀 마스코트/方通 한자 배지는 제거한다(매핑표 §F09와
/// 동일 취지).
class PalmAnalyzingScreen extends StatefulWidget {
  const PalmAnalyzingScreen({super.key});

  @override
  State<PalmAnalyzingScreen> createState() => _PalmAnalyzingScreenState();
}

/// 4개 손금선 태그(생명·두뇌·감정·운명) — content_inventory.csv 인장 매핑과
/// 동일한 4개 키 집합(ReadingArtifactBuilder._palmChip)으로 맞춘다.
class _PalmLine {
  const _PalmLine(this.label);
  final String label;
}

class _PalmAnalyzingScreenState extends State<PalmAnalyzingScreen>
    with TickerProviderStateMixin {
  late final AnimationController _scanController;
  late final AnimationController _pulseController;
  late final AnimationController _percentController;

  bool _navigated = false;
  bool _reachedFull = false;

  static const _lines = [
    _PalmLine('생명'),
    _PalmLine('두뇌'),
    _PalmLine('감정'),
    _PalmLine('운명'),
  ];

  // [기존 시스템 유지 원칙] 이 상수값은 리스킨 전과 동일하게 유지한다.
  static const _lineCycleDuration = Duration(milliseconds: 4200);

  @override
  void initState() {
    super.initState();
    _scanController = AnimationController(
      vsync: this,
      duration: _lineCycleDuration,
    )..repeat();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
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

  void _navigateOnResult(PalmProvider provider) {
    if (_navigated) return;
    if (provider.state.isError) {
      _navigated = true;
      if (!_reachedFull) setState(() => _reachedFull = true);
      Future.delayed(const Duration(milliseconds: 450), () {
        if (!mounted) return;
        Navigator.of(context).pushReplacementNamed(
          '/ai-fortune/palm/result',
          arguments: provider.state.data?.id,
        );
      });
      return;
    }
    if (provider.state.isSuccess) {
      _navigated = true;
      if (!_reachedFull) setState(() => _reachedFull = true);
      // [손금 왼손→오른손 순차 촬영 — 옵션 2, 2026-12] 왼손이 막 끝났든
      // (isSecondHandPending) 오른손이 막 끝났든(hasPairResult) 둘 다
      // 일단 "방금 분석한 손 1개"만의 개별 타이핑 리딩 화면으로 간다 —
      // 두 경우를 가르는 분기는 PalmReadingTimelineScreen이 provider
      // 상태(isSecondHandPending/hasPairResult)로 직접 처리한다(원본
      // 디자인 핸드오프 PalmFlowV6의 "손별 풀이" 단계 재현). 비순차
      // (단일 손) 경로는 기존과 동일하게 동일 라우트로 간다.
      Future.delayed(const Duration(milliseconds: 450), () {
        if (!mounted) return;
        Navigator.of(context).pushReplacementNamed('/ai-fortune/palm/reading');
      });
    }
  }

  /// 현재 스캔 진행률(0.0~1.0)에 대응하는 현재 손금선 인덱스.
  int _currentLineIndex(double t) {
    final index = (t * _lines.length).floor();
    return index.clamp(0, _lines.length - 1);
  }

  /// 장식적 진행률(%) — face_analyzing_screen.dart와 동일한 시간 기반
  /// 점근 곡선(20→90%, 응답 도착 즉시 100%).
  int get _displayPercent {
    if (_reachedFull) return 100;
    final t = _percentController.value;
    final pct = 20 + 70 * (1 - math.exp(-4 * t));
    return pct.round().clamp(20, 90);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PalmProvider>();
    _navigateOnResult(provider);
    final imageBytes = provider.selectedImageBytes;
    final handLabel = provider.handSide == PalmHandSide.right ? '오른손' : '왼손';

    // [로딩 중 뒤로가기 — 2026-12] face_analyzing_screen.dart와 동일한
    // 이유(이미 결제 확정됨 + analyze()가 백그라운드에서 계속 진행되므로
    // 화면을 벗어나면 결과를 못 받음)로, 확인 시트 대신 분석이 끝날 때까지
    // 뒤로가기 자체를 막고 짧은 안내 토스트만 보여준다.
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
              child: LayoutBuilder(
                builder: (context, constraints) {
                  // [반응형 Phase1b 2차] 320x420/키보드 올라온 상태처럼 세로
                  // 공간이 극히 좁을 때 고정 Column(mainAxisAlignment.center)이
                  // RenderFlex overflow를 일으켰다(N4 스크롤 우선 원칙). 기준선
                  // 390x844 등 공간이 충분한 케이스에서는 ConstrainedBox의
                  // minHeight가 그대로 중앙 정렬을 재현하므로 디자인/배치는
                  // 변하지 않는다(N1 기준선 픽셀 보존).
                  return SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'PALM',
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
                              final lineIndex = _currentLineIndex(t);
                              return _PalmCompassDial(
                                imageBytes: imageBytes,
                                rotation: t * 2 * math.pi,
                                lines: _lines,
                                activeLineIndex: lineIndex,
                                pulseValue: _pulseController.value,
                                handLabel: handLabel,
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
                            '두 손의 결을 읽고 있어요',
                            style: GuinjiType.displayLg.copyWith(fontSize: 20),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 6),
                          AnimatedBuilder(
                            animation: _scanController,
                            builder: (context, _) {
                              final lineIndex = _currentLineIndex(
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
                                  '${_lines[lineIndex].label}선을 따라 오르는 중',
                                  key: ValueKey(lineIndex),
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
                            '"손금은 쥐는 대로 자란다"',
                            style: GuinjiType.caption.copyWith(
                              fontStyle: FontStyle.italic,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// P11 목업의 원형 콤파스 다이어그램 — 중앙 손바닥 사진(또는 안전망 아이콘) +
/// 장식 손금선 점 + 회전 궤도 링 + 둘레에 배치된 4개 손금선 태그. 실제
/// 좌표/신뢰도는 엔진이 제공하지 않으므로(Option B) 모든 점/태그 위치는
/// 고정 장식이며, 사진 자체만 실제 업로드본이다.
class _PalmCompassDial extends StatelessWidget {
  const _PalmCompassDial({
    required this.imageBytes,
    required this.rotation,
    required this.lines,
    required this.activeLineIndex,
    required this.pulseValue,
    required this.handLabel,
  });

  final dynamic imageBytes;
  final double rotation;
  final List<_PalmLine> lines;
  final int activeLineIndex;
  final double pulseValue;
  final String handLabel;

  static const double _dialSize = 260;
  static const double _photoSize = 148;

  // 손바닥 위에 얹는 장식용 손금선 점(실측 좌표 아님).
  static const _landmarkDots = [
    Offset(0.30, 0.38),
    Offset(0.70, 0.38),
    Offset(0.50, 0.50),
    Offset(0.35, 0.65),
    Offset(0.65, 0.65),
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
          Container(
            width: _dialSize,
            height: _dialSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: GuinjiColors.lineDashed, width: 1),
            ),
          ),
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
                        Icons.back_hand_rounded,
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
                  // 중앙 하단에 현재 촬영 중인 손 라벨(P11 목업과 동일 위치).
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 6,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: GuinjiColors.scrim,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          handLabel,
                          style: GuinjiType.monoSm.copyWith(
                            color: GuinjiColors.fg,
                            fontSize: 9,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          for (var i = 0; i < lines.length; i++)
            _buildLineTag(i, i == activeLineIndex),
        ],
      ),
    );
  }

  Widget _buildLineTag(int index, bool active) {
    final angle = (-90 + (360 / lines.length) * index) * math.pi / 180;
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
          lines[index].label,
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
