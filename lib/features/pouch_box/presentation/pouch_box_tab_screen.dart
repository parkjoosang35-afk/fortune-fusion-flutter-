import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../theme/lucky_box_tokens.dart';
import '../application/pouch_box_provider.dart';
import '../../wallet/application/wallet_provider.dart';
import 'widgets/pouch_grid_view.dart';
import 'widgets/pouch_navy_background.dart';
import 'widgets/lucky_box_tile.dart';
import 'widgets/pouch_ad_overlay.dart';
import 'widgets/pouch_opening_view.dart';
import 'widgets/pouch_burst_view.dart';
import 'widgets/pouch_result_view.dart';
import 'widgets/gotgan_sheet.dart';
import '../../../theme/app_background.dart';

/// [복주머니 탭 V2] dev-spec.md §1~§3 상태 머신 + 화면 구조를 그대로 구현한
/// 하단바 "복주머니" 탭 메인 화면(PouchBoxTabScreen).
///
/// ```
/// pick(grid) → (탭 선택) → (CTA) → ad → opening → burst → result → pick
/// ```
///
/// [슬롯 선택/오픈 상태는 클라이언트 전용] 서버 API(`pouch_box_model.dart`)에는
/// "몇 번 칸을 선택했는지/어느 칸이 열렸는지"에 대한 필드가 없다(의도적으로
/// 보상 로직과 분리됨). 그래서 "오늘 어느 칸에서 얼마를 받았는지"는 이
/// 화면이 [SharedPreferences]에 04:00 KST 리셋 기준으로 로컬 저장한다.
/// 실제 지급 금액 자체는 여전히 서버 `completeWatch()`가 전적으로 결정한다
/// (dev-spec.md §1 절대원칙2 "보상은 서버가 결정").
enum _Phase { grid, ad, opening, burst, result }

class PouchBoxTabScreen extends StatefulWidget {
  const PouchBoxTabScreen({super.key});

  @override
  State<PouchBoxTabScreen> createState() => _PouchBoxTabScreenState();
}

class _PouchBoxTabScreenState extends State<PouchBoxTabScreen> {
  static const _prefsKey = 'pouch_box.opened_v2';

  _Phase _phase = _Phase.grid;
  bool _starting = false;
  String? _sessionId;
  int _rewardAmount = 0;
  String? _rewardTier;
  int? _balanceAfter;
  int _dailyLeftAfter = 0;

  /// 현재 선택된 타일(§3 "9개 중 직접 고르기"). 다시 탭하면 해제.
  int? _selected;

  /// idx -> 받은 금액(오늘 리워드데이 기준, SharedPreferences 영속화).
  Map<int, int> _opened = {};

  /// 오늘 몇 번째로 연 칸인지 순서를 기억해 결과 화면 "◇ FORTUNE · 01 ◇"에
  /// 사용한다(idx -> 1-based ordinal).
  final Map<int, int> _ordinals = {};

  /// 폭발 원점을 계산하기 위한 타일별 GlobalKey(dev-spec.md §3 "고른 칸
  /// 위치에서 터짐").
  final List<GlobalKey> _tileKeys = List.generate(
    RewardConfig.slots,
    (_) => GlobalKey(),
  );

  Offset? _burstOrigin;

