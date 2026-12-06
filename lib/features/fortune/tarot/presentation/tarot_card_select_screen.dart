import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/widgets/app_dialog.dart';
import '../../../pass/presentation/pass_gate_helper.dart';
import '../../../result_access/domain/result_access_model.dart';
import '../../../result_access/presentation/result_access_gate_sheet.dart';
import '../application/tarot_audio_controller.dart';
import '../application/tarot_provider.dart';
import '../application/tarot_session_controller.dart';
import 'oz/oz_theme.dart';
import 'oz/tarot_spread_deck.dart';
import 'oz/widgets/oz_background.dart';
import 'oz/widgets/oz_card_grid_sliver.dart';
import 'oz/widgets/oz_card_peek_modal.dart';
import 'oz/widgets/oz_card_spread.dart' show OzFaceDownCardArt;
import 'oz/widgets/oz_frame_divider.dart';
import 'oz/widgets/oz_primary_button.dart';
import 'oz/widgets/oz_reset_confirm_dialog.dart';
import 'oz/widgets/oz_reveal_ritual_overlay.dart';
import 'oz/widgets/oz_topbar.dart';
import '../../../../theme/app_background.dart';

/// 선택 가능 장수에 따른 한글 수량 표현(1→'한 장', 3→'세 장', 5→'다섯 장').
/// 헤더 블록/하단 독 양쪽에서 공유하는 순수 유틸 함수.
String _countWord(int n) {
  switch (n) {
    case 1:
      return '한 장';
    case 3:
      return '세 장';
    case 5:
      return '다섯 장';
    default:
      return '$n장';
  }
}

/// [타로 카드뽑기 화면 디자인 핸드오프 매핑 · T1 → 2026.12 재이식] 카드 선택 화면.
///
/// [2026.12 "디자인대로 다시" 재작업] 1차 작업에서는 `03_oz_tarot_draw_screen.dart`의
/// 그리드(5열 스크롤)만 기존 Column 레이아웃에 끼워 넣어, 옛 고정
/// 타이틀 블록 · `OzPickedSlots`/`OzToolButton` 툴바 · 하단의 고아가 된
/// `OzMysticOrbInline`이 그대로 남아 핸드오프 디자인과 달랐다(사용자 피드백:
/// "왜 디자인을 준대로 안했어?"). 이번에는 핸드오프의 실제 화면 구조
/// (고정 상단바 + 스크롤에 따라 미니 슬롯으로 접히는 헤더 + `CustomScrollView`
/// 그리드 + 화면 하단에 고정된 독(dock) 형태의 CTA)를 그대로 이식한다.
///
/// [핵심 원칙 - 절대 변경 금지] 실제로 "뽑힌" N장의 정체는 이 화면이 결정
/// 하지 않는다. [TarotSessionController]가 관리하는 [TarotFaceDownSlot]은
/// 여전히 "선택 여부"만 담은 빈 슬롯이고, 서버가 [reveal] 단계에서 정/역
/// 방향과 실제 카드를 확정한다. 화면에 뒤집혀 보이는 나머지 카드들의
/// 이름/키워드는 순수 진열 장식이며, 사용자가 뽑은 슬롯은 리딩을
/// 시작하기 전까지 끝까지 뒷면으로 유지된다(스펙 §5.3 원칙). 핸드오프
/// 원본은 "다 고르면 전체 카드가 앞면으로 뒤집힌다"는 로컬 연출을 포함
/// 하지만, 거기서도 "내가 고른 카드" 슬롯만은 이 원칙에 따라 계속
/// 뒷면으로 유지하도록 의도적으로 구현을 다르게 한다(아래 `_DrawPickSlot`
/// 참고) — 고른 카드 외 나머지 카드가 장식용으로 앞면 공개되는 것은
/// 기존에도 `canPeek` 로직으로 이미 구현되어 있던 동작이라 그대로 둔다.
class TarotCardSelectScreen extends StatefulWidget {
  const TarotCardSelectScreen({super.key});

