library;

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'mypage_v3_icons.dart';
import 'mypage_v3_theme.dart';

/// [마이페이지 v3 리뉴얼] README §2 "공통 레이아웃" 공용 위젯 모음.
/// `AppHeader`(스크롤 반응 상단바), 배경 그라데이션+장식, `ScrollTopFab`,
/// 토스트, 하단 고정 `Dock`+`CTA` 버튼, 점선 구분선(티켓 절취선 포함)을
/// 모든 v3 서브 화면이 공용으로 가져다 쓴다.

/// README §2 "배경 (모든 화면)" — 세로 그라데이션 + 우상단 금색 radial +
/// 좌측 블루 radial + 작은 별 + 우상단 동심원 오비트(180초 1회전).
/// CSS 배경 장식을 그대로 재현하되, 오비트 회전 애니메이션은 '동작 줄이기'
/// 설정을 읽을 수 없는 환경이라 항상 재생한다(README: 접근성 설정 시 정지 —
/// 플랫폼 MediaQuery.disableAnimations로 추후 연동 가능, 1차 구현에서는 생략).
class MpV3Background extends StatefulWidget {
  const MpV3Background({super.key, required this.child});

  final Widget child;

  @override
  State<MpV3Background> createState() => _MpV3BackgroundState();
}

class _MpV3BackgroundState extends State<MpV3Background>
    with SingleTickerProviderStateMixin {
  late final AnimationController _orbitController;

  @override
  void initState() {
    super.initState();
    _orbitController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 180),
    )..repeat();
  }

  @override
  void dispose() {
    _orbitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: MpV3Colors.bgGradient,
          stops: MpV3Colors.bgGradientStops,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 좌측 블루 wash
          Align(
            alignment: const Alignment(-1.3, 0.2),
            child: Container(
              width: 380,
              height: 380,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [MpV3Colors.bgBlueWash, Colors.transparent],
                ),
              ),
            ),
          ),
          // 우상단 금색 wash
          Align(
            alignment: const Alignment(1.2, -0.95),
            child: Container(
              width: 420,
              height: 320,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [MpV3Colors.bgGoldWash, Colors.transparent],
                ),
              ),
            ),
          ),
          // 우상단 동심원 오비트 장식
          Positioned(
            right: -150,
            top: -120,
            child: AnimatedBuilder(
              animation: _orbitController,
              builder: (context, _) => Transform.rotate(
                angle: _orbitController.value * 2 * math.pi,
                child: CustomPaint(
                  size: const Size(440, 440),
                  painter: _OrbitPainter(),
                ),
              ),
            ),
          ),
          // 작은 별 점 8개
          const Positioned.fill(
            child: CustomPaint(painter: _StarsPainter()),
          ),
          widget.child,
        ],
      ),
    );
  }
}

class _OrbitPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final r in [0.5, 0.72, 0.95]) {
      paint.color = MpV3Colors.gold.withValues(alpha: 0.11);
      canvas.drawCircle(center, size.width / 2 * r, paint);
    }
    paint.color = MpV3Colors.gold.withValues(alpha: 0.10);
    canvas.drawLine(
      Offset(center.dx - size.width / 2, center.dy),
      Offset(center.dx + size.width / 2, center.dy),
      paint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - size.height / 2),
      Offset(center.dx, center.dy + size.height / 2),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _OrbitPainter oldDelegate) => false;
}

class _StarsPainter extends CustomPainter {
  const _StarsPainter();

