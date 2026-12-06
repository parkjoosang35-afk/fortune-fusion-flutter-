import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../theme/lucky_box_tokens.dart';

/// [복주머니 탭 V2] dev-spec.md §2 "NavyBackground — 그라디언트 + 별 + 회전
/// sigil(10%)" + LuckyPouchScreens.jsx `<NavyBg>` 1:1 이식. 화면 전체를
/// 덮는 정적 배경(그라디언트 + 희미한 별 점들)과 중앙 상단의 회전하는
/// 희미한 문양(sigil ring, 120초 1회전, opacity 10%)으로 구성된다.
class PouchNavyBackground extends StatefulWidget {
  const PouchNavyBackground({super.key});

  @override
  State<PouchNavyBackground> createState() => _PouchNavyBackgroundState();
}

class _PouchNavyBackgroundState extends State<PouchNavyBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 120),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(gradient: LuckyBoxTokens.background),
        ),
        CustomPaint(painter: _StarsPainter()),
        Align(
          alignment: const Alignment(0, -0.65),
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              return Transform.rotate(
                angle: _controller.value * 2 * math.pi,
                child: child,
              );
            },
            child: SizedBox(
              width: 280,
              height: 280,
              child: CustomPaint(painter: _SigilPainter()),
            ),
          ),
        ),
      ],
    );
  }
}

class _StarsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const positions = [
      [0.12, 0.22],
      [0.78, 0.14],
      [0.62, 0.58],
      [0.34, 0.78],
      [0.90, 0.40],
      [0.06, 0.52],
    ];
    final paint = Paint()..color = const Color(0x66FFF0C8);
    for (final pos in positions) {
      canvas.drawCircle(
        Offset(size.width * pos[0], size.height * pos[1]),
        1.2,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StarsPainter oldDelegate) => false;
}

class _SigilPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..color = LuckyBoxTokens.gold.withValues(alpha: 0.1);

    paint.strokeWidth = 0.6;
    canvas.drawCircle(center, size.width * 0.46, paint);
    paint.strokeWidth = 0.4;
    canvas.drawCircle(center, size.width * 0.43, paint);
    paint.strokeWidth = 0.5;
    canvas.drawCircle(center, size.width * 0.29, paint);

    final hexPath = Path();
    for (var i = 0; i < 6; i++) {
      final angle = (i * 60 - 90) * math.pi / 180;
      final r = size.width * 0.26;
      final pt = center + Offset(math.cos(angle), math.sin(angle)) * r;
      if (i == 0) {
        hexPath.moveTo(pt.dx, pt.dy);
      } else {
        hexPath.lineTo(pt.dx, pt.dy);
      }
    }
    hexPath.close();
    canvas.drawPath(hexPath, paint..strokeWidth = 0.4);

    const glyphs = ['✧', '☾', '✦', '◈', '✵', '❈', '✶', '◇'];
    for (var i = 0; i < glyphs.length; i++) {
      final a = (i / glyphs.length) * 2 * math.pi - math.pi / 2;
      final r = size.width * 0.37;
      final pt = center + Offset(math.cos(a), math.sin(a)) * r;
      final tp = TextPainter(
        text: TextSpan(
          text: glyphs[i],
          style: TextStyle(
            color: LuckyBoxTokens.gold.withValues(alpha: 0.1),
            fontSize: 10,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, pt - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _SigilPainter oldDelegate) => false;
}
