// test/core/responsive/two_pane_test.dart
//
// [Phase1 완결] 귀인지도-반응형-개발지시서-v1.md §4.6 + Phase1-지시서
// §14("힌지 위에 인터랙티브 요소 배치 금지")를 검증한다. 힌지가 있으면
// 힌지 경계에서 분할, 힌지가 없고 breakpoint 이상이면 40:60 비율 분할,
// 좁으면 detail 단일 패널만 노출하는지 확인한다.
import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_app/core/responsive/responsive_scope.dart';
import 'package:flutter_app/core/responsive/responsive_spec.dart';
import 'package:flutter_app/core/responsive/two_pane.dart';

ResponsiveSpec _spec({
  required Size size,
  List<DisplayFeature> displayFeatures = const [],
}) => ResponsiveSpec(
  size: size,
  viewport: size,
  safeArea: EdgeInsets.zero,
  viewInsets: EdgeInsets.zero,
  textScale: 1.0,
  orientation: Orientation.portrait,
  displayFeatures: displayFeatures,
);

Widget _withSpec(ResponsiveSpec spec, Widget child) {
  return MaterialApp(
    home: ResponsiveScope(spec: spec, child: child),
  );
}

void main() {
  testWidgets('좁은 화면(390x844, 힌지 없음)에서는 detail만 단일 패널로 노출된다', (tester) async {
    await tester.pumpWidget(
      _withSpec(
        _spec(size: const Size(390, 844)),
        const TwoPane(master: Text('MASTER'), detail: Text('DETAIL')),
      ),
    );
    await tester.pump();

    expect(find.text('DETAIL'), findsOneWidget);
    expect(find.text('MASTER'), findsNothing);
  });

  testWidgets('breakpoint 이상(900x1200, 힌지 없음)에서는 40:60 비율로 분할한다', (
    tester,
  ) async {
    await tester.pumpWidget(
      _withSpec(
        _spec(size: const Size(900, 1200)),
        const TwoPane(master: Text('MASTER'), detail: Text('DETAIL')),
      ),
    );
    await tester.pump();

    expect(find.text('MASTER'), findsOneWidget);
    expect(find.text('DETAIL'), findsOneWidget);
    expect(find.byType(VerticalDivider), findsOneWidget);

    final masterBox = tester.getSize(
      find.ancestor(of: find.text('MASTER'), matching: find.byType(SizedBox)),
    );
    expect(masterBox.width, closeTo(900 * 0.4, 0.5));
  });

  testWidgets('힌지가 있으면 힌지 경계에서 정확히 분할하고 좌우 12dp 여백을 둔다', (tester) async {
    final hingeFeature = DisplayFeature(
      bounds: const Rect.fromLTWH(438, 0, 24, 1200), // center.dx = 450
      type: DisplayFeatureType.hinge,
      state: DisplayFeatureState.postureFlat,
    );
    await tester.pumpWidget(
      _withSpec(
        _spec(size: const Size(900, 1200), displayFeatures: [hingeFeature]),
        const TwoPane(master: Text('MASTER'), detail: Text('DETAIL')),
      ),
    );
    await tester.pump();

    expect(find.text('MASTER'), findsOneWidget);
    expect(find.text('DETAIL'), findsOneWidget);

    // 힌지 중심(450) - 12dp = 438 너비의 master SizedBox가 있어야 한다.
    final masterBox = tester.widget<SizedBox>(
      find
          .ancestor(of: find.text('MASTER'), matching: find.byType(SizedBox))
          .first,
    );
    expect(masterBox.width, 450 - 12);

    // 힌지 회피 여백(24dp) SizedBox가 Row 안에 존재해야 한다(인터랙티브
    // 요소가 힌지 위에 배치되지 않도록 분리하는 순수 공백).
    final gapFinder = find.byWidgetPredicate(
      (w) => w is SizedBox && w.width == 24 && w.child == null,
    );
    expect(gapFinder, findsOneWidget);
  });

  testWidgets('커스텀 breakpoint를 지정하면 그 값 기준으로 분할 여부가 바뀐다', (tester) async {
    await tester.pumpWidget(
      _withSpec(
        _spec(size: const Size(700, 900)), // 기본 840 미만이지만...
        const TwoPane(
          master: Text('MASTER'),
          detail: Text('DETAIL'),
          breakpoint: 600, // 커스텀 breakpoint는 통과
        ),
      ),
    );
    await tester.pump();

    expect(find.text('MASTER'), findsOneWidget);
    expect(find.text('DETAIL'), findsOneWidget);
  });
}
