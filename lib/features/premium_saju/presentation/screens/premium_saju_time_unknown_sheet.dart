import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../application/premium_saju_state.dart';
import '../premium_saju_theme.dart';
import '../widgets/premium_saju_widgets.dart';

/// README §5 "02b 출생시간 미상 안내" (바텀시트) — `app3-screens.jsx`의
/// 대응 시트 1:1 포팅. 02 화면의 보조 버튼 「태어난 시간을 몰라요」에서
/// 호출된다.
Future<void> showPremiumSajuTimeUnknownSheet(BuildContext context) {
  return BottomSheetScaffoldContent.show<void>(
    context,
    builder: (_) => const _PremiumSajuTimeUnknownSheetContent(),
  );
}

class _PremiumSajuTimeUnknownSheetContent extends StatelessWidget {
  const _PremiumSajuTimeUnknownSheetContent();

  @override
  Widget build(BuildContext context) {
    final colors = PremiumSajuTheme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.card,
              border: Border.all(color: colors.line),
            ),
            child: Icon(Icons.access_time_rounded, size: 26, color: colors.gold),
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: SajuScreenTitle(
            '정확한 사주 풀이는\n태어난 시간에서 시작됩니다',
            fontSize: 20,
          ),
        ),
        const SizedBox(height: 10),
        Center(
          child: SajuBodyText(
            '시간에 따라 풀이가 달라질 수 있어요.\n'
            '부모님이나 가족분께 한 번 여쭤봐 주세요.',
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 16),
        SajuCard(
          backgroundColor: colors.card,
          child: Center(
            child: Text(
              '정확한 나를 알아가는 데 중요한 정보예요',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: PremiumSajuTokens.fontUi,
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
                color: colors.gold,
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        GoldButton(
          label: '가족에게 확인하고 올게요',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        const SizedBox(height: 8),
        GhostButton(
          label: '시간 없이 진행하기',
          onPressed: () {
            context.read<PremiumSajuState>().setTimeKnown(false);
            Navigator.of(context).maybePop();
          },
        ),
        const SizedBox(height: 10),
        Center(
          child: SajuCaptionLabel('시간 없이 진행해도 여섯 글자로 풀어 드려요'),
        ),
      ],
    );
  }
}
