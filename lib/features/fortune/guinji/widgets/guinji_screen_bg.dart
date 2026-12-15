// ═══════════════════════════════════════════════════════════════
// FILE: guinji_screen_bg.dart
// PURPOSE: 야명 등불 배경 (남색 라디얼 그라디언트 + 별빛 입자)
// USED IN: 관상/손금 화면의 body 최하단 (Stack 첫 자식으로 배치)
//
// [리디자인 2026-12] 크림/한지 톤 -> 남색 톤 전면 교체.
// `dark` 파라미터는 카메라/로딩처럼 더 어두운 배경이 필요한 화면에서
// 그대로 재사용한다(이미 두 변형을 받는 API라 호출부 변경 불필요).
//
// 사용 예:
//   Scaffold(
//     body: Stack(children: [
//       const GuinjiScreenBg(),
//       SafeArea(child: ...),
//     ]),
//   )
// ═══════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';
import '../theme/guinji_colors.dart';

class GuinjiScreenBg extends StatelessWidget {
  /// 카메라/로딩 등 더 어두운 풀스크린 화면용 dark 모드.
  final bool dark;

  const GuinjiScreenBg({super.key, this.dark = false});

  @override
  Widget build(BuildContext context) {
    if (dark) {
      return Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.center,
            radius: 1.0,
            colors: [
              Color(0xFF0C1220),
              Color(0xFF000000),
            ],
            stops: [0, 0.85],
          ),
        ),
      );
    }
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [GuinjiColors.bg1, GuinjiColors.bg2],
        ),
      ),
      child: Stack(
        children: [
          // 중앙 상단 bgMid 라디얼 워시(70%×38% at 50% 36%).
          Positioned.fill(
            child: Align(
              alignment: const Alignment(0, -0.28),
              child: FractionallySizedBox(
                widthFactor: 1.0,
                heightFactor: 0.62,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      radius: 0.9,
                      colors: [
                        GuinjiColors.bgMid.withValues(alpha: 0.9),
                        GuinjiColors.bgMid.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          // 좌상단 금빛 글로우(미세).
          Positioned(
            left: -60, top: -60,
            child: Container(
              width: 280, height: 280,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    GuinjiColors.glow.withValues(alpha: 0.08),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          // 우하단 스카이 글로우(미세).
          Positioned(
            right: -60, bottom: -60,
            child: Container(
              width: 280, height: 280,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    GuinjiColors.crystal.withValues(alpha: 0.06),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
