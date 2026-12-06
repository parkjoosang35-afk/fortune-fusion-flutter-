// [S5 복주머니 결제] 곳간(Store) 화면 — design_handoff_pouch_payment
// PayStore.jsx `StoreScreen` 1:1 포팅. 한번담기(팩)/매달받기(구독) 2탭,
// 선택한 상품으로 체크아웃 화면을 여는 하단 고정 CTA.
//
// [2026-12-06 수정 핸드오프 — 곳간 QA 12항목 반영] "곳간 QA - 디자인 vs
// 구현.html"이 지적한 12개 항목(그중 5개 필수) 중 "한번 담기" 탭(PacksPanel)
// 관련 전부를 design_files/PayStore.jsx `StoreHero`/`PackRow`/
// `StoreBottomBar` 1:1로 다시 포팅한다:
//   #2(필수) 잔액 히어로 — 정적 마법진 + PouchMark(ex MiniPouchIcon) 96px +
//            라벨 + 34px 세리프 잔액 숫자를 헤더 아래 새 섹션으로 추가.
//   #3(권장) "얼마나 담아둘까요" 섹션 제목 + 우측 "1개·₩10" 보조문구 추가.
//   #4(필수) 단일 아이콘 → 티어별 1~3개로 늘어나는 PouchStack.
//   #5(필수) 타이포 위계 반전 — 이름을 muted 작게, 총수량을 세리프 900
//            19~22px로 크게, 그 아래 "기본 + 덤 보너스"를 따로.
//   #6(필수) 쉼표 포맷(₩10,000 · 1,150개) + 원 suffix 제거(₩ prefix만).
//   #7(권장) 가격 위에 작은 "+15%" 골드 배지.
//   #8(선택) 라디오(○/◉) → 다이아몬드(◇/◆).
//   #9(권장) 추천 패키지 카드에 골드 보더 + 상단 글로우 + 숫자 확대(22px).
//   #10(필수) 하단 바 — 왼쪽 선택 요약("한 꾸러미 / 1,150개") + 오른쪽 골드
//            버튼에 가격 포함("₩10,000 담기").
//   #12(필수) 3-폰트 체계(NotoSerifKR=제목/숫자, GowunBatang=이름/버튼,
//            Pretendard=라벨/가격) 전 구간 적용.
// 구독(매달 받기) 탭은 이번 QA 문서의 대상이 아니므로 그대로 둔다.
//
// [재화 절대 원칙] 이 화면은 잔액을 직접 보유하지 않는다 — 상단 잔액 표시는
// 항상 LuckPouchProvider.balance를 그대로 구독해서 보여준다. 실제 지급은
// PouchCheckoutScreen → PouchPayService.buyPack/buySubscription에서만 발생한다.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';

import '../../../core/router/main_bottom_nav_bar.dart';
import '../../luckpouch/application/luck_pouch_provider.dart';
import '../application/pouch_pay_service.dart';
import '../domain/pouch_pay_catalog.dart';
import '../domain/pouch_pay_models.dart';
import 'pouch_checkout_screen.dart';
import 'pouch_navy_theme.dart';
import '../../../theme/app_background.dart';

final NumberFormat _krNumber = NumberFormat('#,###');

/// PayComponents.jsx `num()` 1:1 — 쉼표 구분 정수.
String _num(int n) => _krNumber.format(n);

/// PayComponents.jsx `won()` 1:1 — ₩ prefix, "원" suffix 없음.
String _won(int n) => '₩${_krNumber.format(n)}';

class PouchStoreScreen extends StatefulWidget {
  const PouchStoreScreen({super.key});

  @override
  State<PouchStoreScreen> createState() => _PouchStoreScreenState();
}

class _PouchStoreScreenState extends State<PouchStoreScreen> {
  int _tab = 0; // 0: 한번담기(팩), 1: 매달받기(구독)
  String _billing = 'month'; // 구독탭 전용: month | year
  PouchPack? _selPack;
  PouchSubTier? _selSub;

