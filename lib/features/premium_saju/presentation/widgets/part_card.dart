import 'package:flutter/material.dart';
import '../../domain/premium_saju_part.dart';
import '../premium_saju_theme.dart';

/// README §5 01화면 "여덟 개의 이야기" 가로 카드 — 200×150, 모서리 12,
/// PART 그림 + 아래쪽 navy 막 + 한글 제목.
class PartCard extends StatelessWidget {
  const PartCard({
    super.key,
    required this.part,
    this.onTap,
    this.width = 200,
    this.height = 150,
  });

  final PremiumSajuPart part;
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
              part.artAsset,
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
                    '${part.no}번째 이야기',
                    style: TextStyle(
                      fontFamily: PremiumSajuTokens.fontUi,
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                      color: colors.gold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    part.title,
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
