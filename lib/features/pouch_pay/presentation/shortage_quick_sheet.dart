// [S5 복주머니 결제] 잔액 부족 바텀시트 — design_handoff_pouch_payment
// PayEntry.jsx `ShortageQuickSheet` 1:1 포팅. 기존 `ShortageDialog`(확인만
// 가능한 안내 전용 다이얼로그)를 대체해, 부족한 만큼 바로 담을 수 있는
// 추천 팩 3개 + "곳간 전체 보기" + "무료로 모으기(=기존 지갑시트)" 동선을
// 제공한다.
//
// [호출부 다형성] 기존 3개 상점 화면은 `ShopCatalogItem`을, pay_screen.dart는
// `PayOrder`를 각자의 모델로 들고 있어 하나의 타입으로 묶을 수 없으므로,
// 이 시트는 표시용 문자열(itemLabel)과 need/have 숫자만 받는 얇은
// 인터페이스로 설계했다 — 호출부가 늘어나도 이 시트를 고칠 필요가 없다.
//
// [테마] 상점 3화면과 동일한 WishRoomColors(소원방 V2 Moonlit Crystal)
// 팔레트를 그대로 사용해 시각적 통일성을 유지한다. pay_screen.dart(WrC/WrF
// 팔레트) 쪽 호출부는 이 시트 자체를 별도 Theme로 감싸 일관되게 보여준다.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../application/pouch_pay_service.dart';
import '../domain/pouch_pay_catalog.dart';
import '../domain/pouch_pay_models.dart';
import 'pouch_checkout_screen.dart';
import 'pouch_navy_theme.dart';
import 'pouch_store_screen.dart';

/// 어디서든 동일하게 호출하는 잔액 부족 시트 오프너.
/// [onCollectFree]가 주어지면 "무료로 모으기" 버튼이 그 콜백을 호출한다
/// (기존 지갑시트 openWalletSheet 등). 없으면 시트만 닫는다.
Future<void> openShortageQuickSheet(
  BuildContext context, {
  required String itemLabel,
  required int need,
  required int have,
  VoidCallback? onCollectFree,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => ShortageQuickSheet(
      itemLabel: itemLabel,
      need: need,
      have: have,
      onCollectFree: onCollectFree,
    ),
  );
}

class ShortageQuickSheet extends StatelessWidget {
  const ShortageQuickSheet({
    super.key,
    required this.itemLabel,
    required this.need,
    required this.have,
    this.onCollectFree,
  });

  final String itemLabel;
  final int need;
  final int have;
  final VoidCallback? onCollectFree;

  @override
  Widget build(BuildContext context) {
    final short = (need - have).clamp(1, 1 << 30);
    final packs = suggestPouchPacks(short);
    final hasSub = context.watch<PouchPayService>().activeSubscription != null;

    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        // README §6 — 태블릿/PC에서도 창 폭이 480px를 넘지 않게 한다.
        constraints: const BoxConstraints(maxWidth: 480),
        child: SafeArea(
          top: false,
          child: Container(
            width: double.infinity,
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.88,
            ),
            decoration: BoxDecoration(
              gradient: PouchNavy.sheetGradient,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              border: Border.all(color: PouchNavy.line),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      PouchBackButton(
                        identifier: 'shortage_sheet_back',
                        diameter: 32,
                        onTap: () => Navigator.of(context).maybePop(),
                      ),
                      const SizedBox(width: 10),
                      const Text('🧧', style: TextStyle(fontSize: 20)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '복주머니가 조금 모자라요',
                          style: PouchNavyText.title(17),
                        ),
                      ),
                      Semantics(
                        identifier: 'shortage_sheet_close',
                        button: true,
                        child: InkWell(
                          onTap: () => Navigator.of(context).maybePop(),
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: PouchNavyDeco.backBtn,
                            alignment: Alignment.center,
                            child: const Icon(
                              Icons.close,
                              size: 16,
                              color: PouchNavy.fg,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '$itemLabel · $need개 필요 · 지금 $have개 · $short개 부족',
                    style: PouchNavyText.muted(12),
                  ),
                  const SizedBox(height: 18),
                  ...packs.asMap().entries.map((e) {
                    final idx = e.key;
                    final pk = e.value;
                    final extra = hasSub
                        ? (pk.base * kPouchSubExtraPct / 100).round()
                        : 0;
                    final total = pk.total + extra;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _PackOptionTile(
                        pack: pk,
                        extra: extra,
                        total: total,
                        recommended: idx == 0,
                        onTap: () {
                          Navigator.of(context).pop();
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => PouchCheckoutScreen(
                                request: PouchPurchaseRequest.packWithResume(
                                  pk,
                                  '$itemLabel 이어서 봉인하기',
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  }),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: Semantics(
                      identifier: 'shortage_sheet_open_store',
                      button: true,
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const PouchStoreScreen(),
                            ),
                          );
                        },
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: PouchNavy.line),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          '곳간 전체 보기',
                          style: PouchNavyText.body(
                            14,
                            w: FontWeight.w700,
                            color: PouchNavy.fg,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: Semantics(
                      identifier: 'shortage_sheet_collect_free',
                      button: true,
                      child: TextButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                          onCollectFree?.call();
                        },
                        child: Text(
                          '무료로 모으기',
                          style: PouchNavyText.muted(
                            12,
                          ).copyWith(decoration: TextDecoration.underline),
                        ),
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

class _PackOptionTile extends StatelessWidget {
  const _PackOptionTile({
    required this.pack,
    required this.extra,
    required this.total,
    required this.recommended,
    required this.onTap,
  });

  final PouchPack pack;
  final int extra;
  final int total;
  final bool recommended;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      identifier: 'shortage_sheet_pack_${pack.id}',
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: PouchNavy.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: recommended ? PouchNavy.glow : PouchNavy.line,
              width: recommended ? 1.4 : 1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(pack.name, style: PouchNavyText.body(14)),
                        if (recommended) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: PouchNavy.glow.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '딱 맞아요',
                              style: PouchNavyText.label(
                                10,
                              ).copyWith(color: PouchNavy.glow),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      extra > 0
                          ? '🎁 ${pack.base}개 + 덤 ${pack.bonus}개 + 구독보너스 $extra개'
                          : (pack.bonus > 0
                                ? '🎁 ${pack.base}개 + 덤 ${pack.bonus}개'
                                : '🎁 ${pack.base}개'),
                      style: PouchNavyText.muted(11),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${pack.price}원',
                    style: PouchNavyText.body(14).copyWith(
                      fontWeight: FontWeight.w700,
                      color: PouchNavy.glow,
                    ),
                  ),
                  Text('= 🧧$total', style: PouchNavyText.muted(11)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
