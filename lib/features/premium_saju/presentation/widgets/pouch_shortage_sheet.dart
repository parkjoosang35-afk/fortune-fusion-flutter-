import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../pouch_pay/domain/pouch_pay_catalog.dart';
import '../../../pouch_pay/domain/pouch_pay_models.dart';
import '../../../pouch_pay/presentation/pouch_checkout_screen.dart';
import '../../../pouch_pay/presentation/pouch_store_screen.dart';
import '../../../wallet/application/wallet_provider.dart';
import '../premium_saju_theme.dart';
import 'pouch_gold_icon.dart';
import 'premium_saju_widgets.dart';

/// README §06a · `app3-store.jsx`의 `PouchShortageSheet` 1:1 포팅.
/// 모든 복주머니 사용처(정통종합사주 포함)가 공유하는 "부족분 안내 + 추천
/// 꾸러미 + 바로 담기" 공통 바텀시트. 보유 개수([have])는 넘기지 않고
/// [WalletProvider]에서 직접 읽는다(원본 주석 1:1 — "호출하는 쪽은 넘기지
/// 않는다").
///
/// 결제/곳간 화면은 정통종합사주 전용으로 새로 만들지 않고, README §06b가
/// 명시한 대로 **기존 곳간 디자인을 그대로** 쓴다
/// (`features/pouch_pay/presentation/pouch_store_screen.dart`,
/// `pouch_checkout_screen.dart`) — 이 시트는 그 기존 화면으로 가는 진입점
/// 역할만 한다.
class PremiumSajuShortageItem {
  const PremiumSajuShortageItem({required this.name, this.glyph = '命'});
  final String name;
  final String glyph;
}

/// 정통종합사주(50페이지 인생풀이) 전용 기본 품목 — README `PREMIUM_ITEM` 1:1.
const kPremiumSajuShortageItem = PremiumSajuShortageItem(name: '정통종합사주');

Future<void> showPouchShortageSheet(
  BuildContext context, {
  required PremiumSajuShortageItem item,
  required int need,
  VoidCallback? onAfter,
}) {
  return BottomSheetScaffoldContent.show<void>(
    context,
    builder: (_) => PouchShortageSheet(item: item, need: need, onAfter: onAfter),
  );
}

class PouchShortageSheet extends StatefulWidget {
  const PouchShortageSheet({
    super.key,
    required this.item,
    required this.need,
    this.onAfter,
  });

  final PremiumSajuShortageItem item;
  final int need;
  final VoidCallback? onAfter;

  @override
  State<PouchShortageSheet> createState() => _PouchShortageSheetState();
}

class _PouchShortageSheetState extends State<PouchShortageSheet> {
  late String _pickId;
  late List<PouchPack> _opts;

  @override
  void initState() {
    super.initState();
    final have = context.read<WalletProvider>().balance;
    final short = (widget.need - have).clamp(1, 1 << 30);
    _opts = suggestPouchPacks(short);
    _pickId = _opts.first.id;
  }

  @override
  Widget build(BuildContext context) {
    final colors = PremiumSajuTheme.of(context);
    final have = context.watch<WalletProvider>().balance;
    final short = (widget.need - have) > 0 ? widget.need - have : 0;
    final pick = _opts.firstWhere(
      (p) => p.id == _pickId,
      orElse: () => _opts.first,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '복주머니 부족',
              style: TextStyle(
                fontFamily: PremiumSajuTokens.fontUi,
                fontWeight: FontWeight.w700,
                fontSize: 12,
                color: kPremiumSajuWarning,
              ),
            ),
            IconCircleButton(
              size: 30,
              onPressed: () => Navigator.of(context).maybePop(),
              child: Icon(Icons.close, size: 14, color: colors.ivory),
            ),
          ],
        ),
        const SizedBox(height: 14),
        SajuCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFF9E2F25),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Transform.rotate(
                  angle: -0.07,
                  child: Text(
                    widget.item.glyph,
                    style: const TextStyle(
                      fontFamily: 'NotoSerifKR',
                      fontWeight: FontWeight.w900,
                      fontSize: 24,
                      color: Color(0xFFFFF3D6),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.item.name,
                      style: TextStyle(
                        fontFamily: PremiumSajuTokens.fontUi,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: colors.ivory,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text.rich(
                      TextSpan(
                        style: TextStyle(
                          fontFamily: PremiumSajuTokens.fontUi,
                          fontSize: 12,
                          color: colors.ivory2,
                        ),
                        children: [
                          const TextSpan(text: '필요 '),
                          TextSpan(
                            text: '${widget.need}',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: colors.ivory,
                            ),
                          ),
                          const TextSpan(text: ' · 지금 '),
                          TextSpan(
                            text: '$have',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: colors.ivory,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '$short',
                    style: TextStyle(
                      fontFamily: PremiumSajuTokens.fontUi,
                      fontWeight: FontWeight.w900,
                      fontSize: 22,
                      color: colors.btn,
                    ),
                  ),
                  Text(
                    '더 필요해요',
                    style: TextStyle(
                      fontFamily: PremiumSajuTokens.fontUi,
                      fontSize: 11,
                      color: colors.ivory2,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          '바로 담고 이어서 만들까요',
          style: TextStyle(
            fontFamily: PremiumSajuTokens.fontUi,
            fontWeight: FontWeight.w800,
            fontSize: 17,
            color: colors.ivory,
          ),
        ),
        const SizedBox(height: 10),
        ..._opts.asMap().entries.map((e) {
          final i = e.key;
          final p = e.value;
          final on = p.id == _pickId;
          final total = p.total;
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              onTap: () => setState(() => _pickId = p.id),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: on ? colors.card : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: on ? colors.btn : colors.line2),
                ),
                child: Row(
                  children: [
                    Text(
                      on ? '◆' : '◇',
                      style: TextStyle(
                        fontSize: 14,
                        color: on ? colors.btn : colors.ivory2,
                      ),
                    ),
                    const SizedBox(width: 12),
                    PouchGoldIcon(size: 26, glow: on),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                '${PouchCount.fmt(total)}개',
                                style: TextStyle(
                                  fontFamily: PremiumSajuTokens.fontUi,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 16,
                                  color: colors.ivory,
                                ),
                              ),
                              if (i == 0) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.btn,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '딱 맞아요',
                                    style: TextStyle(
                                      fontFamily: PremiumSajuTokens.fontUi,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 9.5,
                                      color: colors.onBtn,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${p.name}${p.bonus > 0 ? ' · 덤 ${p.bonus}' : ''} · 만든 뒤 ${have + total - widget.need}개 남아요',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: PremiumSajuTokens.fontUi,
                              fontSize: 11,
                              color: colors.ivory2,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${p.price}원',
                      style: TextStyle(
                        fontFamily: PremiumSajuTokens.fontUi,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: colors.ivory,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
        const SizedBox(height: 8),
        GoldButton(
          label: '${pick.price}원 담고 바로 이어서 만들기',
          onPressed: () {
            Navigator.of(context).pop();
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => PouchCheckoutScreen(
                  request: PouchPurchaseRequest.packWithResume(
                    pick,
                    '${widget.item.name} 이어서 만들기',
                  ),
                ),
              ),
            );
            widget.onAfter?.call();
          },
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: GhostButton(
                label: '곳간 전체 보기',
                onPressed: () {
                  Navigator.of(context).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const PouchStoreScreen(),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: GhostButton(
                label: '무료로 모으기',
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
