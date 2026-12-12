import 'dart:math';
import 'package:flutter/material.dart';

import '../../../application/tarot_session_controller.dart';
import '../../../domain/tarot_card_assets.dart';
import '../oz_theme.dart';
import '../tarot_spread_deck.dart';
import 'oz_card_spread.dart' show OzFaceDownCardArt;

/// [2026.12 핸드오프 재이식 - 스티키 헤더 + 하단 독 아키텍처] 78장 진열대를
/// `CustomScrollView`의 sliver로 바로 넣기 위한 버전.
///
/// [oz_card_spread_scroll.dart]의 `OzCardSpreadScroll`(일반 Widget,
/// `GridView.builder` 기반)을 대체하지 않고 그대로 보존한다(프로젝트
/// 컨벤션 - 파일 삭제 금지, 더 이상 참조만 안 할 뿐). 이 위젯은 그 핵심
/// 로직(셔플 장식 매핑 · 550ms 뽑기 지연 · 등장/뒤집기 애니메이션)을
/// 그대로 재사용하되, build()가 `Sliver` 트리를 반환해
/// `03_oz_tarot_draw_screen.dart`의 `_buildGrid`와 동일하게
/// `CustomScrollView` 안에 직접 들어갈 수 있게 한다.
///
/// [핵심 원칙 - 절대 변경 금지] 카드 정체 비공개 원칙(§5.3)은 동일하게
/// 유지한다: [slots]는 "선택 여부"만 담은 값 객체이고, 이미 선택
/// (isSelected)된 슬롯은 이 그리드에서 완전히 제거된다(상단 "뽑은 카드"
/// 슬롯 자리에서 뒷면으로만 계속 표시됨 - [tarot_card_select_screen.dart]의
/// `_PickSlot` 참고). 그리드 안에서는 어떤 카드 정체도 선택된 적 있는
/// 카드로서 노출되지 않는다.
class OzCardGridSliver extends StatefulWidget {
  final List<TarotFaceDownSlot> slots;
  final bool canPick;
  final bool canPeek;
  final ValueChanged<int> onPick;
  final ValueChanged<TarotSpreadCardMeta> onPeek;
  final int shuffleSignal;
  final VoidCallback? onShuffleVisualComplete;

  const OzCardGridSliver({
    super.key,
    required this.slots,
    required this.canPick,
    required this.canPeek,
    required this.onPick,
    required this.onPeek,
    required this.shuffleSignal,
    this.onShuffleVisualComplete,
  });

  @override
  State<OzCardGridSliver> createState() => _OzCardGridSliverState();
}

class _OzCardGridSliverState extends State<OzCardGridSliver> {
  static const int _kCols = 5;
  static const double _kGapX = 9.0;
  static const double _kGapY = 12.0;
  static const double _kSidePad = 16.0;
  static const double _kCardRatio = 1 / 1.62;

  bool _isShuffling = false;
  int? _pickingSlotIndex;
  int? _lastUndoneSlotIndex;
  List<TarotFaceDownSlot> _prevSlots = const [];

  /// slotIndex → tarotSpreadDeck 인덱스(셔플 버튼으로만 바뀌는 장식 매핑).
  late List<int> _deckAssignment;

  @override
  void initState() {
    super.initState();
    _deckAssignment = List.generate(78, (i) => i);
    _prevSlots = widget.slots;
  }

  @override
  void didUpdateWidget(OzCardGridSliver oldWidget) {
    super.didUpdateWidget(oldWidget);
    for (final slot in widget.slots) {
      final prev = _prevSlots.where((s) => s.slotIndex == slot.slotIndex);
      if (prev.isNotEmpty && prev.first.isSelected && !slot.isSelected) {
        _lastUndoingReset(slot.slotIndex);
      }
    }
    _prevSlots = widget.slots;

    if (widget.shuffleSignal != oldWidget.shuffleSignal) {
      _playShuffleVisual();
    }
  }

