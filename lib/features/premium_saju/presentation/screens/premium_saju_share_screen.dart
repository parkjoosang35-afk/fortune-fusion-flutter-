import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../auth/application/auth_provider.dart';
import '../premium_saju_flow.dart';
import '../premium_saju_theme.dart';
import '../widgets/mini_cover.dart';
import '../widgets/premium_saju_screen_scaffold.dart';
import '../widgets/premium_saju_widgets.dart';

/// README §5 "12 다운로드 · 공유".
///
/// [범위 메모] 실제 PDF 서명 URL 발급/다운로드/share intent 연동은 Step 3
/// 서버 작업이다. 이 턴에서는 README가 명시한 화면 구성(파일 카드, 두 버튼,
/// 안내 문구)만 갖추고, 버튼 동작은 추후 연결 지점을 명확히 남긴 스낵바로
/// 대체한다(가짜 진행 타이머나 거짓 완료 표시는 하지 않는다 — 버튼을 누르면
/// "아직 연결되지 않았다"는 사실을 그대로 보여 준다).
class PremiumSajuShareScreen extends StatelessWidget {
  const PremiumSajuShareScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;
    final name = user?.realName?.trim().isNotEmpty == true
        ? user!.realName!
        : (user?.nickname ?? '회원');

    return PremiumSajuScreenScaffold(
      screenId: PremiumSajuScreenId.share,
      child: Builder(
        builder: (context) {
          final colors = PremiumSajuTheme.of(context);
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: SajuHeaderBar(title: '다운로드 · 공유'),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: Column(
                    children: [
                      SajuCard(
                        child: Row(
                          children: [
                            MiniCover(name: name, width: 64),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${name}_정통종합사주.pdf',
                                    style: TextStyle(
                                      fontFamily: PremiumSajuTokens.fontUi,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5,
                                      color: colors.ivory,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'A4 · 전체 풀이 · 약 6.8MB · 한글 폰트 포함',
                                    style: TextStyle(
                                      fontFamily: PremiumSajuTokens.fontUi,
                                      fontSize: 11.5,
                                      color: colors.ivory2,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      GoldButton(
                        label: '⇩ 기기에 PDF 저장',
                        onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('PDF 저장 연동은 다음 단계에서 이어집니다'),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      GhostButton(
                        label: '↗ 다른 앱으로 공유',
                        onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('공유 연동은 다음 단계에서 이어집니다'),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      SajuBodyText(
                        '파일에는 구매자 정보가 은은하게 새겨져 있어요. '
                        '개인 소장용으로 이용해 주세요.',
                        textAlign: TextAlign.center,
                        fontSize: 12.5,
                        color: colors.ivory2,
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
