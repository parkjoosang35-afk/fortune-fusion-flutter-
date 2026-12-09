import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../auth/application/auth_provider.dart';
import '../../application/premium_saju_state.dart';
import '../premium_saju_flow.dart';
import '../premium_saju_theme.dart';
import '../widgets/mini_cover.dart';
import '../widgets/premium_saju_screen_scaffold.dart';
import '../widgets/premium_saju_widgets.dart';
import 'premium_saju_reading_screen.dart';
import 'premium_saju_summary_screen.dart';

/// README §5 "09 발급 완료".
class PremiumSajuIssuedScreen extends StatelessWidget {
  const PremiumSajuIssuedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;
    final reportId = context.watch<PremiumSajuState>().reportId ?? '-';
    final name = user?.realName?.trim().isNotEmpty == true
        ? user!.realName!
        : (user?.nickname ?? '회원');

    return PremiumSajuScreenScaffold(
      screenId: PremiumSajuScreenId.issued,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              MiniCover(name: name, width: 160),
              const SizedBox(height: 24),
              SajuScreenTitle('$name 님의\n종합사주가 완성됐어요', fontSize: 23),
              const SizedBox(height: 8),
              Builder(
                builder: (context) => SajuCaptionLabel(
                  '발급번호 $reportId',
                  color: PremiumSajuTheme.of(context).ivory2,
                ),
              ),
              const SizedBox(height: 28),
              GoldButton(
                label: '요약부터 보기',
                onPressed: () {
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute(
                      builder: (_) => const PremiumSajuSummaryScreen(),
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              GhostButton(
                label: '전체 풀이서 바로 열기',
                onPressed: () {
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute(
                      builder: (_) => const PremiumSajuReadingScreen(),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