  void _lastUndoingReset(int slotIndex) {
    setState(() => _lastUndoneSlotIndex = slotIndex);
    Future.delayed(const Duration(milliseconds: 650), () {
      if (!mounted) return;
      if (_lastUndoneSlotIndex == slotIndex) {
        setState(() => _lastUndoneSlotIndex = null);
      }
    });
  }

  void _playShuffleVisual() {
    setState(() => _isShuffling = true);
    Future.delayed(const Duration(milliseconds: 650), () {
      if (!mounted) return;
      final rnd = Random();
      setState(() => _deckAssignment.shuffle(rnd));
    });
    Future.delayed(const Duration(milliseconds: 1000), () {
      if (!mounted) return;
      setState(() => _isShuffling = false);
      widget.onShuffleVisualComplete?.call();
    });
  }

  void _handleTapSlot(int slotIndex, TarotSpreadCardMeta meta) {
    if (_isShuffling || _pickingSlotIndex != null) return;
    if (widget.canPeek) {
      widget.onPeek(meta);
      return;
    }
    if (!widget.canPick) return;
    // [기존 뽑기 타이밍 보존] 550ms 지연 후 widget.onPick 호출 - 기존
    // OzCardSpreadScroll과 동일한 타이밍/순서를 그대로 유지한다.
    setState(() => _pickingSlotIndex = slotIndex);
    Future.delayed(const Duration(milliseconds: 550), () {
      if (!mounted) return;
      widget.onPick(slotIndex);
      setState(() => _pickingSlotIndex = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final visible = widget.slots.where((s) => !s.isSelected).toList();
    if (visible.isEmpty) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }

    final total = visible.length;
    final rows = (total / _kCols).ceil();

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(_kSidePad, 4, _kSidePad, 24),
      sliver: SliverOpacity(
        opacity: _isShuffling ? 0.35 : 1.0,
        sliver: SliverLayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.crossAxisExtent;
            final cardW = (w - _kGapX * (_kCols - 1)) / _kCols;
            final cardH = cardW / _kCardRatio;

            return SliverList(
              delegate: SliverChildBuilderDelegate((context, row) {
                final start = row * _kCols;
                final count = min(_kCols, total - start);
                return Padding(
                  padding: EdgeInsets.only(
                    bottom: row == rows - 1 ? 0 : _kGapY,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (int c = 0; c < count; c++) ...[
                        if (c > 0) const SizedBox(width: _kGapX),
                        SizedBox(
                          width: cardW,
                          height: cardH,
                          child: Builder(
                            builder: (context) {
                              final index = start + c;
                              final slot = visible[index];
                              final deckIdx =
                                  _deckAssignment[slot.slotIndex % 78] % 78;
                              final meta = tarotSpreadDeck[deckIdx];
                              return _GridSliverTile(
                                key: ValueKey(
                                  'grid-sliver-slot-${slot.slotIndex}',
                                ),
                                meta: meta,
                                appearIndex: index,
                                isPicking: _pickingSlotIndex == slot.slotIndex,
                                isUndoing:
                                    _lastUndoneSlotIndex == slot.slotIndex,
                                revealFront: widget.canPeek,
                                interactive:
                                    (widget.canPick || widget.canPeek) &&
                                    !_isShuffling,
                                onTap: () =>
                                    _handleTapSlot(slot.slotIndex, meta),
                              );
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              }, childCount: rows),
            );
          },
        ),
      ),
    );
  }
}

/// 그리드 안의 카드 1장(앞/뒷면 뒤집기 + 등장 애니메이션).
class _GridSliverTile extends StatefulWidget {
  final TarotSpreadCardMeta meta;
  final int appearIndex;
  final bool isPicking;
  final bool isUndoing;
  final bool revealFront;
  final bool interactive;
  final VoidCallback onTap;

  const _GridSliverTile({
    super.key,
    required this.meta,
    required this.appearIndex,
    required this.isPicking,
    required this.isUndoing,
    required this.revealFront,
    required this.interactive,
    required this.onTap,
  });

  @override
  State<_GridSliverTile> createState() => _GridSliverTileState();
}

class _GridSliverTileState extends State<_GridSliverTile>
    with TickerProviderStateMixin {
  late AnimationController _appearController;
  late AnimationController _flipController;

  @override
  void initState() {
    super.initState();
    _appearController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _flipController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
      value: widget.revealFront ? 1 : 0,
    );
    final delay = min(widget.appearIndex * 14, 700);
    Future.delayed(Duration(milliseconds: delay), () {
      if (mounted) _appearController.forward();
    });
  }

  @override
  void didUpdateWidget(_GridSliverTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.revealFront != oldWidget.revealFront) {
      if (widget.revealFront) {
        _flipController.forward();
      } else {
        _flipController.reverse();
      }
    }
  }

  @override
  void dispose() {
    _appearController.dispose();
    _flipController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget card = AnimatedBuilder(
      animation: _flipController,
      builder: (context, _) {
        final angle = _flipController.value * pi;
        final showFront = angle > pi / 2;
        final transform = Matrix4.identity()
          ..setEntry(3, 2, 0.0015)
          ..rotateY(angle);
        return Transform(
          alignment: Alignment.center,
          transform: transform,
          child: showFront
              ? Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()..rotateY(pi),
                  child: _GridCardFace(front: true, meta: widget.meta),
                )
              : _GridCardFace(front: false, meta: widget.meta),
        );
      },
    );

    card = GestureDetector(
      onTap: widget.interactive ? widget.onTap : null,
      child: card,
    );

    final highlight = widget.isPicking
        ? OzColors.gold.withValues(alpha: 0.9)
        : widget.isUndoing
        ? OzColors.gold.withValues(alpha: 0.6)
        : null;

    return AnimatedBuilder(
      animation: _appearController,
      builder: (context, child) {
        final t = Curves.easeOutBack.transform(_appearController.value);
        final scale = 0.7 + 0.3 * t;
        final opacity = Curves.easeOut.transform(_appearController.value);
        return Opacity(
          opacity: opacity.clamp(0.0, 1.0),
          child: Transform.scale(
            scale: widget.isPicking ? 1.08 : scale,
            child: AnimatedOpacity(
              opacity: widget.isPicking ? 0.0 : 1.0,
              duration: const Duration(milliseconds: 420),
              child: child,
            ),
          ),
        );
      },
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          card,
          if (highlight != null)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    boxShadow: [
                      BoxShadow(color: highlight, blurRadius: 12),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _GridCardFace extends StatelessWidget {
  final bool front;
  final TarotSpreadCardMeta meta;
  const _GridCardFace({required this.front, required this.meta});

  @override
  Widget build(BuildContext context) {
    if (!front) {
      return const OzFaceDownCardArt();
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Container(
        color: const Color(0xFFF4ECD8),
        // [이미지 순차 로딩 버그 수정] 78장이 5열 그리드로 한 번에 깔리는데
        // 각 카드 원본이 수백x수백 해상도라, 디코딩 없이 그냥 그리면
        // 카드들이 한꺼번에 뜨지 않고 디코딩 완료 순서대로 하나씩 "팝"
        // 하며 나타나 보인다 — 실제 표시 폭 기준으로만 디코딩하도록
        // LayoutBuilder + cacheWidth를 적용한다.
        child: LayoutBuilder(
          builder: (context, constraints) => Image.asset(
            tarotCardImagePath(meta.name),
            fit: BoxFit.cover,
            cacheWidth: constraints.maxWidth.isFinite
                ? (constraints.maxWidth *
                          MediaQuery.devicePixelRatioOf(context))
                      .round()
                : null,
            errorBuilder: (_, __, ___) => Center(
              child: Text(
                meta.symbol,
                style: TextStyle(fontSize: 22, color: OzColors.goldDeep),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
