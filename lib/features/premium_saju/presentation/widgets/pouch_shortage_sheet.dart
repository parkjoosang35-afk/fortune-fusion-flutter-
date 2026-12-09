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
///
/// [06d/06e/06f 처리 방침] README §06d·06e·06f는 결제 완료/취소/실패 각각에
/// 정통종합사주 전용 문구("이어서 정통종합사주 만들기" 등)를 쓴 전용 화면을
/// 묘사하지만, DEV_PROMPT.md는 "기존 복주머니 결제 화면을 재설계하지
/// 않는다"를 명시한다. 그래서 이 화면들을 별도로 새로 만들지 않고
/// `PouchCheckoutScreen`의 기존 done/fail 화면을 그대로 쓰기로 한다:
///   - 06d(완료) → `PouchCheckoutScreen._doneView()`. 전용 문구 대신
///     `PouchPurchaseRequest.packWithResume(pick, '${item.name} 이어서
///     만들기')`로 넘긴 `resumeLabel`이 "소원방으로 돌아가기" 버튼 자리에
///     그대로 노출되어 06d의 "이어서 OOO 만들기" 역할을 대신한다. 그 버튼을
///     누르면 이 화면(결제 시트를 띄운 콜 스택)까지 pop되어 돌아오고, 그
///     직후 아래 `onAfter` 콜백이 보유량을 재확인해 충분하면 자동으로
///     06(사용 확인 시트)을 띄운다 — 06d가 말하는 "보유≥need면 06으로"를
///     기존 화면 변경 없이 동일하게 달성.
///   - 06e(취소)/06f(실패) → `PouchCheckoutScreen._failView()`(또는 사용자가
///     뒤로가기로 체크아웃을 그냥 닫는 경우)를 그대로 쓴다. 이 경우
///     `await navigator.push(...)`가 반환된 뒤 보유량이 여전히 부족하므로
///     `onAfter`가 호출되지 않고, 05(신청 확인) 화면이 최신 보유량으로 다시
///     보인다 — 06e/06f가 말하는 "결제된 것 없음, 입력 정보·보유량 그대로"와
///     동일한 결과.
/// 전용 06d/06e/06f 화면 자체가 필요해지면(예: 문구 차별화 요구가 생기면)
/// 이 주석을 갱신하고 별도 화면을 추가해야 한다.
class PremiumSajuShortageItem {
  // [README §3 한자 금지 — QA 발견/수정] 기본값이 한자 '命'이었다. README
  // §3-1은 "장식용 한자(命, 壹~捌, 福)... 는 넣지 않습니다"라고 命과 福을
  // 모두 명시적으로 금지하므로(PouchGoldIcon 내부의 '福'도 같은 QA에서
  // 제거했다 — pouch_gold_icon.dart 참고), 예외 없이 한글 글자로 교체한다.
  const PremiumSajuShortageItem({required this.name, this.glyph = '명'});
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
          onPressed: () async {
            // [onAfter 호출 시점 수정] 기존에는 PouchCheckoutScreen을 push한
            // 직후(결제 시작 즉시, 완료 전)에 onAfter를 바로 불러버려 05→06
            // 사용 확인 시트가 결제 화면 위로 너무 일찍 겹쳐 떴다. 체크아웃
            // 화면에서 돌아올 때까지 기다렸다가, 실제로 잔액이 채워졌을
            // 때(= 결제가 끝났거나 이미 충분했을 때)에만 onAfter를 호출해
            // README 06d("이어서 정통종합사주 만들기")가 의도한 05→06a→
            // (결제)→06 흐름이 되도록 한다. 결제 화면/모듈 자체는 수정하지
            // 않는다(기존 pouch_pay 모듈 그대로 재사용).
            final wallet = context.read<WalletProvider>();
            final need = widget.need;
            final navigator = Navigator.of(context);
            navigator.pop();
            await navigator.push(
              MaterialPageRoute(
                builder: (_) => PouchCheckoutScreen(
                  request: PouchPurchaseRequest.packWithResume(
                    pick,
                    '${widget.item.name} 이어서 만들기',
                  ),
                ),
              ),
            );
            if (wallet.balance >= need) {
              widget.onAfter?.call();
            }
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
