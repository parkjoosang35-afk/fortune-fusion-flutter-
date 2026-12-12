import 'package:flutter/material.dart';
import '../../../../core/widgets/sized_asset_image.dart';
import '../premium_saju_theme.dart';
import '../screens/premium_saju_intro_screen.dart';
import 'sigil_painter.dart';

/// README §5 "00 귀인지도 메인 — 정통종합사주 배너"
///
/// 기존 메인 목록(귀인지도 홈 v2 시트)의 관상 · 손금 카드 바로 아래에
/// 삽입하는 전용 배너. 궁합지도 큰 카드와 같은 가로 꽉 참 크기이되,
/// 높이는 README 스펙(176)을 그대로 따른다(궁합지도 큰 카드의 184와는
/// 별개 — 이 배너 자신의 전용 치수).
///
/// 이 위젯은 앱 전역 테마(AppTheme.light) 밖에서 쓰이므로, 자체적으로
/// `PremiumSajuTheme.build(sintong)`을 씌워 정통종합사주 전용 다크/골드
/// 팔레트를 독립적으로 적용한다(홈 화면의 다른 영역에 영향 없음).
class PremiumSajuBanner extends StatelessWidget {
  const PremiumSajuBanner({super.key});

  static const String _heroAsset = 'assets/premium_saju/art/hero.png';

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: PremiumSajuTheme.build(PremiumSajuThemeId.sintong),
      child: Builder(
        builder: (context) {
          final colors = PremiumSajuTheme.of(context);
          return GestureDetector(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const PremiumSajuIntroScreen(),
              ),
            ),
            child: Container(
              height: 176,
              width: double.infinity,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colors.gold.withValues(alpha: 0.55)),
                boxShadow: [
                  BoxShadow(
                    color: colors.gold.withValues(alpha: 0.18),
                    blurRadius: 30,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // 배경 — hero.png cover, position 50% 22%.
                  // [이미지 로딩 버그 수정] 레이아웃 크기(176 높이) 기준
                  // cacheWidth/cacheHeight 제한.
                  SizedAssetImage(
                    path: _heroAsset,
                    fit: BoxFit.cover,
                    alignment: const Alignment(0, -0.56),
                    errorBuilder: (context, error, stack) =>
                        ColoredBox(color: colors.navy),
                  ),
                  // 왼쪽 → 오른쪽으로 어두워지는 막.
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          colors.navy.withValues(alpha: 0.88),
                          colors.navy.withValues(alpha: 0.55),
                          colors.navy.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                  // 아래쪽 막(제목 가독성).
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          colors.navy.withValues(alpha: 0),
                          colors.navy.withValues(alpha: 0.6),
                        ],
                        stops: const [0.4, 1.0],
                      ),
                    ),
                  ),
                  // 오른쪽 위 — 회전하는 마법진(210px, 금색 35%).
                  Positioned(
                    top: -60,
                    right: -60,
                    child: IgnorePointer(
                      child: SpinningSigil(size: 210, opacity: 0.35),
                    ),
                  ),
                  // 오른쪽 위 — "PDF 소장" 배지.
                  Positioned(
                    top: 12,
                    right: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFD23F),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        'PDF 소장',
                        style: TextStyle(
                          fontFamily: PremiumSajuTokens.fontUi,
                          fontWeight: FontWeight.w800,
                          fontSize: 9.5,
                          color: Color(0xFF241B3A),
                        ),
                      ),
                    ),
                  ),
                  // 왼쪽 아래 — 제목 · 설명.
                  Positioned(
                    left: 16,
                    right: 60,
                    bottom: 14,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '정통종합사주',
                          style: TextStyle(
                            fontFamily: PremiumSajuTokens.fontDisplay,
                            fontWeight: FontWeight.w900,
                            fontSize: 21,
                            color: colors.ivory,
                            shadows: const [
                              Shadow(color: Color(0xCC000000), blurRadius: 8),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '한 사람의 인생을 깊은 인생풀이로',
                          style: TextStyle(
                            fontFamily: PremiumSajuTokens.fontUi,
                            fontWeight: FontWeight.w600,
                            fontSize: 11,
                            color: colors.ivory.withValues(alpha: 0.85),
                            shadows: const [
                              Shadow(color: Color(0xCC000000), blurRadius: 6),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  // 오른쪽 아래 — 28px 금색 원 버튼.
                  Positioned(
                    right: 14,
                    bottom: 14,
                    child: Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          center: const Alignment(-0.3, -0.4),
                          colors: [
                            const Color(0xFFF6E6A8),
                            colors.gold,
                            const Color(0xFF7E6420),
                          ],
                          stops: const [0, 0.5, 1.0],
                        ),
                      ),
                      child: const Icon(
                        Icons.chevron_right_rounded,
                        size: 16,
                        color: Color(0xFF1A1406),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
