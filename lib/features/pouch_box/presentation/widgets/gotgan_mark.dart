import 'package:flutter/material.dart';
import '../../../../theme/lucky_box_tokens.dart';

/// [복주머니 탭 V2] dev-spec.md §4 "기와 지붕 아이콘" +
/// LuckyPouchScreens.jsx `<GotganMark>` 1:1 이식. 곳간 배너와 곳간
/// 바텀시트 헤더 양쪽에서 공용으로 쓰는 작은 로고 아이콘.
class GotganMark extends StatelessWidget {
  final double size;
  const GotganMark({super.key, this.size = 36});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _GotganMarkPainter()),
    );
  }
}

class _GotganMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 40;
    Offset p(double x, double y) => Offset(x * s, y * s);

    // 바탕 라운드 사각.
    final bg = RRect.fromRectAndRadius(
      Rect.fromLTWH(0.5 * s, 0.5 * s, 39 * s, 39 * s),
      Radius.circular(10 * s),
    );
    canvas.drawRRect(
      bg,
      Paint()..color = LuckyBoxTokens.gold.withValues(alpha: 0.12),
    );
    canvas.drawRRect(
      bg,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s
        ..color = LuckyBoxTokens.gold.withValues(alpha: 0.35),
    );

    // 기와 지붕.
    final roof = Path()
      ..moveTo(p(5, 16).dx, p(5, 16).dy)
      ..quadraticBezierTo(
        p(20, 7).dx,
        p(20, 7).dy,
        p(35, 16).dx,
        p(35, 16).dy,
      )
      ..quadraticBezierTo(p(30, 15).dx, p(30, 15).dy, p(27, 17).dx, p(27, 17).dy)
      ..lineTo(p(13, 17).dx, p(13, 17).dy)
      ..quadraticBezierTo(p(10, 15).dx, p(10, 15).dy, p(5, 16).dx, p(5, 16).dy)
      ..close();
    canvas.drawPath(roof, Paint()..color = LuckyBoxTokens.gold);

    canvas.drawRect(
      Rect.fromPoints(p(9, 17), p(31, 19)),
      Paint()..color = LuckyBoxTokens.goldDeep,
    );

    // 몸체 + 문.
    final body = Rect.fromPoints(p(11, 19), p(29, 32));
    canvas.drawRect(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2 * s
        ..color = LuckyBoxTokens.gold,
    );
    canvas.drawLine(
      p(20, 19),
      p(20, 32),
      Paint()
        ..strokeWidth = s
        ..color = LuckyBoxTokens.gold,
    );
    canvas.drawCircle(p(18.6, 26), 0.9 * s, Paint()..color = LuckyBoxTokens.gold);
    canvas.drawCircle(p(21.4, 26), 0.9 * s, Paint()..color = LuckyBoxTokens.gold);
  }

  @override
  bool shouldRepaint(covariant _GotganMarkPainter oldDelegate) => false;
}
