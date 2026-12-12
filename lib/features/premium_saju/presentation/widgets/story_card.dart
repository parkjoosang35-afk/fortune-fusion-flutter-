import 'package:flutter/material.dart';
import '../../../../core/widgets/sized_asset_image.dart';
import '../../domain/premium_saju_story.dart';
import '../premium_saju_theme.dart';

/// 01 소개 · 10 요약 · 10b 이야기 상세 화면에서 공통으로 쓰는 가로 카드
/// (200×150, 모서리 12, 그림 + 아래쪽 navy 막) — [PremiumSajuStory](도완녀
/// 9섹션 기준 "아홉 개 이야기")를 표시한다.
///
/// 이 화면에 보여 주는 미리보기는 실제로 고객이 11번 풀이 열람 화면에서
/// 읽게 될 글 구성과 같아야 한다는 사용자 피드백에 따라, 폐기된
/// premium_saju_v2의 8-PART 축은 쓰지 않는다(2026-12 정리로 premium_saju
/// 전체 화면이 이 Story(9개) 축 하나로 통일됨).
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
            // [이미지 로딩 버그 수정 — 9개 이야기 카드 그리드] 여러 장이
            // 동시에 뜨는 화면에서 cacheWidth/cacheHeight 없이 원본
            // 해상도로 디코딩되며 완료 순서가 제각각이라 한 장씩 뜨는
            // 것처럼 보였다. width×height 표시 크기로 제한한다.
            SizedAssetImage(
              path: story.artAsset,
              width: width,
              height: height,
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
