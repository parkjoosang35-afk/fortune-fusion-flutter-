// [Phase2 런북 STEP 2 — 390x420+keyboard 2건 원인 특정]
// decor_screen / wish_light_screen의 390x420+keyboard 케이스 overflow
// 원문(위젯 이름 + 파일:줄 + 픽셀 수)을 그대로 캡처한다. "실패"라고만
// 쓰지 않고 exceptionAsString() 전체를 출력해 다음 턴이 코드를 안 열고도
// 판정할 수 있게 한다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:flutter_app/features/wishroom/application/wishroom_provider.dart';
import 'package:flutter_app/features/wishroom/data/models.dart';
import 'package:flutter_app/features/wishroom/data/wr_api.dart';
import 'package:flutter_app/features/wishroom/data/wr_catalog.dart';
import 'package:flutter_app/features/wishroom/features/decor/decor_screen.dart';
import 'package:flutter_app/features/wishroom/features/compose/wish_light_screen.dart';

const _kbCase = Size(390, 420);
const _kbInsets = EdgeInsets.only(bottom: 300);

class _FakeWrRepository implements WrRepository {
  @override
  Future<List<WishRoom>> archive() async => [];
  @override
  Future<List<Map<String, dynamic>>> ledger() async => [];
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}

Map<String, dynamic> _roomJson() => {
  'id': 'wr_1', 'ownerId': 'u', 'text': '건강하고 행복하게 오래오래오래 살고 싶어요', 'char': 'F00',
  'theme': 'free', 'outfitNow': 'free',
  'devotionCount': 3, 'supportCount': 1, 'pouchReceived': 10,
  'level': 2, 'points': 40.0, 'levelName': '피어나는 소망입니다만', 'curLevelPts': 0, 'nextLevelPts': 100,
  'brightness': 1.0, 'isMine': true, 'decayBadge': false, 'absentDays': 0,
  'devotionsToday': 2, 'devotionsRemaining': 8, 'dailyLimit': 10,
  'cooldownSec': 30, 'daysLit': 5,
};

Me _buildMe() => Me.fromJson({
  'id': 'u', 'nick': '검증', 'repChar': 'F00', 'pouch': 1000,
  'ownedChars': ['F00', 'M00'],
});

WishRoomProvider _buildProvider() => WishRoomProvider(_FakeWrRepository())
  ..room = WishRoom.fromJson(_roomJson())
  ..me = _buildMe()
  ..catalogLoaded = true
  ..characters = WrCatalog.I.characters
  ..items = WrCatalog.I.items;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('DIAG STEP2 - decor_screen @390x420+keyboard overflow 원문', (tester) async {
    tester.view.physicalSize = _kbCase * 3.0;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final errors = <FlutterErrorDetails>[];
    final original = FlutterError.onError;
    FlutterError.onError = errors.add;

    await tester.runAsync(() async {
      await WrCatalog.load();
    });

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: _kbCase, viewInsets: _kbInsets),
        child: ChangeNotifierProvider<WishRoomProvider>.value(
          value: _buildProvider(),
          child: const MaterialApp(home: DecorScreen()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    FlutterError.onError = original;

    // ignore: avoid_print
    print('[decor_screen @390x420+kb] errors captured: ${errors.length}');
    for (final e in errors) {
      // ignore: avoid_print
      print('---RAW BEGIN---\n${e.toString()}\n---RAW END---');
    }
  });

  testWidgets('DIAG STEP2 - wish_light_screen @390x420+keyboard overflow 원문', (tester) async {
    tester.view.physicalSize = _kbCase * 3.0;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final errors = <FlutterErrorDetails>[];
    final original = FlutterError.onError;
    FlutterError.onError = errors.add;

    await tester.runAsync(() async {
      await WrCatalog.load();
    });

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: _kbCase, viewInsets: _kbInsets),
        child: MaterialApp(
          home: WishLightScreen(
            text: '건강하고 행복하게 오래오래 살고 싶어요',
            wishColor: 'red',
            onGo: () {},
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 3500));

    FlutterError.onError = original;

    // ignore: avoid_print
    print('[wish_light_screen @390x420+kb] errors captured: ${errors.length}');
    for (final e in errors) {
      // ignore: avoid_print
      print('---RAW BEGIN---\n${e.toString()}\n---RAW END---');
    }

    // 테스트 위생: FX 타이머 흘려보내기(레이아웃 판정과 무관)
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
