// [Phase2 STEP7 — 가설 검증] 390x420(viewInsets=0) × 글자배율 1.0/1.3/1.5/2.0
// 에서 현재 코드(상수 90/56 기반 클램프)가 실제로 overflow를 내는지 먼저
// "수정 전" 상태로 확인한다. 대표님 가설: "CTA/칩의 실제 렌더 높이가
// 배율에 따라 커지므로 상수(90/56)로는 안 맞을 것" — 이 테스트는 그
// 가설을 코드 수정 전에 먼저 검증하기 위한 것이다(추측이 아니라 실측).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:flutter_app/features/wishroom/application/wishroom_provider.dart';
import 'package:flutter_app/features/wishroom/data/models.dart';
import 'package:flutter_app/features/wishroom/data/wr_api.dart';
import 'package:flutter_app/features/wishroom/data/wr_catalog.dart';
import 'package:flutter_app/features/wishroom/features/decor/decor_screen.dart';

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

  for (final h in [320.0, 390.0, 420.0]) {
    for (final scale in [1.0, 1.3, 1.5, 2.0]) {
      testWidgets('DIAG STEP7 - decor_screen @390x$h scale=$scale (viewInsets=0)', (tester) async {
        final size = Size(390, h);
        tester.view.physicalSize = size * 3.0;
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
            data: MediaQueryData(
              size: size,
              viewInsets: EdgeInsets.zero,
              textScaler: TextScaler.linear(scale),
            ),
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
        print('[h=$h scale=$scale] errors: ${errors.length}');
        for (final e in errors) {
          final s = e.toString();
          final m = RegExp(r'overflowed by ([\d.]+) pixels').firstMatch(s);
          final loc = RegExp(r'decor_screen\.dart:(\d+):(\d+)').firstMatch(s);
          // ignore: avoid_print
          print('  -> overflow px: ${m?.group(1) ?? "?"} at line ${loc?.group(1) ?? "?"}');
        }
      });
    }
  }
}
