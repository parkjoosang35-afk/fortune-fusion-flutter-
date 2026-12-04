// [Phase2 런북 STEP 1 — 하네스 결함인지 먼저 확인]
// guinji_map_result_screen 4케이스 전부 실패가 "레이아웃 버그"가 아니라
// "테스트 결함(Provider 누락)"일 확률이 높다는 가설을 검증한다. 런북
// 지시대로 390x844 기준선에서 Provider 유/무 2단계로 먼저 확인한다.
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

  testWidgets('DIAG 1 - 390x844, Provider 없이 pump', (tester) async {
    tester.view.physicalSize = const Size(390, 844) * 3.0;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(home: GuinjiMapResultScreen()),
    );
    await tester.pump();
    final ex = tester.takeException();
    // ignore: avoid_print
    print('[DIAG1 no-provider] exception = ${ex?.runtimeType}: $ex');
  });

  testWidgets('DIAG 2 - 390x844, Provider 넣고 pump', (tester) async {
    tester.view.physicalSize = const Size(390, 844) * 3.0;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MultiProvider(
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
    );
    await tester.pump();
    final ex = tester.takeException();
    // ignore: avoid_print
    print('[DIAG2 with-provider] exception = ${ex?.runtimeType}: $ex');
  });
}