  // 고정 시드 — 매 빌드마다 위치가 바뀌지 않도록 상수 좌표 사용.
  static const _points = [
    Offset(0.12, 0.08),
    Offset(0.78, 0.05),
    Offset(0.92, 0.18),
    Offset(0.06, 0.32),
    Offset(0.55, 0.14),
    Offset(0.35, 0.22),
    Offset(0.88, 0.40),
    Offset(0.20, 0.46),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white.withValues(alpha: 0.5);
    for (final p in _points) {
      canvas.drawCircle(Offset(p.dx * size.width, p.dy * size.height), 1.1, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _StarsPainter oldDelegate) => false;
}

/// README §2 `AppHeader` — 메인·서브 공통 상단바.
/// 3칸 grid(44|1fr|92) + 스크롤 반응(`.stuck`). [stuck]을 호출부에서
/// 스크롤 컨트롤러로 계산해 넘기면, 배경/하단 테두리/그림자가 전환된다.
class MpV3AppHeader extends StatelessWidget {
  const MpV3AppHeader({
    super.key,
    required this.title,
    this.stuck = false,
    this.onBack,
    this.trailing,
  });

  /// 상단바 가운데 타이틀.
  final String title;

  /// 스크롤 임계값을 넘었는지(메인 36px / 서브 8px — README §2).
  final bool stuck;

  /// 왼쪽 뒤로가기. null이면 뒤로가기 버튼을 숨긴다(쓸 일은 거의 없음).
  final VoidCallback? onBack;

  /// 오른쪽 영역(메인: bell+gear, 서브: 보통 없음 또는 1개 버튼).
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: MpV3Motion.durUi,
      padding: EdgeInsets.fromLTRB(
        12,
        MediaQuery.of(context).padding.top + 10,
        12,
        8,
      ),
      decoration: BoxDecoration(
        color: stuck ? MpV3Colors.headerStuck : Colors.transparent,
        border: stuck
            ? const Border(bottom: BorderSide(color: MpV3Colors.gold, width: 1))
            : null,
        boxShadow: stuck
            ? const [
                BoxShadow(
                  color: Color(0x40000000),
                  blurRadius: 24,
                  offset: Offset(0, 10),
                ),
              ]
            : null,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            height: 44,
            child: onBack != null
                ? InkWell(
                    onTap: onBack,
                    customBorder: const CircleBorder(),
                    child: const Center(
                      child: MpV3Icon('chevL', size: 23, color: MpV3Colors.ink),
                    ),
                  )
                : null,
          ),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: MpV3TextStyles.header,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          SizedBox(
            width: 92,
            child: trailing ?? const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

/// S01 메인 상단바 오른쪽 영역 — bell(안읽음 점) + gear.
class MpV3HeaderMainTrailing extends StatelessWidget {
  const MpV3HeaderMainTrailing({
    super.key,
    required this.hasUnread,
    required this.onBell,
    required this.onGear,
  });

  final bool hasUnread;
  final VoidCallback onBell;
  final VoidCallback onGear;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        SizedBox(
          width: 44,
          height: 44,
          child: InkWell(
            onTap: onBell,
            customBorder: const CircleBorder(),
            child: Stack(
              alignment: Alignment.center,
              children: [
                const MpV3Icon('bell', size: 22, color: MpV3Colors.ink),
                if (hasUnread)
                  const Positioned(
                    top: 10,
                    right: 11,
                    child: _Dot(color: MpV3Colors.alert, size: 6),
                  ),
              ],
            ),
          ),
        ),
        SizedBox(
          width: 44,
          height: 44,
          child: InkWell(
            onTap: onGear,
            customBorder: const CircleBorder(),
            child: const Center(
              child: MpV3Icon('gear', size: 22, color: MpV3Colors.ink),
            ),
          ),
        ),
      ],
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

/// README §2 `ScrollTopFab` — 44px 금색 원, chevR를 -90도 회전.
class MpV3ScrollTopFab extends StatelessWidget {
  const MpV3ScrollTopFab({super.key, required this.visible, required this.onTap});

  final bool visible;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: visible ? 1 : 0,
      duration: MpV3Motion.durUi,
      child: IgnorePointer(
        ignoring: !visible,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: MpV3Colors.goldGrad,
              shape: BoxShape.circle,
              boxShadow: MpV3Shadows.gold,
            ),
            child: Transform.rotate(
              angle: -math.pi / 2,
              child: const Center(
                child: MpV3Icon('chevR', size: 20, color: MpV3Colors.onGold),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// README §2 "토스트" — 하단 탭 위 16px, 알약, bg rgba(246,238,219,.95).
void showMpV3Toast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xF2F6EEDB),
        margin: const EdgeInsets.fromLTRB(40, 0, 40, 110),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MpV3Radius.pill),
        ),
        duration: const Duration(milliseconds: 1600),
        content: Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: MpV3Fonts.ui,
            fontWeight: FontWeight.w700,
            fontSize: 13,
            color: MpV3Colors.bgMid,
          ),
        ),
      ),
    );
}

/// README §4 공통 "하단 고정 버튼 영역 `Dock`" + `CTA` 버튼.
/// 서브 화면 전용 — 하단 탭(94) 바로 위에 붙고, 위쪽은 배경색 그라데이션으로
/// 흐려진다.
class MpV3Dock extends StatelessWidget {
  const MpV3Dock({
    super.key,
    required this.label,
    required this.onTap,
    this.enabled = true,
  });

  final String label;
  final VoidCallback? onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final active = enabled && onTap != null;
    return Container(
      padding: EdgeInsets.fromLTRB(
        MpV3Spacing.subX,
        24,
        MpV3Spacing.subX,
        MediaQuery.of(context).padding.bottom + 14,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [MpV3Colors.bgBottom.withValues(alpha: 0), MpV3Colors.bgBottom],
          stops: const [0.0, 0.45],
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(MpV3Radius.btn),
        onTap: active ? onTap : null,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            gradient: active ? MpV3Colors.goldGrad : null,
            color: active ? null : const Color(0x1AF6EEDB),
            borderRadius: BorderRadius.circular(MpV3Radius.btn),
            boxShadow: active ? MpV3Shadows.gold : null,
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontFamily: MpV3Fonts.ui,
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: active ? MpV3Colors.bgMid : MpV3Colors.ink3,
            ),
          ),
        ),
      ),
    );
  }
}

