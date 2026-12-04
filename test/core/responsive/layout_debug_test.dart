// test/core/responsive/layout_debug_test.dart
//
// [Phase1 완결] layout_debug.dart — debug 모드 계측 오버레이 + overflow
// 수집 기능 검증. `flutter test`는 기본적으로 debug 모드(kDebugMode)로
// 실행되므로, `LayoutDebug.install()`이 FlutterError.onError를
// 체이닝하고, `LayoutDebugOverlay`가 child를 그대로 감싸며 배지를
// 추가로 그리는지 확인한다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_app/core/responsive/layout_debug.dart';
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

void main() {
  setUp(() {
    LayoutDebug.reset();
  });

  tearDown(() {
    LayoutDebug.reset();
  });

  testWidgets('LayoutDebugOverlay는 child를 그대로 렌더링한다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ResponsiveScope(
          spec: _spec(const Size(390, 844)),
          child: const LayoutDebugOverlay(
            child: Scaffold(body: Center(child: Text('BODY'))),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('BODY'), findsOneWidget);
  });

  testWidgets('디버그 모드에서는 ResponsiveSpec 배지가 함께 표시된다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ResponsiveScope(
          spec: _spec(const Size(390, 844)),
          child: const LayoutDebugOverlay(
            child: Scaffold(body: Center(child: Text('BODY'))),
          ),
        ),
      ),
    );
    await tester.pump();

    // compact/medium 390x844 @1.0 형태의 배지 텍스트가 존재해야 한다.
    expect(find.textContaining('390x844'), findsOneWidget);
  });

  test('install() 전에는 overflows가 비어 있다', () {
    expect(LayoutDebug.overflows.value, isEmpty);
  });

  test('reset()은 overflows 기록을 비운다', () {
    LayoutDebug.overflows.value = [
      LayoutOverflowRecord(message: 'test', timestamp: DateTime.now()),
    ];
    expect(LayoutDebug.overflows.value, isNotEmpty);

    LayoutDebug.reset();
    expect(LayoutDebug.overflows.value, isEmpty);
  });

  testWidgets('overflow가 기록되면 배지에 건수가 표시된다', (tester) async {
    LayoutDebug.overflows.value = [
      LayoutOverflowRecord(
        message: 'overflowed by 10px',
        timestamp: DateTime.now(),
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: ResponsiveScope(
          spec: _spec(const Size(390, 844)),
          child: const LayoutDebugOverlay(
            child: Scaffold(body: Center(child: Text('BODY'))),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.textContaining('⚠1'), findsOneWidget);
  });
}
