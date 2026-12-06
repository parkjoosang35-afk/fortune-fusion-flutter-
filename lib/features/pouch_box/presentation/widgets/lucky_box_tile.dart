import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../theme/lucky_box_tokens.dart';
import 'mini_pouch_icon.dart';

/// [복주머니 탭 V2] dev-spec.md §3 "타일 상태" 표 + LuckyPouchComponents.jsx
/// `<BoxTile>`을 그대로 이식한 3x3 그리드의 상자 1칸.
///
/// | state    | 테두리           | 아이콘           | 표시                 | 탭    |
/// |----------|------------------|------------------|----------------------|-------|
/// | idle     | 골드 26% 1px     | 3s 흔들림        | —                    | 선택  |
/// | selected | 골드 2px+글로우  | 발광             | ✓배지 + PICKED       | 해제  |
/// | opening  | 동일             | 0.35s 흔들림반복 | ✓                    | 불가  |
/// | opened   | 골드 10%         | 흐리게45%        | `+N` + OPENED        | 불가  |
/// | locked   | 동일             | 정지·40%         | —                    | 불가  |
enum PouchTileState { idle, selected, opening, opened, locked }

class LuckyBoxTile extends StatefulWidget {
  final int index;
  final PouchTileState state;
  final int? amount;
  final VoidCallback? onTap;

  /// 폭발 원점 계산용 — 호출부가 `key: tileKeys[i]`로 GlobalKey를 넘기면
  /// (표준 위젯 `key:` 인자 재사용), 선택된 칸의 화면 좌표를
  /// `(key as GlobalKey).currentContext`로 읽어낼 수 있다
  /// (dev-spec.md §3 "고른 칸 좌표 = 폭발 원점").
  const LuckyBoxTile({
    super.key,
    required this.index,
    this.state = PouchTileState.idle,
    this.amount,
    this.onTap,
  });

  @override
  State<LuckyBoxTile> createState() => _LuckyBoxTileState();
}

