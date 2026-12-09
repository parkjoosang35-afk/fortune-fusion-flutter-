import 'package:flutter/material.dart';

import '../premium_saju_flow.dart';
import '../premium_saju_theme.dart';

/// 정통종합사주 28화면 공용 셸 — `PremiumSajuTheme.build()`로 서브트리를
/// 감싸고, [screenId]가 `A3_NO_BACK`에 속하면 뒤로가기(시스템 제스처/
/// 버튼 포함)를 막는다(README §5 "뒤로가기도 숨깁니다").
///
/// [하단바] 이 화면들은 대부분 `Navigator.push`로 전역 하단바 셸
/// (`global_bottom_nav_shell.dart`) 밖에서 진입하므로, 하단바를 "숨기는"
/// 쪽은 사실 기본 동작(처음부터 안 그림)이고, [screenId]가 그룹1(신청)
/// 소개/기본정보처럼 하단바를 "보여줘야 하는" 화면이면 호출부가 직접
/// `bottomNavigationBar`를 채워 넣는다. 이 스캐폴드는 하단바 유무를
/// 강제하지 않고 뒤로가기 차단만 공통 처리한다(단일 책임 원칙).
class PremiumSajuScreenScaffold extends StatelessWidget {
  const PremiumSajuScreenScaffold({
    super.key,
    required this.screenId,
    required this.child,
    this.themeId = PremiumSajuThemeId.sintong,
    this.bottomNavigationBar,
    this.resizeToAvoidBottomInset = true,
  });

  final PremiumSajuScreenId screenId;
  final Widget child;
  final PremiumSajuThemeId themeId;
  final Widget? bottomNavigationBar;
  final bool resizeToAvoidBottomInset;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: PremiumSajuTheme.build(themeId),
      child: Builder(
        builder: (context) {
          final colors = PremiumSajuTheme.of(context);
          return PopScope(
            canPop: !screenId.hidesBackButton,
            child: Scaffold(
              resizeToAvoidBottomInset: resizeToAvoidBottomInset,
              backgroundColor: colors.navy,
              body: DecoratedBox(
                decoration: colors.screenBackground,
                child: SafeArea(child: child),
              ),
              bottomNavigationBar: bottomNavigationBar,
            ),
          );
        },
      ),
    );
  }
}
