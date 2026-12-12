import 'dart:math';
import 'package:flutter/material.dart';

import '../../../application/tarot_session_controller.dart';
import '../../../domain/tarot_card_assets.dart';
import '../oz_theme.dart';
import '../tarot_spread_deck.dart';
import 'oz_card_spread.dart' show OzFaceDownCardArt;

/// [2026.12.06 핸드오프 - 타로 카드뽑기 반응형 스크롤 레이아웃] 78장을
/// 5열 세로 스크롤 그리드로 보여주는 신규 진열대.
///
/// 기존 [OzCardSpread](7행 비례축소, 스크롤 없음)를 대체하되, 그 파일은
/// 삭제하지 않고 보존한다(프로젝트 컨벤션). 이 위젯은 [OzCardSpread]와
/// **완전히 동일한 public API**(slots/canPick/canPeek/onPick/onPeek/
/// shuffleSignal/onShuffleVisualComplete)를 가지므로
/// `tarot_card_select_screen.dart`는 이 위젯으로 교체만 하면 되고,
/// [TarotSessionController]/결제 게이트/에러 처리 등 다른 로직은 단
/// 한 줄도 바뀌지 않는다.
///
/// 레이아웃 수치는 핸드오프 README의 "레이아웃 숫자표"를 따른다: 5열,
/// 가로 간격 9px, 세로 간격 12px, 좌우 패딩 16px, 카드 비율 1:1.62.
///
/// 카드 정체(진짜로 뽑힌 카드가 무엇인지)는 이 위젯이 절대 결정하지
/// 않는다. [slots]는 "선택 여부"만 담은 [TarotFaceDownSlot] 목록이고,
/// 화면에 보이는 이름/키워드는 [tarotSpreadDeck]의 순수 장식용 레이블이다
/// (§5.3 원칙 - OzCardSpread와 동일).
class OzCardSpreadScroll extends StatefulWidget {
  final List<TarotFaceDownSlot> slots;
  final bool canPick;
  final bool canPeek;
  final ValueChanged<int> onPick;
  final ValueChanged<TarotSpreadCardMeta> onPeek;
  final int shuffleSignal;
  final VoidCallback? onShuffleVisualComplete;

