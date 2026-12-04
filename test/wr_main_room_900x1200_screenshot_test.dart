// [사용자 지시 5단계 — "900×1200 스크린샷 1장을 남겨 세로 이음새 육안 확인"]
// 일회성 수동 검증용 테스트: main_room_screen을 900×1200(폴드 와이드류 화면비)
// 에서 렌더링해 PNG로 저장한다. golden 비교가 아니라 육안 확인이 목적이므로
// matchesGoldenFile을 쓰지 않고 tester.runAsync() + RepaintBoundary.toImage()로
// 직접 PNG 바이트를 뽑아 파일로 쓴다.
import 'dart:io';
import 'dart:ui' show ImageByteFormat;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:flutter_app/features/wishroom/application/wishroom_provider.dart';
import 'package:flutter_app/features/wishroom/data/models.dart';
import 'package:flutter_app/features/wishroom/data/wr_api.dart';
import 'package:flutter_app/features/wishroom/data/wr_catalog.dart';
import 'package:flutter_app/features/wishroom/features/room/main_room_screen.dart';

class _FakeWrRepository implements WrRepository {
  @override
  Future<WallpaperStatus> wallpaperStatus() async => const WallpaperStatus.empty();
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}

Map<String, dynamic> _roomJson() => {
  'id': 'wr_1', 'ownerId': 'u', 'text': '건강하고 행복하게 살고 싶어요', 'char': 'F00',
  'theme': 'free', 'outfitNow': 'free',
  'devotionCount': 3, 'supportCount': 1, 'pouchReceived': 10,
  'level': 2, 'points': 40.0, 'levelName': '피어나는 소망입니다만', 'curLevelPts': 0, 'nextLevelPts': 100,
  'brightness': 1.0, 'isMine': true, 'decayBadge': false, 'absentDays': 0,
  'devotionsToday': 2, 'devotionsRemaining': 8, 'dailyLimit': 10,
  'cooldownSec': 30, 'daysLit': 5,
  'effects': {'src': [
    {'id': 'i1', 'type': 'devo', 'v': 5},
  ]},
};

Me _buildMe() => Me.fromJson({
  'id': 'u', 'nick': '검증', 'repChar': 'F00', 'pouch': 1000,
  'ownedChars': ['F00', 'M00'],
});

Future<void> _loadFontsOnce() async {
  final data = ByteData.view(File('/usr/share/fonts/truetype/nanum/NanumSquareR.ttf').readAsBytesSync().buffer);
  for (final f in ['Pretendard', 'NotoSerifKR', 'GowunBatang', 'IBMPlexMono']) {
    await (FontLoader(f)..addFont(Future.value(data))).load();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('900x1200 스크린샷 저장 — 세로 이음새 육안 확인용', (tester) async {
    const size = Size(900, 1200);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.runAsync(() async {
      await WrCatalog.load();
      await _loadFontsOnce();
    });

    // [이미지 디코딩 — runAsync 필수 + 캐시 키 일치 필수] Image.asset()의
    // 실제 디코드는 플랫폼 채널/isolate를 거치는 real I/O라 fake-async
    // pump()만으로는 끝나지 않는다. 게다가 `Image.asset(path,
    // cacheWidth: 96)`은 내부적으로 `ResizeImage(AssetImage(path), width:
    // 96)`로 래핑되어 일반 `AssetImage(path)`와 **다른 캐시 키**를 쓴다 —
    // RoomBackdrop(cacheWidth:96)과 RoomScene 전경(cacheWidth 없음) 두
    // ImageProvider를 각각 정확한 키로 precache해야 한다(하나만 precache하면
    // 다른 하나는 여전히 미디코드 상태로 캡처될 수 있다 — 1차 시도에서 실제로
    // 겪은 문제).
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    final warmupContext = tester.element(find.byType(Scaffold));
    await tester.runAsync(() async {
      await precacheImage(
        const AssetImage('assets/wishroom/room-empty.jpg'),
        warmupContext,
      );
      await precacheImage(
        ResizeImage(
          const AssetImage('assets/wishroom/room-empty.jpg'),
          width: 96,
        ),
        warmupContext,
      );
    });

    final provider = WishRoomProvider(_FakeWrRepository())
      ..room = WishRoom.fromJson(_roomJson())
      ..me = _buildMe()
      ..catalogLoaded = true
      ..characters = WrCatalog.I.characters
      ..items = WrCatalog.I.items;

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: size),
        child: ChangeNotifierProvider<WishRoomProvider>.value(
          value: provider,
          child: const MaterialApp(home: RepaintBoundary(child: MainRoomScreen())),
        ),
      ),
    );
    await tester.pump();
    // [이미지 디코딩 타이밍] 띠 배경의 Image.asset()이 비동기로 디코드되므로
    // 1회 pump만으로는 아직 1x1 placeholder 상태일 수 있다 — 여러 프레임을
    // pump해 디코드가 끝날 시간을 확보한다(애니메이션 때문에 pumpAndSettle은
    // 영원히 끝나지 않으므로 고정 횟수 pump를 쓴다).
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);

    final boundary = find.byType(RepaintBoundary).evaluate().first.renderObject
        as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1.0);
    final bytes = await image.toByteData(format: ImageByteFormat.png);

    final outDir = Directory('/home/user/flutter_app/test/.tmp_screenshots');
    if (!outDir.existsSync()) outDir.createSync(recursive: true);
    final outFile = File('${outDir.path}/main_room_900x1200.png');
    outFile.writeAsBytesSync(bytes!.buffer.asUint8List());
    // ignore: avoid_print
    print('screenshot saved: ${outFile.path}');
  });
}
