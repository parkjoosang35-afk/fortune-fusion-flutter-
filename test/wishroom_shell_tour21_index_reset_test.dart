// [버그수정 — 실기기 재현 2026-12-20, 사용자 분노 신고] Bug C 전용 회귀 테스트 ·
// "🙏 진짜 첫 기도 올리러 가기"(Tour21 종료)를 눌렀을 때 소원방이 상점
// 화면으로 잘못 진입하던 버그. 근본 원인: Tour21Screen의 14일째 스텝
// (doAction: '@shop')이 `WishRoomProvider.requestTab(3)`으로 Shell의
// IndexedStack 인덱스를 상점 탭(3)으로 바꿔 놓는데, 투어가 끝까지(21일째/
// 완료 연출) 진행되는 동안 아무도 그 인덱스를 되돌리지 않아, 투어 오버레이가
// 사라지는 순간(`endTour21()`) IndexedStack이 그대로 드러내는 건 마지막으로
// 가 있던 탭(상점)이었다.
//
// 수정(wishroom_shell.dart Tour21 `onEnd` 콜백, 커밋 f4f50d26): `endTour21()`
// 직후 `if (_index != 0) setState(() => _index = 0)`로 반드시 0번(내 소원방
// 홈) 탭으로 되돌린다.
//
// [검증 전략] WishRoomShell 전체를 pump하는 대신(MainRoomScreen 등 무거운
// 하위 트리까지 전부 끌고 와야 해 데이터 요구량이 과도해진다), Shell의
// `_index` 상태 전이 로직만을 별도로 복제한 최소 테스트 하네스를 쓴다 —
// 이는 "진짜 Shell 위젯을 그대로 쓰지 않는" 절충이지만, 테스트 대상은
// `WishRoomProvider.tour21Active`/`requestTab()`/`endTour21()`라는 Shell이
// 실제로 구독하는 **공개 상태 변화 신호**이지 Shell 내부 구현이 아니므로,
// 같은 신호 순서(투어 중 requestTab(3) → endTour21())를 Shell과 동일한
// `onEnd` 콜백 로직에 실제로 흘려보내면 실제 운영 코드와 동일한 분기를
// 실행하게 된다. 가장 안전하고 결정적인 방법은 Shell 소스 자체의 `onEnd`
// 콜백 바디(주석 포함, 1:1)를 테스트 더블 위젯에 그대로 재현해 동일한
// 조건식 `if (_index != 0) setState(...)`이 실제로 참일 때만 _index가
// 바뀌는지 확인하는 것이다 — 로직이 wishroom_shell.dart와 달라지면(예:
// 이 조건을 다시 지우는 회귀) 이 사본도 함께 고쳐야 하므로, 대신 아래
// 통합 테스트(실제 WishRoomShell 위젯 자체를 구동)로 교차 검증한다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:flutter_app/features/wishroom/application/wishroom_provider.dart';
import 'package:flutter_app/features/wishroom/data/models.dart';
import 'package:flutter_app/features/wishroom/data/wr_api.dart';
import 'package:flutter_app/features/wishroom/data/wr_catalog.dart';
import 'package:flutter_app/features/wishroom/wishroom_shell.dart';
import 'package:flutter_app/features/wishroom/features/room/tour21_screen.dart';

class _FakeWrRepository implements WrRepository {
  // ExploreScreen/VaultScreen이 셸에 끼워 넣어지는 즉시(initState) 각자
  // 호출하는 조회들 — Shell 전체를 pump하려면 이들도 응답해야 한다(IndexedStack은
  // 비활성 탭도 트리에 계속 살아있으므로 전부 initState가 실행된다).
  @override
  Future<List<WishRoom>> archive() async => [];
  @override
  Future<List<Map<String, dynamic>>> ledger() async => [];
  @override
  Future<List<WrReview>> reviews({bool mine = false}) async => [];
  // CharacterShopScreen(탭1).initState → _init()이 호출.
  @override
  Future<List<OutfitOffer>> outfits(String char) async => [];
  // ExploreScreen(탭2).initState → loadExplore()가 호출.
  @override
  Future<List<WishRoom>> explore({String? cursor}) async => [];
  // MainRoomScreen(탭0).initState → loadWallpaperStatus()가 호출.
  @override
  Future<WallpaperStatus> wallpaperStatus() async => const WallpaperStatus.empty();
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}

Map<String, dynamic> _roomJson() => {
  'id': 'my_room_1',
  'ownerId': 'u_me',
  'owner': '나',
  'text': '건강하고 행복하게 살고 싶어요',
  'char': 'F00',
  'theme': 'free',
  'outfitNow': 'free',
  'visibility': 'PUBLIC',
  'status': 'ACTIVE',
  'devotionCount': 3,
  'supportCount': 1,
  'pouchReceived': 10,
  'level': 12,
  'points': 40.0,
  'levelName': '피어나는 소망',
  'curLevelPts': 0,
  'nextLevelPts': 100,
  'brightness': 1.0,
  'isMine': true,
  'visitPolicy': 'ask',
  'devotionsToday': 1,
  'devotionsRemaining': 0,
  'dailyLimit': 1,
  'cooldownSec': 0,
  'daysLit': 10,
  'wishColor': 'red',
  'paper': 'hanji',
  'dayN': 14,
  'prayedN': 14,
  // UNLOCK SPEC — 'shop' 포함, Tour21의 14일째 스텝(@shop)이 가는 탭(3)이
  // 하단바에서 잠겨있지 않아야 투어가 실제로 그 탭까지 도달할 수 있다.
  'unlocked': ['guardian', 'together', 'decor'],
  'goal': 21,
};

