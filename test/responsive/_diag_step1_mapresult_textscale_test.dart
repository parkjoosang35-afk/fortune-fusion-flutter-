// test/responsive/_diag_step1_mapresult_textscale_test.dart
//
// [Phase2 런북 STEP 1 후속] providers를 넣어 하네스 결함을 해소한 뒤
// guinji_map_result_screen을 kCritical 4케이스로 재측정했더니
// 390x844@2.0(글자 200% 확대)에서 새로운 진짜 overflow가 나왔다
// (test/phase1b_lite_test.dart 실행 로그: guinji_map_result_screen.dart
// :1003/:1006 Row/Column). 이 overflow의 정확한 원문(위젯 이름 + 파일:줄 +
// 픽셀 수)을 캡처하기 위한 1회성 진단 테스트.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:flutter_app/core/theme/text_scale_provider.dart';
import 'package:flutter_app/features/auth/application/auth_provider.dart';
import 'package:flutter_app/features/auth/data/auth_repository.dart';
import 'package:flutter_app/features/guinji/application/guinji_provider.dart';
import 'package:flutter_app/features/guinji/data/guinji_repository.dart';
import 'package:flutter_app/features/guinji/presentation/guinji_map_result_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('DIAG - 390x844@2.0 overflow 원문 캡처', (tester) async {
    tester.view.physicalSize = const Size(390, 844) * 3.0;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final errors = <FlutterErrorDetails>[];
    final original = FlutterError.onError;
    FlutterError.onError = errors.add;

    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(
          size: const Size(390, 844),
          devicePixelRatio: 3.0,
          textScaler: const TextScaler.linear(2.0),
        ),
        child: MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => AuthProvider(AuthRepository())),
            ChangeNotifierProvider(create: (_) => GuinjiProvider(GuinjiRepository())),
            ChangeNotifierProvider<TextScaleProvider>(create: (_) => TextScaleProvider()),
          ],
          child: const MaterialApp(home: GuinjiMapResultScreen()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    FlutterError.onError = original;

    for (final e in errors) {
      // ignore: avoid_print
      print('===== FULL ERROR =====\n${e.toString()}\n=======================');
    }
    // 판정 목적의 진단 테스트 — 실패 여부는 보지 않고 원문만 본다.
  });
}
