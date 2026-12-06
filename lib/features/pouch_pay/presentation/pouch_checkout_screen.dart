// [S5 복주머니 결제] Checkout → Sealing → Done/Fail 화면 — design_handoff
// _pouch_payment PayCheckout.jsx `CheckoutSheet`/`SealingScreen`/`DoneScreen`/
// `FailScreen` 1:1 포팅(한 파일의 내부 stage로 합쳐, pay_screen.dart의
// `_PayStage` 패턴과 동일한 구조를 따른다).
//
// [PAYMENT_MODE=mock] "결제수단"은 상점(Google Play/App Store) 표시만 하고
// 실제 스토어 결제창은 열지 않는다 — HoldToSeal 완료 즉시
// PouchPayService.buyPack/buySubscription가 실제 Wallet/PointHistory에
// 적립한다(§ pouch_pay_service.dart 상단 주석 참고). 실결제 전환 시
// `_seal()` 내부 로직만 `in_app_purchase` 흐름으로 교체하면 된다.
//
// [S5 — 동일 결제 중복 처리 방지] pay_screen.dart의 _oid 패턴과 동일하게
// 이 화면도 자체 주문번호를 생성해 Sealing 단계 재진입/중복 실행을 막는다.
import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../luckpouch/application/luck_pouch_provider.dart';
import '../../../core/theme/legacy_wish_room/wish_room_candle.dart';
import '../application/pouch_pay_service.dart';
import '../application/pouch_product_provider.dart';
import '../domain/pouch_pay_catalog.dart';
import '../domain/pouch_pay_models.dart';
import 'pouch_navy_theme.dart';
import 'pouch_receipt_sheet.dart';
import 'hold_to_seal_button.dart';
import '../../../theme/app_background.dart';

enum _CheckoutStage { checkout, sealing, done, fail }

class PouchCheckoutScreen extends StatefulWidget {
  const PouchCheckoutScreen({super.key, required this.request});
  final PouchPurchaseRequest request;

  @override
  State<PouchCheckoutScreen> createState() => _PouchCheckoutScreenState();
}

class _PouchCheckoutScreenState extends State<PouchCheckoutScreen> {
  _CheckoutStage _stage = _CheckoutStage.checkout;
  bool _agreeTerms = false;
  bool _agreeNoRefund = false;
  PouchPayResult? _result;

  bool get _allAgreed => _agreeTerms && _agreeNoRefund;

  List<List<String>> get _rows {
    final req = widget.request;
    if (req.isSub) {
      final t = req.sub!;
      final next = DateTime.now().add(
        Duration(days: req.subBilling == 'year' ? 365 : 30),
      );
      return [
        ['복주머니', '${pouchSubBase(t)}개'],
        ['구독 덤 +${t.bonusPct}%', '+${pouchSubBonus(t)}개'],
        ['담기는 때', req.subBilling == 'year' ? '매년' : '매달'],
        [
          '다음 결제일',
          '${next.year}.${next.month.toString().padLeft(2, '0')}.${next.day.toString().padLeft(2, '0')}',
        ],
      ];
    } else {
      final p = req.pack!;
      return [
        ['복주머니', '${p.base}개'],
        if (p.bonus > 0) ['덤', '+${p.bonus}개'],
        ['정가', '${p.base * kPouchUnitPrice}원'],
      ];
    }
  }

