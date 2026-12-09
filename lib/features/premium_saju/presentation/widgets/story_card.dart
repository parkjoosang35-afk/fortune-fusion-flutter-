import 'package:flutter/material.dart';
import '../../domain/premium_saju_story.dart';
import '../premium_saju_theme.dart';

/// 01 소개 화면 "도완녀의 아홉 개 이야기" 가로 카드 — [PartCard]와 같은
/// 레이아웃(200×150, 모서리 12, 그림 + 아래쪽 navy 막)을 쓰되,
/// [PremiumSajuStory](11번 풀이 열람 화면의 9개 이야기 축)를 표시한다.
///
/// 이 화면에 보여 주는 미리보기는 실제로 고객이 11번 화면에서 읽게 될
/// 글 구성과 같아야 한다는 사용자 피드백에 따라, 기존에 쓰던
/// [PremiumSajuPart](8개 PDF 챕터 축)를 더 이상 이 카드에 쓰지 않는다.
class StoryCard extends StatelessWidget {
  const StoryCard({
    super.key,
    required this.story,
    this.onTap,
    this.width = 200,
    this.height = 150,
  });

  final PremiumSajuStory story;
  final VoidCallback? onTap;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = PremiumSajuTheme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
        height: height,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(PremiumSajuTokens.radiusCard),
          border: Border.all(color: colors.line),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              story.artAsset,
              fit: BoxFit.cover,
              alignment: const Alignment(0.4, 0),
              errorBuilder: (context, error, stack) =>
                  ColoredBox(color: colors.tint),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                    colors.navy.withValues(alpha: 0.92),
                    colors.navy.withValues(alpha: 0),
                  ],
                  stops: const [0, 0.7],
                ),
              ),
            ),
            Positioned(
              left: 12,
              right: 12,
              bottom: 10,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    story.ordinal,
                    style: TextStyle(
                      fontFamily: PremiumSajuTokens.fontUi,
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                      color: colors.gold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    story.title,
                    style: TextStyle(
                      fontFamily: PremiumSajuTokens.fontUi,
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                      color: colors.ivory,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
