// [Phase1 결정 — HIGH 10 재검증] 사용자 지시: "HIGH 10건도 재검증하세요.
// 화면당 1케이스(320×568)만 돌려 통과하면 등급 강등". docs/phase0_baseline.md
// HIGH 10 중 main_room_screen/complete_screen/link_invite_screen/
// wallpaper_screen 4종은 이미 전용 overflow 테스트가 320×568(및 그보다
// 가혹한 조건)을 포함해 전부 통과함을 확인했다(기존 테스트 재실행만으로
// 충분, 본 파일 대상 아님).
//
// 아래는 전용 overflow 테스트가 아직 없던 나머지 4종(shrine_v3_gate_screen/
// decor_screen/vault_screen/wish_light_screen)에 대해 "320×568 1케이스 —
// 예외 없이 렌더되는가"만 최소로 확인하는 스모크 테스트다. 세부 버튼/겹침
// 판정(Phase 1b-lite 또는 Phase 2)이 아니라 "이 화면이 이 크기에서 최소한
// 크래시/오버플로 없이 뜨는가"만 본다.
//
// wr_level_up(WrLevelUp)은 독립 화면이 아니라 다른 화면(main_room 등) 위에
// 얹히는 오버레이 위젯이라, 이 스모크 테스트에서는 제외하고 별도 메모로
// 남긴다(§ 하단 참고).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:flutter_app/features/auth/application/auth_provider.dart';
import 'package:flutter_app/features/auth/data/auth_repository.dart';
import 'package:flutter_app/features/shrine_v3/presentation/screens/shrine_v3_gate_screen.dart';
import 'package:flutter_app/features/wishroom/application/wishroom_provider.dart';
import 'package:flutter_app/features/wishroom/data/models.dart';
import 'package:flutter_app/features/wishroom/data/wr_api.dart';
import 'package:flutter_app/features/wishroom/data/wr_catalog.dart';
import 'package:flutter_app/features/wishroom/features/decor/decor_screen.dart';
import 'package:flutter_app/features/wishroom/features/vault/vault_screen.dart';
import 'package:flutter_app/features/wishroom/features/compose/wish_light_screen.dart';

const _kSize = Size(320, 568);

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

Future<void> _setSize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('shrine_v3_gate_screen이 320x568에서 예외 없이 뜬다', (tester) async {
    await _setSize(tester, _kSize);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: _kSize),
        child: ChangeNotifierProvider(
          create: (_) => AuthProvider(AuthRepository()),
          child: const MaterialApp(home: ShrineV3GateScreen()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final ex = tester.takeException();
    if (ex != null) debugDumpRenderTree();
    expect(ex, isNull);
  });

  testWidgets('decor_screen이 320x568에서 예외 없이 뜬다', (tester) async {
    await _setSize(tester, _kSize);
    await tester.runAsync(() async {
      await WrCatalog.load();
    });
    final provider = _buildProvider();
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: _kSize),
        child: ChangeNotifierProvider<WishRoomProvider>.value(
          value: provider,
          child: const MaterialApp(home: DecorScreen()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final ex = tester.takeException();
    if (ex != null) debugDumpRenderTree();
    expect(ex, isNull);
  });

  testWidgets('vault_screen이 320x568에서 예외 없이 뜬다', (tester) async {
    await _setSize(tester, _kSize);
    await tester.runAsync(() async {
      await WrCatalog.load();
    });
    final provider = _buildProvider();
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: _kSize),
        child: ChangeNotifierProvider<WishRoomProvider>.value(
          value: provider,
          child: const MaterialApp(home: VaultScreen()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final ex = tester.takeException();
    if (ex != null) debugDumpRenderTree();
    expect(ex, isNull);
  });

  testWidgets('wish_light_screen이 320x568에서 예외 없이 뜬다', (tester) async {
    await _setSize(tester, _kSize);
    await tester.runAsync(() async {
      await WrCatalog.load();
    });
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: _kSize),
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
    // ph0→ph1→ph2→ph3 전환(1.3s/1.9s/3.3s)을 전부 지나도록 충분히 pump.
    await tester.pump(const Duration(milliseconds: 3500));
    final ex = tester.takeException();
    if (ex != null) debugDumpRenderTree();
    expect(ex, isNull);
    // [테스트 위생] WrBurst/WrPetalRain 등 내부 FX 위젯의 반복/지연 타이머가
    // 이 시점까지 전부 발화하지 않을 수 있어(레이아웃 버그와 무관), 위젯
    // 트리를 먼저 비워 dispose시킨 뒤 남은 타이머를 흘려보낸다.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}

// [메모 — wr_level_up.dart 제외 사유]
// WrLevelUp은 독립 Scaffold 화면이 아니라 다른 화면(main_room_screen 등)
// 위에 Overlay/Dialog 형태로 얹히는 "레벨업 알림" 위젯이다(생성자가
// `required this.level, required this.onDone, this.wallpaperNotice`만
// 받고 자체 Scaffold가 없음). main_room_screen_overflow_test.dart가 이미
// MainRoomScreen 자체를 320x568까지 포함해 검증했고, WrLevelUp이 등장하는
// 트리거 조건(레벨업 발생)은 그 화면의 하위 상태라 별도 스모크가 필요하면
// Phase 2(실제 리팩터링) 단계에서 main_room 테스트에 조건을 추가하는 편이
// 중복 하네스를 만들지 않는 길이다. Phase 1에서는 "미측정"으로 남긴다.
