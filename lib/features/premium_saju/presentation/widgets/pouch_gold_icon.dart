import 'package:flutter/material.dart';

/// `design_files/saju/v3/app3-pouch-core.jsx`의 `PouchGold` SVG를
/// CustomPainter로 포팅한 금빛 복주머니 아이콘 — 정통종합사주 결제 화면
/// 전용(기존 앱의 `AppIcons`/`WishRoomSeal` 복주머니 아이콘과는 별개 — 이
/// 메뉴의 금박 복주머니 톤을 그대로 재현하기 위함).
///
/// 원본 SVG: 빨간 끈 2개 + 윗단, 복주머니 몸통(세로 그라디언트 amber),
/// 하이라이트 곡선, 가운데 빨간 원 안에 "福" 한자가 있었다.
///
/// [QA 수정] README §3-1은 "장식용 한자(命, 壹~捌, 福)... 는 넣지 않습니다"라고
/// 이 '福' 글자를 포함해 명시적으로 금지하고 있다(이전 턴에서 "일러스트
/// 장식이라 예외"로 간주했던 판단은 README 원문과 정면으로 배치되어
/// QA에서 뒤집는다). 한자 글자 대신, 같은 자리에 작은 하이라이트 점(흰색
/// 반투명 호)을 그려 원래 디자인의 "가운데 포인트가 있는 복주머니" 느낌만
/// 유지한다.
class PouchGoldIcon extends StatelessWidget {
  const PouchGoldIcon({super.key, this.size = 28, this.glow = true});

  final double size;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final icon = CustomPaint(
      size: Size(size, size * 1.1),
      painter: _PouchGoldPainter(),
    );
    if (!glow) return icon;
    return DecoratedBox(
      decoration: BoxDecoration(
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFFD23F).withValues(alpha: 0.45),
            blurRadius: size * 0.3,
          ),
        ],
      ),
      child: icon,
    );
  }
}

class _PouchGoldPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 100;
    final sy = size.height / 110;
    Offset p(double x, double y) => Offset(x * sx, y * sy);

    final cordPaint = Paint()
      ..color = const Color(0xFFC9302C)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3 * sx
      ..strokeCap = StrokeCap.round;

    // 왼쪽/오른쪽 끈
    final leftCord = Path()
      ..moveTo(32 * sx, 20 * sy)
      ..quadraticBezierTo(30 * sx, 10 * sy, 40 * sx, 10 * sy)
      ..quadraticBezierTo(45 * sx, 10 * sy, 45 * sx, 18 * sy);
    canvas.drawPath(leftCord, cordPaint);
    final rightCord = Path()
      ..moveTo(68 * sx, 20 * sy)
      ..quadraticBezierTo(70 * sx, 10 * sy, 60 * sx, 10 * sy)
      ..quadraticBezierTo(55 * sx, 10 * sy, 55 * sx, 18 * sy);
    canvas.drawPath(rightCord, cordPaint);

    // 윗단 곡선
    final topCurve = Path()
      ..moveTo(25 * sx, 26 * sy)
      ..quadraticBezierTo(50 * sx, 18 * sy, 75 * sx, 26 * sy);
    canvas.drawPath(
      topCurve,
      Paint()
        ..color = const Color(0xFFC9302C)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5 * sx
        ..strokeCap = StrokeCap.round,
    );

    // 목 부분(작은 사다리꼴)
    final neck = Path()
      ..moveTo(28 * sx, 32 * sy)
      ..quadraticBezierTo(50 * sx, 26 * sy, 72 * sx, 32 * sy)
      ..lineTo(68 * sx, 40 * sy)
      ..quadraticBezierTo(50 * sx, 36 * sy, 32 * sx, 40 * sy)
      ..close();
    canvas.drawPath(neck, Paint()..color = const Color(0xFFD99A2B));

    // 몸통 — 세로 그라디언트(amber)
    final body = Path()
      ..moveTo(32 * sx, 40 * sy)
      ..quadraticBezierTo(50 * sx, 36 * sy, 68 * sx, 40 * sy)
      ..lineTo(78 * sx, 60 * sy)
      ..quadraticBezierTo(82 * sx, 90 * sy, 50 * sx, 100 * sy)
      ..quadraticBezierTo(18 * sx, 90 * sy, 22 * sx, 60 * sy)
      ..close();
    final bodyRect = Rect.fromLTWH(0, 10 * sy, size.width, 90 * sy);
    final bodyPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment(0, -0.8),
        end: Alignment(0.3, 1),
        colors: [Color(0xFFFFE79A), Color(0xFFF5B935), Color(0xFFB9781F)],
        stops: [0, 0.55, 1],
      ).createShader(bodyRect)
      ..style = PaintingStyle.fill;
    canvas.drawPath(body, bodyPaint);
    canvas.drawPath(
      body,
      Paint()
        ..color = const Color(0xFF9A6216)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1 * sx,
    );

    // 하이라이트 곡선(왼쪽)
    final highlight = Path()
      ..moveTo(30 * sx, 52 * sy)
      ..quadraticBezierTo(26 * sx, 68 * sy, 32 * sx, 84 * sy);
    canvas.drawPath(
      highlight,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3 * sx
        ..strokeCap = StrokeCap.round,
    );

    // 가운데 빨간 원
    canvas.drawCircle(
      p(50, 70),
      14 * sx,
      Paint()..color = const Color(0xFFC9302C),
    );

    // [QA 수정 — 한자 '福' 제거] 가운데 빨간 원 안에 작은 하이라이트 호만
    // 남겨 "포인트가 있는 복주머니" 느낌을 유지한다(README §3-1 한자 금지).
    final dotHighlight = Path()
      ..moveTo(44 * sx, 64 * sy)
      ..quadraticBezierTo(50 * sx, 60 * sy, 56 * sx, 64 * sy);
    canvas.drawPath(
      dotHighlight,
      Paint()
        ..color = const Color(0xFFFFE79A).withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4 * sx
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _PouchGoldPainter oldDelegate) => false;
}

/// 숫자와 함께 쓰는 복주머니 — "990" 처럼 개수를 표기할 때 공용으로 쓰는
/// 인라인 위젯(`design_files/saju/v3/app3-pouch-core.jsx`의 `PouchCount`).
class PouchCount extends StatelessWidget {
  const PouchCount({
    super.key,
    required this.n,
    this.size = 18,
    this.color,
    this.fontSize,
  });

  final int n;
  final double size;
  final Color? color;
  final double? fontSize;

  /// 천단위 콤마 포맷 — 이 위젯 밖(예: `PouchShortageSheet`)에서도 동일한
  /// 표기를 쓰기 위해 public으로 둔다.
  static String fmt(int n) {
    final s = n.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buffer.write(',');
      buffer.write(s[i]);
    }
    return buffer.toString();
  }

  @override
  Widget build(BuildContext context) {
    final textColor = color ?? Theme.of(context).colorScheme.onSurface;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PouchGoldIcon(size: size, glow: false),
        SizedBox(width: size * 0.28),
        Text(
          fmt(n),
          style: TextStyle(
            fontFamily: 'Pretendard',
            fontWeight: FontWeight.w800,
            fontSize: fontSize ?? size * 0.8,
            color: textColor,
          ),
        ),
      ],
    );
  }
}
