import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../auth/application/auth_provider.dart';
import '../../domain/premium_saju_story.dart';
import '../premium_saju_flow.dart';
import '../premium_saju_theme.dart';
import '../widgets/premium_saju_screen_scaffold.dart';
import '../widgets/premium_saju_widgets.dart';
import '../widgets/story_card.dart';
import 'premium_saju_part_detail_screen.dart';
import 'premium_saju_reading_screen.dart';
import 'premium_saju_share_screen.dart';
import 'premium_saju_style_screen.dart';

/// README §5 "10 요약 뷰어".
///
/// 하단 탭(요약 · 풀이서 · 보관함)은 이 화면이 전역 하단바를 대신하는
/// 그룹4(소장) 전용 탭으로, 기존 앱의 전역 하단바(MainBottomNavBar)와는
/// 다른 보조 탭이다 — 기존 전역 하단바 자체를 바꾸지 않는다는 원칙과
/// 충돌하지 않도록 이 화면 안에서만 쓰는 로컬 탭으로 구현한다.
class PremiumSajuSummaryScreen extends StatelessWidget {
  const PremiumSajuSummaryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;
    final name = user?.realName?.trim().isNotEmpty == true
        ? user!.realName!
        : (user?.nickname ?? '회원');

    return PremiumSajuScreenScaffold(
      screenId: PremiumSajuScreenId.summary,
      child: Builder(
        builder: (context) {
          final colors = PremiumSajuTheme.of(context);
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: SajuHeaderBar(title: '정통종합사주'),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SajuScreenTitle('$name 님만을 위한\n인생풀이가 완성됐어요', fontSize: 22),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: GoldButton(
                              label: '풀이서 열기',
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      const PremiumSajuReadingScreen(),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: GhostButton(
                              label: '⇩ 저장',
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      const PremiumSajuShareScreen(),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: GhostButton(
                              label: '◈ 색',
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const PremiumSajuStyleScreen(
                                    isRestyle: true,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SajuSectionLabel(text: '핵심 발견'),
                      SizedBox(
                        height: 110,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: 3,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 10),
                          itemBuilder: (context, i) => Container(
                            width: 220,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: colors.card,
                              borderRadius: BorderRadius.circular(
                                PremiumSajuTokens.radiusCard,
                              ),
                              border: Border.all(color: colors.cardBorder),
                            ),
                            child: SajuBodyText(
                              _kHighlights[i],
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ),
                      const SajuSectionLabel(text: '아홉 개 이야기'),
                      ...kPremiumSajuStories.map(
                        (story) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(
                              PremiumSajuTokens.radiusCard,
                            ),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    PremiumSajuPartDetailScreen(story: story),
                              ),
                            ),
                            child: StoryCard(story: story, width: double.infinity),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SajuBodyText(
                        '귀인지도 사주엔진의 계산을 바탕으로 도완녀 선생님의 '
                        '시선으로 풀어낸 인생풀이예요. 의료 · 투자 판단을 '
                        '대신하지 않아요.',
                        fontSize: 12,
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

const _kHighlights = [
  '타고난 기질이 삶의 고비마다 든든한 버팀목이 되어 줘요.',
  '관계 속에서 진가가 드러나는 사주예요.',
  '꾸준함이 쌓여 큰 흐름을 만드는 시기가 다가와요.',
];
