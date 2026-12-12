import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../auth/application/auth_provider.dart';
import '../../application/premium_saju_state.dart';
import '../premium_saju_flow.dart';
import '../premium_saju_theme.dart';
import '../widgets/mini_cover.dart';
import '../widgets/premium_saju_screen_scaffold.dart';
import '../widgets/premium_saju_widgets.dart';
import 'premium_saju_intro_screen.dart';
import 'premium_saju_progress_screen.dart';
import 'premium_saju_reading_screen.dart';
import 'premium_saju_refund_info_screen.dart';
import 'premium_saju_share_screen.dart';
import 'premium_saju_style_screen.dart';

/// README §5 "13 나의 사주 보관함".
///
/// [범위 메모] 여러 건의 발급 이력을 보관하는 서버 목록 API는 Step 3
/// 영역이다. 이 턴에서는 [PremiumSajuState.reportId]로 "현재 세션에서
/// 방금 발급된 리포트 1건"만 표시하는 구조를 먼저 갖추고, 실제 다건 목록은
/// Step 3에서 이 화면의 데이터 소스만 교체하면 되도록 분리해 둔다.
///
/// [QA 수정] README §5 "13" 상태표의 "정상" 행은 버튼 3개
/// ("열기 · ⇩ 저장 · ◈ 다른 색")를 명시하지만, 기존 구현은 "열기"/
/// "◈ 다른 색" 2개뿐이었다 — "⇩ 저장"을 12(다운로드·공유) 화면으로
/// 연결해 추가한다. "환불됨" 행은 서버가 환불 상태를 내려줘야 판정할 수
/// 있어 Step 3(서버 연동) 영역으로 남겨 둔다(현재 [PremiumSajuJobStatus]에
/// 환불 상태 자체가 없음).
class PremiumSajuLibraryScreen extends StatelessWidget {
  const PremiumSajuLibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;
    final premiumState = context.watch<PremiumSajuState>();
    final name = user?.realName?.trim().isNotEmpty == true
        ? user!.realName!
        : (user?.nickname ?? '회원');
    final hasReport = premiumState.reportId != null;
    final isFailed = premiumState.jobStatus == PremiumSajuJobStatus.failed;
    // [Task D2 — 앱 재시작 대응] 스플래시에서 restorePersistedJob()이
    // 복원한 jobId가 있지만 아직 reportResult(완료)도 failed도 아닌 경우
    // — 즉 생성 도중 앱이 종료됐다가 재시작된 상태. jobId 자체는 유효하므로
    // 07 진행 화면으로 다시 들어가면 그 jobId로 폴링이 재개된다(서버
    // DowanyeoReportJob은 이미 백그라운드에서 계속 생성 중이었을 것).
    final isResumable =
        !hasReport && !isFailed && premiumState.jobId != null;

    return PremiumSajuScreenScaffold(
      screenId: PremiumSajuScreenId.library,
      child: Builder(
        builder: (context) {
          final colors = PremiumSajuTheme.of(context);
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: SajuHeaderBar(title: '나의 사주 보관함'),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SajuScreenTitle('나의 사주\n보관함'),
                      const SizedBox(height: 8),
                      SajuBodyText(
                        '발급된 풀이서는 언제든 다시 열고 내려받을 수 있어요.',
                      ),
                      const SizedBox(height: 16),
                      if (isFailed)
                        _LibraryCard(
                          name: name,
                          statusLabel: '● 생성 실패 · 다시 시도 가능',
                          statusColor: kPremiumSajuWarning,
                          actionLabel: '다시 시도',
                          onAction: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const PremiumSajuProgressScreen(),
                            ),
                          ),
                          colors: colors,
                        )
                      else if (isResumable)
                        // [Task D2 — 앱 재시작 대응] 생성 도중 앱이
                        // 종료됐다가 재시작된 경우 — jobId는 복원됐지만
                        // 완료 여부를 아직 모른다. "이어서 확인하기"를
                        // 누르면 07 진행 화면이 같은 jobId로 폴링을
                        // 재개한다(서버는 이미 백그라운드에서 계속 생성
                        // 중이었을 것).
                        _LibraryCard(
                          name: name,
                          statusLabel: '● 생성 중이었어요 · 이어서 확인할게요',
                          statusColor: colors.gold,
                          actionLabel: '이어서 확인하기',
                          onAction: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const PremiumSajuProgressScreen(),
                            ),
                          ),
                          colors: colors,
                        )
                      else if (hasReport)
                        _LibraryCard(
                          name: name,
                          statusLabel: null,
                          actionLabel: null,
                          colors: colors,
                          onOpen: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const PremiumSajuReadingScreen(),
                            ),
                          ),
                          onSave: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const PremiumSajuShareScreen(),
                            ),
                          ),
                          onRestyle: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  const PremiumSajuStyleScreen(isRestyle: true),
                            ),
                          ),
                        )
                      else
                        SajuCard(
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 24),
                              child: SajuBodyText(
                                '아직 발급된 정통종합사주가 없어요.',
                                textAlign: TextAlign.center,
                                color: colors.ivory2,
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 20),
                      GhostButton(
                        label: '+ 다른 사람의 종합사주 신청하기',
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const PremiumSajuIntroScreen(),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      GhostButton(
                        label: '환불 안내',
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const PremiumSajuRefundInfoScreen(),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _LibraryCard extends StatelessWidget {
  const _LibraryCard({
    required this.name,
    required this.colors,
    this.statusLabel,
    this.statusColor,
    this.actionLabel,
    this.onAction,
    this.onOpen,
    this.onSave,
    this.onRestyle,
  });

  final String name;
  final PremiumSajuColors colors;
  final String? statusLabel;
  final Color? statusColor;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onOpen;
  final VoidCallback? onSave;
  final VoidCallback? onRestyle;

  @override
  Widget build(BuildContext context) {
    return SajuCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MiniCover(name: name, width: 64),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$name 님의 정통종합사주',
                  style: TextStyle(
                    fontFamily: PremiumSajuTokens.fontUi,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                    color: colors.ivory,
                  ),
                ),
                const SizedBox(height: 4),
                if (statusLabel != null)
                  Text(
                    statusLabel!,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: statusColor ?? colors.ivory2,
                    ),
                  ),
                const SizedBox(height: 8),
                if (actionLabel != null)
                  SizedBox(
                    height: 36,
                    child: OutlinedButton(
                      onPressed: onAction,
                      child: Text(actionLabel!),
                    ),
                  )
                else
                  Wrap(
                    spacing: 8,
                    children: [
                      _MiniAction(label: '열기', onTap: onOpen, colors: colors),
                      _MiniAction(
                        label: '⇩ 저장',
                        onTap: onSave,
                        colors: colors,
                      ),
                      _MiniAction(
                        label: '◈ 다른 색',
                        onTap: onRestyle,
                        colors: colors,
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniAction extends StatelessWidget {
  const _MiniAction({required this.label, required this.onTap, required this.colors});
  final String label;
  final VoidCallback? onTap;
  final PremiumSajuColors colors;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: colors.line2),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: PremiumSajuTokens.fontUi,
            fontWeight: FontWeight.w600,
            fontSize: 12,
            color: colors.ivory,
          ),
        ),
      ),
    );
  }
}
