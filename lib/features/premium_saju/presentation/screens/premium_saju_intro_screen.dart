import 'package:flutter/material.dart';

import '../../domain/premium_saju_story.dart';
import '../premium_saju_flow.dart';
import '../premium_saju_theme.dart';
import '../widgets/premium_saju_screen_scaffold.dart';
import '../widgets/premium_saju_widgets.dart';
import '../widgets/story_card.dart';
import 'premium_saju_basic_screen.dart';

/// README §5 "01 정통종합사주 소개" — `app3-screens.jsx`의 `A3Intro` 1:1 포팅.
///
/// 00 메인 배너를 누르면 이 화면으로 들어온다. 여기서는 하단바가 보이지
/// 않는 화면(결제/생성류)이 아니므로 README 공통 규칙("상단: 왼쪽
/// 뒤로가기 · 가운데 제목 · 오른쪽 선택 아이콘")에 맞춰 상단에 ✕ 버튼만
/// 두고(원본 JSX와 동일), 전역 하단바는 이 화면이 `Navigator.push`로
/// 진입하는 보조 플로우라 그대로 숨겨진 채 유지한다(기존 앱 전역
/// 하단바/네비게이션 동작을 바꾸지 않음 — DEV_PROMPT.md 금지사항).
class PremiumSajuIntroScreen extends StatelessWidget {
  const PremiumSajuIntroScreen({super.key});

  static const String _heroAsset = 'assets/premium_saju/art/hero.png';

  @override
  Widget build(BuildContext context) {
    return PremiumSajuScreenScaffold(
      screenId: PremiumSajuScreenId.intro,
      child: Builder(
        builder: (context) {
          final colors = PremiumSajuTheme.of(context);
          return Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 위쪽 500px — hero.png 전체 화면 + 위아래 navy 막.
                      SizedBox(
                        height: 500,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.asset(
                              _heroAsset,
                              fit: BoxFit.cover,
                              alignment: const Alignment(0, -0.76),
                              errorBuilder: (context, error, stack) =>
                                  ColoredBox(color: colors.navy),
                            ),
                            DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    colors.navy.withValues(alpha: 0.55),
                                    colors.navy.withValues(alpha: 0),
                                    colors.navy.withValues(alpha: 0),
                                    colors.navy,
                                  ],
                                  stops: const [0, 0.18, 0.58, 1.0],
                                ),
                              ),
                            ),
                            Positioned(
                              top: 8,
                              left: 4,
                              right: 4,
                              child: SajuHeaderBar(
                                title: '정통종합사주',
                                showBack: false,
                                trailing: IconCircleButton(
                                  onPressed: () =>
                                      Navigator.of(context).maybePop(),
                                  child: Icon(
                                    Icons.close,
                                    size: 18,
                                    color: colors.ivory,
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              left: 20,
                              right: 20,
                              bottom: 10,
                              child: Column(
                                children: [
                                  // [QA 수정] 'PART'가 영문 단위로 노출되어
                                  // README §3-1 "영문 모노 라벨(`8 PARTS` 등)
                                  // 넣지 않음" 금지와 사실상 같은 위반이었다.
                                  // README §5 "01"의 안내 카드 셋째
                                  // "PDF · 평생 소장"(PDF는 §3-1 유일 예외
                                  // 단어) 문구로 교체.
                                  SajuCaptionLabel(
                                    'PDF · 평생 소장',
                                    color: colors.gold,
                                  ),
                                  const SizedBox(height: 8),
                                  SajuScreenTitle(
                                    '한 사람의 인생을\n전체 풀이에 담은 인생풀이',
                                    fontSize: 27,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: SajuBodyText(
                                '귀인지도 사주엔진이 계산하고,\n'
                                '도완녀 선생님의 시선으로 따뜻하게 풀어 드려요.',
                                textAlign: TextAlign.center,
                              ),
                            ),
                            const SajuSectionLabel(text: '도완녀의 아홉 개 이야기'),
                            SizedBox(
                              height: 150,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                padding: EdgeInsets.zero,
                                itemCount: kPremiumSajuStories.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(width: 10),
                                itemBuilder: (context, i) =>
                                    StoryCard(story: kPremiumSajuStories[i]),
                              ),
                            ),
                            const SizedBox(height: 12),
                            _InfoCardsRow(),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                child: GoldButton(
                  label: '정통종합사주 신청하기',
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const PremiumSajuBasicScreen(),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// README §5 01 "안내 카드" — 2칸 배열("기존 정보 · 자동 연결",
/// "추가 질문 · 선택 사항") + 2칸을 다 쓰는 넓은 카드("PDF · 평생 소장").
class _InfoCardsRow extends StatelessWidget {
  const _InfoCardsRow();

  static const List<(String, String)> _rows = [
    ('기존 정보', '자동 연결'),
    ('추가 질문', '선택 사항'),
    ('PDF', '평생 소장'),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = PremiumSajuTheme.of(context);
    Widget cell((String, String) r) => SajuCard(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            r.$1,
            style: TextStyle(
              fontFamily: PremiumSajuTokens.fontUi,
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: colors.ivory,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            r.$2,
            style: TextStyle(fontSize: 12, color: colors.ivory2),
          ),
        ],
      ),
    );
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: cell(_rows[0])),
            const SizedBox(width: 8),
            Expanded(child: cell(_rows[1])),
          ],
        ),
        const SizedBox(height: 8),
        cell(_rows[2]),
      ],
    );
  }
}

