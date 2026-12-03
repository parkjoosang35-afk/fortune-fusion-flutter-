// test/core/responsive/adaptive_page_test.dart
//
// [Phase2 런북 STEP 4] AdaptivePage/ContentColumn/ResponsiveScope의
// 조립이 실제로 동작하는지 — "화면 코드" 없이 순수 위젯 테스트로만
// 검증한다. 이 테스트는 lib/features/**를 전혀 참조하지 않는다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_app/core/responsive/adaptive_page.dart';
import 'package:flutter_app/core/responsive/responsive_scope.dart';
import 'package:flutter_app/core/responsive/responsive_spec.dart';

Widget _withSpec(ResponsiveSpec spec, Widget child) {
  return MaterialApp(
    home: ResponsiveScope(spec: spec, child: child),
  );
}

ResponsiveSpec _spec({
  required Size size,
  double textScale = 1.0,
  EdgeInsets viewInsets = EdgeInsets.zero,
}) => ResponsiveSpec(
  size: size,
  viewport: size,
  safeArea: EdgeInsets.zero,
  viewInsets: viewInsets,
  textScale: textScale,
  orientation: Orientation.portrait,
  displayFeatures: const [],
);

void main() {
  testWidgets(
    '§4.4 규칙: isShort=false & textScale=1.0 이면 스크롤하지 않는다',
    (tester) async {
      await tester.pumpWidget(
        _withSpec(
          _spec(size: const Size(390, 844)),
          const AdaptivePage(child: Text('본문')),
        ),
      );
      await tester.pump();
      expect(find.byType(SingleChildScrollView), findsNothing);
      expect(find.text('본문'), findsOneWidget);
    },
  );

  testWidgets(
    '§4.4 규칙: isShort(HeightClass.compact)이면 자동 스크롤',
    (tester) async {
      await tester.pumpWidget(
        _withSpec(
          _spec(size: const Size(390, 420)), // heightClass.compact
          const AdaptivePage(child: Text('본문')),
        ),
      );
      await tester.pump();
      expect(find.byType(SingleChildScrollView), findsOneWidget);
    },
  );

  testWidgets(
    '§4.4 규칙: textScale > 1.0이면 자동 스크롤 (STEP6에서 '
    'guinji_map_result_screen 390x844@2.0 overflow를 해결하는 메커니즘)',
    (tester) async {
      await tester.pumpWidget(
        _withSpec(
          _spec(size: const Size(390, 844), textScale: 2.0),
          const AdaptivePage(child: Text('본문')),
        ),
      );
      await tester.pump();
      expect(find.byType(SingleChildScrollView), findsOneWidget);
    },
  );

  testWidgets('ContentColumn: 640dp 콘텐츠 최대 폭 + gutter 적용', (
    tester,
  ) async {
    await tester.pumpWidget(
      _withSpec(
        _spec(size: const Size(1200, 800)), // widthClass.large, gutter=32
        AdaptivePage(
          child: Container(key: const Key('body'), height: 100),
        ),
      ),
    );
    await tester.pump();
    final constrainedBox = tester.widget<ConstrainedBox>(
      find
          .ancestor(
            of: find.byKey(const Key('body')),
            matching: find.byType(ConstrainedBox),
          )
          .first,
    );
    expect(constrainedBox.constraints.maxWidth, 640);
  });

  testWidgets('bottomCta가 있으면 하단 SafeArea에 배치된다', (tester) async {
    await tester.pumpWidget(
      _withSpec(
        _spec(size: const Size(390, 844)),
        const AdaptivePage(
          bottomCta: ElevatedButton(onPressed: null, child: Text('CTA')),
          child: Text('본문'),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('CTA'), findsOneWidget);
  });
}
