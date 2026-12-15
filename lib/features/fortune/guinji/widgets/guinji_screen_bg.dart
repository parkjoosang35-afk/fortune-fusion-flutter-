// ═══════════════════════════════════════════════════════════════
// FILE: guinji_screen_bg.dart
// PURPOSE: 야명 등불 배경 (남색 라디얼 그라디언트 + 별빛 입자)
// USED IN: 관상/손금 화면의 body 최하단 (Stack 첫 자식으로 배치)
//
// [리디자인 2026-12] 크림/한지 톤 -> 남색 톤 전면 교체.
// `dark` 파라미터는 카메라/로딩처럼 더 어두운 배경이 필요한 화면에서
// 그대로 재사용한다(이미 두 변형을 받는 API라 호출부 변경 불필요).
//
// [상태바 아이콘 밝게 — README §9 "다크/라이트" "관상·손금만 남색 다크.
// 상태바 아이콘 밝게"] 관상·손금 전체 화면이 예외 없이 이 위젯을
// 배경으로 쓰므로(모든 F/P 화면 공통 Stack 첫 자식), 이 한 곳에
// `AnnotatedRegion<SystemUiOverlayStyle>`을 둬 어떤 화면에서 호출해도
// 상태바(시계·배터리·신호) 아이콘이 남색 배경 위에서 흰색으로 밝게
// 보이도록 한다 — 화면마다 개별 처리할 필요가 없다. `AnnotatedRegion`은
// 위젯 트리 내 위치(Stack의 몇 번째 자식인지)와 무관하게 동작하므로
// `Positioned.fill(child: GuinjiScreenBg())`로 쓰여도 문제없다.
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
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import '../theme/guinji_colors.dart';

class GuinjiScreenBg extends StatelessWidget {
  /// 카메라/로딩 등 더 어두운 풀스크린 화면용 dark 모드.
  final bool dark;

  const GuinjiScreenBg({super.key, this.dark = false});

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: dark ? _buildDark() : _buildLight(),
    );
  }

  Widget _buildDark() {
    return Container(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment.center,
          radius: 1.0,
          colors: [Color(0xFF0C1220), Color(0xFF000000)],
          stops: [0, 0.85],
        ),
      ),
    );
  }

  Widget _buildLight() {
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
            left: -60,
            top: -60,
            child: Container(
              width: 280,
              height: 280,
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
            right: -60,
            bottom: -60,
            child: Container(
              width: 280,
              height: 280,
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
