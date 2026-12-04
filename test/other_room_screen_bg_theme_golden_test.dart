// test/other_room_screen_bg_theme_golden_test.dart
//
// [배경 SafeArea 커밋(9caf5301) 사후 보강 — 사용자 지적 반영]
// "`golden 12/12`는 main_room/decor/vault 등 10개 화면 + rect 2개를
// 검증했을 뿐 `other_room_screen`은 애초에 그 12장에 포함되지 않았다.
// `Colors.black → WrC.bg2` 변경은 other_room의 Scaffold 배경색을 바꾸는
// *디자인 변경*인데, `other_room_screen_sheets_overflow_test.dart`의
// `_buildRoom()`은 `theme` 필드를 주지 않아 기본값 WrTheme.free로만
// 렌더된다 — god/buddha/shaman 테마(서로 다른 배경 이미지, 가장자리
// 색이 크게 다름: god #3d252a, buddha #4b231f, shaman #683a2f)는 지금까지
// 어떤 테스트에서도 렌더된 적이 없다."
//
// 이 파일은 4개 테마 전부를 390×844 golden으로 캡처해 두어, 앞으로
// Scaffold 배경색이나 WrCanvasScaler 배율이 다시 바뀔 때 4개 테마
// 전체의 레터박스/색 이음새 회귀를 잡는다.
//
// 갱신: flutter test --update-goldens test/other_room_screen_bg_theme_golden_test.dart
// 재현성 확인(필수): flutter test test/other_room_screen_bg_theme_golden_test.dart
import 'package:flutter/material.dart' hide Visibility;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:flutter_app/features/wishroom/application/wishroom_provider.dart';
import 'package:flutter_app/features/wishroom/data/models.dart';
import 'package:flutter_app/features/wishroom/data/wr_api.dart';
import 'package:flutter_app/features/wishroom/data/wr_catalog.dart';
import 'package:flutter_app/features/wishroom/features/explore/other_room_screen.dart';

import 'support/golden_config.dart';

class _FakeWrRepository implements WrRepository {
  final WishRoom testRoom;
  _FakeWrRepository(this.testRoom);

  @override
  Future<WishRoom> room(String id) async => testRoom;
  @override
  Future<List<WrComment>> comments(String id) async => [];
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}

WishRoom _buildRoom(String theme) => WishRoom.fromJson({
  'id': 'other-room-1',
  'ownerId': 'owner-1',
  'owner': '민들레',
  'region': '서울',
  'text': '건강하고 행복하게 오래오래 살고 싶어요',
  'char': 'F03',
  'theme': theme,
  'devotionCount': 3,
  'supportCount': 12,
  'pouchReceived': 40,
  'level': 3,
  'points': 30,
  'levelName': '정성',
  'curLevelPts': 0,
  'nextLevelPts': 100,
  'brightness': 1.0,
  'status': 'ACTIVE',
  'visibility': 'PUBLIC',
  'daysLit': 5,
  'wishColor': 'hope',
  'paper': 'hanji',
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // wishroom_data.json THEMES: free/god/buddha/shaman — 4종 전부 커버.
  const themes = ['free', 'god', 'buddha', 'shaman'];

  for (final theme in themes) {
    testWidgets('baseline: other_room_screen (theme=$theme)', (
      tester,
    ) async {
      tester.view.physicalSize =
          Size(kBaselineWidth, kBaselineHeight) * kBaselineDevicePixelRatio;
      tester.view.devicePixelRatio = kBaselineDevicePixelRatio;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await loadAppFontsForGolden();
      await tester.runAsync(() => WrCatalog.load());

      final provider = WishRoomProvider(_FakeWrRepository(_buildRoom(theme)));

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(kBaselineWidth, kBaselineHeight),
            textScaler: TextScaler.linear(kBaselineTextScale),
          ),
          child: ChangeNotifierProvider<WishRoomProvider>.value(
            value: provider,
            child: const MaterialApp(home: OtherRoomScreen(roomId: 'other-room-1')),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull);

      await expectLater(
        find.byType(OtherRoomScreen),
        matchesGoldenFile(
          'goldens/baseline/other_room_screen/390x844_$theme.png',
        ),
      );
    });
  }
}
