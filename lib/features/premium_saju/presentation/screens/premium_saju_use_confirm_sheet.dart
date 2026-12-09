import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../wallet/application/wallet_provider.dart';
import '../premium_saju_theme.dart';
import '../widgets/pouch_gold_icon.dart';
import '../widgets/premium_saju_widgets.dart';
import '../widgets/sigil_painter.dart';
import 'premium_saju_confirm_screen.dart';
import 'premium_saju_verify_screen.dart';

/// README §5 "06 복주머니 사용 확인" (바텀시트, 05 위에).
///
/// 실제 차감(WalletProvider.spend)은 이 시트가 아니라 다음 화면인
/// 06g(확인 중)에서 수행한다 — "체크 후 버튼을 누르면 즉시 차감"이 아니라
/// "다음 화면에서 서버가 잔액을 검증한 뒤 차감한다"는 README §5 06g 설명에
/// 맞추기 위함. 이 시트는 동의 체크와 화면 전환만 담당한다.
Future<void> showPremiumSajuUseConfirmSheet(BuildContext context) {
  return BottomSheetScaffoldContent.show<void>(
    context,
    builder: (_) => const _UseConfirmSheetContent(),
  );
}

class _UseConfirmSheetContent extends StatefulWidget {
  const _UseConfirmSheetContent();

  @override
  State<_UseConfirmSheetContent> createState() =>
      _UseConfirmSheetContentState();
}

class _UseConfirmSheetContentState extends State<_UseConfirmSheetContent> {
  bool _agreed = false;

  @override
  Widget build(BuildContext context) {
    final colors = PremiumSajuTheme.of(context);
    final have = context.watch<WalletProvider>().balance;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: SizedBox(
            width: 116,
            height: 116,
            child: Stack(
              alignment: Alignment.center,
              children: [
                const SpinningSigil(size: 116, opacity: 0.4),
                const PouchGoldIcon(size: 62),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: SajuScreenTitle('복주머니를 풀어\n풀이를 엮을까요', fontSize: 20),
        ),
        const SizedBox(height: 16),
        PouchBalanceRow(have: have, need: kPremiumSajuNeedPouch),
        const SizedBox(height: 10),
        SajuBodyText(
          '정통종합사주 · 복주머니 990개 (9,900원 상당)\n'
          '생성이 실패하면 복주머니는 그대로 돌려 드려요.',
          fontSize: 12.5,
        ),
        const SizedBox(height: 14),
        InkWell(
          onTap: () => setState(() => _agreed = !_agreed),
          borderRadius: BorderRadius.circular(PremiumSajuTokens.radiusCard),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _agreed
                  ? colors.btn.withValues(alpha: 0.08)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(
                PremiumSajuTokens.radiusCard,
              ),
              border: Border.all(
                color: _agreed ? colors.btn : kPremiumSajuWarning,
                width: 1.2,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  _agreed
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked,
                  size: 20,
                  color: _agreed ? colors.btn : kPremiumSajuWarning,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style: TextStyle(
                        fontFamily: PremiumSajuTokens.fontUi,
                        fontSize: 12.5,
                        height: 1.5,
                        color: colors.ivory,
                      ),
                      children: const [
                        TextSpan(
                          text: '완성된 종합사주는 환불되지 않아요. ',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                        TextSpan(
                          text:
                              '한 사람만을 위해 만드는 디지털 풀이서라, 생성이 '
                              '시작되면 사용한 복주머니는 돌려 드릴 수 없어요. '
                              '(필수)',
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        GoldButton(
          label: '복주머니 $kPremiumSajuNeedPouch개 사용하기',
          enabled: _agreed,
          onPressed: () {
            Navigator.of(context).pop();
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const PremiumSajuVerifyScreen(),
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        GhostButton(
          label: '다음에 할게요',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ],
    );
  }
}
