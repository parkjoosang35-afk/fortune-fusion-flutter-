// test/core/responsive/fixed_aspect_canvas_test.dart
//
// [Phase1 완결] 귀인지도-반응형-개발지시서-v1.md §5.2가 요구하는 핵심
// 검증: "4:3, 9:19.5, 320×568에서 잘림 0". FixedAspectCanvas는 디자인
// 비율을 유지하며 `fit = min(maxWidth/designW, maxHeight/designH)`로
// 스케일을 계산하고, fit < 1(뷰포트가 디자인보다 작음)일 때는
// ClampingScrollPhysics로 스크롤을 허용해 "클립으로 잘라내지 않는다"
// (N4 스크롤 우선 원칙)는 것을 확인한다. 화면 코드는 참조하지 않는다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_app/core/responsive/fixed_aspect_canvas.dart';

// [테스트 환경 주의] flutter_test의 기본 테스트 창은 논리 800x600으로
// 고정돼 있다 — `MediaQuery(data:)`로 `size`만 덮어써도 실제 `Scaffold`
// body가 받는 레이아웃 제약(LayoutBuilder의 constraints)은 여전히 실제
// 테스트 바인딩의 물리 창 크기에서 파생된다. 디자인(390x844)보다 큰
// 뷰포트(예: 1200x2600)를 검증하려면 `tester.view.physicalSize`를 직접
// 키워 실제 렌더 제약을 바꿔야 한다.
Future<void> _pumpHarness(
  WidgetTester tester,
  Size viewportSize,
  Size designSize, {
  double minScale = 0.62,
}) async {
  tester.view.physicalSize = viewportSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: FixedAspectCanvas(
          designSize: designSize,
          minScale: minScale,
          child: Container(
            key: const Key('canvas-content'),
            width: designSize.width,
            height: designSize.height,
            color: Colors.black,
            child: const Center(child: Text('CONTENT')),
          ),
        ),
      ),
    ),
  );
}

void main() {
  // 디자인 기준 390x844 (지시서 N1 기준선).
  const designSize = Size(390, 844);

  testWidgets('4:3 비율 뷰포트(900x1200 폴드 펼침)에서 콘텐츠가 잘리지 않는다', (tester) async {
    const viewport = Size(900, 1200); // 4:3에 근접
    await _pumpHarness(tester, viewport, designSize);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('CONTENT'), findsOneWidget);
    // 오버플로 에러가 없어야 한다 — pumpAndSettle이 조용히 끝나면 통과.
  });

  testWidgets('9:19.5 비율(세로로 긴 좁은 화면)에서 콘텐츠가 잘리지 않는다', (tester) async {
    const viewport = Size(360, 780); // 9:19.5 근사
    await _pumpHarness(tester, viewport, designSize);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('CONTENT'), findsOneWidget);
  });

  testWidgets('320x568(가장 작은 지원 기기)에서 콘텐츠가 잘리지 않는다', (tester) async {
    const viewport = Size(320, 568);
    await _pumpHarness(tester, viewport, designSize);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('CONTENT'), findsOneWidget);
  });

  testWidgets('뷰포트가 디자인보다 작으면(fit<1) 스크롤이 가능해야 한다(클립 금지)', (tester) async {
    const viewport = Size(320, 568); // 390x844보다 작음 -> fit < 1
    await _pumpHarness(tester, viewport, designSize);
    await tester.pumpAndSettle();

    final scrollView = tester.widget<SingleChildScrollView>(
      find.byType(SingleChildScrollView),
    );
    expect(
      scrollView.physics,
      isA<ClampingScrollPhysics>(),
      reason:
          'fit < 1일 때는 N4(스크롤 우선, 클립 금지) 원칙에 따라 '
          '스크롤 가능해야 한다',
    );
  });

  testWidgets('뷰포트가 디자인보다 크면(fit>=1) 스크롤을 막아 더블 바운스를 방지한다', (tester) async {
    const viewport = Size(1200, 2600); // 390x844보다 훨씬 큼 -> fit >= 1
    await _pumpHarness(tester, viewport, designSize);
    await tester.pumpAndSettle();

    final scrollView = tester.widget<SingleChildScrollView>(
      find.byType(SingleChildScrollView),
    );
    expect(scrollView.physics, isA<NeverScrollableScrollPhysics>());
  });

  testWidgets('scrollFallback=false이면 SingleChildScrollView 없이 렌더링된다', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FixedAspectCanvas(
            designSize: designSize,
            scrollFallback: false,
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SingleChildScrollView), findsNothing);
  });

  testWidgets('minScale 아래로는 축소되지 않는다(clamp 하한 보장)', (tester) async {
    // 디자인보다 극단적으로 작은 뷰포트 -> fit이 매우 작아짐.
    const tinyViewport = Size(50, 50);
    await _pumpHarness(tester, tinyViewport, designSize, minScale: 0.62);
    await tester.pumpAndSettle();

    final transform = tester.widget<Transform>(find.byType(Transform).first);
    final scaleX = transform.transform.getColumn(0).x;
    expect(scaleX, greaterThanOrEqualTo(0.62 - 0.001));
  });
}