class _LuckyBoxTileState extends State<LuckyBoxTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  bool get _animatesIdle =>
      widget.state == PouchTileState.idle ||
      widget.state == PouchTileState.selected;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.state == PouchTileState.opening
          ? LuckyBoxTokens.boxShake
          : LuckyBoxTokens.boxIdle,
    )..repeat();
    _controller.value = (widget.index * 0.13) % 1.0;
  }

  @override
  void didUpdateWidget(covariant LuckyBoxTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      _controller.duration = widget.state == PouchTileState.opening
          ? LuckyBoxTokens.boxShake
          : LuckyBoxTokens.boxIdle;
      _controller
        ..reset()
        ..repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.state == PouchTileState.selected;
    final opening = widget.state == PouchTileState.opening;
    final opened = widget.state == PouchTileState.opened;
    final locked = widget.state == PouchTileState.locked;
    final selectedLike = selected || opening;
    final clickable = widget.state == PouchTileState.idle || selected;

    final borderColor = selectedLike
        ? LuckyBoxTokens.gold
        : (opened || locked
              ? LuckyBoxTokens.line.withValues(alpha: 0.10)
              : LuckyBoxTokens.line);

    return Semantics(
      identifier: 'pouch_box_tile_${widget.index}',
      button: clickable,
      child: AnimatedContainer(
        duration: LuckyBoxTokens.selectDuration,
        curve: LuckyBoxTokens.sheetCurve,
        transform: selectedLike
            ? (Matrix4.identity()
                ..translate(0.0, -3.0)
                ..scale(1.04))
            : Matrix4.identity(),
        transformAlignment: Alignment.center,
        decoration: BoxDecoration(
          // dev-spec.md §3-4: idle만 세로 그라디언트(7.5%→2%), opened·locked는
          // 평평한 2% 골드 틴트, selected·opening은 아래 골드 라디얼.
          color: selectedLike
              ? null
              : ((opened || locked) ? LuckyBoxTokens.gold.withValues(alpha: 0.02) : null),
          gradient: selectedLike
              ? RadialGradient(
                  center: const Alignment(0, -0.2),
                  colors: [
                    LuckyBoxTokens.gold.withValues(alpha: 0.28),
                    LuckyBoxTokens.gold.withValues(alpha: 0.06),
                  ],
                )
              : ((opened || locked) ? null : LuckyBoxTokens.tileIdleGradient),
          borderRadius: BorderRadius.circular(LuckyBoxTokens.rTile),
          border: Border.all(
            color: borderColor,
            width: selectedLike ? 2 : 1,
          ),
          boxShadow: selectedLike ? LuckyBoxTokens.selectedGlow : null,
        ),
        child: Opacity(
          opacity: locked ? 0.4 : 1.0,
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(LuckyBoxTokens.rTile),
            child: InkWell(
              borderRadius: BorderRadius.circular(LuckyBoxTokens.rTile),
              onTap: clickable ? widget.onTap : null,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  _AnimatedPouchIcon(
                    controller: _controller,
                    opening: opening,
                    animatesIdle: _animatesIdle,
                    lit: selectedLike,
                    open: opened,
                    iconRatio: opened
                        ? LuckyBoxTokens.pouchIconRatioOpened
                        : LuckyBoxTokens.pouchIconRatio,
                    dimmed: opened,
                  ),
                  if (selectedLike)
                    Positioned(
                      top: -7,
                      right: -7,
                      child: _CheckBadge(),
                    ),
                  if (selected)
                    const Positioned(
                      bottom: 7,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: Text(
                          '선택',
                          style: TextStyle(
                            fontFamily: LuckyBoxTokens.fontUi,
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
                            letterSpacing: 0.2,
                            color: LuckyBoxTokens.goldLight,
                          ),
                        ),
                      ),
                    ),
                  if (opened)
                    Positioned(
                      bottom: 10,
                      left: 0,
                      right: 0,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '+${widget.amount ?? 0}',
                            style: const TextStyle(
                              fontFamily: LuckyBoxTokens.fontDisplay,
                              fontWeight: FontWeight.w900,
                              fontSize: 17,
                              letterSpacing: -0.3,
                              color: LuckyBoxTokens.goldLight,
                            ),
                          ),
                          const SizedBox(height: 1),
                          const Text(
                            '열림',
                            style: TextStyle(
                              fontFamily: LuckyBoxTokens.fontUi,
                              fontWeight: FontWeight.w600,
                              fontSize: 10.5,
                              letterSpacing: 0.1,
                              color: LuckyBoxTokens.fgMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  // [복주머니 탭 V3] dev-spec.md §3-4 항목6(P1) "4-귀퉁이
                  // 금색 장식" — idle은 45% 골드, selected/opening은 더
                  // 밝은 goldLight로 교체(opened/locked에서는 표시 안 함).
                  if (!opened && !locked)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: _TileCornerPainter(bright: selectedLike),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// [복주머니 탭 V3] dev-spec.md §3-4 "4-corner L자 금색 장식(9x9, stroke
/// 1.2px, 7px inset, 코너 radius 3px)". 타일 네 귀퉁이에 작은 L자 선을
/// 그린다 — idle은 cornerIdle(45%), selected/opening은 goldLight.
class _TileCornerPainter extends CustomPainter {
  final bool bright;
  const _TileCornerPainter({required this.bright});

  static const double _len = 9;
  static const double _inset = 7;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round
      ..color = bright ? LuckyBoxTokens.goldLight : LuckyBoxTokens.cornerIdle;

    // top-left
    canvas.drawPath(
      Path()
        ..moveTo(_inset, _inset + _len)
        ..lineTo(_inset, _inset)
        ..lineTo(_inset + _len, _inset),
      paint,
    );
    // top-right
    canvas.drawPath(
      Path()
        ..moveTo(size.width - _inset - _len, _inset)
        ..lineTo(size.width - _inset, _inset)
        ..lineTo(size.width - _inset, _inset + _len),
      paint,
    );
    // bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(_inset, size.height - _inset - _len)
        ..lineTo(_inset, size.height - _inset)
        ..lineTo(_inset + _len, size.height - _inset),
      paint,
    );
    // bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(size.width - _inset - _len, size.height - _inset)
        ..lineTo(size.width - _inset, size.height - _inset)
        ..lineTo(size.width - _inset, size.height - _inset - _len),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _TileCornerPainter oldDelegate) =>
      oldDelegate.bright != bright;
}

class _CheckBadge extends StatefulWidget {
  @override
  State<_CheckBadge> createState() => _CheckBadgeState();
}

class _CheckBadgeState extends State<_CheckBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: LuckyBoxTokens.selectDuration,
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: CurvedAnimation(
        parent: _controller,
        curve: LuckyBoxTokens.overshootCurve,
      ),
      child: Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [LuckyBoxTokens.goldLight, LuckyBoxTokens.gold],
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.4),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: const Text(
          '✓',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: LuckyBoxTokens.bg2,
            height: 1.0,
          ),
        ),
      ),
    );
  }
}

/// idle(3s sin bob)과 opening(0.35s shake loop) 두 애니메이션을 한 컨트롤러로
/// 재사용해 그린다 — `_controller.duration`이 [LuckyBoxTile]에서 상태 전환
/// 시 바뀌므로, 여기서는 그 진행률만 해석해 어느 모션을 적용할지 고른다.
class _AnimatedPouchIcon extends StatelessWidget {
  final AnimationController controller;
  final bool opening;
  final bool animatesIdle;
  final bool lit;
  final bool open;
  final double iconRatio;
  final bool dimmed;

  const _AnimatedPouchIcon({
    required this.controller,
    required this.opening,
    required this.animatesIdle,
    required this.lit,
    required this.open,
    required this.iconRatio,
    required this.dimmed,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final tileSize = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 90.0;
        final iconSize = tileSize * iconRatio;
        final icon = Opacity(
          opacity: dimmed ? 0.45 : 1.0,
          child: MiniPouchIcon(size: iconSize, lit: lit, open: open),
        );
        if (opening) {
          return AnimatedBuilder(
            animation: controller,
            builder: (context, child) {
              final t = controller.value * 2 * math.pi;
              final angleDeg = math.sin(t) * 6;
              return Transform.rotate(
                angle: angleDeg * math.pi / 180,
                child: child,
              );
            },
            child: icon,
          );
        }
        if (!animatesIdle) return icon;
        return AnimatedBuilder(
          animation: controller,
          builder: (context, child) {
            final t = controller.value * 2 * math.pi;
            final dy = math.sin(t) * 3;
            final rot = math.sin(t) * (2 * math.pi / 180);
            return Transform.translate(
              offset: Offset(0, dy),
              child: Transform.rotate(angle: rot, child: child),
            );
          },
          child: icon,
        );
      },
    );
  }
}
