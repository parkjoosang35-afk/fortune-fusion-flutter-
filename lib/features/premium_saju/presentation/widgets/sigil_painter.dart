import 'dart:math' as math;
import 'package:flutter/material.dart';

/// `design_files/saju/sigils.jsx`의 `Sigil` SVG를 CustomPainter로 포팅한
/// 회전하는 마법진 — 생성 진행(07), 복주머니 시트(06/06b/06d), 메인 배너(00)
/// 등에서 쓰는 장식 링.
///
/// 원본은 outer/middle 링, 36개 눈금, 12개 룬 문자, 육각별(hexagram)로
/// 구성된다. 여기서는 큰 틀(링 2겹 + 눈금 + 육각별)만 유지하고 룬 유니코드
/// 문자는 과도한 디테일이라 생략했다 — 40~90초 회전 애니메이션과 후광
/// 색 순환이 핵심 체감 요소이기 때문.
class SigilPainter extends CustomPainter {
  const SigilPainter({required this.color, this.opacity = 0.4});

  final Color color;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2;
    final strokeColor = color.withValues(alpha: opacity);

    void circle(double radiusFactor, double strokeWidth, double a) {
      canvas.drawCircle(
        center,
        r * radiusFactor,
        Paint()
          ..color = color.withValues(alpha: opacity * a)
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth,
      );
    }

    circle(0.90, 1.1, 1.0);
    circle(0.86, 0.8, 0.5);
    circle(0.60, 0.9, 0.6);

    // 36 눈금
    final tickPaint = Paint()
      ..color = strokeColor.withValues(alpha: opacity * 0.8)
      ..strokeWidth = 1.0;
    for (var i = 0; i < 36; i++) {
      final a = (i / 36) * 2 * math.pi;
      final p1 = Offset(
        center.dx + r * 0.86 * math.cos(a),
        center.dy + r * 0.86 * math.sin(a),
      );
      final p2 = Offset(
        center.dx + r * 0.90 * math.cos(a),
        center.dy + r * 0.90 * math.sin(a),
      );
      canvas.drawLine(p1, p2, tickPaint);
    }

    // 육각별(두 개의 정삼각형)
    Path hexTriangle(double rotationDeg) {
      final path = Path();
      for (var i = 0; i < 3; i++) {
        final a = (rotationDeg + i * 120) * math.pi / 180;
        final p = Offset(
          center.dx + r * 0.52 * math.cos(a),
          center.dy + r * 0.52 * math.sin(a),
        );
        if (i == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      path.close();
      return path;
    }

    final hexPaint = Paint()
      ..color = color.withValues(alpha: opacity * 0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    canvas.drawPath(hexTriangle(-90), hexPaint);
    canvas.drawPath(hexTriangle(-30), hexPaint);
  }

  @override
  bool shouldRepaint(covariant SigilPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.opacity != opacity;
  }
}

/// 후광 색이 7초 주기로 금 → 분홍 → 하늘색으로 순환하며, [spinDuration] 동안
/// 1바퀴 회전하는 마법진 위젯(README §4-5 "마법진 회전" 애니메이션).
class SpinningSigil extends StatefulWidget {
  const SpinningSigil({
    super.key,
    required this.size,
    this.spinDuration = const Duration(seconds: 60),
    this.opacity = 0.4,
    this.child,
  });

  final double size;
  final Duration spinDuration;
  final double opacity;
  final Widget? child;

  @override
  State<SpinningSigil> createState() => _SpinningSigilState();
}

class _SpinningSigilState extends State<SpinningSigil>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spinController;
  late final AnimationController _auraController;

  static const List<Color> _auraColors = [
    Color(0xFFFFD23F), // 금
    Color(0xFFFF7AA2), // 분홍
    Color(0xFF8CB4FF), // 하늘색
  ];

  @override
  void initState() {
    super.initState();
    _spinController = AnimationController(
      vsync: this,
      duration: widget.spinDuration,
    )..repeat();
    _auraController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 7),
    )..repeat();
  }

  @override
  void dispose() {
    _spinController.dispose();
    _auraController.dispose();
    super.dispose();
  }

  Color _auraColorAt(double t) {
    final n = _auraColors.length;
    final scaled = t * n;
    final i = scaled.floor() % n;
    final next = (i + 1) % n;
    final localT = scaled - scaled.floor();
    return Color.lerp(_auraColors[i], _auraColors[next], localT)!;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: Listenable.merge([_spinController, _auraController]),
            builder: (context, _) {
              final auraColor = _auraColorAt(_auraController.value);
              return Transform.rotate(
                angle: _spinController.value * 2 * math.pi,
                child: CustomPaint(
                  size: Size(widget.size, widget.size),
                  painter: SigilPainter(
                    color: auraColor,
                    opacity: widget.opacity,
                  ),
                ),
              );
            },
          ),
          if (widget.child != null) widget.child!,
        ],
      ),
    );
  }
}
