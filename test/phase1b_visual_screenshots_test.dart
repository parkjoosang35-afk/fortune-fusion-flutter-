// test/phase1b_visual_screenshots_test.dart
//
// 사용자 요청: "반응형 앱이 된거야? 눈으로 확인해보고 싶다" — Phase1b 2차
// 9화면을 대표 기기 크기/배율 조합으로 렌더링해 PNG 스크린샷으로 저장하는
// 일회성 육안 확인용 테스트. golden 비교(matchesGoldenFile)가 아니라
// RepaintBoundary.toImage()로 직접 PNG를 뽑아 파일로 쓴다
// (test/wr_main_room_900x1200_screenshot_test.dart와 동일한 패턴).
//
// 이 파일은 순수 시각 검증용이며 lib/ 코드를 수정하지 않는다.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import 'package:flutter_app/core/sound/guinji_sound_service.dart';
import 'package:flutter_app/features/fortune/face/application/face_provider.dart';
import 'package:flutter_app/features/fortune/face/presentation/face_history_screen.dart';
import 'package:flutter_app/features/fortune/face/presentation/face_result_screen.dart';
import 'package:flutter_app/features/fortune/palm/presentation/palm_analyzing_screen.dart';
import 'package:flutter_app/features/fortune/palm/application/palm_provider.dart';
import 'package:flutter_app/features/fortune/palm/presentation/palm_result_screen.dart';
import 'package:flutter_app/features/fortune/tarot/application/tarot_provider.dart';
import 'package:flutter_app/features/fortune/tarot/application/tarot_session_controller.dart';
import 'package:flutter_app/features/fortune/tarot/presentation/tarot_intro_screen.dart';
import 'package:flutter_app/features/fortune/tarot/presentation/tarot_loading_screen.dart';
import 'package:flutter_app/features/gunghap/application/gunghap_provider.dart';
import 'package:flutter_app/features/gunghap/presentation/gunghap_result_screen.dart';
import 'package:flutter_app/features/wallet/presentation/wallet_minimal_screen.dart';
import 'package:flutter_app/features/wishroom/application/wishroom_provider.dart';
import 'package:flutter_app/features/wishroom/core/wr_canvas.dart';
import 'package:flutter_app/features/wishroom/data/wr_api.dart';
import 'package:flutter_app/features/wishroom/features/room/tour21_screen.dart';

import 'support/fortune_fixtures.dart';

class _UnusedWrRepository implements WrRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}

/// 캡처할 대표 케이스(kMatrix 15개 중 "실사용 체감"이 큰 4가지만 선별).
class _Shot {
  const _Shot(
    this.name,
    this.size, {
    this.textScale = 1.0,
    this.viewInsets = EdgeInsets.zero,
  });
  final String name;
  final Size size;
  final double textScale;
  final EdgeInsets viewInsets;
}

const _shots = <_Shot>[
  _Shot('01_small_320x568', Size(320, 568)), // 가장 작은 iPhone SE급
  _Shot('02_baseline_390x844', Size(390, 844)), // 기준 화면(일반 안드로이드/아이폰)
  _Shot('03_bigtext_390x844@2.0', Size(390, 844), textScale: 2.0), // 글자 확대 최대
  _Shot('04_tablet_900x1200', Size(900, 1200)), // 폴드/태블릿 와이드
];

Future<void> _loadFontsOnce() async {
  const candidatePaths = [
    '/usr/share/fonts/truetype/nanum/NanumSquareR.ttf',
    '/usr/share/fonts/truetype/nanum/NanumBarunGothic.ttf',
  ];
  final path = candidatePaths.firstWhere(
    (p) => File(p).existsSync(),
    orElse: () => '',
  );
  if (path.isEmpty) return;
  final bytes = File(path).readAsBytesSync();
  final data = ByteData.view(bytes.buffer);
  for (final f in ['Pretendard', 'NotoSerifKR', 'GowunBatang', 'IBMPlexMono']) {
    await (FontLoader(f)..addFont(Future.value(data))).load();
  }
}

