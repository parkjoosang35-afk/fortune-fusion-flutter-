// test/support/matrix.dart
//
// Phase 1 (1a) — 반응형 테스트 하네스.
// 귀인지도-반응형-개발지시서-v1.md §11.2 kMatrix/pumpScreen/isOverflow를
// 그대로 채택하고, 귀인지도-반응형-Phase1-지시서.md §C-1이 추가로 요구한
// "MediaQuery를 MaterialApp 바깥에 둔다" 패턴을 반영한다.
//
// 금지 사항 (Phase1 §B-1 1a):
//   - 이 파일 작성 시점에는 서비스 화면(lib/features/**) 코드를 일절
//     참조·수정하지 않는다. 이 파일은 순수 테스트 인프라다.
//
// 사용 예:
//   for (final c in kMatrix) {
//     testWidgets('내 화면 - ${c.name}', (tester) async {
//       final errors = await pumpScreen(tester, () => const MyScreen(), c);
//       expect(errors.where(isOverflow), isEmpty);
//     });
//   }

import 'dart:ui' show DisplayFeature, DisplayFeatureType, DisplayFeatureState;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

/// 매트릭스 1케이스를 표현한다.
///
/// [viewInsets]는 키보드 등 하단에서 올라오는 영역(Phase1 §C-1: 키보드
/// 올라온 상태 = `ResponsiveSpec.isShort` 판정에 영향).
/// [safeArea]는 노치/상태바/제스처바 등 시스템 UI 영역 — 기본값은 전형적인
/// 모바일 상단 상태바(24dp)만 가정한다. 화면별 테스트에서 필요하면 개별
/// override 한다.
@immutable
class MatrixCase {
  const MatrixCase(
    this.name,
    this.size, {
    this.textScale = 1.0,
    this.viewInsets = EdgeInsets.zero,
    this.safeArea = const EdgeInsets.only(top: 24),
    this.displayFeatures = const <DisplayFeature>[],
    this.devicePixelRatio = 3.0,
  });

  final String name;
  final Size size;
  final double textScale;
  final EdgeInsets viewInsets;
  final EdgeInsets safeArea;
  final List<DisplayFeature> displayFeatures;
  final double devicePixelRatio;
}

/// 귀인지도-반응형-개발지시서-v1.md §11.1 "필수 9 + 필수 추가 3" = 12종 +
/// §9 글자 확대(1.3/1.5/2.0) 중 390x844 기준 3종 + 900x1200@1.5 1종을
/// 더한 kMatrix 원본 리스트(15케이스). 원문 §11.2 코드 블록을 그대로
/// 옮긴 것이며, 이 리스트의 원소 수·값은 Phase 진행 중 임의로 바꾸지
/// 않는다(바꾸려면 v1.0/v1.1 문서 갱신 + 재승인 필요).
const kMatrix = <MatrixCase>[
  MatrixCase('320x568', Size(320, 568)), // 1. 최소 iPhone SE
  MatrixCase('360x640', Size(360, 640)), // 2. 구형 안드로이드
  MatrixCase('360x800', Size(360, 800)), // 3. 보급형 안드로이드
  MatrixCase('390x844', Size(390, 844)), // 4. 기준선
  MatrixCase('430x932', Size(430, 932)), // 5. 대형 폰
  MatrixCase('600x800', Size(600, 800)), // 6. 폴드 커버/분할
  MatrixCase('740x980', Size(740, 980)), // 7. 폴드 커버 가로
  MatrixCase('900x1200', Size(900, 1200)), // 8. 폴드8 와이드 펼침 4:3
  MatrixCase('1200x800', Size(1200, 800)), // 9. 태블릿 가로
  MatrixCase('320x420', Size(320, 420)), // 10. 분할화면/힌지 반접힘
  MatrixCase(
    '390x420+keyboard',
    Size(390, 420),
    viewInsets: EdgeInsets.only(bottom: 300),
  ), // 11. 키보드 올라온 상태
  MatrixCase('390x844@1.3', Size(390, 844), textScale: 1.3), // 12.
  MatrixCase('390x844@1.5', Size(390, 844), textScale: 1.5), // 13.
  MatrixCase('390x844@2.0', Size(390, 844), textScale: 2.0), // 14.
  MatrixCase('900x1200@1.5', Size(900, 1200), textScale: 1.5), // 15.
];