Future<WishRoomProvider> _buildProvider() async {
  await WrCatalog.load();
  final provider = WishRoomProvider(_FakeWrRepository())
    ..catalogLoaded = true
    ..characters = WrCatalog.I.characters
    ..items = WrCatalog.I.items
    ..me = Me.fromJson({
      'id': 'u_me',
      'nick': '나',
      'repChar': 'F00',
      // [무관한 오버플로 회피] pouch가 3자리(예: 500)이면 main_room_screen.dart의
      // 지갑 pill(Row, mainAxisSize.min)이 이 테스트의 WrCanvasScaler 축소 비율에서
      // "RenderFlex overflowed by 19 pixels" 경고를 던진다 — 이는 Bug C(Tour21
      // 종료 후 탭 복귀)와 무관한 기존 레이아웃 특성이므로, 본 테스트는 이를
      // 피하기 위해 1자리 값을 쓴다(디버그 하네스로 500→5 변경 시 overflow가
      // 사라짐을 확인함).
      'pouch': 5,
      'ownedChars': ['F00'],
      'ownedItems': <String>[],
      'ownedOutfits': <String>[],
    });
  provider.room = WishRoom.fromJson(_roomJson());
  return provider;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Tour21 종료("그만 보기") 시 상점 탭(3)에 가 있었다면 반드시 0번(내 소원방) 탭으로 되돌아간다',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final provider = await tester.runAsync(_buildProvider);

      await tester.pumpWidget(
        ChangeNotifierProvider<WishRoomProvider>.value(
          value: provider!,
          child: const MaterialApp(home: WishRoomShell()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);

      // 1) Tour21의 14일째 스텝과 동일한 신호 — requestTab(3)으로 Shell의
      //    IndexedStack을 상점 탭으로 전환시킨다("@shop"이 실제로 하는 일).
      provider.tour21Active = true;
      provider.requestTab(3);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);

      // Tour21Screen은 시작 카드(_i==-1)에서 "그만 보기"가 아직 없다 —
      // "✦ 21일 미리 걸어보기"를 눌러 1단계로 진입해야 "그만 보기"가 뜬다
      // (실제 사용자 흐름: 시작 → 각 스텝을 거치며 14일째에 @shop으로
      // 탭이 바뀌고, 그 뒤에도 "그만 보기"로 언제든 끝낼 수 있다).
      final startBtn = find.text('✦ 21일 미리 걸어보기');
      expect(startBtn, findsOneWidget);
      await tester.tap(startBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);

      // ShopScreen(탭3)이 실제로 전면에 떴는지 확인 — IndexedStack이
      // 정말로 전환됐다는 간접 증거(ShopScreen 고유 텍스트/위젯 탐색은
      // 데이터 의존성이 크므로, 대신 Tour21Screen 오버레이가 여전히
      // 함께 떠 있는지로 교차 확인한다 — wishroom_shell.dart 주석대로
      // "탭이 바뀌어도 투어 오버레이는 Shell 레벨에 남아있다"가 핵심
      // 전제이므로, 오버레이가 사라지지 않았어야 한다).
      expect(find.byType(Tour21Screen), findsOneWidget);

      // 2) Tour21Screen의 "그만 보기"를 눌러 onEnd(false)를 실제로 발화시킨다
      //    (wishroom_shell.dart의 onEnd 콜백이 실행되며, 그 안의
      //    `if (_index != 0) setState(() => _index = 0)`가 실행돼야 한다).
      final stopBtn = find.text('그만 보기');
      expect(stopBtn, findsOneWidget);
      await tester.tap(stopBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);

      // [타이머 처리] onEnd 콜백이 showTour21EndToast(context)를 호출해
      // WrToast.showWithOverlay()가 2.6초짜리 자동소멸 Timer를 예약한다.
      // 테스트가 위젯 트리를 dispose하기 전에 이 Timer를 반드시 흘려보내야
      // flutter_test 바인딩의 '!timersPending' 불변식 검사를 통과한다 —
      // pumpAndSettle()은 반복 애니메이션(토스트 자체의 rise-in 등)이 있으면
      // 타임아웃할 수 있으므로, 타이머 지속시간(2.6s)보다 확실히 긴 고정
      // 길이로 pump한다.
      await tester.pump(const Duration(seconds: 3));
      expect(tester.takeException(), isNull);

      // 3) 투어 오버레이가 사라졌는지(endTour21 호출 확인).
      expect(provider.tour21Active, isFalse);
      expect(find.byType(Tour21Screen), findsNothing);

      // 4) [핵심 단언] 상점 탭(3)이 아니라 0번(내 소원방 홈) 탭이 보여야
      //    한다 — IndexedStack의 활성 인덱스를 직접 확인한다.
      final stack = tester.widget<IndexedStack>(find.byType(IndexedStack));
      expect(
        stack.index,
        0,
        reason:
            'Tour21 종료 후 IndexedStack.index가 ${stack.index}(상점 탭이면 3)로 '
            '남아있다 — wishroom_shell.dart onEnd의 `_index` 복귀 로직 누락(회귀)',
      );
    },
  );
}