Future<void> _capture(
  WidgetTester tester,
  String screenName,
  Widget Function() build,
  _Shot shot, {
  List<dynamic> Function()? providers,
  Duration settle = const Duration(milliseconds: 500),
}) async {
  tester.view.physicalSize = shot.size * 2.0;
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);

  Widget app = MaterialApp(
    debugShowCheckedModeBanner: false,
    home: RepaintBoundary(child: build()),
  );
  final provList = (providers?.call() ?? const []).cast<SingleChildWidget>();
  if (provList.isNotEmpty) {
    app = MultiProvider(providers: provList, child: app);
  }

  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: shot.size,
        devicePixelRatio: 2.0,
        textScaler: TextScaler.linear(shot.textScale),
        viewInsets: shot.viewInsets,
        padding: const EdgeInsets.only(top: 24),
      ),
      child: app,
    ),
  );
  await tester.pump(settle);

  final boundary =
      find.byType(RepaintBoundary).evaluate().first.renderObject
          as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: 1.0);
  final bytes = await image.toByteData(format: ImageByteFormat.png);

  final outDir = Directory('/home/user/flutter_app/test/.tmp_screenshots');
  if (!outDir.existsSync()) outDir.createSync(recursive: true);
  final outFile = File('${outDir.path}/${screenName}__${shot.name}.png');
  outFile.writeAsBytesSync(bytes!.buffer.asUint8List());
  // ignore: avoid_print
  print('screenshot saved: ${outFile.path}');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  ensureSharedPreferencesMock();

  setUpAll(() async {
    await _loadFontsOnce();
  });

  for (final shot in _shots) {
    testWidgets('palm_result_screen ${shot.name}', (tester) async {
      await tester.runAsync(() async {});
      await _capture(
        tester,
        'palm_result_screen',
        () => const PalmResultScreen(),
        shot,
        providers: () => [
          ChangeNotifierProvider<PalmProvider>.value(
            value: buildPalmProvider(),
          ),
          ChangeNotifierProvider<GuinjiSoundService>(
            create: (_) => GuinjiSoundService(),
          ),
        ],
      );
    });

    testWidgets('face_result_screen ${shot.name}', (tester) async {
      await _capture(
        tester,
        'face_result_screen',
        () => const FaceResultScreen(),
        shot,
        providers: () => [
          ChangeNotifierProvider<FaceProvider>.value(
            value: buildFaceProvider(),
          ),
          ChangeNotifierProvider<GuinjiSoundService>(
            create: (_) => GuinjiSoundService(),
          ),
        ],
      );
    });

    testWidgets('face_history_screen ${shot.name}', (tester) async {
      await _capture(
        tester,
        'face_history_screen',
        () => const FaceHistoryScreen(),
        shot,
        providers: () => [
          ChangeNotifierProvider<FaceProvider>.value(
            value: buildFaceProvider(withResult: false),
          ),
        ],
      );
    });

    testWidgets('palm_analyzing_screen ${shot.name}', (tester) async {
      await _capture(
        tester,
        'palm_analyzing_screen',
        () => const PalmAnalyzingScreen(),
        shot,
        providers: () => [
          ChangeNotifierProvider<PalmProvider>.value(
            value: buildPalmProvider(withResult: false),
          ),
        ],
      );
    });

    testWidgets('tarot_intro_screen ${shot.name}', (tester) async {
      await _capture(
        tester,
        'tarot_intro_screen',
        () => const TarotIntroScreen(),
        shot,
      );
    });

    testWidgets('tarot_loading_screen ${shot.name}', (tester) async {
      await _capture(
        tester,
        'tarot_loading_screen',
        () => const TarotLoadingScreen(),
        shot,
        providers: () => [
          ChangeNotifierProvider<TarotProvider>.value(
            value: buildTarotProvider(),
          ),
          ChangeNotifierProvider<TarotSessionController>.value(
            value: buildTarotSessionController(),
          ),
        ],
        settle: const Duration(milliseconds: 4500),
      );
    });

    testWidgets('gunghap_result_screen ${shot.name}', (tester) async {
      await _capture(
        tester,
        'gunghap_result_screen',
        () => const GunghapResultScreen(resultId: 'gr_77'),
        shot,
        providers: () => [
          ...commonFortuneProviders(),
          ChangeNotifierProvider<GunghapProvider>.value(
            value: buildGunghapProvider(),
          ),
        ],
        settle: const Duration(milliseconds: 1200),
      );
    });

    testWidgets('tour21_screen ${shot.name}', (tester) async {
      await _capture(
        tester,
        'tour21_screen',
        () => WrCanvasScaler(
          contentHeight: 800,
          child: Tour21Screen(onEnd: (_) {}),
        ),
        shot,
        providers: () => [
          ChangeNotifierProvider<WishRoomProvider>(
            create: (_) => WishRoomProvider(_UnusedWrRepository()),
          ),
        ],
      );
    });

    testWidgets('wallet_minimal_screen ${shot.name}', (tester) async {
      await _capture(
        tester,
        'wallet_minimal_screen',
        () => const WalletMinimalScreen(),
        shot,
        providers: () => walletMinimalProviders(),
        settle: const Duration(milliseconds: 800),
      );
    });
  }

  // 키보드 환경(390x420+keyboard) 전용 — 이번에 실제로 수정한 3화면만
  // 별도로 캡처해 수정 효과를 직접 비교할 수 있게 한다.
  const kbShot = _Shot(
    '05_keyboard_390x420',
    Size(390, 420),
    viewInsets: EdgeInsets.only(bottom: 300),
  );

  testWidgets('palm_analyzing_screen ${kbShot.name}', (tester) async {
    await _capture(
      tester,
      'palm_analyzing_screen',
      () => const PalmAnalyzingScreen(),
      kbShot,
      providers: () => [
        ChangeNotifierProvider<PalmProvider>.value(
          value: buildPalmProvider(withResult: false),
        ),
      ],
    );
  });

  testWidgets('tarot_loading_screen ${kbShot.name}', (tester) async {
    await _capture(
      tester,
      'tarot_loading_screen',
      () => const TarotLoadingScreen(),
      kbShot,
      providers: () => [
        ChangeNotifierProvider<TarotProvider>.value(
          value: buildTarotProvider(),
        ),
        ChangeNotifierProvider<TarotSessionController>.value(
          value: buildTarotSessionController(),
        ),
      ],
      settle: const Duration(milliseconds: 4500),
    );
  });

  testWidgets('gunghap_result_screen ${kbShot.name}', (tester) async {
    await _capture(
      tester,
      'gunghap_result_screen',
      () => const GunghapResultScreen(resultId: 'gr_77'),
      kbShot,
      providers: () => [
        ...commonFortuneProviders(),
        ChangeNotifierProvider<GunghapProvider>.value(
          value: buildGunghapProvider(),
        ),
      ],
      settle: const Duration(milliseconds: 1200),
    );
  });
}
