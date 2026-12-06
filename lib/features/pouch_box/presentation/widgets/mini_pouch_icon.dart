import 'package:flutter/material.dart';
import '../../../../theme/lucky_box_tokens.dart';

/// [복주머니 탭 V2] dev-spec.md §0 항목13 "복주머니 아이콘: 🎁 이모지 →
/// 붉은 비단 + 금 매듭 + 福(SVG asset, P1)" 매핑. 전용 SVG 벡터 에셋 없이
/// `CustomPainter`로 LuckyPouchComponents.jsx의 `<MiniPouch>`(비단 주머니
/// 바디 + 금끈 + 福 글자)를 근사해 직접 그린다 — 이모지 의존을 제거하고
/// 네이비+골드 팔레트와 톤이 맞는 벡터 아이콘으로 교체했다.
///
/// [lit]이면 발광(끈/테두리가 더 밝은 골드) 상태, [open]이면 "이미 연
/// 칸"(어둡게 가라앉은 색) 상태를 그린다(dev-spec.md §3 타일 상태표
/// opened: "흐리게 45%"는 호출부(LuckyBoxTile)가 Opacity로 처리하고,
/// 여기서는 open=true일 때 색 자체를 더 어둡게 눌러 "닫힌 주머니"와
/// 구분한다).
class MiniPouchIcon extends StatelessWidget {
  final double size;
  final bool lit;
  final bool open;

  const MiniPouchIcon({
    super.key,
    this.size = 20,
    this.lit = false,
    this.open = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size * 1.05,
      child: CustomPaint(painter: _MiniPouchPainter(lit: lit, open: open)),
    );
  }
}

class _MiniPouchPainter extends CustomPainter {
  final bool lit;
  final bool open;
  const _MiniPouchPainter({required this.lit, required this.open});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final sx = w / 60;
    final sy = h / 63;
    Offset p(double x, double y) => Offset(x * sx, y * sy);

    final bodyColor = lit
        ? LuckyBoxTokens.goldLight.withValues(alpha: 0.95)
        : (open
              ? LuckyBoxTokens.accentRust.withValues(alpha: 0.55)
              : LuckyBoxTokens.accentRust);
    final deepColor = open
        ? LuckyBoxTokens.accentRust.withValues(alpha: 0.35)
        : const Color(0xFF7A2A20);
    final goldColor = open ? LuckyBoxTokens.goldDeep : LuckyBoxTokens.gold;

    // 비단 몸체(주머니 본체) — 둥근 삼각 느낌의 자루 모양.
    final bodyPath = Path()
      ..moveTo(p(19, 25).dx, p(19, 25).dy)
      ..quadraticBezierTo(
        p(30, 22).dx,
        p(30, 22).dy,
        p(41, 25).dx,
        p(41, 25).dy,
      )
      ..lineTo(p(48, 42).dx, p(48, 42).dy)
      ..quadraticBezierTo(
        p(50, 58).dx,
        p(50, 58).dy,
        p(30, 60).dx,
        p(30, 60).dy,
      )
      ..quadraticBezierTo(
        p(10, 58).dx,
        p(10, 58).dy,
        p(12, 42).dx,
        p(12, 42).dy,
      )
      ..close();

    final bodyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [bodyColor, deepColor],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(bodyPath, bodyPaint);

    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = sx * 0.6
      ..color = goldColor.withValues(alpha: open ? 0.5 : 0.85);
    canvas.drawPath(bodyPath, strokePaint);

    // 목 부분(끈 조임).
    final neckPath = Path()
      ..moveTo(p(17, 18).dx, p(17, 18).dy)
      ..quadraticBezierTo(
        p(30, 14).dx,
        p(30, 14).dy,
        p(43, 18).dx,
        p(43, 18).dy,
      )
      ..lineTo(p(40, 25).dx, p(40, 25).dy)
      ..quadraticBezierTo(
        p(30, 22).dx,
        p(30, 22).dy,
        p(20, 25).dx,
        p(20, 25).dy,
      )
      ..close();
    canvas.drawPath(
      neckPath,
      Paint()..color = deepColor.withValues(alpha: 0.9),
    );
    canvas.drawPath(
      neckPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = sx * 0.4
        ..color = goldColor,
    );

    // 윗 매듭 끈 2가닥.
    final tiePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = sx * 1.1
      ..strokeCap = StrokeCap.round
      ..color = goldColor.withValues(alpha: open ? 0.45 : 0.95);
    if (!open) {
      canvas.drawPath(
        Path()
          ..moveTo(p(20, 10).dx, p(20, 10).dy)
          ..quadraticBezierTo(
            p(22, 5).dx,
            p(22, 5).dy,
            p(27, 8).dx,
            p(27, 8).dy,
          ),
        tiePaint,
      );
      canvas.drawPath(
        Path()
          ..moveTo(p(40, 10).dx, p(40, 10).dy)
          ..quadraticBezierTo(
            p(38, 5).dx,
            p(38, 5).dy,
            p(33, 8).dx,
            p(33, 8).dy,
          ),
        tiePaint,
      );
    }

    // 중앙 福 원형 매듭.
    final medalCenter = p(30, 44);
    canvas.drawCircle(
      medalCenter,
      sx * 7.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = sx * 0.8
        ..color = goldColor.withValues(alpha: open ? 0.55 : 0.9),
    );

    final textPainter = TextPainter(
      text: TextSpan(
        text: '福',
        style: TextStyle(
          fontFamily: LuckyBoxTokens.fontDisplay,
          fontWeight: FontWeight.w900,
          fontSize: sx * 9.5,
          color: goldColor.withValues(alpha: open ? 0.6 : 1),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(
      canvas,
      medalCenter - Offset(textPainter.width / 2, textPainter.height / 2),
    );

    // 발광 효과.
    if (lit) {
      final glowPaint = Paint()
        ..color = LuckyBoxTokens.gold.withValues(alpha: 0.5)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, sx * 2.5);
      canvas.drawPath(bodyPath, glowPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _MiniPouchPainter oldDelegate) =>
      oldDelegate.lit != lit || oldDelegate.open != open;
}
