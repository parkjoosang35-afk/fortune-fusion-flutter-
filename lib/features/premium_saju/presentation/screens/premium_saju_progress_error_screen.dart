import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../application/premium_saju_state.dart';
import '../premium_saju_flow.dart';
import '../premium_saju_theme.dart';
import '../widgets/premium_saju_screen_scaffold.dart';
import '../widgets/premium_saju_widgets.dart';
import 'premium_saju_library_screen.dart';
import 'premium_saju_verify_screen.dart';

/// README §5 "07b 오류 · 재시도".
///
/// 서버(admin_web dowanyeo-report/start)가 생성에 최종 실패하면 자동으로
/// 990개를 환불한다(§ "생성이 실패하면 복주머니는 그대로 돌려 드려요" —
/// DowanyeoReportJob.refundedAt). 이 화면은 안내 문구와 이동만 담당한다.
///
/// [Step 3 서버 연동] "다시 만들기"는 실패한 작업을 재폴링하지 않는다 —
/// 실패 시 이미 환불이 끝난 상태이므로, 완전히 새로운 결제+생성 신청을
/// 다시 시작해야 한다(06g 복주머니 확인 화면부터 재진입 — 990개를 다시
/// 차감하고 새 Job을 발급한다).
class PremiumSajuProgressErrorScreen extends StatelessWidget {
  const PremiumSajuProgressErrorScreen({super.key, required this.stoppedStage});

  final int stoppedStage;

  @override
  Widget build(BuildContext context) {
    return PremiumSajuScreenScaffold(
      screenId: PremiumSajuScreenId.progressError,
      child: Builder(
        builder: (context) {
          final colors = PremiumSajuTheme.of(context);
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: SajuHeaderBar(title: '생성 오류', showBack: false),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SajuScreenTitle('풀이서를 만드는 중에\n문제가 생겼어요'),
                      const SizedBox(height: 20),
                      SajuCard(
                        child: Column(
                          children: [
                            InfoRow.text(
                              label: '멈춘 곳',
                              value: '풀이 엮기 ($stoppedStage / 5)',
                              isFirst: true,
                            ),
                            InfoRow.text(label: '완성된 부분', value: '절반쯤'),
                            InfoRow.text(
                              label: '복주머니',
                              value: '다시 쓰지 않아요',
                              valueColor: colors.btn,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      SajuBodyText(
                        '끝내 실패하면 사용한 복주머니는 자동으로 돌려 드려요.',
                        fontSize: 12.5,
                        color: colors.ivory2,
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: Column(
                  children: [
                    GoldButton(
                      label: '다시 만들기',
                      onPressed: () {
                        final state = context.read<PremiumSajuState>();
                        state.jobId = null;
                        state.jobStatus = PremiumSajuJobStatus.queued;
                        Navigator.of(context).pushReplacement(
                          MaterialPageRoute(
                            builder: (_) => const PremiumSajuVerifyScreen(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    GhostButton(
                      label: '보관함에서 나중에',
                      onPressed: () {
                        Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute(
                            builder: (_) => const PremiumSajuLibraryScreen(),
                          ),
                          (route) => route.isFirst,
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
