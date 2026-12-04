// lib/core/responsive/adaptive_scaffold.dart
//
// [Phase1 완결] 귀인지도-반응형-개발지시서-v1.md §4.5를 그대로 채택한다.
// 원문 스켈레톤:
//   // WidthClass.compact/medium -> NavigationBar
//   // expanded+ -> NavigationRail
//   // body는 항상 각 화면의 AdaptivePage
//   class AdaptiveScaffold extends StatelessWidget { ... }
//
// 전역 내비게이션(하단 탭바)이 있는 화면에서 쓰는 뼈대다 — compact/medium
// 너비(폰 세로/태블릿 좁은 모드)에서는 익숙한 하단 NavigationBar를 쓰고,
// expanded 이상(태블릿 가로, 폴드 펼침, 데스크톱 웹)에서는 옆에 고정된
// NavigationRail로 전환해 가로 공간을 낭비하지 않는다. body 자체는 이
// 위젯이 스타일을 정하지 않고, 호출 측이 넘긴 위젯(통상
// `AdaptivePage`)을 그대로 배치한다.
//
// 이 파일 작성 시점에는 lib/features/** 화면 코드를 참조·수정하지
// 않는다(1d — "화면 적용 0").
import 'package:flutter/material.dart';

import 'responsive_scope.dart';
import 'responsive_spec.dart';

/// 하단 탭 내비게이션이 있는 화면의 반응형 뼈대.
///
/// [WidthClass.compact]/[WidthClass.medium]에서는 하단 [NavigationBar]를,
/// [WidthClass.expanded] 이상에서는 좌측 고정 [NavigationRail]을 쓴다.
/// [body]는 두 경우 모두 그대로 전달되며, 호출 측에서 이미
/// `AdaptivePage`로 감싼 콘텐츠를 넘기는 것을 전제로 한다(§4.5 원문
/// "body는 항상 각 화면의 AdaptivePage").
class AdaptiveScaffold extends StatelessWidget {
  const AdaptiveScaffold({
    super.key,
    required this.body,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    this.appBar,
    this.floatingActionButton,
  });

  /// 화면 본문. 통상 `AdaptivePage`로 이미 감싼 위젯을 전달한다.
  final Widget body;

  /// 탭 목록. [NavigationBar]와 [NavigationRail] 양쪽에서 공유되는
  /// 단일 소스 — 탭이 늘어나거나 아이콘이 바뀌어도 한 곳만 고치면 된다.
  final List<NavigationDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  final PreferredSizeWidget? appBar;
  final Widget? floatingActionButton;

  @override
  Widget build(BuildContext context) {
    final spec = context.spec;
    final useRail =
        spec.widthClass != WidthClass.compact &&
        spec.widthClass != WidthClass.medium;

    if (!useRail) {
      // compact/medium: 익숙한 하단 NavigationBar.
      return Scaffold(
        appBar: appBar,
        body: body,
        bottomNavigationBar: NavigationBar(
          selectedIndex: selectedIndex,
          onDestinationSelected: onDestinationSelected,
          destinations: destinations,
        ),
        floatingActionButton: floatingActionButton,
      );
    }

    // expanded 이상: 좌측 고정 NavigationRail + body.
    return Scaffold(
      appBar: appBar,
      body: Row(
        children: [
          NavigationRail(
            selectedIndex: selectedIndex,
            onDestinationSelected: onDestinationSelected,
            labelType: NavigationRailLabelType.all,
            destinations: [
              for (final d in destinations)
                NavigationRailDestination(
                  icon: d.icon,
                  selectedIcon: d.selectedIcon,
                  label: Text(d.label),
                ),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: body),
        ],
      ),
      floatingActionButton: floatingActionButton,
    );
  }
}