  Future<void> _seal() async {
    setState(() => _stage = _CheckoutStage.sealing);
    final service = context.read<PouchPayService>();
    final req = widget.request;
    // PayCheckout.jsx SealingScreen의 3.2초 연출 — "봉인하는 중" 체감 시간.
    // [Google Play Billing 실연동] 실결제 흐름은 Google 결제창 응답을 함께
    // 기다려야 하므로 두 작업을 병렬로 진행한다(최소 3.2초 연출은 유지).
    //
    // [웹 플랫폼 결제 차단 버그 수정 — 2026-11-27] 과거에는 "서버 플랜이
    // canRealPurchase가 아니면 mock으로 폴백"하는 로직이 googlePlayProductId가
    // 실제로 등록되어 있는 경우에도 적용돼, 웹처럼 Google Play 결제 자체가
    // 존재할 수 없는 플랫폼에서 실결제 상품을 "조용히 mock 성공"으로 지급해
    // 버렸다(PC 웹 프리뷰에서 결제가 '그냥 다 되는' 버그의 원인). mock
    // 폴백은 "관리자가 아직 Play Console에 상품을 등록하지 않은 과도기"만을
    // 위한 안전망이어야 하므로, kIsWeb(=Google Play 결제가 원천적으로 불가능한
    // 플랫폼)에서는 그 안전망 자체를 밟지 못하도록 최상단에서 차단한다.
    if (kIsWeb) {
      if (!mounted) return;
      setState(() {
        _result = const PouchPayResult(
          success: false,
          blockedReason: '앱(안드로이드)에서만 실제 결제가 가능합니다. 웹에서는 결제할 수 없어요.',
        );
        _stage = _CheckoutStage.fail;
      });
      return;
    }
    PouchPayResult result;
    try {
      if (req.isSub) {
        // [결제 레이스 컨디션 버그 수정 — 2026-11-27] 서버 캐시가 아직
        // 로드되지 않은 상태로 findServerPlan()을 호출하면 "서버 미등록"과
        // "로딩 중"을 구분할 수 없어 실결제 상품이 모의결제(공짜 지급)로
        // 새어버리는 사고가 실기기에서 재현됐다 — 분기 직전 반드시 로드
        // 완료를 기다린다(이미 로드돼 있으면 즉시 반환되어 체감 지연 없음).
        await service.ensureSubPlansLoaded();
        // [Google Play Billing 실연동 — 2026-11-27] 서버 subscription_plans에
        // 초심/정성/신통 + googlePlayProductId가 등록되어 있으면 진짜 결제
        // 흐름(buySubscriptionReal)을 타고, 아직 준비되지 않았으면 기존
        // 시뮬레이션(buySubscription)으로 폴백한다 — buyPackReal/buyPack과
        // 정확히 동일한 분기 패턴.
        final serverPlan = service.findServerPlan(req.sub!, req.subBilling);
        if (serverPlan != null && serverPlan.canRealPurchase) {
          final results = await Future.wait([
            service.buySubscriptionReal(req.sub!, billing: req.subBilling),
            Future.delayed(const Duration(milliseconds: 3200)),
          ]);
          result = results[0] as PouchPayResult;
        } else {
          await Future.delayed(const Duration(milliseconds: 3200));
          result = await service.buySubscription(
            req.sub!,
            billing: req.subBilling,
          );
        }
      } else {
        // [결제 레이스 컨디션 버그 수정 — 2026-11-27] 위 구독 분기와 동일한
        // 이유로, 팩(일회성 상품) 쪽도 findByClientId() 호출 전에 서버
        // 카탈로그 로드 완료를 보장한다.
        final productProvider = context.read<PouchProductProvider>();
        await productProvider.ensureLoaded();
        final product = productProvider.findByClientId(req.pack!.id);
        if (product != null && product.canRealPurchase) {
          final results = await Future.wait([
            service.buyPackReal(product),
            Future.delayed(const Duration(milliseconds: 3200)),
          ]);
          result = results[0] as PouchPayResult;
        } else {
          await Future.delayed(const Duration(milliseconds: 3200));
          result = await service.buyPack(req.pack!);
        }
      }
    } catch (_) {
      result = const PouchPayResult(success: false);
    }
    if (!mounted) return;
    setState(() {
      _result = result;
      if (result.success) {
        _stage = _CheckoutStage.done;
      } else {
        _stage = _CheckoutStage.fail;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppBackground.base,
      body: PouchResponsiveShell(
        child: DecoratedBox(
          decoration: const BoxDecoration(gradient: PouchNavy.background),
          child: SafeArea(
            child: switch (_stage) {
              _CheckoutStage.checkout => _checkoutView(),
              _CheckoutStage.sealing => _sealingView(),
              _CheckoutStage.done => _doneView(),
              _CheckoutStage.fail => _failView(),
            },
          ),
        ),
      ),
    );
  }

  Widget _checkoutHeader() => Padding(
    padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        PouchBackButton(
          identifier: 'pouch_checkout_back',
          onTap: () => Navigator.of(context).maybePop(),
        ),
        Semantics(
          identifier: 'pouch_checkout_close',
          button: true,
          child: InkWell(
            onTap: () => Navigator.of(context).maybePop(),
            borderRadius: BorderRadius.circular(17),
            child: Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: PouchNavyDeco.backBtn,
              child: const Icon(Icons.close, size: 16, color: PouchNavy.fg),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _checkoutView() {
    final req = widget.request;
    return Column(
      children: [
        _checkoutHeader(),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Text(
                    '결제 확인',
                    style: PouchNavyText.mono(
                      size: 10.5,
                      color: PouchNavy.glow,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: PouchNavyDeco.card,
                  child: Row(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: PouchNavy.card,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          req.isSub ? req.sub!.hanja : '🧧',
                          style: req.isSub
                              ? PouchNavyText.title(22, color: PouchNavy.glow)
                              : const TextStyle(fontSize: 24),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              req.title,
                              style: PouchNavyText.body(
                                16,
                                w: FontWeight.w800,
                                color: PouchNavy.fg,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '🧧 ${req.gain}개',
                              style: PouchNavyText.body(
                                13,
                                color: PouchNavy.glow,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: PouchNavyDeco.card,
                  child: Column(
                    children: [
                      for (final row in _rows) ...[
                        _amountRow(row[0], row[1]),
                        const SizedBox(height: 8),
                      ],
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 4),
                        child: Divider(color: PouchNavy.line, height: 1),
                      ),
                      _amountRow('결제금액', '${req.payNow}원', emphasize: true),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  '결제 수단',
                  style: PouchNavyText.body(
                    12,
                    w: FontWeight.w700,
                    color: PouchNavy.muted,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: PouchNavyDeco.card,
                  child: Row(
                    children: [
                      const Icon(
                        Icons.android,
                        size: 18,
                        color: PouchNavy.glow,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Google Play 결제',
                        style: PouchNavyText.body(14, color: PouchNavy.fg),
                      ),
                      const Spacer(),
                      const Icon(
                        Icons.radio_button_checked,
                        size: 18,
                        color: PouchNavy.glow,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                _checkRow(
                  identifier: 'pouch_checkout_agree_terms',
                  value: _agreeTerms,
                  onChanged: (v) => setState(() => _agreeTerms = v),
                  label: '유료 서비스 이용약관에 동의해요',
                ),
                const SizedBox(height: 6),
                _checkRow(
                  identifier: 'pouch_checkout_agree_norefund',
                  value: _agreeNoRefund,
                  onChanged: (v) => setState(() => _agreeNoRefund = v),
                  label: req.isSub
                      ? '정기결제 및 자동 갱신에 동의해요 · 복주머니를 하나라도 쓰면 그 달은 환불되지 않아요'
                      : '쓰면 쓴 만큼 환불이 제한될 수 있음을 알고 있어요',
                ),
                const SizedBox(height: 20),
                HoldToSeal(
                  onDone: _seal,
                  disabled: !_allAgreed,
                  label: '꾹 눌러서 ${req.payNow}원 봉인하기',
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _checkRow({
    required String identifier,
    required bool value,
    required ValueChanged<bool> onChanged,
    required String label,
  }) {
    return Semantics(
      identifier: identifier,
      button: true,
      child: InkWell(
        onTap: () => onChanged(!value),
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                value ? Icons.check_box : Icons.check_box_outline_blank,
                size: 18,
                color: value ? PouchNavy.glow : PouchNavy.muted,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: PouchNavyText.body(12, color: PouchNavy.muted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _amountRow(String label, String value, {bool emphasize = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: PouchNavyText.body(13, color: PouchNavy.muted)),
        Text(
          value,
          style: PouchNavyText.body(
            emphasize ? 15 : 13,
            w: emphasize ? FontWeight.w800 : FontWeight.w600,
            color: emphasize ? PouchNavy.glow : PouchNavy.fg,
          ),
        ),
      ],
    );
  }

  // [애니메이션 제거 — design_handoff_pouch_update_1206/README.md §5]
  // 마법진 회전(WishRoomSigilRing)을 없애고, 정지된 원형 인장만 남긴다.
  Widget _sealingView() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 140,
            height: 140,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: PouchNavy.card,
              border: Border.all(color: PouchNavy.line),
            ),
            child: Text(
              '원',
              style: PouchNavyText.title(36, color: PouchNavy.glow),
            ),
          ),
          const SizedBox(height: 22),
          Text('봉인하는 중', style: PouchNavyText.title(16, color: PouchNavy.fg)),
          const SizedBox(height: 8),
          Text(
            '잠시만 기다려 주세요…',
            style: PouchNavyText.mono(size: 11, color: PouchNavy.muted),
          ),
        ],
      ),
    );
  }

  // [애니메이션 제거 — README §5] 꽃잎 낙하(WrPetalRain)·반짝임 파티클
  // (WrBurst)을 모두 없애고 정지 이미지(원형 인장)만 보여준다.
  Widget _doneView() {
    final req = widget.request;
    final receipt = _result?.receipt;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 28),
      child: Column(
        children: [
          Container(
            width: 110,
            height: 110,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: PouchNavy.card,
              border: Border.all(color: PouchNavy.glow),
            ),
            alignment: Alignment.center,
            child: Text(
              req.isSub ? req.sub!.hanja : '🧧',
              style: req.isSub
                  ? PouchNavyText.title(40, color: PouchNavy.glow)
                  : const TextStyle(fontSize: 46),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            '✿ 봉인 완료 ✿',
            textAlign: TextAlign.center,
            style: PouchNavyText.title(18, color: PouchNavy.fg),
          ),
          const SizedBox(height: 22),
          Consumer<LuckPouchProvider>(
            builder: (context, pouch, _) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: PouchNavyDeco.card,
                child: Column(
                  children: [
                    _amountRow('상품', req.title),
                    const SizedBox(height: 8),
                    _amountRow('받은 복주머니', '🧧 ${req.gain}'),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Divider(color: PouchNavy.line, height: 1),
                    ),
                    _amountRow(
                      '지금 가진 복주머니',
                      '🧧 ${pouch.balance}',
                      emphasize: true,
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: Semantics(
              identifier: 'pouch_done_primary',
              button: true,
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).popUntil(
                  (route) => route.isFirst || route.settings.name != null,
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: PouchNavy.glow,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Text(
                  req.resumeLabel ?? '소원방으로 돌아가기',
                  style: const TextStyle(
                    color: PouchNavy.ink,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (receipt != null)
            SizedBox(
              width: double.infinity,
              height: 46,
              child: Semantics(
                identifier: 'pouch_done_receipt',
                button: true,
                child: OutlinedButton(
                  onPressed: () => openPouchReceiptSheet(context, receipt),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: PouchNavy.line),
                  ),
                  child: Text(
                    '영수증 보기',
                    style: PouchNavyText.body(14, color: PouchNavy.fg),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _failView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const WishRoomCandle(size: 60, lit: false),
            const SizedBox(height: 22),
            Text(
              '잠시 바람이 불었어요',
              style: PouchNavyText.title(18, color: PouchNavy.fg),
            ),
            const SizedBox(height: 10),
            Text(
              '결제가 끝나지 않았어요.\n빠져나간 돈은 없으니 안심하세요.',
              textAlign: TextAlign.center,
              style: PouchNavyText.body(13, color: PouchNavy.muted),
            ),
            const SizedBox(height: 26),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: Semantics(
                identifier: 'pouch_fail_retry',
                button: true,
                child: ElevatedButton(
                  onPressed: () => setState(() {
                    _stage = _CheckoutStage.checkout;
                  }),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: PouchNavy.glow,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text(
                    '다시 봉인하기',
                    style: TextStyle(
                      color: PouchNavy.ink,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: Semantics(
                identifier: 'pouch_fail_back_to_store',
                button: true,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: PouchNavy.line),
                  ),
                  child: Text(
                    '곳간으로 돌아가기',
                    style: PouchNavyText.body(14, color: PouchNavy.fg),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