/// S01 `QuickActions`의 2버튼(Secondary/Primary) 공용 위젯.
enum MpV3ButtonVariant { secondary, primary }

class MpV3ActionButton extends StatelessWidget {
  const MpV3ActionButton({
    super.key,
    required this.label,
    required this.icon,
    required this.variant,
    required this.onTap,
  });

  final String label;
  final String icon;
  final MpV3ButtonVariant variant;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isPrimary = variant == MpV3ButtonVariant.primary;
    return InkWell(
      borderRadius: BorderRadius.circular(MpV3Radius.btn),
      onTap: onTap,
      child: Container(
        height: 52,
        decoration: BoxDecoration(
          gradient: isPrimary ? MpV3Colors.goldGrad : null,
          color: isPrimary ? null : MpV3Colors.btn2,
          border: isPrimary
              ? null
              : Border.all(color: MpV3Colors.btn2Bd, width: 1),
          borderRadius: BorderRadius.circular(MpV3Radius.btn),
          boxShadow: isPrimary ? MpV3Shadows.gold : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            MpV3Icon(
              icon,
              size: 18,
              color: isPrimary ? MpV3Colors.onGold : MpV3Colors.gold,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: isPrimary
                  ? MpV3TextStyles.btnPrimary
                  : MpV3TextStyles.btn,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

/// README §3 "가운데 절취선" — 티켓처럼 보이도록 양 끝에 배경색 원을 뚫은
/// 1px 금색 점선. `mypage_dashed_border.dart`의 직선형 CustomPainter 관례를
/// 그대로 따르되, 양 끝 노치(배경색 원)를 추가로 그린다.
class MpV3TicketDivider extends StatelessWidget {
  const MpV3TicketDivider({super.key, this.notchColor = MpV3Colors.bgMid});

  final Color notchColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 20,
      child: CustomPaint(
        painter: _TicketDividerPainter(notchColor: notchColor),
        size: const Size(double.infinity, 20),
      ),
    );
  }
}

class _TicketDividerPainter extends CustomPainter {
  _TicketDividerPainter({required this.notchColor});

  final Color notchColor;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final linePaint = Paint()
      ..color = MpV3Colors.gold.withValues(alpha: 0.35)
      ..strokeWidth = 1;
    const dashWidth = 8.0;
    const dashGap = 8.0;
    double x = 0;
    while (x < size.width) {
      canvas.drawLine(Offset(x, y), Offset((x + dashWidth).clamp(0, size.width), y), linePaint);
      x += dashWidth + dashGap;
    }
    final notchPaint = Paint()..color = notchColor;
    canvas.drawCircle(Offset(0, y), 9, notchPaint);
    canvas.drawCircle(Offset(size.width, y), 9, notchPaint);
  }

  @override
  bool shouldRepaint(covariant _TicketDividerPainter oldDelegate) =>
      oldDelegate.notchColor != notchColor;
}

/// README §3-④ `ArchivePanel` / §3-⑤ 설정 리스트 등에서 공용으로 쓰는
/// "surface 패널" 컨테이너(모서리 22, 배경 surface, 테두리 surfaceBd).
class MpV3Panel extends StatelessWidget {
  const MpV3Panel({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: MpV3Colors.surface,
        borderRadius: BorderRadius.circular(MpV3Radius.panel),
        border: Border.all(color: MpV3Colors.surfaceBd, width: 1),
      ),
      child: child,
    );
  }
}

/// README §4 공통 확인 창(D1~D3) — 50px 원 아이콘 + 제목 19/800 + 본문 13 +
/// [취소][확인] 2버튼.
Future<bool> showMpV3ConfirmDialog(
  BuildContext context, {
  required String icon,
  required String title,
  required String message,
  required String confirmLabel,
  bool danger = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: const Color(0xFF16285A),
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(MpV3Radius.dialog),
        side: const BorderSide(color: MpV3Colors.gold, width: 1),
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(22, 28, 22, 18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(MpV3Radius.dialog),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF16285A), Color(0xFF0D1834)],
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: MpV3Colors.gold.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: MpV3Icon(icon, size: 24, color: MpV3Colors.gold2),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: MpV3Fonts.ui,
                fontWeight: FontWeight.w800,
                fontSize: 19,
                color: MpV3Colors.ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: MpV3Fonts.ui,
                fontWeight: FontWeight.w500,
                fontSize: 13,
                height: 1.5,
                color: MpV3Colors.ink2,
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      backgroundColor: const Color(0x14F6EEDB),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      '취소',
                      style: TextStyle(
                        fontFamily: MpV3Fonts.ui,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: MpV3Colors.ink2,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.of(ctx).pop(true),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      backgroundColor: danger
                          ? MpV3Colors.danger
                          : MpV3Colors.gold,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      confirmLabel,
                      style: const TextStyle(
                        fontFamily: MpV3Fonts.ui,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: MpV3Colors.onGold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  return result ?? false;
}
