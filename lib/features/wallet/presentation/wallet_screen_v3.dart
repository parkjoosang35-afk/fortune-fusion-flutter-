import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../fortune_ad/application/fortune_ad_provider.dart';
import '../../fortune_ad/domain/fortune_ad_model.dart';
import '../../fortune_ad/presentation/fortune_ad_watch_dialog_v3.dart';
import '../../mypage/presentation/theme/mypage_v3_icons.dart';
import '../../mypage/presentation/theme/mypage_v3_theme.dart';
import '../../mypage/presentation/theme/mypage_v3_widgets.dart';
import '../../pouch_pay/presentation/pouch_store_screen.dart';
import '../application/wallet_provider.dart';
import '../domain/point_history_model.dart';

/// [마이페이지 v3 리뉴얼 — S03 복주머니 지갑]
///
/// `design_handoff_mypage_v3.zip` README §4 S03 스펙(금색 메달 히어로 74px
/// 잔액 + 140초 회전 원 장식 / 금색 광고 카드(빛 효과) / 쿠폰 카드(하드섀도) /
/// [전체·적립·사용] 탭 + 날짜별 내역)에 따른 신규 화면이다. 직전 "미니멀
/// (한지 크림)" 버전(`wallet_minimal_screen.dart`)을 대체하며, 기존 파일은
/// 프로젝트 관례에 따라 삭제하지 않고 유지한다. `/reward/wallet` 라우트만
/// 이 화면을 가리키도록 교체한다.
///
/// [곳간 버튼 재배치 — my_screen_v3.dart QuickActions 축소분 복원]
/// v3 README S01 QuickActions는 버튼 2개(내역 보기/광고 보고 받기)만
/// 명시하여 기존 3번째 버튼("곳간에서 복주머니 담기")이 빠질 뻔했으나,
/// "기능 1:1 유지" 원칙에 따라 README가 이미 "지갑 › 적립/사용 내역"을
/// 언급한 이 지갑 화면(S03)의 광고/쿠폰 카드 영역 아래에 재배치한다 —
/// 로직(PouchStoreScreen 이동)은 기존과 완전히 동일하다.
class WalletScreenV3 extends StatefulWidget {
  const WalletScreenV3({super.key});

  @override
  State<WalletScreenV3> createState() => _WalletScreenV3State();
}

enum _LedgerFilter { all, earn, spend }

