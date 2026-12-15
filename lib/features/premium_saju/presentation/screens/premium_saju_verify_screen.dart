import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../wallet/application/wallet_provider.dart';
import '../../application/premium_saju_state.dart';
import '../../data/dowanyeo_report_api.dart';
import '../premium_saju_flow.dart';
import '../premium_saju_theme.dart';
import '../widgets/premium_saju_screen_scaffold.dart';
import '../widgets/premium_saju_widgets.dart';
import '../widgets/sigil_painter.dart';
import 'premium_saju_style_screen.dart';

/// README §5 "06g 복주머니 확인" (서버 처리 중, 뒤로가기 없음).
///
/// [Step 3 서버 연동] admin_web `POST /premium-saju/dowanyeo-report/start`
/// 하나의 호출로 "잔액 검증 → 990개 원자적 차감 → 생성 작업(Job) 발급 →
/// saju_engine 호출 시작"까지 서버가 전부 처리한다(§ admin_web 지갑이 결제
/// 확인의 메인 — DowanyeoReportJob/Wallet 참고). 이 화면은 더 이상
/// [WalletProvider.spend]를 직접 호출하지 않는다 — 복주머니 차감은 이제
/// start API 내부(spendLuckPouch)에서 1회만 일어나며, 여기서 다시 spend()를
/// 부르면 이중 차감이 된다. 성공 후에는 [WalletProvider.load]로 최신
/// 잔액만 재조회해 화면 표시를 동기화한다.
class PremiumSajuVerifyScreen extends StatefulWidget {
  const PremiumSajuVerifyScreen({super.key});

  @override
  State<PremiumSajuVerifyScreen> createState() =>
      _PremiumSajuVerifyScreenState();
}

class _PremiumSajuVerifyScreenState extends State<PremiumSajuVerifyScreen> {
  final _api = DowanyeoReportApi();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  Future<void> _run() async {
    final premiumState = context.read<PremiumSajuState>();
    final wallet = context.read<WalletProvider>();
    final reality = premiumState.reality;
    final result = await _api.start(
      question: reality.question,
      marriage: reality.marriage,
      kids: reality.kids,
      job: reality.job,
      love: reality.love,
      interest: reality.interest.isNotEmpty ? reality.interest : null,
    );
    if (!mounted) return;

    if (result.success) {
      premiumState.jobId = result.data!.jobId;
      // [Task D2 — 앱 재시작 대응] jobId가 생기는 즉시 로컬에 저장해 둔다 —
      // 07 진행 화면에서 앱이 종료돼도 다음 실행 시 복원할 수 있게 한다.
      await premiumState.persistJobState();
      // start API가 서버 쪽에서 이미 차감을 끝냈으므로, 화면에 보이는 잔액만
      // 최신값으로 재조회한다(여기서 spend()를 또 부르면 이중 차감이 된다).
      await wallet.load();
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const PremiumSajuStyleScreen()),
      );
    } else {
      // 잔액 부족 등 검증 실패 — 05로 되돌린다(README 기존 분기와 동일).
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