  final ScrollController _scrollController = ScrollController();
  bool _scrolled = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<PouchBoxProvider>().loadState();
      context.read<WalletProvider>().load();
    });
    unawaited(_loadOpenedFromPrefs());
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    final v = _scrollController.offset > LuckyBoxTokens.headerBlurThreshold;
    if (v != _scrolled) setState(() => _scrolled = v);
  }

  // ───────────────────────── 04:00 KST 리워드데이 영속화 ─────────────────

  /// dev-spec.md §1 절대원칙4 "하루 5회 · 04:00 KST 리셋" — 서버 현황
  /// ([PouchBoxProvider.state])과 동일한 리셋 기준을 로컬 저장에도 그대로
  /// 적용한다. KST(UTC+9) 기준 04:00 이전 시각은 "전날"로 취급한다.
  String _currentRewardDayKey() {
    final nowUtc = DateTime.now().toUtc();
    final kst = nowUtc.add(const Duration(hours: 9));
    final rewardDay = kst.hour < RewardConfig.resetHourKst
        ? kst.subtract(const Duration(days: 1))
        : kst;
    return '${rewardDay.year.toString().padLeft(4, '0')}-'
        '${rewardDay.month.toString().padLeft(2, '0')}-'
        '${rewardDay.day.toString().padLeft(2, '0')}';
  }

  Future<void> _loadOpenedFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null) return;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      if (decoded['day'] != _currentRewardDayKey()) {
        // 리워드데이가 바뀜(04:00 KST 경과) — 로컬 기록도 함께 리셋.
        await prefs.remove(_prefsKey);
        return;
      }
      final openedJson = decoded['opened'] as Map<String, dynamic>? ?? {};
      final ordinalsJson = decoded['ordinals'] as Map<String, dynamic>? ?? {};
      if (!mounted) return;
      setState(() {
        _opened = openedJson.map(
          (k, v) => MapEntry(int.parse(k), v as int),
        );
        _ordinals
          ..clear()
          ..addAll(
            ordinalsJson.map((k, v) => MapEntry(int.parse(k), v as int)),
          );
      });
    } catch (_) {
      // 손상된 데이터는 무시하고 빈 상태로 둔다(서버 state가 진실 공급원).
    }
  }

  Future<void> _persistOpened() async {
    final prefs = await SharedPreferences.getInstance();
    final payload = jsonEncode({
      'day': _currentRewardDayKey(),
      'opened': _opened.map((k, v) => MapEntry('$k', v)),
      'ordinals': _ordinals.map((k, v) => MapEntry('$k', v)),
    });
    await prefs.setString(_prefsKey, payload);
  }

  // ───────────────────────── 타일 선택/상태 매핑 ─────────────────────────

  PouchTileState _tileStateOf(int i) {
    if (_opened.containsKey(i)) return PouchTileState.opened;
    if (_selected == i) {
      return _phase == _Phase.opening
          ? PouchTileState.opening
          : PouchTileState.selected;
    }
    if (_dailyDone) return PouchTileState.locked;
    return PouchTileState.idle;
  }

  bool get _dailyDone => _opened.length >= RewardConfig.dailyLimit;

  void _onTapTile(int i) {
    if (_phase != _Phase.grid) return;
    if (_dailyDone) return;
    if (_opened.containsKey(i)) return;
    setState(() => _selected = _selected == i ? null : i);
  }

  // ───────────────────────── 상태 머신 ─────────────────────────

  Future<void> _onTapOpenCta() async {
    if (_starting || _selected == null || _dailyDone) return;
    setState(() => _starting = true);
    final result = await context.read<PouchBoxProvider>().startWatch();
    if (!mounted) return;
    setState(() => _starting = false);
    if (!result.success) {
      _showSnack(result.errorMessage ?? '지금은 열 수 없어요.');
      context.read<PouchBoxProvider>().loadState();
      return;
    }
    _sessionId = result.data!.sessionId;
    setState(() => _phase = _Phase.ad);
  }

  void _onAdCompleted(int watchSeconds) {
    if (!mounted) return;
    setState(() => _phase = _Phase.opening);
    unawaited(_completeOnServer(watchSeconds));
  }

  Future<void>? _pendingComplete;

  Future<void> _completeOnServer(int watchSeconds) async {
    if (_sessionId == null) return;
    final future = context.read<PouchBoxProvider>().completeWatch(
      sessionId: _sessionId!,
      watchSeconds: watchSeconds,
    );
    _pendingComplete = future.then((result) {
      if (!mounted) return;
      if (!result.success) {
        _rewardAmount = 0;
        _rewardTier = null;
        _balanceAfter = null;
        _dailyLeftAfter = context.read<PouchBoxProvider>().dailyLeft;
        _showSnack(result.errorMessage ?? '보상 지급에 실패했어요.');
        setState(() => _phase = _Phase.grid);
        return;
      }
      final reward = result.data!;
      _rewardAmount = reward.rewardAmount;
      _rewardTier = reward.rewardTier;
      _balanceAfter = reward.balance;
      _dailyLeftAfter = reward.dailyLeft;
      unawaited(context.read<WalletProvider>().load());
    });
  }

  void _onAdCancelled() {
    if (!mounted) return;
    setState(() => _phase = _Phase.grid);
  }

  void _onAdFailed() {
    if (!mounted) return;
    _showSnack('광고를 불러오지 못했어요. 잠시 후 다시 시도해주세요.');
    setState(() => _phase = _Phase.grid);
  }

  Future<void> _onOpeningSettle() async {
    if (_pendingComplete != null) {
      await _pendingComplete;
    }
    if (!mounted) return;
    if (_phase != _Phase.opening) return; // 이미 grid로 되돌아간 경우(실패)

    // dev-spec.md §3 "폭발이 고른 칸 위치에서 시작" — 선택된 타일의 화면
    // 좌표를 폭발 원점으로 캡처한다.
    _burstOrigin = _captureSelectedTileOrigin();

    if (_rewardTier == 'jackpot') {
      HapticFeedback.heavyImpact();
    } else {
      HapticFeedback.mediumImpact();
    }

    // 선택한 칸을 "연 칸"으로 즉시 기록(연출상 burst 진입 시점에 반영해
    // 그리드 아래 타일이 바로 opened 상태로 보이도록).
    if (_selected != null) {
      final idx = _selected!;
      setState(() {
        _opened[idx] = _rewardAmount;
        _ordinals[idx] = _opened.length;
      });
      unawaited(_persistOpened());
    }

    setState(() => _phase = _Phase.burst);
  }

  Offset? _captureSelectedTileOrigin() {
    if (_selected == null) return null;
    final key = _tileKeys[_selected!];
    final renderObject = key.currentContext?.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.attached) return null;
    final size = renderObject.size;
    final topLeft = renderObject.localToGlobal(Offset.zero);
    return topLeft + Offset(size.width / 2, size.height / 2);
  }

  void _onBurstSettle() {
    if (!mounted) return;
    setState(() => _phase = _Phase.result);
  }

  void _onResultDone() {
    if (!mounted) return;
    setState(() {
      _phase = _Phase.grid;
      _selected = null;
    });
    context.read<PouchBoxProvider>().loadState();
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  /// dev-spec.md §3-3/§10 "폭발 파티클 수 = min(240, 40 + 보상×2)".
  int _particleCountFor(int rewardAmount) {
    if (_rewardTier == 'jackpot') return RewardConfig.particlesMax;
    return RewardConfig.particleCountForReward(rewardAmount);
  }

  /// dev-spec.md §3 뒤로가기: 선택 중이면 해제, 아니면 그리드로만 복귀
  /// (하단 탭 자체이므로 이 화면에서 앱이 종료/탭 전환되지 않게 흡수한다).
  void _handleBack() {
    if (_phase != _Phase.grid) {
      setState(() => _phase = _Phase.grid);
      return;
    }
    if (_selected != null) {
      setState(() => _selected = null);
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final usedCount = _opened.length;
    final dailyLeft = RewardConfig.dailyLimit - usedCount;
    final pouchState = context.watch<PouchBoxProvider>().state;
    final reasonLabel = pouchState.reasonLabel;

    return PopScope(
      canPop: _phase == _Phase.grid && _selected == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        backgroundColor: AppBackground.base,
        body: Stack(
          children: [
            const PouchNavyBackground(),
            NotificationListener<ScrollNotification>(
              onNotification: (n) {
                return false;
              },
              child: SingleChildScrollView(
                controller: _scrollController,
                padding: EdgeInsets.only(
                  top: MediaQuery.paddingOf(context).top + 60,
                  bottom: LuckyBoxTokens.scrollBottomPadding,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: LuckyBoxTokens.contentMaxWidth,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: LuckyBoxTokens.sidePadding,
                      ),
                      child: PouchGridView(
                        onTapTile: _onTapTile,
                        tileStateOf: _tileStateOf,
                        opened: _opened,
                        tileKeys: _tileKeys,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: PouchHeader(
                scrolled: _scrolled,
                onBack: _handleBack,
                // [복주머니 탭 V3] dev-spec.md §0 항목3(P0) "곳간 배너 삭제 →
                // 잔액 pill 탭 시 곳간 바텀시트" — 삭제된 _GotganBanner의
                // onTap을 여기로 옮겨 연결한다.
                onBalanceTap: () => showGotganSheet(context),
              ),
            ),
            if (_phase == _Phase.grid)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: PouchCta(
                  hasSelection: _selected != null,
                  done: _dailyDone,
                  loading: _starting,
                  reasonLabel: reasonLabel,
                  onTap: _onTapOpenCta,
                ),
              ),
            if (_phase == _Phase.ad)
              PouchAdOverlay(
                onCompleted: _onAdCompleted,
                onCancelled: _onAdCancelled,
                onFailed: _onAdFailed,
              ),
            if (_phase == _Phase.opening)
              ColoredBox(
                color: LuckyBoxTokens.bgSoft,
                child: PouchOpeningView(onSettle: _onOpeningSettle),
              ),
            if (_phase == _Phase.burst)
              ColoredBox(
                color: LuckyBoxTokens.bgSoft,
                child: PouchBurstView(
                  particleCount: _particleCountFor(_rewardAmount),
                  isJackpot: _rewardTier == 'jackpot',
                  origin: _burstOrigin,
                  onSettle: _onBurstSettle,
                ),
              ),
            if (_phase == _Phase.result)
              ColoredBox(
                color: LuckyBoxTokens.bgBase,
                child: PouchResultView(
                  balance:
                      _balanceAfter ?? context.watch<WalletProvider>().balance,
                  rewardAmount: _rewardAmount,
                  isJackpot: _rewardTier == 'jackpot',
                  dailyLeft: _dailyLeftAfter.clamp(0, RewardConfig.dailyLimit) ==
                          0
                      ? dailyLeft.clamp(0, RewardConfig.dailyLimit)
                      : _dailyLeftAfter,
                  openedOrdinal:
                      _selected != null && _ordinals.containsKey(_selected)
                      ? _ordinals[_selected]!
                      : usedCount,
                  onDone: _onResultDone,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
