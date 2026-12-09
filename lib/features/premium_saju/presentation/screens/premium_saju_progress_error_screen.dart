import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../application/premium_saju_state.dart';
import '../premium_saju_flow.dart';
import '../premium_saju_theme.dart';
import '../widgets/premium_saju_screen_scaffold.dart';
import '../widgets/premium_saju_widgets.dart';
import 'premium_saju_library_screen.dart';
import 'premium_saju_progress_screen.dart';

/// README §5 "07b 오류 · 재시도".
///
/// 서버가 자동 재시도 1회 후에도 실패하면 이 화면을 띄우고, 최종 실패 시
/// 990개를 자동 반환한다(README 명시 — 복주머니 재화 로직은 WalletProvider
/// 쪽에서 처리할 몫이라 이 화면은 안내 문구와 이동만 담당한다).
///
/// [QA 메모 — 현재 도달 불가] 실패 트리거는 Step 3(서버 폴링 결과 `failed`)
/// 에서만 발생하므로, 서버 연동 전인 지금은 이 화면으로 진입하는 경로가
/// 코드베이스 어디에도 없다(README "가짜 타이머로 넘기지 않습니다" 원칙상
/// 가짜 실패를 만들어 연결하지 않았다). Step 3에서 `premium_saju_progress_
/// screen.dart`의 폴링 콜백이 `failed` 상태를 받으면 이 화면으로
/// push하도록 연결해야 한다.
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
                      label: '멈춘 곳부터 다시 만들기',
                      onPressed: () {
                        context.read<PremiumSajuState>().jobStatus =
                            PremiumSajuJobStatus.queued;
                        Navigator.of(context).pushReplacement(
                          MaterialPageRoute(
                            builder: (_) => const PremiumSajuProgressScreen(),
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
