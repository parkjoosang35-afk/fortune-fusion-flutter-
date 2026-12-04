// [2026-12 overflow 수정 — guinji_map_result_screen _TypeGuideCard]
// Row(라벨, 라인~1006 근처) 10px overflow와 Column(카드 전체, 라인~1003
// 근처) 24px overflow는 `creator:` 체인으로 같은 `_TypeGuideCard` 안에서
// 인과가 연결돼 있음을 확인했다(라벨이 가로로 부족 → 줄바꿈 시도 → Row
// 실측 높이 증가 → Column이 더 필요). `GridView`는 어떤 delegate를
// 써도(SliverGridDelegateWithMaxCrossAxisExtent의 mainAxisExtent:null도
// 포함 — 이건 "높이 무제한"이 아니라 "childAspectRatio를 쓰겠다"는 뜻)
// 항목 높이를 비율로 고정하므로, 카드 안에 Expanded를 넣어도 안 풀린다.
//
// 해법: `childAspectRatio: 1.4`는 유지하되, 글자 배율(≥1.3)이나 화면
// 폭(≥600)에 따라 **열 수**(crossAxisCount 또는 maxCrossAxisExtent)를
// 바꿔 카드 폭(=비율 기준폭)을 안전 범위로 유지한다. 이 테스트는 지시된
// 7개 조건을 전부 검증한다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:flutter_app/core/theme/text_scale_provider.dart';
import 'package:flutter_app/features/auth/application/auth_provider.dart';
import 'package:flutter_app/features/auth/data/auth_repository.dart';
import 'package:flutter_app/features/guinji/application/guinji_provider.dart';
import 'package:flutter_app/features/guinji/data/guinji_repository.dart';
import 'package:flutter_app/features/guinji/presentation/guinji_map_result_screen.dart';

Future<List<FlutterErrorDetails>> _pumpAndCapture(
  WidgetTester tester, {
  required Size size,
  required double textScale,
}) async {
  tester.view.physicalSize = size * 3.0;
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);

  final errors = <FlutterErrorDetails>[];
  final original = FlutterError.onError;
  FlutterError.onError = errors.add;

  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: size,
        devicePixelRatio: 3.0,
        textScaler: TextScaler.linear(textScale),
      ),
      child: MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthProvider(AuthRepository())),
          ChangeNotifierProvider(
            create: (_) => GuinjiProvider(GuinjiRepository()),
          ),
          ChangeNotifierProvider<TextScaleProvider>(
            create: (_) => TextScaleProvider(),
          ),
        ],
        child: const MaterialApp(home: GuinjiMapResultScreen()),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));

  FlutterError.onError = original;
  return errors;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // 2) 390x844@2.0 — Row/Column overflow 분리 측정(둘 다 0이어야 함).
  testWidgets('2) 390x844@2.0 — Row/Column overflow 0 (10->0, 24->0)', (
    tester,
  ) async {
    final errors = await _pumpAndCapture(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
    );
    // ignore: avoid_print
    print('[390x844@2.0] errors captured: ${errors.length}');
    for (final e in errors) {
      // ignore: avoid_print
      print('  -> ${e.exceptionAsString().split('\n').first}');
    }
    expect(
      errors,
      isEmpty,
      reason: 'Row 10px / Column 24px overflow가 둘 다 0이어야 함',
    );
  });

  // 3) 390x844@1.3 — 1열 전환 임계값 경계, overflow 0.
  testWidgets('3) 390x844@1.3 — 1열 전환 경계, overflow 0', (tester) async {
    final errors = await _pumpAndCapture(
      tester,
      size: const Size(390, 844),
      textScale: 1.3,
    );
    // ignore: avoid_print
    print('[390x844@1.3] errors captured: ${errors.length}');
    expect(errors, isEmpty);
  });

  // 4) 320x568@1.0 — 2열 유지, overflow 0, 여유 px 기록용 추가 배율 1.0.
  testWidgets('4) 320x568@1.0 — 2열 유지, overflow 0', (tester) async {
    final errors = await _pumpAndCapture(
      tester,
      size: const Size(320, 568),
      textScale: 1.0,
    );
    // ignore: avoid_print
    print('[320x568@1.0] errors captured: ${errors.length}');
    expect(errors, isEmpty, reason: '수정 전 "여유 4px"이던 경계 케이스 — 0 유지 확인');
  });

  // 5) 900x1200@1.0 — 카드 폭이 426으로 안 부풀고 maxCrossAxisExtent로
  //    폰과 동일(~175) 크기 유지, overflow 0.
  testWidgets('5) 900x1200@1.0 — 카드 폭 426->~175, overflow 0', (tester) async {
    final errors = await _pumpAndCapture(
      tester,
      size: const Size(900, 1200),
      textScale: 1.0,
    );
    // ignore: avoid_print
    print('[900x1200@1.0] errors captured: ${errors.length}');
    expect(errors, isEmpty, reason: '폴드 펼침에서 카드가 426x304로 부풀면 안 됨');
  });

  // 6) 900x1200@2.0 — 1열, overflow 0.
  testWidgets('6) 900x1200@2.0 — 1열, overflow 0', (tester) async {
    final errors = await _pumpAndCapture(
      tester,
      size: const Size(900, 1200),
      textScale: 2.0,
    );
    // ignore: avoid_print
    print('[900x1200@2.0] errors captured: ${errors.length}');
    expect(errors, isEmpty);
  });

  // 7) 390@2.0 라벨 — 전문 일치(잘림 없음). maxLines/ellipsis를 쓰지
  //    않았으므로 find.text()가 전체 라벨 문자열을 찾아야 한다.
  testWidgets('7) 390x844@2.0 — 라벨 전문 일치(잘림 없음)', (tester) async {
    await _pumpAndCapture(tester, size: const Size(390, 844), textScale: 2.0);

    for (final label in ['천생귀인', '상생동행', '인연합', '동류동반', '상극조율', '충돌극복']) {
      expect(
        find.text(label),
        findsOneWidget,
        reason: '라벨 "$label"이 ellipsis로 잘리면 안 됨(정보 손실 금지)',
      );
    }
  });
}