  @override
  State<TarotCardSelectScreen> createState() => _TarotCardSelectScreenState();
}

class _TarotCardSelectScreenState extends State<TarotCardSelectScreen> {
  bool _navigatedToLoading = false;
  int _shuffleSignal = 0;
  bool _isShuffling = false;
  TarotSpreadCardMeta? _peekMeta;
  bool _showResetConfirm = false;

  // [2026.12 핸드오프 재이식 - 스티키 헤더 + 스윕 자동 스크롤] 아래 4개
  // 필드는 모두 순수 시각 연출 상태다. 카드 선택/서버 호출 로직과는
  // 전혀 무관하며, [TarotSessionController]의 상태 전이에 관여하지 않는다.
  final ScrollController _scroll = ScrollController();
  final GlobalKey _slotsKey = GlobalKey();
  bool _compactTopbar = false;
  bool _sweeping = false;
  int _sweepToken = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _startShuffle());
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _startShuffle() {
    final controller = context.read<TarotSessionController>();
    if (controller.state.status == TarotSessionStatus.questionReady) {
      controller.beginShuffle();
      context.read<TarotAudioController>().playShuffle();
      setState(() {
        _isShuffling = true;
        _shuffleSignal++;
      });
    }
  }

  /// [디자인 스펙 §5.5 4단계 셔플] 진열대 자체의 셔플 연출이 끝났을 때
  /// 호출된다. 최초 진입 시(`shuffling` 상태)에는 이 콜백이 곧
  /// [TarotSessionController.shuffleFinished]를 호출해 `selectingCards`
  /// 상태로 전이시킨다. 사용자가 "카드 섞기" 버튼을 눌러 재생하는 경우는
  /// 이미 `selectingCards`/`cardsChosen` 상태이므로 이 조건에 걸리지 않고
  /// 그냥 시각 효과로만 끝난다.
  ///
  /// [2026.12 핸드오프 재이식 - 진입 스윕] 최초 셔플이 끝나 카드 선택이
  /// 가능해진 그 순간에만, 핸드오프가 묘사한 "덱 전체를 한 번 훑어
  /// 보여주는" 자동 스크롤을 추가로 시작한다. 이 호출은 순수 시각
  /// 연출이고 상태 전이 호출(`shuffleFinished()`)의 순서/조건은 그대로다.
  void _onShuffleVisualComplete() {
    if (!mounted) return;
    setState(() => _isShuffling = false);
    final controller = context.read<TarotSessionController>();
    if (controller.state.status == TarotSessionStatus.shuffling) {
      controller.shuffleFinished();
      Future.delayed(const Duration(milliseconds: 400), () {
        if (mounted) _sweep();
      });
    }
  }

  void _replaySuffleVisual() {
    context.read<TarotAudioController>().playShuffle();
    setState(() {
      _isShuffling = true;
      _shuffleSignal++;
    });
  }

  void _handlePick(int slotIndex) {
    context.read<TarotAudioController>().playCardTap();
    context.read<TarotSessionController>().selectSlot(slotIndex);
  }

  void _handlePeek(TarotSpreadCardMeta meta) {
    context.read<TarotAudioController>().playUiTap();
    setState(() => _peekMeta = meta);
  }

  void _handleUndo() {
    context.read<TarotAudioController>().playUiTap();
    context.read<TarotSessionController>().undoLastSelection();
  }

  void _handleResetConfirmed() {
    setState(() => _showResetConfirm = false);
    context.read<TarotSessionController>().resetSelection();
    Future.delayed(const Duration(milliseconds: 50), () {
      if (!mounted) return;
      _replaySuffleVisual();
    });
  }

  // ─── [2026.12 핸드오프 재이식 - 스윕 자동 스크롤] ────────────────────
  // 아래 세 메서드는 `03_oz_tarot_draw_screen.dart`의 `_sweep`/`_stopSweep`/
  // `_onScroll`을 그대로 이식한 것으로, 전부 순수 시각 연출이다. 카드
  // 선택/뽑기/결제/서버 호출 로직에는 전혀 관여하지 않는다.
  Future<void> _sweep() async {
    if (!_scroll.hasClients) return;
    final token = ++_sweepToken;
    final max = _scroll.position.maxScrollExtent;
    if (max <= 0) return;
    if (mounted) setState(() => _sweeping = true);
    try {
      await _scroll.animateTo(
        max,
        duration: const Duration(milliseconds: 2600),
        curve: Curves.easeInOutCubic,
      );
      if (token != _sweepToken) return;
      await Future.delayed(const Duration(milliseconds: 400));
      if (token != _sweepToken) return;
      await _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 1800),
        curve: Curves.easeInOutCubic,
      );
    } catch (_) {
      // 사용자 스크롤/위젯 해제 등으로 중단됨 - 정상 흐름.
    }
    if (mounted && token == _sweepToken) setState(() => _sweeping = false);
  }

  void _stopSweep() {
    if (!_sweeping) return;
    _sweepToken++;
    if (_scroll.hasClients) _scroll.jumpTo(_scroll.offset);
    setState(() => _sweeping = false);
  }

  void _onScroll() {
    final ctx = _slotsKey.currentContext;
    if (ctx == null) return;
    final box = ctx.findRenderObject();
    if (box is! RenderBox || !box.attached) return;
    final bottom = box.localToGlobal(Offset.zero).dy + box.size.height;
    final compact = bottom < 120; // 상단바 높이 근처로 내려오면 미니 슬롯 표시
    if (compact != _compactTopbar) setState(() => _compactTopbar = compact);
  }

  Future<void> _onRevealPressed() async {
    final session = context.read<TarotSessionController>();
    final tarotProvider = context.read<TarotProvider>();

    // [결과보기 통합 권한 시스템 v1.0, §6/§8.5] 카테고리 탐색·질문 입력·
    // 카드 선택까지는 자유 이용(P1/P2)이므로 게이트 없이 진행하고, "리딩
    // 시작하기" 버튼(=곧 결과보기로 이어지는 지점)을 누른 이 시점에만
    // 3택 게이트를 띄운다. [§7 예외] 타로는 뽑힌 카드 슬롯이 세션
    // 메모리에만 있고 디스크에 영속화되지 않으므로(카드 뒷면 상태),
    // 쿠팡 이동으로 프로세스가 kill되면 세션이 소실된다 — face/palm과
    // 동일하게 쿠팡 복원 대상에서 제외한다(사용자가 카드를 다시 뽑아야
    // 함, 의도된 제약).
    final categoryLabel = session.state.category?.label ?? '타로';
    final beginResult = await showResultAccessGateSheet(
      context,
      contentType: 'tarot',
      categoryKey: 'tarot',
      contentTitle: categoryLabel,
      returnRoute: '/ai-fortune/tarot/question',
    );
    if (!mounted || beginResult == null) return;

    context.read<TarotAudioController>().playRevealImpact();
    await session.reveal(
      tarotProvider,
      paymentMethod: beginResult.paymentMethod.code,
      transactionId: beginResult.transactionId,
    );
    if (!mounted) return;
    if (session.state.status == TarotSessionStatus.resultReady &&
        !_navigatedToLoading) {
      _navigatedToLoading = true;
      Navigator.of(context).pushReplacementNamed('/ai-fortune/tarot/loading');
      return;
    }
    // [프리패스 카테고리 제한 안내 버그 수정] 카드를 다 고르고 실제 서버에
    // 요청을 보낸 이 시점에야 "오늘 이 프리패스로 이용할 수 있는 횟수를
    // 모두 사용했습니다" 같은 카테고리별 제한 초과가 확인되는 경우, 일반
    // 오류(OOPS) 전체화면 대신 다른 운세 카테고리와 동일한 안내
    // 다이얼로그([showCategoryLimitReachedSheet])를 보여주고 이전 화면으로
    // 돌아간다.
    final state = session.state;
    if (state.status == TarotSessionStatus.error &&
        state.errorReason == 'CATEGORY_LIMIT_REACHED') {
      final title = state.category?.label ?? '타로';
      await showCategoryLimitReachedSheet(
        context,
        categoryTitle: title,
        message: state.errorMessage,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      return;
    }
    // [자유질문 무관 텍스트 리딩 생성 버그 수정] 서버가 질문 자체를 부적절하다고
    // 판단해 거부한 경우(INVALID_QUESTION)는 "다시 시도하기"로 같은 질문을
    // 재전송해도 계속 동일하게 거부된다(질문 내용 자체가 원인이므로). 따라서
    // 일반 오류(OOPS) 화면 대신 안내 다이얼로그를 보여준 뒤 질문 입력 화면으로
    // 돌아가 사용자가 질문을 고쳐 쓰도록 한다.
    if (state.status == TarotSessionStatus.error &&
        state.errorReason == 'INVALID_QUESTION') {
      await showAppInfoDialog(
        context,
        title: '질문을 다시 입력해주세요',
        message: state.errorMessage ?? '타로로 궁금한 내용을 질문해주세요.',
        confirmLabel: '질문 다시 쓰기',
      );
      if (!mounted) return;
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<TarotSessionController>();
    final audio = context.watch<TarotAudioController>();
    final state = session.state;
    final selected = state.selectedSlotIndexes.length;
    final required = state.requiredCardCount;
    final complete = state.status == TarotSessionStatus.cardsChosen;
    final revealing = state.status == TarotSessionStatus.revealing;
    final topInset = MediaQuery.of(context).padding.top;

    return Scaffold(
      backgroundColor: AppBackground.base,
      body: Stack(
        children: [
          const OzBackground(),
          if (state.status == TarotSessionStatus.error)
            SafeArea(
              child: Column(
                children: [
                  OzTopbar(
                    title: state.category?.label ?? '카드를 골라주세요',
                    onBack: () => Navigator.of(context).pop(),
                    actions: [
                      OzTopbarIconButton(
                        icon: audio.muted
                            ? Icons.volume_off_rounded
                            : Icons.volume_up_rounded,
                        tooltip: audio.muted ? '소리 켜기' : '소리 끄기',
                        onTap: () => audio.toggleMute(),
                      ),
                    ],
                  ),
                  Expanded(child: _ErrorView(state: state)),
                ],
              ),
            )
          else ...[
            // ─── 스크롤 영역(상단바 고정 + 헤더 + 78장 그리드) ───
            Listener(
              onPointerDown: (_) => _stopSweep(),
              child: NotificationListener<UserScrollNotification>(
                onNotification: (_) {
                  _stopSweep();
                  return false;
                },
                child: CustomScrollView(
                  controller: _scroll,
                  slivers: [
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: _DrawTopbarDelegate(
                        title: state.category?.label ?? '카드를 골라주세요',
                        topInset: topInset,
                        compact: _compactTopbar,
                        need: required,
                        picked: selected,
                        muted: audio.muted,
                        onBack: () => Navigator.of(context).pop(),
                        onSound: () => audio.toggleMute(),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: _DrawHeaderBlock(
                        state: state,
                        selected: selected,
                        required: required,
                        complete: complete,
                        slotsKey: _slotsKey,
                        isShuffling: _isShuffling,
                        onShuffle: _replaySuffleVisual,
                        onReshuffleRequest: () =>
                            setState(() => _showResetConfirm = true),
                        onUndo: _handleUndo,
                      ),
                    ),
                    OzCardGridSliver(
                      slots: state.deckSlots,
                      canPick:
                          state.status == TarotSessionStatus.selectingCards &&
                          !_isShuffling,
                      canPeek: complete,
                      onPick: _handlePick,
                      onPeek: _handlePeek,
                      shuffleSignal: _shuffleSignal,
                      onShuffleVisualComplete: _onShuffleVisualComplete,
                    ),
                    const SliverToBoxAdapter(
                      child: SizedBox(height: _kDockSpace),
                    ),
                  ],
                ),
              ),
            ),

            // ─── 셔플 중 안내 ───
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

            // ─── 스윕(자동 훑어보기) 안내 ───
            Positioned(
              left: 0,
              right: 0,
              bottom: _kDockSpace - 4,
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: _sweeping ? 1 : 0,
                  duration: const Duration(milliseconds: 400),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: OzColors.bgDeep.withValues(alpha: 0.78),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: OzColors.line),
                      ),
                      child: Text(
                        '✦ 덱 전체를 펼쳐 보이는 중 · 터치하면 멈춰요',
                        style: TextStyle(
                          fontFamily: 'GowunBatang',
                          fontSize: 12,
                          color: OzColors.muted,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // ─── 하단 고정 독 ───
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _DrawDock(
                selected: selected,
                required: required,
                complete: complete,
                revealing: revealing,
                onPressed: complete ? _onRevealPressed : null,
              ),
            ),
          ],
          if (_peekMeta != null)
            OzCardPeekModal(
              meta: _peekMeta!,
              onClose: () => setState(() => _peekMeta = null),
            ),
          if (_showResetConfirm)
            OzResetConfirmDialog(
              pickedCount: selected,
              onCancel: () => setState(() => _showResetConfirm = false),
              onConfirm: _handleResetConfirmed,
            ),
          // ["리딩 시작하기" 대기 연출 개선 - 2026-11] API 호출을 기다리는
          // [TarotSessionStatus.revealing] 동안 버튼 안의 작은 스피너만
          // 보이던 것을, 전체화면 리추얼 오버레이로 덮어 더 멋지게
          // 보이도록 한다. 순수 시각 레이어이며 _onRevealPressed의 호출
          // 순서/네비게이션 타이밍은 전혀 바꾸지 않는다.
          if (revealing) const OzRevealRitualOverlay(),
        ],
      ),
    );
  }
}

/// 하단 고정 독에 가려지지 않도록 그리드 아래 남겨둘 여백.
const double _kDockSpace = 196.0;

class _ErrorView extends StatelessWidget {
  final TarotSessionState state;
  const _ErrorView({required this.state});

  /// [결과보기 통합 권한 시스템 v1.0, §8.6] "다시 시도하기"는 최초 시도에서
  /// 이미 결제→환불이 끝난 상태이므로, 재시도 역시 §6 게이트를 다시 띄워
  /// 새 결제를 확정한 뒤에만 서버에 요청을 보낸다. 게이트 없이 곧바로
  /// retryReveal()을 호출하면 서버가 paymentMethod/transactionId 누락을
  /// 보고 레거시(무료) 경로로 빠지는 결제 우회 버그가 생긴다.
  Future<void> _handleRetry(BuildContext context) async {
    final session = context.read<TarotSessionController>();
    final categoryLabel = session.state.category?.label ?? '타로';
    final beginResult = await showResultAccessGateSheet(
      context,
      contentType: 'tarot',
      categoryKey: 'tarot',
      contentTitle: categoryLabel,
      returnRoute: '/ai-fortune/tarot/question',
    );
    if (!context.mounted || beginResult == null) return;
    await session.retryReveal(
      context.read<TarotProvider>(),
      paymentMethod: beginResult.paymentMethod.code,
      transactionId: beginResult.transactionId,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: OzTokens.spaceLg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 40,
              color: OzColors.faint,
            ),
            const SizedBox(height: OzTokens.spaceMd),
            Text(
              state.errorMessage ?? '타로 리딩에 실패했습니다.',
              textAlign: TextAlign.center,
              style: OzTypography.body(),
            ),
            const SizedBox(height: OzTokens.spaceLg),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: OzColors.gold,
                side: BorderSide(color: OzColors.gold.withValues(alpha: 0.6)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(OzTokens.radiusPill),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: OzTokens.spaceXl,
                  vertical: OzTokens.spaceSm,
                ),
              ),
              onPressed: () => _handleRetry(context),
              child: const Text('다시 시도하기'),
            ),
          ],
        ),
      ),
    );
  }
}