  @override
  void initState() {
    super.initState();
    _selPack = kPouchPacks[3]; // 가장 많이 담아요 기본 선택
    _selSub = kPouchSubs[1]; // 정성 기본 선택
    // [초심/정성/신통 구독 실결제 연동 — 2026-11-27] 곳간 화면이 열릴
    // 때마다 서버의 진짜 구독 상태로 "구독중" 배지를 맞춘다 — 마이페이지→
    // 구독에서 해지했거나 서버가 만료 처리한 경우 로컬 캐시가 낡아 두 화면이
    // 어긋나는 문제를 막는다(PouchPayService.syncSubscriptionFromServer).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<PouchPayService>().syncSubscriptionFromServer();
    });
  }

  @override
  Widget build(BuildContext context) {
    final balance = context.watch<LuckPouchProvider>().balance;
    final pay = context.watch<PouchPayService>();
    final activeSub = pay.activeSubscription;

    return Scaffold(
      backgroundColor: AppBackground.base,
      body: PouchResponsiveShell(
        child: Stack(
          children: [
            const Positioned.fill(child: PouchNavyBackground()),
            SafeArea(
              bottom: false,
              child: Column(
                children: [
                  _header(context),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 150),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _hero(balance, activeSub),
                          const SizedBox(height: 22),
                          _tabs(),
                          const SizedBox(height: 20),
                          _tab == 0
                              ? _packsPanel(activeSub)
                              : _subsPanel(activeSub),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _bottomBar(context, activeSub),
                  const MainBottomNavBar(currentIndex: 2),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── 상단 제목줄 — QA #1: ← 곳간 → 센터 "복주머니 곳간" → ⋯ ──
  Widget _header(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          PouchBackButton(
            identifier: 'pouch_store_back',
            onTap: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: Center(
              child: Text(
                '복주머니 곳간',
                style: PouchNavyText.title(
                  16,
                  w: FontWeight.w900,
                ).copyWith(fontFamily: 'NotoSerifKR', letterSpacing: -0.3),
              ),
            ),
          ),
          Semantics(
            identifier: 'pouch_store_menu',
            button: true,
            child: SizedBox(
              width: 36,
              height: 36,
              child: Center(
                child: Text(
                  '⋯',
                  style: PouchNavyText.body(
                    18,
                    color: PouchNavy.fg,
                  ).copyWith(height: 1),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── 잔액 영역(히어로) — QA #2 필수: StoreHero 1:1 ──
  Widget _hero(int balance, PouchSubscriptionState? activeSub) {
    return SizedBox(
      height: 236,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          // 정적 마법진(회전 없음) — README §6 애니메이션 제거 지침.
          Positioned(
            top: 6,
            child: _StaticSigil(size: 210, opacity: 0.42, color: PouchNavy.glow),
          ),
          Positioned(
            top: 44,
            child: _PouchMark(size: 96),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '지금 담긴 복주머니',
                  style: PouchNavyText.label(10.5).copyWith(
                    letterSpacing: 0.04 * 10.5,
                    color: PouchNavy.muted,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      _num(balance),
                      style: const TextStyle(
                        fontFamily: 'NotoSerifKR',
                        fontWeight: FontWeight.w900,
                        fontSize: 34,
                        letterSpacing: -0.03 * 34,
                        color: PouchNavy.fg,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '개',
                      style: PouchNavyText.body(
                        14,
                        color: PouchNavy.muted,
                      ).copyWith(fontFamily: 'GowunBatang'),
                    ),
                  ],
                ),
                if (activeSub != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: PouchNavy.card,
                      border: Border.all(color: PouchNavy.line),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          activeSub.tier.hanja,
                          style: const TextStyle(
                            fontFamily: 'NotoSerifKR',
                            fontWeight: FontWeight.w900,
                            fontSize: 11,
                            color: PouchNavy.glow,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${activeSub.tier.name} 구독 중 · 다음 결제일 +'
                          '${_num(pouchSubGrant(activeSub.tier))}개',
                          style: PouchNavyText.body(
                            11,
                            color: PouchNavy.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabs() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: PouchNavy.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: PouchNavy.line),
      ),
      child: Row(children: [_tabBtn('한 번 담기', 0), _tabBtn('매달 받기', 1)]),
    );
  }

  Widget _tabBtn(String label, int idx) {
    final active = _tab == idx;
    return Expanded(
      child: Semantics(
        identifier: 'pouch_store_tab_$idx',
        button: true,
        child: InkWell(
          onTap: () => setState(() => _tab = idx),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active ? PouchNavy.glow : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              label,
              style: PouchNavyText.body(
                14,
                w: FontWeight.w700,
                color: active ? PouchNavy.ink : PouchNavy.muted,
              ).copyWith(fontFamily: 'GowunBatang'),
            ),
          ),
        ),
      ),
    );
  }

  // ── 한번담기 패널 — QA #3(섹션제목)/#4~#9(패키지 줄) ──
  Widget _packsPanel(PouchSubscriptionState? activeSub) {
    final sub =
        activeSub != null ? kPouchSubs.firstWhere((s) => s.id == activeSub.tierId, orElse: () => kPouchSubs[0]) : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (activeSub != null && sub != null) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: PouchNavy.card,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: PouchNavy.glow),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SealBadge(text: sub.hanja, size: 26, premium: sub.premium),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${sub.name} 구독 중에도 더 담을 수 있어요',
                        style: PouchNavyText.body(
                          12.5,
                          color: PouchNavy.fg,
                        ).copyWith(fontFamily: 'GowunBatang', height: 1.5),
                      ),
                      const SizedBox(height: 2),
                      RichText(
                        text: TextSpan(
                          style: PouchNavyText.muted(11.5),
                          children: [
                            const TextSpan(text: '담을 때마다 구독 덤 '),
                            TextSpan(
                              text: '+$kPouchSubExtraPct%',
                              style: const TextStyle(
                                color: PouchNavy.glow,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const TextSpan(text: ' 더'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 0, 2, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '얼마나 담아둘까요',
                style: PouchNavyText.title(
                  18,
                  w: FontWeight.w700,
                ).copyWith(fontFamily: 'NotoSerifKR', letterSpacing: -0.02 * 18),
              ),
              Text(
                '1개 · ₩10',
                style: PouchNavyText.label(10.5).copyWith(
                  letterSpacing: 0.04 * 10.5,
                  color: PouchNavy.muted,
                ),
              ),
            ],
          ),
        ),
        for (var i = 0; i < kPouchPacks.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _packRow(kPouchPacks[i], i),
          ),
      ],
    );
  }

  // QA #4~#9: 아이콘 스택 + 타이포 위계 + 쉼표 + 배지 + 다이아몬드 + 추천 강조.
  Widget _packRow(PouchPack pk, int tier) {
    final selected = _selPack?.id == pk.id;
    final featured = pk.tag != null;

    final row = Container(
      padding: EdgeInsets.symmetric(
        horizontal: 14,
        vertical: featured ? 16 : 12,
      ),
      decoration: BoxDecoration(
        color: featured ? PouchNavy.bg2 : PouchNavy.card,
        borderRadius: BorderRadius.circular(featured ? 18 : 14),
        border: featured
            ? null
            : Border.all(
                color: selected ? PouchNavy.glow : PouchNavy.line,
                width: selected ? 1.4 : 1,
              ),
        boxShadow: selected && !featured
            ? [
                BoxShadow(
                  color: PouchNavy.glow.withValues(alpha: 0.28),
                  blurRadius: 18,
                ),
              ]
            : null,
      ),
      child: Stack(
        children: [
          if (featured)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: RadialGradient(
                    center: const Alignment(-0.6, -1.0),
                    radius: 1.3,
                    colors: [
                      PouchNavy.glowShadow,
                      PouchNavy.glowShadow.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _Diamond(on: selected),
              const SizedBox(width: 12),
              _PouchStack(tier: tier),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          pk.name,
                          style: PouchNavyText.body(
                            13,
                            w: FontWeight.w700,
                            color: PouchNavy.muted,
                          ).copyWith(fontFamily: 'GowunBatang'),
                        ),
                        if (pk.tag != null) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: PouchNavy.glow,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              pk.tag!,
                              style: PouchNavyText.label(11).copyWith(
                                color: PouchNavy.ink,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          _num(pk.total),
                          style: TextStyle(
                            fontFamily: 'NotoSerifKR',
                            fontWeight: FontWeight.w900,
                            fontSize: featured ? 22 : 19,
                            letterSpacing: -0.02 * (featured ? 22 : 19),
                            color: PouchNavy.fg,
                          ),
                        ),
                        const SizedBox(width: 3),
                        Text(
                          '개',
                          style: PouchNavyText.body(
                            12,
                            color: PouchNavy.muted,
                          ).copyWith(fontFamily: 'GowunBatang'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    pk.bonus > 0
                        ? RichText(
                            text: TextSpan(
                              style: PouchNavyText.body(
                                11,
                                color: PouchNavy.muted,
                              ),
                              children: [
                                TextSpan(text: _num(pk.base)),
                                TextSpan(
                                  text: ' + 덤 ${_num(pk.bonus)}',
                                  style: const TextStyle(
                                    color: PouchNavy.glow,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : Text(
                            '처음 담아보기 좋아요',
                            style: PouchNavyText.body(
                              11,
                              color: PouchNavy.muted,
                            ),
                          ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (pk.bonusPct > 0)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        '+${pk.bonusPct}%',
                        style: PouchNavyText.mono(
                          size: 10.5,
                          color: PouchNavy.glow,
                        ),
                      ),
                    ),
                  Text(
                    _won(pk.price),
                    style: PouchNavyText.body(
                      15,
                      w: FontWeight.w700,
                      color: PouchNavy.fg,
                    ).copyWith(letterSpacing: -0.01 * 15),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );

    final tappable = Semantics(
      identifier: 'pouch_store_pack_${pk.id}',
      button: true,
      selected: selected,
      child: InkWell(
        onTap: () => setState(() => _selPack = pk),
        borderRadius: BorderRadius.circular(featured ? 18 : 14),
        child: row,
      ),
    );

    if (!featured) return tappable;
    // QA #9: 추천 패키지 — 골드 보더(foil) + 선택 시 글로우.
    return Container(
      padding: const EdgeInsets.all(1),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(19),
        gradient: const LinearGradient(
          colors: [PouchNavy.glow, Color(0x00E6C36D), PouchNavy.glow],
        ),
        boxShadow: selected
            ? [
                BoxShadow(
                  color: PouchNavy.glowShadow,
                  blurRadius: 24,
                ),
              ]
            : null,
      ),
      child: tappable,
    );
  }

  Widget _subsPanel(PouchSubscriptionState? activeSub) {
    final pay = context.watch<PouchPayService>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _billingToggle(),
        const SizedBox(height: 12),
        for (final tier in kPouchSubs) _tierCard(tier, activeSub, pay),
      ],
    );
  }

  Widget _billingToggle() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: PouchNavy.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: PouchNavy.line),
      ),
      child: Row(
        children: [
          _billingBtn('매달 결제', 'month'),
          _billingBtn('한해 결제 (2개월 무료)', 'year'),
        ],
      ),
    );
  }

  Widget _billingBtn(String label, String val) {
    final active = _billing == val;
    return Expanded(
      child: Semantics(
        identifier: 'pouch_store_billing_$val',
        button: true,
        child: InkWell(
          onTap: () => setState(() => _billing = val),
          borderRadius: BorderRadius.circular(9),
          child: Container(
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active ? PouchNavy.glow : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(
              label,
              style: PouchNavyText.muted(11).copyWith(
                fontWeight: FontWeight.w700,
                color: active ? PouchNavy.ink : PouchNavy.muted,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tierCard(
    PouchSubTier tier,
    PouchSubscriptionState? activeSub,
    PouchPayService pay,
  ) {
    final selected = _selSub?.id == tier.id;
    final isCurrent = activeSub?.tierId == tier.id;
    // [초심/정성/신통 구독 실결제 연동 — 2026-11-27] 서버에 실결제 가능한
    // 플랜이 등록돼 있으면 서버 가격/지급량을 우선 표시한다(관리자가 바꾼
    // 값과 화면이 어긋나지 않도록). 서버 미등록 시에만 클라이언트 하드코딩
    // 카탈로그(pouch_pay_catalog.dart) 값으로 폴백한다.
    final serverPlan = pay.findServerPlan(tier, _billing);
    final price = serverPlan?.canRealPurchase == true
        ? serverPlan!.price
        : (_billing == 'year' ? pouchSubYearPrice(tier) : tier.month);
    final grant = serverPlan?.canRealPurchase == true
        ? serverPlan!.pouchGrantTotal
        : pouchSubGrant(tier);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        identifier: 'pouch_store_sub_${tier.id}',
        button: true,
        selected: selected,
        child: InkWell(
          onTap: () => setState(() => _selSub = tier),
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: tier.premium
                  ? const LinearGradient(
                      colors: [Color(0x33E6C36D), Color(0x11E6C36D)],
                    )
                  : null,
              color: tier.premium ? null : PouchNavy.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: selected ? PouchNavy.glow : PouchNavy.line,
                width: selected ? 1.6 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      tier.hanja,
                      style: PouchNavyText.title(17).copyWith(
                        color: tier.premium ? PouchNavy.glow : PouchNavy.fg,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tier.name, style: PouchNavyText.body(14)),
                      ],
                    ),
                    const Spacer(),
                    if (isCurrent)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: PouchNavy.success.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '지금 함께하는 길',
                          style: PouchNavyText.label(
                            10,
                          ).copyWith(color: PouchNavy.success),
                        ),
                      )
                    else if (tier.tag != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: PouchNavy.glow.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          tier.tag!,
                          style: PouchNavyText.label(
                            10,
                          ).copyWith(color: PouchNavy.glow),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(tier.tagline, style: PouchNavyText.muted(12)),
                const SizedBox(height: 10),
                Text(
                  '${_won(price)} · 🧧 ${_num(grant)}개 (기본+${tier.bonusPct}%)',
                  style: PouchNavyText.body(
                    14,
                    w: FontWeight.w700,
                    color: PouchNavy.glow,
                  ),
                ),
                if (selected) ...[
                  const SizedBox(height: 10),
                  ...tier.perks.map(
                    (p) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        children: [
                          const Text('✦ ', style: TextStyle(fontSize: 11)),
                          Expanded(
                            child: Text(p, style: PouchNavyText.muted(11)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── 하단 결제 줄 — QA #10 필수: 좌측 선택 요약 + 우측 가격 포함 버튼 ──
  Widget _bottomBar(BuildContext context, PouchSubscriptionState? activeSub) {
    Widget left;
    String cta;
    VoidCallback? onTap;

    if (_tab == 0) {
      final pk = _selPack;
      if (pk != null) {
        left = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              pk.name,
              style: PouchNavyText.label(10).copyWith(
                letterSpacing: 0.04 * 10,
                color: PouchNavy.muted,
              ),
            ),
            const SizedBox(height: 2),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  _num(pk.total),
                  style: const TextStyle(
                    fontFamily: 'NotoSerifKR',
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                    letterSpacing: -0.02 * 18,
                    color: PouchNavy.fg,
                  ),
                ),
                const SizedBox(width: 3),
                Text(
                  '개',
                  style: PouchNavyText.body(12, color: PouchNavy.muted),
                ),
              ],
            ),
          ],
        );
        cta = '${_won(pk.price)} 담기';
        onTap = () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                PouchCheckoutScreen(request: PouchPurchaseRequest.pack(pk)),
          ),
        );
      } else {
        left = Text(
          '주머니를 골라주세요',
          style: PouchNavyText.body(13, color: PouchNavy.muted),
        );
        cta = '담기';
        onTap = null;
      }
    } else {
      final tier = _selSub;
      if (tier == null) {
        left = Text(
          '길을 골라주세요',
          style: PouchNavyText.body(13, color: PouchNavy.muted),
        );
        cta = '구독하기';
        onTap = null;
      } else {
        left = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${tier.name} · ${_billing == 'year' ? '한 해' : '매달'}',
              style: PouchNavyText.label(10).copyWith(
                letterSpacing: 0.04 * 10,
                color: PouchNavy.muted,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              _billing == 'year'
                  ? '${_won(pouchSubYearPrice(tier))} / 년'
                  : '${_won(tier.month)} / 월',
              style: PouchNavyText.body(
                15,
                w: FontWeight.w700,
                color: PouchNavy.fg,
              ),
            ),
          ],
        );
        if (activeSub == null) {
          cta = '구독 시작하기';
          onTap = () => _goCheckoutSub(context, tier);
        } else if (activeSub.tierId == tier.id) {
          cta = '지금 함께하는 길';
          onTap = null;
        } else {
          final cur = kPouchSubs.indexWhere((t) => t.id == activeSub.tierId);
          final sel = kPouchSubs.indexWhere((t) => t.id == tier.id);
          cta = sel > cur ? '길 올리기' : '길 바꾸기';
          onTap = () => _goCheckoutSub(context, tier);
        }
      }
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 24, 18, 14),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00071024), Color(0xF0071024)],
          stops: [0, 0.38],
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(child: left),
          const SizedBox(width: 14),
          Semantics(
            identifier: 'pouch_store_cta',
            button: true,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 158),
              child: ElevatedButton(
                onPressed: onTap,
                style: ElevatedButton.styleFrom(
                  backgroundColor: PouchNavy.glow,
                  disabledBackgroundColor: PouchNavy.card,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 15,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  cta,
                  textAlign: TextAlign.center,
                  style: PouchNavyText.body(
                    15,
                    w: FontWeight.w700,
                    color: PouchNavy.ink,
                  ).copyWith(fontFamily: 'GowunBatang'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _goCheckoutSub(BuildContext context, PouchSubTier tier) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PouchCheckoutScreen(
          request: PouchPurchaseRequest.sub(tier, subBilling: _billing),
        ),
      ),
    );
  }
}

/// QA #8(선택) — 다이아몬드 선택 표시. PayComponents.jsx `Diamond` 1:1.
class _Diamond extends StatelessWidget {
  final bool on;
  const _Diamond({required this.on});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 20,
      height: 20,
      child: Center(
        child: Text(
          on ? '◆' : '◇',
          style: TextStyle(
            fontSize: 15,
            height: 1,
            color: on ? PouchNavy.glow : PouchNavy.muted,
            shadows: on
                ? [
                    Shadow(
                      color: PouchNavy.glowShadow,
                      blurRadius: 6,
                    ),
                  ]
                : null,
          ),
        ),
      ),
    );
  }
}

/// QA #4(필수) — 티어가 올라갈수록 1→2→3개로 늘어나는 복주머니 스택.
/// PayComponents.jsx `PouchStack` 1:1(티어 0~5 → 개수 1,1,2,2,3,3).
class _PouchStack extends StatelessWidget {
  final int tier;
  const _PouchStack({required this.tier});

  static const _counts = [1, 1, 2, 2, 3, 3];
  static const _sizes = [30.0, 34.0, 30.0, 32.0, 30.0, 32.0];

  @override
  Widget build(BuildContext context) {
    final n = _counts[tier.clamp(0, _counts.length - 1)];
    final s = _sizes[tier.clamp(0, _sizes.length - 1)];
    return SizedBox(
      width: 54,
      height: 48,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          for (var i = 0; i < n; i++)
            Positioned(
              bottom: (i == 1 && n == 3) ? 6 : 0,
              left: 27 + (n == 1 ? 0 : (i - (n - 1) / 2) * 13) - s / 2,
              child: _PouchMark(size: s, glow: i == 0),
            ),
        ],
      ),
    );
  }
}

/// PouchMark SVG(PayComponents.jsx) 1:1 근사 — 비단 복주머니 + 금사 매듭 +
/// 福 자수. 기존 `MiniPouchIcon`(복주머니 탭)과 별개로, Store 화면의 더 큰
/// 사이즈(최대 96px)와 "쌓인 스택" 레이아웃에 맞춘 전용 CustomPainter.
class _PouchMark extends StatelessWidget {
  final double size;
  final bool glow;
  const _PouchMark({required this.size, this.glow = true});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size * 1.1,
      child: CustomPaint(painter: _PouchMarkPainter(glow: glow)),
    );
  }
}

class _PouchMarkPainter extends CustomPainter {
  final bool glow;
  const _PouchMarkPainter({required this.glow});

  static const _silk = PouchNavy.silk;
  static const _thread = PouchNavy.glow;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 100;
    final sy = size.height / 110;
    Offset p(double x, double y) => Offset(x * sx, y * sy);

    if (glow) {
      final glowPaint = Paint()
        ..shader = RadialGradient(
          colors: [_thread.withValues(alpha: 0.45), _thread.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: p(50, 62), radius: 52 * sx));
      canvas.drawCircle(p(50, 62), 52 * sx, glowPaint);
    }

    // 윗 매듭 끈 2가닥.
    final tiePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 * sx
      ..color = _thread;
    canvas.drawPath(
      Path()
        ..moveTo(p(33, 21).dx, p(33, 21).dy)
        ..quadraticBezierTo(p(29, 8).dx, p(29, 8).dy, p(41, 9).dx, p(41, 9).dy)
        ..quadraticBezierTo(p(46, 10).dx, p(46, 10).dy, p(46, 19).dx, p(46, 19).dy),
      tiePaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(p(67, 21).dx, p(67, 21).dy)
        ..quadraticBezierTo(p(71, 8).dx, p(71, 8).dy, p(59, 9).dx, p(59, 9).dy)
        ..quadraticBezierTo(p(54, 10).dx, p(54, 10).dy, p(54, 19).dx, p(54, 19).dy),
      tiePaint,
    );

    // 목 조임 선.
    canvas.drawPath(
      Path()
        ..moveTo(p(26, 27).dx, p(26, 27).dy)
        ..quadraticBezierTo(p(50, 19).dx, p(50, 19).dy, p(74, 27).dx, p(74, 27).dy),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2 * sx
        ..color = _thread,
    );

    // 윗깃(목둘레 비단 띠).
    final collarPath = Path()
      ..moveTo(p(29, 32).dx, p(29, 32).dy)
      ..quadraticBezierTo(p(50, 26).dx, p(50, 26).dy, p(71, 32).dx, p(71, 32).dy)
      ..lineTo(p(67, 41).dx, p(67, 41).dy)
      ..quadraticBezierTo(p(50, 37).dx, p(50, 37).dy, p(33, 41).dx, p(33, 41).dy)
      ..close();
    canvas.drawPath(
      collarPath,
      Paint()..color = _silk,
    );
    canvas.drawPath(
      collarPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8 * sx
        ..color = _thread.withValues(alpha: 0.8),
    );

    // 몸체(비단 주머니 본체) — 그라디언트.
    final bodyPath = Path()
      ..moveTo(p(33, 41).dx, p(33, 41).dy)
      ..quadraticBezierTo(p(50, 37).dx, p(50, 37).dy, p(67, 41).dx, p(67, 41).dy)
      ..lineTo(p(78, 61).dx, p(78, 61).dy)
      ..quadraticBezierTo(p(82, 92).dx, p(82, 92).dy, p(50, 101).dx, p(50, 101).dy)
      ..quadraticBezierTo(p(18, 92).dx, p(18, 92).dy, p(22, 61).dx, p(22, 61).dy)
      ..close();
    canvas.drawPath(
      bodyPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: const Alignment(0.35, 1.0),
          colors: [
            Colors.white.withValues(alpha: 0.35),
            _silk,
            _silk.withValues(alpha: 0.72),
          ],
          stops: const [0.0, 0.18, 1.0],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );
    canvas.drawPath(
      bodyPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8 * sx
        ..color = _thread.withValues(alpha: 0.9),
    );
    // 음영(아래쪽 어둡게).
    canvas.drawPath(
      bodyPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withValues(alpha: 0),
            Colors.black.withValues(alpha: 0.35),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );

    // 세로 박음선.
    canvas.drawPath(
      Path()
        ..moveTo(p(26, 64).dx, p(26, 64).dy)
        ..quadraticBezierTo(p(50, 58).dx, p(50, 58).dy, p(74, 64).dx, p(74, 64).dy),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8 * sx
        ..color = _thread.withValues(alpha: 0.5),
    );
    // 하이라이트.
    canvas.drawPath(
      Path()
        ..moveTo(p(30, 51).dx, p(30, 51).dy)
        ..quadraticBezierTo(p(26, 68).dx, p(26, 68).dy, p(32, 84).dx, p(32, 84).dy),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6 * sx
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.35),
    );

    // 福 자수 메달.
    canvas.drawCircle(
      p(50, 77),
      11 * sx,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1 * sx
        ..color = _thread.withValues(alpha: 0.8),
    );
    final textPainter = TextPainter(
      text: TextSpan(
        text: '복',
        style: TextStyle(
          fontFamily: 'NotoSerifKR',
          fontWeight: FontWeight.w900,
          fontSize: 13 * sx,
          color: _thread,
        ),
      ),
      textDirection: ui.TextDirection.ltr,
    )..layout();
    textPainter.paint(
      canvas,
      p(50, 77) - Offset(textPainter.width / 2, textPainter.height / 2),
    );

    // 아래 술(끈+방울).
    canvas.drawLine(
      p(50, 101),
      p(50, 108),
      Paint()
        ..strokeWidth = 1.4 * sx
        ..color = _thread,
    );
    canvas.drawCircle(p(50, 109), 2.4 * sx, Paint()..color = _thread);
  }

  @override
  bool shouldRepaint(covariant _PouchMarkPainter oldDelegate) =>
      oldDelegate.glow != glow;
}

/// QA #2 — 정적(회전 없음) 마법진. sigils.jsx `<Sigil>`을 단순 원형 눈금
/// 패턴으로 근사(전용 폰트/SVG 자산 없이 CustomPainter로 벡터 렌더링).
/// README §6 "마법진 회전 애니메이션 제거" 지침에 따라 정지 상태로만 그린다.
class _StaticSigil extends StatelessWidget {
  final double size;
  final double opacity;
  final Color color;
  const _StaticSigil({
    required this.size,
    required this.opacity,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _SigilPainter(color: color.withValues(alpha: opacity)),
      ),
    );
  }
}

class _SigilPainter extends CustomPainter {
  final Color color;
  const _SigilPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.width / 2;
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.012
      ..color = color;
    canvas.drawCircle(center, r * 0.98, ringPaint);
    canvas.drawCircle(center, r * 0.82, ringPaint);
    canvas.drawCircle(center, r * 0.30, ringPaint);
    const spokes = 12;
    for (var i = 0; i < spokes; i++) {
      final a = (i / spokes) * math.pi * 2;
      final from = Offset(
        center.dx + r * 0.30 * math.cos(a),
        center.dy + r * 0.30 * math.sin(a),
      );
      final to = Offset(
        center.dx + r * 0.82 * math.cos(a),
        center.dy + r * 0.82 * math.sin(a),
      );
      canvas.drawLine(from, to, ringPaint);
    }
    final dotPaint = Paint()..color = color;
    for (var i = 0; i < spokes; i++) {
      final a = (i / spokes) * math.pi * 2;
      canvas.drawCircle(
        Offset(
          center.dx + r * 0.82 * math.cos(a),
          center.dy + r * 0.82 * math.sin(a),
        ),
        r * 0.02,
        dotPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SigilPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// 구독 패널에서 쓰는 한자 인장(이미 _tierCard가 PouchNavyText.title만
/// 쓰고 있어 간단한 원형 배지로 보강 — PacksPanel의 구독중 안내줄에만 사용).
class _SealBadge extends StatelessWidget {
  final String text;
  final double size;
  final bool premium;
  const _SealBadge({
    required this.text,
    required this.size,
    required this.premium,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: premium ? const Color(0xFFB8892E) : PouchNavy.silk,
          width: 1.4,
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: 'NotoSerifKR',
          fontWeight: FontWeight.w900,
          fontSize: size * 0.46,
          color: premium ? const Color(0xFFB8892E) : PouchNavy.silk,
        ),
      ),
    );
  }
}