/// v1.0 §11.1 표에는 "12. 900×1200 + hinge at x=450" 행이 별도로
/// 존재하지만, 같은 문서 §11.2의 kMatrix 코드 블록(15개)에는 힌지
/// 케이스가 포함되어 있지 않다 — 원문 자체의 표와 코드 불일치다.
/// 힌지 분할(TwoPane) 전용 테스트에서는 kMatrix와 별도로 이 케이스를
/// 사용한다. kMatrix 15개의 구성을 바꾸지 않기 위해 분리했다.
final hingeCase = MatrixCase(
  '900x1200+hinge@450',
  const Size(900, 1200),
  displayFeatures: [
    DisplayFeature(
      bounds: const Rect.fromLTWH(438, 0, 24, 1200),
      type: DisplayFeatureType.hinge,
      state: DisplayFeatureState.postureFlat,
    ),
  ],
);

/// 화면 위젯을 주어진 [MatrixCase] 조건으로 펌프하고, 그 사이에 발생한
/// [FlutterErrorDetails]를 모두 수집해 반환한다 (overflow 포함).
///
/// Phase1-지시서 §C-1 추가 요구사항: SafeArea·뷰포트를 실제로 반영하기
/// 위해 MediaQuery를 MaterialApp **바깥**에 둔다(MaterialApp(home:) 안쪽에
/// MediaQuery를 두면 일부 화면에서 Scaffold가 자체 MediaQuery를 다시
/// 읽어 padding이 무시되는 사례가 있었다).
///
/// [Phase2 런북 STEP 1] `providers`를 추가했다 — `guinji_map_result_screen`
/// 4케이스 전부 실패가 실제로는 Provider 누락(테스트 하네스 결함)이었음이
/// `test/responsive/_diag_map_result_test.dart`의 진단으로 확정됐다
/// (Provider 없이: `ProviderNotFoundException<GuinjiProvider>`, Provider
/// 넣은 뒤: 예외 없음). 화면이 Provider를 요구하면 이 파라미터로 주입한다
/// — 기본값 `const []`이므로 기존 호출부는 전혀 영향받지 않는다.
Future<List<FlutterErrorDetails>> pumpScreen(
  WidgetTester tester,
  Widget Function() build,
  MatrixCase c, {
  Duration settle = const Duration(milliseconds: 400),
  ThemeData? theme,
  List<SingleChildWidget> providers = const [],
}) async {
  final errors = <FlutterErrorDetails>[];
  final original = FlutterError.onError;
  FlutterError.onError = errors.add;

  tester.view.physicalSize = c.size * c.devicePixelRatio;
  tester.view.devicePixelRatio = c.devicePixelRatio;
  addTearDown(tester.view.reset);

  Widget app = MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: theme,
    home: build(),
  );
  if (providers.isNotEmpty) {
    app = MultiProvider(providers: providers, child: app);
  }

  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: c.size,
        devicePixelRatio: c.devicePixelRatio,
        textScaler: TextScaler.linear(c.textScale),
        viewInsets: c.viewInsets,
        padding: c.safeArea,
        displayFeatures: c.displayFeatures,
      ),
      child: app,
    ),
  );
  await tester.pump(settle);

  FlutterError.onError = original;
  return errors;
}

/// 수집된 오류 중 "RenderFlex overflowed" 류의 overflow 예외만 추출한다.
bool isOverflow(FlutterErrorDetails e) =>
    e.exceptionAsString().contains('overflowed');

/// 매트릭스 케이스 × 화면의 측정 결과 한 칸.
/// docs/phase0_baseline.md 표 생성에 사용한다.
enum MatrixResult { pass, overflowFail, otherFail, notMeasured }

extension MatrixResultLabel on MatrixResult {
  String get mark => switch (this) {
    MatrixResult.pass => '✅',
    MatrixResult.overflowFail => '❌(overflow)',
    MatrixResult.otherFail => '❌(기타)',
    MatrixResult.notMeasured => '미측정',
  };
}
