import 'package:flutter/material.dart';

import '../../../../core/widgets/midnight_bottom_nav.dart';
import '../screens/shrine_v3_box_screen.dart';
import '../screens/shrine_v3_main_screen.dart';
import 'dowannyeo_intro_sheet.dart';

/// README §1/§2 — 「도완녀의 부적」 전용 하단 탭바 4칸: 홈(→ 귀인지도) ·
/// 도완녀의 부적 · 부적함 · 선생님(→ M1 바텀시트).
///
/// 기존 전역 [MainBottomNavBar]는 "선생님" 개념이 없는 공용 4탭(홈/
/// 소원방/복주머니/마이)이라 그대로 재사용할 수 없다 — 이 화면군(S1/S2/
/// S3/S6)에서만 쓰는 전용 탭 구성을 새로 만들고, [MidnightBottomNavBar]
/// 공용 위젯(아이콘/배경/글꼴 등 시각 스펙)은 그대로 재사용한다.
class ShrineV3BottomNavBar extends StatelessWidget {
  const ShrineV3BottomNavBar({super.key, required this.currentIndex});

  /// 0 홈 · 1 도완녀의 부적(메인) · 2 부적함 · 3 선생님(탭 전환 아님 —
  /// 항상 M1을 열고 현재 화면에 머문다).
  final int currentIndex;

  static const _tabs = [
    MidnightNavTabData(iconKey: 'home', label: '홈'),
    MidnightNavTabData(iconKey: 'shrine', label: '도완녀의 부적'),
    MidnightNavTabData(iconKey: 'pouch', label: '부적함'),
    MidnightNavTabData(iconKey: 'my', label: '선생님'),
  ];

  void _onTap(BuildContext context, int index) {
    switch (index) {
      case 0:
        // 홈(→ 귀인지도): 전역 AppShell 0번 탭으로 스택을 정리하고 복귀.
        Navigator.of(
          context,
        ).pushNamedAndRemoveUntil('/home', (route) => false, arguments: 0);
        return;
      case 1:
        if (currentIndex == 1) return;
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const ShrineV3MainScreen()),
          (route) => route.isFirst,
        );
        return;
      case 2:
        if (currentIndex == 2) return;
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const ShrineV3BoxScreen()),
        );
        return;
      case 3:
        // 선생님: 탭 이동이 아니라 M1 바텀시트만 연다(현재 화면 유지).
        showDowannyeoIntroSheet(context);
        return;
    }
  }

  @override
  Widget build(BuildContext context) {
    return MidnightBottomNavBar(
      currentIndex: currentIndex,
      tabs: _tabs,
      onTap: (i) => _onTap(context, i),
    );
  }
}
