import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../wallet/application/wallet_provider.dart';
import '../premium_saju_flow.dart';
import '../premium_saju_theme.dart';
import '../widgets/premium_saju_screen_scaffold.dart';
import '../widgets/premium_saju_widgets.dart';
import '../widgets/sigil_painter.dart';
import 'premium_saju_confirm_screen.dart';
import 'premium_saju_style_screen.dart';

/// README §5 "06g 복주머니 확인" (서버 처리 중, 뒤로가기 없음).
///
/// 잔액을 검증한 뒤 990개를 차감하고 생성 작업(job)을 발급한다. 이 턴에서는
/// 아직 실제 서버 job 발급 API(Step 3)가 없으므로, 기존에 이미 검증된
/// [WalletProvider.spend] 하나만 호출해 차감을 수행한다 — 복주머니
/// 재화/차감 로직 자체(WalletProvider/repository)는 전혀 건드리지 않는다.
class PremiumSajuVerifyScreen extends StatefulWidget {
  const PremiumSajuVerifyScreen({super.key});

  @override
  State<PremiumSajuVerifyScreen> createState() =>
      _PremiumSajuVerifyScreenState();
}

class _PremiumSajuVerifyScreenState extends State<PremiumSajuVerifyScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  Future<void> _run() async {
    final wallet = context.read<WalletProvider>();
    // 사용자 체감상 "확인 중" 문구가 최소한의 시간 머무르도록 짧게 지연한다
    // (README "잠시면 돼요" — 가짜 진행 타이머가 아니라 실제 spend() 호출
    // 완료를 기다리는 자연스러운 지연).
    final ok = await wallet.spend(kPremiumSajuNeedPouch, '정통종합사주');
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const PremiumSajuStyleScreen()),
      );
    } else {
      // 검증 시점에 잔액이 바뀌어 실패한 극히 드문 경우 — 05로 되돌린다.
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PremiumSajuScreenScaffold(
      screenId: PremiumSajuScreenId.verify,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SpinningSigil(size: 150, opacity: 0.45),
            const SizedBox(height: 24),
            Builder(
              builder: (context) {
                final colors = PremiumSajuTheme.of(context);
                return Column(
                  children: [
                    SajuScreenTitle('복주머니를\n확인하고 있어요', fontSize: 20),
                    const SizedBox(height: 10),
                    SajuBodyText(
                      '잠시면 돼요. 생성이 실패하면\n복주머니는 그대로 돌려 드려요.',
                      textAlign: TextAlign.center,
                      color: colors.ivory2,
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
