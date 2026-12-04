// test/core/responsive/adaptive_scaffold_test.dart
//
// [Phase1 완결] 귀인지도-반응형-개발지시서-v1.md §4.5를 검증한다:
// WidthClass.compact/medium에서는 하단 NavigationBar, expanded 이상에서는
// 좌측 NavigationRail로 전환되는지 확인한다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_app/core/responsive/adaptive_scaffold.dart';
import 'package:flutter_app/core/responsive/responsive_scope.dart';
import 'package:flutter_app/core/responsive/responsive_spec.dart';

ResponsiveSpec _spec(Size size) => ResponsiveSpec(
  size: size,
  viewport: size,
  safeArea: EdgeInsets.zero,
  viewInsets: EdgeInsets.zero,
  textScale: 1.0,
  orientation: Orientation.portrait,
  displayFeatures: const [],
);

Widget _harness(ResponsiveSpec spec) {
  return MaterialApp(
    home: ResponsiveScope(
      spec: spec,
      child: AdaptiveScaffold(
        body: const Center(child: Text('BODY')),
        selectedIndex: 0,
        onDestinationSelected: (_) {},
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: '홈'),
          NavigationDestination(icon: Icon(Icons.person), label: '마이'),
        ],
      ),
    ),
  );
}

void main() {
  testWidgets('WidthClass.compact(390)에서는 하단 NavigationBar를 쓴다', (
    tester,
  ) async {
    await tester.pumpWidget(_harness(_spec(const Size(390, 844))));
    await tester.pump();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.text('BODY'), findsOneWidget);
  });

  testWidgets('WidthClass.medium(700)에서도 하단 NavigationBar를 쓴다', (tester) async {
    await tester.pumpWidget(_harness(_spec(const Size(700, 900))));
    await tester.pump();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
  });

  testWidgets('WidthClass.expanded(900) 이상에서는 좌측 NavigationRail로 전환된다', (
    tester,
  ) async {
    await tester.pumpWidget(_harness(_spec(const Size(900, 1200))));
    await tester.pump();

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('BODY'), findsOneWidget);
  });

  testWidgets('destinations 목록이 NavigationBar/Rail 양쪽에서 동일하게 반영된다', (
    tester,
  ) async {
    await tester.pumpWidget(_harness(_spec(const Size(1200, 800))));
    await tester.pump();

    final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
    expect(rail.destinations.length, 2);
  });

  testWidgets('탭을 선택하면 onDestinationSelected 콜백이 호출된다(compact)', (
    tester,
  ) async {
    int? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: ResponsiveScope(
          spec: _spec(const Size(390, 844)),
          child: AdaptiveScaffold(
            body: const SizedBox(),
            selectedIndex: 0,
            onDestinationSelected: (i) => selected = i,
            destinations: const [
              NavigationDestination(icon: Icon(Icons.home), label: '홈'),
              NavigationDestination(icon: Icon(Icons.person), label: '마이'),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('마이'));
    await tester.pump();
    expect(selected, 1);
  });
}
