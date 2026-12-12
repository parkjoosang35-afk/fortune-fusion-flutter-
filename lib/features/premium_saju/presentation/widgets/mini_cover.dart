import 'package:flutter/material.dart';
import '../../../../core/widgets/sized_asset_image.dart';
import '../premium_saju_theme.dart';

/// README §5 "미니 표지 컴포넌트"(05·09·12·13 공통) — A4 비율(1:1.414),
/// cover.png를 위쪽 78%에 깔고 아래로 navy 막, 아래쪽에 "정통종합사주" +
/// 고객 이름을 새긴다. 테마를 바꾸면 색도 함께 바뀐다.
class MiniCover extends StatelessWidget {
  const MiniCover({super.key, required this.name, this.width = 120});

  final String name;
  final double width;

  static const String _coverAsset = 'assets/premium_saju/art/cover.png';

  @override
  Widget build(BuildContext context) {
    final colors = PremiumSajuTheme.of(context);
    final height = width * 1.414;
    return Container(
      width: width,
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.navy,
        border: Border.all(color: colors.gold.withValues(alpha: 0.5)),
        boxShadow: const [
          BoxShadow(color: Color(0x80000000), blurRadius: 40, offset: Offset(0, 16)),
        ],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 상단 tint 빛
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(-0.4, -1.0),
                radius: 1.2,
                colors: [colors.tint, colors.navy.withValues(alpha: 0)],
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: height * 0.78,
            // [이미지 로딩 버그 수정] 레이아웃 크기 기준
            // cacheWidth/cacheHeight 제한(LayoutBuilder 기반).
            child: SizedAssetImage(
              path: _coverAsset,
              fit: BoxFit.cover,
              alignment: const Alignment(0, -0.7),
              errorBuilder: (context, error, stack) =>
                  ColoredBox(color: colors.tint),
            ),
          ),
          // 아래로 navy 막
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  colors.navy.withValues(alpha: 0),
                  colors.navy.withValues(alpha: 0.92),
                  colors.navy,
                ],
                stops: const [0.4, 0.66, 0.78],
              ),
            ),
          ),
          // 안쪽 금선 테두리
          Padding(
            padding: EdgeInsets.all(width * 0.04),
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(
                  color: colors.gold.withValues(alpha: 0.4),
                  width: 0.8,
                ),
              ),
            ),
          ),
          // 글자
          Align(
            alignment: const Alignment(0, 0.72),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '정통종합사주',
                  style: TextStyle(
                    fontFamily: PremiumSajuTokens.fontUi,
                    fontSize: width * 0.06,
                    color: colors.ivory2,
                  ),
                ),
                SizedBox(height: height * 0.02),
                Text(
                  name,
                  style: TextStyle(
                    fontFamily: PremiumSajuTokens.fontDisplay,
                    fontWeight: FontWeight.w900,
                    fontSize: width * 0.15,
                    letterSpacing: -0.04 * (width * 0.15),
                    color: colors.gold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