  const OzCardSpreadScroll({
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
  State<OzCardSpreadScroll> createState() => _OzCardSpreadScrollState();
}

class _OzCardSpreadScrollState extends State<OzCardSpreadScroll> {
  static const int _kCols = 5;
  static const double _kGapX = 9.0;
  static const double _kGapY = 12.0;
  static const double _kCardRatio = 1 / 1.62;

  bool _isShuffling = false;
  int? _pickingSlotIndex;
  int? _lastUndoneSlotIndex;
  List<TarotFaceDownSlot> _prevSlots = const [];

  /// slotIndex → tarotSpreadDeck 인덱스(셔플 버튼으로만 바뀌는 장식 매핑).
  late List<int> _deckAssignment;

  // [카드 탭 확대 연출] OzCardSpread와 동일하게, 실제 선택 로직과는
  // 분리된 순수 시각 효과.
  int? _zoomSlotIndex;

  @override
  void initState() {
    super.initState();
    _deckAssignment = List.generate(78, (i) => i);
    _prevSlots = widget.slots;
  }

  @override
  void didUpdateWidget(OzCardSpreadScroll oldWidget) {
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
    // [기존 뽑기 타이밍 보존] 550ms 지연 후 widget.onPick 호출 — 기존
    // OzCardSpread와 동일한 타이밍/순서를 그대로 유지한다.
    setState(() {
      _pickingSlotIndex = slotIndex;
      _zoomSlotIndex = slotIndex;
    });
    Future.delayed(const Duration(milliseconds: 550), () {
      if (!mounted) return;
      widget.onPick(slotIndex);
      setState(() => _pickingSlotIndex = null);
    });
    Future.delayed(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      setState(() => _zoomSlotIndex = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final visible = widget.slots.where((s) => !s.isSelected).toList();
    if (visible.isEmpty) return const SizedBox.shrink();

    return Stack(
      children: [
        AnimatedOpacity(
          opacity: _isShuffling ? 0.35 : 1.0,
          duration: const Duration(milliseconds: 320),
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: _kCols,
              crossAxisSpacing: _kGapX,
              mainAxisSpacing: _kGapY,
              childAspectRatio: _kCardRatio,
            ),
            itemCount: visible.length,
            itemBuilder: (context, index) {
              final slot = visible[index];
              final deckIdx = _deckAssignment[slot.slotIndex % 78] % 78;
              final meta = tarotSpreadDeck[deckIdx];
              return _ScrollSpreadTile(
                key: ValueKey('spread-scroll-slot-${slot.slotIndex}'),
                meta: meta,
                appearIndex: index,
                isPicking: _pickingSlotIndex == slot.slotIndex,
                isUndoing: _lastUndoneSlotIndex == slot.slotIndex,
                revealFront: widget.canPeek,
                interactive:
                    (widget.canPick || widget.canPeek) && !_isShuffling,
                onTap: () => _handleTapSlot(slot.slotIndex, meta),
              );
            },
          ),
        ),
        if (_isShuffling)
          Positioned.fill(
            child: IgnorePointer(
              child: Center(
                child: Text(
                  '✦ 카드를 섞고 있어요 ✦',
                  style: OzTypography.koreanLabel(
                    fontSize: 13,
                    color: OzColors.gold,
                  ),
                ),
              ),
            ),
          ),
        if (_zoomSlotIndex != null) _buildZoomOverlay(),
      ],
    );
  }

  Widget _buildZoomOverlay() {
    return Positioned.fill(
      child: IgnorePointer(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.0, end: 1.0),
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutBack,
          builder: (context, t, _) {
            return Container(
              color: Colors.black.withValues(alpha: 0.4 * t.clamp(0.0, 1.0)),
              alignment: Alignment.center,
              child: Transform.scale(
                scale: 0.5 + 0.5 * t.clamp(0.0, 1.0),
                child: Opacity(
                  opacity: t.clamp(0.0, 1.0),
                  child: Container(
                    width: 132,
                    height: 198,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      gradient: OzColors.cardGemGradient,
                      border: Border.all(color: OzColors.gold, width: 1.5),
                      boxShadow: [
                        BoxShadow(
                          color: OzColors.gold.withValues(alpha: 0.45),
                          blurRadius: 24,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '✨',
                      style: TextStyle(
                        fontSize: 40,
                        color: OzColors.gold.withValues(alpha: 0.9),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// 그리드 안에서 카드 1장(앞/뒷면 뒤집기 + 등장 + 선택 하이라이트).
class _ScrollSpreadTile extends StatefulWidget {
  final TarotSpreadCardMeta meta;
  final int appearIndex;
  final bool isPicking;
  final bool isUndoing;
  final bool revealFront;
  final bool interactive;
  final VoidCallback onTap;

  const _ScrollSpreadTile({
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
  State<_ScrollSpreadTile> createState() => _ScrollSpreadTileState();
}

class _ScrollSpreadTileState extends State<_ScrollSpreadTile>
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
  void didUpdateWidget(_ScrollSpreadTile oldWidget) {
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
                  child: _ScrollCardFace(front: true, meta: widget.meta),
                )
              : _ScrollCardFace(front: false, meta: widget.meta),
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
                    borderRadius: BorderRadius.circular(4),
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

class _ScrollCardFace extends StatelessWidget {
  final bool front;
  final TarotSpreadCardMeta meta;
  const _ScrollCardFace({required this.front, required this.meta});

  @override
  Widget build(BuildContext context) {
    if (!front) {
      return const OzFaceDownCardArt();
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: Container(
        color: const Color(0xFFF4ECD8),
        // [이미지 순차 로딩 버그 수정] 실제 표시 폭 기준으로만 디코딩.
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