/// [2026.12 핸드오프 재이식] 스크롤 영역 맨 위에 오는 헤더 블록 -
/// eyebrow 라벨 · 타이틀 · "뽑은 카드" 슬롯 행 · 보조 버튼 3개 ·
/// "◆ N장 · 전체 덱 ◆" 구분선. `03_oz_tarot_draw_screen.dart`의
/// `_buildHeader`에 대응한다.
class _DrawHeaderBlock extends StatelessWidget {
  final TarotSessionState state;
  final int selected;
  final int required;
  final bool complete;
  final GlobalKey slotsKey;
  final bool isShuffling;
  final VoidCallback onShuffle;
  final VoidCallback onReshuffleRequest;
  final VoidCallback onUndo;

  const _DrawHeaderBlock({
    required this.state,
    required this.selected,
    required this.required,
    required this.complete,
    required this.slotsKey,
    required this.isShuffling,
    required this.onShuffle,
    required this.onReshuffleRequest,
    required this.onUndo,
  });

  String _eyebrow() {
    switch (state.status) {
      case TarotSessionStatus.shuffling:
        return '카드 섞는 중';
      case TarotSessionStatus.selectingCards:
        return '카드 고르기';
      case TarotSessionStatus.cardsChosen:
        return '준비 완료';
      case TarotSessionStatus.revealing:
        return '리딩 준비 중';
      default:
        return '준비하는 중';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPickingStage =
        state.status == TarotSessionStatus.selectingCards ||
        state.status == TarotSessionStatus.cardsChosen;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
      child: Column(
        children: [
          Text(_eyebrow(), style: OzTypography.koreanLabel()),
          const SizedBox(height: 10),
          if (isPickingStage)
            Text.rich(
              TextSpan(
                children: [
                  const TextSpan(text: '마음이 이끄는 카드\n'),
                  TextSpan(
                    text: _countWord(required),
                    style: TextStyle(color: OzColors.gold),
                  ),
                  TextSpan(text: complete ? '이 모였어요' : '을 골라주세요'),
                ],
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'NotoSerifKR',
                fontWeight: FontWeight.w900,
                fontSize: 21,
                height: 1.35,
                letterSpacing: -0.5,
                color: OzColors.fg,
              ),
            )
          else
            Text(
              state.status == TarotSessionStatus.shuffling
                  ? '카드를 섞고 있어요...'
                  : '카드의 기운을 읽는 중...',
              textAlign: TextAlign.center,
              style: OzTypography.sectionTitle(fontSize: 18),
            ),
          const SizedBox(height: 18),
          Row(
            key: slotsKey,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (int i = 0; i < required; i++) ...[
                if (i > 0) const SizedBox(width: 9),
                _DrawPickSlot(index: i, filled: i < selected, w: 48, h: 76),
              ],
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _DrawActionPill(
                label: '⤮ 카드 섞기',
                enabled:
                    !isShuffling &&
                    state.status != TarotSessionStatus.revealing,
                onTap: onShuffle,
              ),
              const SizedBox(width: 7),
              _DrawActionPill(
                label: '↻ 다시 뽑기',
                enabled: selected > 0 && !isShuffling,
                onTap: onReshuffleRequest,
              ),
              const SizedBox(width: 7),
              _DrawActionPill(
                label: complete ? '↶ 다시 고르기' : '↶ 되돌리기',
                enabled: selected > 0 && !isShuffling,
                onTap: onUndo,
              ),
            ],
          ),
          const SizedBox(height: 4),
          OzFrameDivider(
            child: Text(
              '78장 · 전체 덱',
              style: OzTypography.koreanLabel(
                fontSize: 11,
                color: OzColors.gold.withValues(alpha: 0.65),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 상단 "뽑은 카드" 슬롯 1칸(큰 헤더용 48×76 / 압축 상단바용 22×34
/// 양쪽에서 재사용). CSS 대응: `03_oz_tarot_draw_screen.dart`의 `_Slot`.
///
/// [§5.3 원칙 고수] 핸드오프 원본의 `_Slot`은 reveal 단계에서
/// `showFront`가 true면 카드 앞면을 보여주지만, 이 앱에서는 사용자가
/// 고른 카드의 실제 정체가 서버 [reveal] 호출 전까지 절대 공개되지
/// 않아야 하므로 이 슬롯은 항상 뒷면([OzFaceDownCardArt])만 그린다.
class _DrawPickSlot extends StatelessWidget {
  final int index;
  final bool filled;
  final double w;
  final double h;
  const _DrawPickSlot({
    required this.index,
    required this.filled,
    required this.w,
    required this.h,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 500),
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: filled ? null : OzColors.card,
        borderRadius: BorderRadius.circular(w > 30 ? 7 : 3),
        border: Border.all(
          color: filled ? OzColors.gold : OzColors.gold.withValues(alpha: 0.42),
        ),
        boxShadow: filled
            ? [BoxShadow(color: OzColors.gold.withValues(alpha: 0.3), blurRadius: 16)]
            : null,
      ),
      clipBehavior: Clip.hardEdge,
      alignment: Alignment.center,
      child: !filled
          ? Text(
              '${index + 1}',
              style: TextStyle(
                fontFamily: 'IBMPlexMono',
                fontSize: w > 30 ? 13 : 9,
                color: OzColors.gold.withValues(alpha: 0.65),
              ),
            )
          : Stack(
              children: [
                const Positioned.fill(child: OzFaceDownCardArt()),
                if (w > 30)
                  Positioned(
                    bottom: 1,
                    right: 1,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 3,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Text(
                        '${index + 1}',
                        style: TextStyle(
                          color: OzColors.gold,
                          fontSize: 8,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'serif',
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

/// 보조 버튼(한 줄 고정 필 형태). CSS 대응: `_ActionPill`.
class _DrawActionPill extends StatelessWidget {
  final String label;
  final bool enabled;
  final VoidCallback onTap;
  const _DrawActionPill({
    required this.label,
    required this.onTap,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.35,
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          decoration: BoxDecoration(
            color: OzColors.card,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: OzColors.line),
          ),
          child: Text(
            label,
            maxLines: 1,
            softWrap: false,
            style: OzTypography.koreanLabel(fontSize: 11.5, color: OzColors.fg),
          ),
        ),
      ),
    );
  }
}

/// 고정 상단바(스크롤 전: 뒤로가기/제목/소리, 스크롤 시: 미니 슬롯 행이
/// 추가로 펼쳐짐). CSS 대응: `_TopbarDelegate`.
class _DrawTopbarDelegate extends SliverPersistentHeaderDelegate {
  final String title;
  final double topInset;
  final bool compact;
  final int need;
  final int picked;
  final bool muted;
  final VoidCallback onBack;
  final VoidCallback onSound;

  _DrawTopbarDelegate({
    required this.title,
    required this.topInset,
    required this.compact,
    required this.need,
    required this.picked,
    required this.muted,
    required this.onBack,
    required this.onSound,
  });

  static const double _bar = 48.0;
  static const double _mini = 44.0;

  @override
  double get minExtent => topInset + _bar + (compact ? _mini : 0);
  @override
  double get maxExtent => minExtent;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    // [RenderFlex 1px 오버플로 방지] BoxDecoration.border는 자동으로
    // decoration padding을 만들어 자식 레이아웃 공간을 줄이므로, 고정
    // 높이(minExtent==maxExtent) 컨테이너에서는 border 대신 Stack 위에
    // 얇은 선을 겹쳐 그린다(레이아웃 공간을 전혀 차지하지 않음).
    return Container(
      padding: EdgeInsets.only(top: topInset),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [OzColors.topbar, OzColors.bgMid.withValues(alpha: 0.8)],
        ),
      ),
      child: Stack(
        children: [
          _buildColumn(),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: compact ? 1 : 0,
                duration: const Duration(milliseconds: 200),
                child: Container(height: 1, color: OzColors.line),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildColumn() {
    return Column(
      children: [
          SizedBox(
            height: _bar,
            child: Row(
              children: [
                IconButton(
                  onPressed: onBack,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 40,
                    minHeight: 40,
                  ),
                  icon: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    color: OzColors.fg,
                    size: 18,
                  ),
                ),
                Expanded(
                  child: Text(
                    title,
                    overflow: TextOverflow.ellipsis,
                    style: OzTypography.sectionTitle(fontSize: 17),
                  ),
                ),
                IconButton(
                  onPressed: onSound,
                  icon: Icon(
                    muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                    color: OzColors.fg,
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
          AnimatedOpacity(
            opacity: compact ? 1 : 0,
            duration: const Duration(milliseconds: 500),
            child: compact
                ? SizedBox(
                    height: _mini,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (int i = 0; i < need; i++) ...[
                          if (i > 0) const SizedBox(width: 6),
                          _DrawPickSlot(
                            index: i,
                            filled: i < picked,
                            w: 22,
                            h: 34,
                          ),
                        ],
                        const SizedBox(width: 10),
                        Text(
                          '$picked/$need',
                          style: TextStyle(
                            fontFamily: 'IBMPlexMono',
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: OzColors.gold,
                          ),
                        ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      );
  }

  @override
  bool shouldRebuild(covariant _DrawTopbarDelegate old) =>
      old.compact != compact ||
      old.picked != picked ||
      old.title != title ||
      old.muted != muted;
}

/// 화면 하단에 고정되는 독(dock) - 그라디언트 페이드 + 진행 힌트 +
/// 처음부터 골드인 CTA 버튼. CSS 대응: `_buildDock`.
///
/// [2026.12.06 핸드오프 §4 - CTA 버튼은 처음부터 골드] 기존
/// [OzPrimaryButton]을 `forceGoldVisual: true`로 재사용한다 - 버튼은
/// 항상 골드로 보이고 라벨/탭 가능 여부만 단계별로 바뀐다(탭 가능
/// 여부 자체는 변경 없음 - onPressed는 여전히 complete일 때만 전달).
class _DrawDock extends StatelessWidget {
  final int selected;
  final int required;
  final bool complete;
  final bool revealing;
  final VoidCallback? onPressed;

  const _DrawDock({
    required this.selected,
    required this.required,
    required this.complete,
    required this.revealing,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final countKo = _countWord(required);
    final hint = revealing
        ? '카드의 기운을 깨우는 중이에요'
        : complete
        ? '$countKo이 모였어요 · 곧 리딩이 시작돼요'
        : '깊은 숨을 쉬고 마음을 비워요';

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 44, 16, 0),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            OzColors.bgDeep.withValues(alpha: 0),
            OzColors.bgDeep.withValues(alpha: 0.9),
            OzColors.bgDeep,
          ],
          stops: const [0, 0.3, 0.6],
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: OzColors.line),
                  ),
                  child: Text(
                    '☾',
                    style: TextStyle(fontSize: 11, color: OzColors.gold),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    hint,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'GowunBatang',
                      fontSize: 12,
                      color: OzColors.muted,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$selected/$required',
                  style: TextStyle(
                    fontFamily: 'IBMPlexMono',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: OzColors.gold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            OzPrimaryButton(
              label: complete
                  ? '리딩 시작하기 ✦'
                  : '${required - selected}장 더 골라주세요',
              loading: revealing,
              onPressed: onPressed,
              forceGoldVisual: true,
              trailingIcon: complete ? Icons.auto_awesome_rounded : null,
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}