class _WalletScreenV3State extends State<WalletScreenV3>
    with SingleTickerProviderStateMixin {
  _LedgerFilter _filter = _LedgerFilter.all;
  late final AnimationController _ringController;
  final ScrollController _scrollController = ScrollController();
  bool _stuck = false;

  @override
  void initState() {
    super.initState();
    // README §4-S03: "260px 원 장식 140초 회전".
    _ringController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 140),
    )..repeat();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<WalletProvider>().load();
      context.read<FortuneAdProvider>().load();
    });
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _ringController.dispose();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    // README §2 "스크롤 반응: 서브는 8px".
    final stuck = _scrollController.offset > 8;
    if (stuck != _stuck) setState(() => _stuck = stuck);
  }

  Future<void> _refresh() => context.read<WalletProvider>().load();

  List<PointHistoryModel> _filterHistory(
    List<PointHistoryModel> source,
    _LedgerFilter filter,
  ) {
    switch (filter) {
      case _LedgerFilter.all:
        return source;
      case _LedgerFilter.earn:
        return source.where((e) => e.type == PointHistoryType.earn).toList();
      case _LedgerFilter.spend:
        return source.where((e) => e.type == PointHistoryType.spend).toList();
    }
  }

  List<_DateGroup> _groupByDate(List<PointHistoryModel> items) {
    final Map<String, List<PointHistoryModel>> map = {};
    final List<String> order = [];
    for (final item in items) {
      final key =
          '${item.createdAt.year}.${item.createdAt.month.toString().padLeft(2, '0')}.${item.createdAt.day.toString().padLeft(2, '0')}';
      if (!map.containsKey(key)) {
        map[key] = [];
        order.add(key);
      }
      map[key]!.add(item);
    }
    return order.map((key) {
      final d = map[key]!.first.createdAt;
      final label =
          '${d.year} · ${d.month.toString().padLeft(2, '0')} · ${d.day.toString().padLeft(2, '0')}';
      return _DateGroup(label: label, items: map[key]!);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final wallet = context.watch<WalletProvider>();
    final adProvider = context.watch<FortuneAdProvider>();
    final filtered = _filterHistory(wallet.history, _filter);
    final grouped = _groupByDate(filtered);

    return Scaffold(
      backgroundColor: MpV3Colors.bgBottom,
      body: MpV3Background(
        child: Stack(
          children: [
            SafeArea(
              bottom: false,
              child: RefreshIndicator(
                color: MpV3Colors.gold,
                backgroundColor: MpV3Colors.bgMid,
                onRefresh: _refresh,
                child: ListView(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(
                    MpV3Spacing.subX,
                    56,
                    MpV3Spacing.subX,
                    130,
                  ),
                  children: [
                    _Hero(
                      balance: wallet.balance,
                      isLoading: wallet.isLoading,
                      ringController: _ringController,
                    ),
                    const SizedBox(height: 28),
                    const Text('복주머니 더 받기', style: MpV3TextStyles.cardTitle),
                    const SizedBox(height: 10),
                    _EarnAdCard(ads: adProvider.ads),
                    const SizedBox(height: 14),
                    const _EarnCouponCard(),
                    const SizedBox(height: 14),
                    // [곳간 버튼 재배치] 기존 my_screen.dart 3번째 버튼을
                    // 그대로 가져온 위치 — S03 지갑 화면의 "더 받기" 섹션.
                    const _StoreEntryCard(),
                    const SizedBox(height: 16),
                    Center(
                      child: TextButton(
                        onPressed: () => Navigator.of(context).pushNamed('/shrine'),
                        child: const Text(
                          '복주머니 사용하러 가기 ›',
                          style: TextStyle(
                            fontFamily: MpV3Fonts.ui,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: MpV3Colors.ink2,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    _LedgerFilterChips(
                      value: _filter,
                      onChanged: (f) => setState(() => _filter = f),
                    ),
                    const SizedBox(height: 14),
                    if (filtered.isEmpty)
                      const _LedgerEmptyState()
                    else
                      for (final group in grouped) ...[
                        _DateGroupLabel(label: group.label),
                        const SizedBox(height: 8),
                        for (final item in group.items) _LedgerTile(item: item),
                        const SizedBox(height: 6),
                      ],
                  ],
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: MpV3AppHeader(
                title: '복주머니 지갑',
                stuck: _stuck,
                onBack: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DateGroup {
  const _DateGroup({required this.label, required this.items});
  final String label;
  final List<PointHistoryModel> items;
}

/// README §4-S03 히어로: 56px 금색 메달(`pouch` 28px, 바깥 6px 금빛 링) +
/// 74px/900 잔액(금빛 글자 그림자) + 260px 원 장식 140초 회전.
class _Hero extends StatelessWidget {
  const _Hero({
    required this.balance,
    required this.isLoading,
    required this.ringController,
  });

  final int balance;
  final bool isLoading;
  final AnimationController ringController;

  String _comma(int value) {
    final str = value.toString();
    final buffer = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      if (i > 0 && (str.length - i) % 3 == 0) buffer.write(',');
      buffer.write(str[i]);
    }
    return buffer.toString();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 18, 0, 10),
      child: Center(
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedBuilder(
              animation: ringController,
              builder: (context, child) {
                return Transform.rotate(
                  angle: ringController.value * 2 * math.pi,
                  child: child,
                );
              },
              child: SizedBox(
                width: 260,
                height: 260,
                child: CustomPaint(painter: _OrbitRingPainter()),
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: MpV3Colors.goldGrad,
                    boxShadow: MpV3Shadows.gold,
                  ),
                  padding: const EdgeInsets.all(6),
                  child: Container(
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [Color(0xFF2B4482), Color(0xFF101D42)],
                      ),
                    ),
                    alignment: Alignment.center,
                    child: const MpV3Icon('pouch', size: 28, color: MpV3Colors.gold2),
                  ),
                ),
                const SizedBox(height: 14),
                isLoading
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: SizedBox(
                          width: 32,
                          height: 32,
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            color: MpV3Colors.gold,
                          ),
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            _comma(balance),
                            style: MpV3TextStyles.walletNumber.copyWith(
                              shadows: const [
                                Shadow(color: Color(0x80D9B45A), blurRadius: 22),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Text(
                            '개',
                            style: TextStyle(
                              fontFamily: MpV3Fonts.ui,
                              fontWeight: FontWeight.w700,
                              fontSize: 20,
                              color: MpV3Colors.gold2,
                            ),
                          ),
                        ],
                      ),
                const SizedBox(height: 6),
                const Text('보유 중인 복주머니', style: MpV3TextStyles.caption),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _OrbitRingPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final r in [0.5, 0.72, 0.95]) {
      paint.color = MpV3Colors.gold.withValues(alpha: 0.14);
      canvas.drawCircle(center, size.width / 2 * r, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _OrbitRingPainter oldDelegate) => false;
}

/// README §4-S03 광고 카드 — 금색 그라데이션, +3, '무료' 배지, 빛이 스치는
/// 효과 3.6초 반복. 관리자가 등록한 광고(복수 가능)를 순회해 카드를
/// 반복 렌더링한다.
class _EarnAdCard extends StatefulWidget {
  const _EarnAdCard({required this.ads});
  final List<FortuneAdModel> ads;

  @override
  State<_EarnAdCard> createState() => _EarnAdCardState();
}

class _EarnAdCardState extends State<_EarnAdCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shineController;

  @override
  void initState() {
    super.initState();
    _shineController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    )..repeat();
  }

  @override
  void dispose() {
    _shineController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.ads.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      children: [
        for (int i = 0; i < widget.ads.length; i++) ...[
          _buildCard(context, widget.ads[i]),
          if (i != widget.ads.length - 1) const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _buildCard(BuildContext context, FortuneAdModel ad) {
    final reachedLimit = !ad.watchable && ad.todayRemainingCount <= 0;

    return GestureDetector(
      onTap: ad.watchable ? () => _watchAd(context, ad) : null,
      child: Opacity(
        opacity: reachedLimit ? 0.5 : 1.0,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(MpV3Radius.panel),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment(-0.8, -1),
                end: Alignment(0.8, 1),
                colors: [
                  Color(0xFFF6DC94),
                  Color(0xFFD9B45A),
                  Color(0xFFB48A3A),
                ],
                stops: [0.0, 0.55, 1.0],
              ),
              boxShadow: MpV3Shadows.earn,
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // shine 대각선 하이라이트 애니메이션(40~80% 구간 동안 지나감).
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: _shineController,
                    builder: (context, child) {
                      final t = _shineController.value;
                      double shineX;
                      if (t < 0.4 || t > 0.8) {
                        shineX = -2.0;
                      } else {
                        shineX = ((t - 0.4) / 0.4) * 3.0 - 1.5;
                      }
                      return ClipRect(
                        child: Align(
                          alignment: Alignment(shineX, 0),
                          widthFactor: 0.35,
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Colors.white.withValues(alpha: 0.0),
                                  Colors.white.withValues(alpha: 0.35),
                                  Colors.white.withValues(alpha: 0.0),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: MpV3Colors.bgTop,
                        borderRadius: BorderRadius.circular(15),
                      ),
                      alignment: Alignment.center,
                      child: const MpV3Icon('play', size: 24, color: MpV3Colors.gold2),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '광고 보고 복주머니 받기',
                            style: TextStyle(
                              fontFamily: MpV3Fonts.ui,
                              fontWeight: FontWeight.w800,
                              fontSize: 17,
                              color: MpV3Colors.onGold,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            reachedLimit
                                ? '오늘은 모두 받았어요 · 내일 다시 만나요'
                                : '${ad.watchSeconds}초 광고 시청 · 하루 ${ad.perUserDailyLimit}번까지',
                            style: const TextStyle(
                              fontFamily: MpV3Fonts.ui,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                              color: Color(0xCC14203F),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    reachedLimit
                        ? const Icon(
                            Icons.check_rounded,
                            color: MpV3Colors.onGold,
                            size: 28,
                          )
                        : Text(
                            '+${ad.rewardAmount}',
                            style: const TextStyle(
                              fontFamily: MpV3Fonts.ui,
                              fontWeight: FontWeight.w900,
                              fontSize: 32,
                              color: MpV3Colors.onGold,
                            ),
                          ),
                  ],
                ),
                if (!reachedLimit)
                  Positioned(
                    top: -6,
                    right: -2,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: MpV3Colors.bgTop,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        '무료',
                        style: TextStyle(
                          fontFamily: MpV3Fonts.ui,
                          fontWeight: FontWeight.w800,
                          fontSize: 10,
                          color: MpV3Colors.gold2,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // S04(복주머니 광고 시트) v3 리스킨 다이얼로그를 호출한다. 상태머신
  // (AdMob SDK 전체화면 광고 포함)·서버 지급 로직은 원본
  // `FortuneAdWatchDialog`와 동일하고, 스킨만 v3 Midnight Navy+Gold로
  // 교체했다(`fortune_ad_watch_dialog_v3.dart` 참고).
  Future<void> _watchAd(BuildContext context, FortuneAdModel ad) async {
    final walletProvider = context.read<WalletProvider>();
    final adProvider = context.read<FortuneAdProvider>();
    final result = await FortuneAdWatchDialogV3.show(context, ad: ad);
    if (!context.mounted) return;

    switch (result.outcome) {
      case FortuneAdWatchOutcome.granted:
        await walletProvider.load();
        await adProvider.refreshStatus(ad);
        if (context.mounted) {
          showMpV3Toast(context, '복주머니가 열렸습니다! +${result.grantedAmount}개');
        }
        break;
      case FortuneAdWatchOutcome.cancelled:
        break;
      case FortuneAdWatchOutcome.failed:
        if (context.mounted) {
          showMpV3Toast(context, result.errorMessage ?? '보상 지급에 실패했습니다.');
        }
        break;
    }
  }
}

/// README §4-S03 쿠폰 카드 — 1.5px 금색 테두리 + 하드섀도(`4px 4px 0
/// #a8843a`, 누르면 1px로 줄고 3px 밀림).
class _EarnCouponCard extends StatefulWidget {
  const _EarnCouponCard();

  @override
  State<_EarnCouponCard> createState() => _EarnCouponCardState();
}

class _EarnCouponCardState extends State<_EarnCouponCard> {
  bool _pressed = false;

  void _navigate(BuildContext context) {
    Navigator.of(context).pushNamed('/reward/coupon/scan');
  }

  @override
  Widget build(BuildContext context) {
    final offset = _pressed ? const Offset(1, 1) : const Offset(4, 4);
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) => setState(() => _pressed = false),
      onTap: () => _navigate(context),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        transform: Matrix4.translationValues(
          _pressed ? 3 : 0,
          _pressed ? 3 : 0,
          0,
        ),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: const Color(0xE60E1A3A),
          border: Border.all(color: MpV3Colors.gold, width: 1.5),
          borderRadius: BorderRadius.circular(MpV3Radius.panel),
          boxShadow: [
            BoxShadow(color: MpV3Colors.gold3, offset: offset),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: const Color(0x24D9B45A),
                borderRadius: BorderRadius.circular(15),
              ),
              alignment: Alignment.center,
              child: const MpV3Icon('ticket', size: 22, color: MpV3Colors.gold2),
            ),
            const SizedBox(width: 14),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('쿠폰 등록하기', style: MpV3TextStyles.cardTitle),
                  SizedBox(height: 4),
                  Text(
                    '받은 쿠폰 코드 입력 · QR 스캔',
                    style: TextStyle(
                      fontFamily: MpV3Fonts.ui,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                      color: MpV3Colors.ink3,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: MpV3Colors.gold,
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Text(
                '등록 ›',
                style: TextStyle(
                  fontFamily: MpV3Fonts.ui,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                  color: MpV3Colors.onGold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// [곳간 버튼 재배치] 기존 `my_screen.dart`의 "곳간에서 복주머니 담기 ›"
/// 버튼(`PouchStoreScreen` 이동)을 동일한 로직으로 지갑 화면에 재배치한
/// 카드. v3 디자인 스펙에 명시된 컴포넌트는 아니지만, 쿠폰 카드와 같은
/// surface 톤(`MpV3Panel`)으로 디자인 언어를 맞췄다.
class _StoreEntryCard extends StatelessWidget {
  const _StoreEntryCard();

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(MpV3Radius.panel),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const PouchStoreScreen()),
      ),
      child: MpV3Panel(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: MpV3Colors.tileBg,
                borderRadius: BorderRadius.circular(15),
              ),
              alignment: Alignment.center,
              child: const MpV3Icon('gift', size: 22, color: MpV3Colors.gold),
            ),
            const SizedBox(width: 14),
            const Expanded(
              child: Text(
                '곳간에서 복주머니 담기',
                style: MpV3TextStyles.row,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const MpV3Icon('chevR', size: 16, color: MpV3Colors.ink3),
          ],
        ),
      ),
    );
  }
}

/// README §4-S03 탭 [전체/적립/사용] — 선택된 탭 금색 배경.
class _LedgerFilterChips extends StatelessWidget {
  const _LedgerFilterChips({required this.value, required this.onChanged});

  final _LedgerFilter value;
  final ValueChanged<_LedgerFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _chip('전체', _LedgerFilter.all),
        const SizedBox(width: 8),
        _chip('적립', _LedgerFilter.earn),
        const SizedBox(width: 8),
        _chip('사용', _LedgerFilter.spend),
      ],
    );
  }

  Widget _chip(String label, _LedgerFilter filter) {
    final selected = value == filter;
    return GestureDetector(
      onTap: () => onChanged(filter),
      child: AnimatedContainer(
        duration: MpV3Motion.durUi,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          gradient: selected ? MpV3Colors.goldGrad : null,
          color: selected ? null : MpV3Colors.surface,
          borderRadius: BorderRadius.circular(999),
          border: selected
              ? null
              : Border.all(color: MpV3Colors.surfaceBd, width: 1),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: MpV3Fonts.ui,
            fontWeight: FontWeight.w700,
            fontSize: 13,
            color: selected ? MpV3Colors.onGold : MpV3Colors.ink2,
          ),
        ),
      ),
    );
  }
}

class _DateGroupLabel extends StatelessWidget {
  const _DateGroupLabel({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4, top: 6),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: MpV3Fonts.mono,
          fontWeight: FontWeight.w500,
          fontSize: 10,
          letterSpacing: 2.5,
          color: MpV3Colors.ink3,
        ),
      ),
    );
  }
}

/// README §4-S03 원장 행: 36px 아이콘 + 제목 + 시간 + 금액(적립 gold2,
/// 사용 ink2).
class _LedgerTile extends StatelessWidget {
  const _LedgerTile({required this.item});
  final PointHistoryModel item;

  @override
  Widget build(BuildContext context) {
    final isEarn = item.type == PointHistoryType.earn;
    final timeLabel =
        '${item.createdAt.hour.toString().padLeft(2, '0')}:${item.createdAt.minute.toString().padLeft(2, '0')}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: isEarn ? const Color(0x24D9B45A) : const Color(0x0DFFECBE),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: MpV3Icon(
              isEarn ? 'sparkle' : 'pouch',
              size: 17,
              color: isEarn ? MpV3Colors.gold2 : MpV3Colors.ink3,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.reason,
                  style: MpV3TextStyles.row.copyWith(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  timeLabel,
                  style: const TextStyle(
                    fontFamily: MpV3Fonts.ui,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                    color: MpV3Colors.ink3,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '${isEarn ? '+' : '-'}${item.amount}',
            style: TextStyle(
              fontFamily: MpV3Fonts.ui,
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: isEarn ? MpV3Colors.gold2 : MpV3Colors.ink2,
            ),
          ),
        ],
      ),
    );
  }
}

class _LedgerEmptyState extends StatelessWidget {
  const _LedgerEmptyState();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          MpV3Icon('calendar', size: 36, color: MpV3Colors.ink3),
          SizedBox(height: 10),
          Text('아직 복주머니 내역이 없어요', style: MpV3TextStyles.caption),
        ],
      ),
    );
  }
}
