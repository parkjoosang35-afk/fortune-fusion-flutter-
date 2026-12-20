// [버그수정 — 실기기 재현 2026-12-20, 사용자 분노 신고] Bug A 전용 회귀 테스트 ·
// other_room_screen.dart(SCR-07 타인의 소원방) 공용 오프너 `_openSheet()`가
// 여는 4개 시트(방문 여쭤보기/수호자 보내기 · 복주머니 보내기 · 응원 메시지 ·
// 더보기) 전부를 대상으로 한다. 근본 원인·수정 패턴·검증 방법론은
// wr_sheet_safearea_regression_test.dart 상단 주석 및 커밋 8cee53aa 설명과 동일
// — 요약: `_openSheet()`가 `SafeArea(top:false, child: builder(ctx))`로 감싸는
// 수정이 이미 f4f50d26에 커밋되어 있고, 이 파일은 그 수정에 대한 자동 회귀
// 테스트가 없던 공백을 메운다.
//
// [검증 방법론 — wr_sheet_safearea_regression_test.dart와 동일한 교훈 적용]
// 1차 시도로 SafeArea "자신"의 RenderBox 사각형을 재려 했으나, 디버그 실측
// 결과 SafeArea 위젯 자체는 항상 화면 전체(예: 0~780)를 차지한다(패딩을
// "자식"에게 적용할 뿐 자기 자신은 줄어들지 않는다) — 그래서 SafeArea
// 자체의 rect로는 절대 회귀를 탐지할 수 없다(이 파일에서도 처음에 이
// 실수를 했다가 디버그 스크립트로 확인 후 바로잡았다). 실제로 인셋만큼
// 줄어드는 것은 그 바로 아래 `Container(decoration: WrDeco.sheet, ...)`이므로,
// `find.descendant(of: safeArea, matching: find.byType(Container)).first`로
// 그 컨테이너의 하단 경계를 잰다.
//
// [회귀 탐지력 검증 완료] `_openSheet()`의 SafeArea 래핑을 임시로
// `builder: (ctx) => builder(ctx)`로 되돌려 재실행 → "더보기" 테스트가
// `findsOneWidget` 단언에서 즉시 실패(SafeArea 자체가 사라져 0개 매칭)함을
// 확인 → 수정 복원 후 재실행 → 통과 확인. 이 파일의 네 그룹 모두 같은
// `_openSheet()` 공용 헬퍼를 거치므로 탐지력은 동일하게 적용된다.
import 'package:flutter/material.dart' hide Visibility;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:flutter_app/features/wishroom/application/wishroom_provider.dart';
import 'package:flutter_app/features/wishroom/data/models.dart';
import 'package:flutter_app/features/wishroom/data/wr_api.dart';
import 'package:flutter_app/features/wishroom/data/wr_catalog.dart';
import 'package:flutter_app/features/wishroom/features/explore/other_room_screen.dart';

class _FakeWrRepository implements WrRepository {
  @override
  Future<WishRoom> room(String id) async => WishRoom.fromJson(_roomJson());
  @override
  Future<List<WrComment>> comments(String id) async => [
    WrComment.fromJson(_comment()),
  ];
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}

Map<String, dynamic> _roomJson() => {
  'id': 'other_room_1',
  'ownerId': 'u_other',
  'owner': '다른분',
  'region': null,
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
  'isMine': false,
  'visitPolicy': 'ask',
  'devotionsToday': 0,
  'devotionsRemaining': 1,
  'dailyLimit': 1,
  'cooldownSec': 0,
  'daysLit': 10,
  'wishColor': 'red',
  'paper': 'hanji',
  'dayN': 5,
};

Map<String, dynamic> _ownedCharJson() => {
  'id': 'F00',
  'name': '테스트수호자',
  'title': '테스트',
  'grade': 'F',
  'gender': 'f',
  'emblem': '',
  'owned': true,
  'behaviors': <String>[],
};

Map<String, dynamic> _comment() => {
  'id': 'c1',
  'author': '테스트유저',
  'text': '응원합니다! 아주 길게 써봅니다 아주 길게 써봅니다 아주 길게 써봅니다',
  'at': DateTime.now().millisecondsSinceEpoch,
};

WishRoomProvider _buildProvider() {
  final provider = WishRoomProvider(_FakeWrRepository())
    ..catalogLoaded = true
    ..characters = WrCatalog.I.characters
    ..items = WrCatalog.I.items
    // 방문/수호자 보내기 시트는 `owned`(보유 수호자 목록)가 비어 있지 않아야
    // 실제 CTA 버튼까지 렌더된다.
    ..me = Me.fromJson({
      'id': 'u_me',
      'nick': '나',
      'repChar': 'F00',
      'pouch': 500,
      'ownedChars': ['F00'],
      'ownedItems': <String>[],
      'ownedOutfits': <String>[],
    });
  provider.viewedRoom = WishRoom.fromJson(_roomJson());
  provider.viewedComments = [WrComment.fromJson(_comment())];
  if (!WrCatalog.I.characters.any((c) => c.id == 'F00')) {
    provider.characters = [
      ...WrCatalog.I.characters,
      WrCharacter.fromJson(_ownedCharJson()),
    ];
  }
  return provider;
}

Future<void> _pumpOtherRoom(
  WidgetTester tester, {
  required Size size,
  required double bottomInset,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.runAsync(() async {
    await WrCatalog.load();
  });

  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: size,
        padding: EdgeInsets.only(bottom: bottomInset),
      ),
      child: ChangeNotifierProvider<WishRoomProvider>.value(
        value: _buildProvider(),
        child: const MaterialApp(home: OtherRoomScreen(roomId: 'other_room_1')),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

/// `_openSheet()`로 열린 시트의 "컨테이너" 하단 경계를 측정 — SafeArea 자신이
/// 아니라 그 바로 아래 Container를 재야 한다(상단 주석 참고).
Rect _measureSheetContainerRect(WidgetTester tester) {
  final safeAreas = find.byWidgetPredicate((w) => w is SafeArea && w.top == false);
  expect(safeAreas, findsOneWidget, reason: '_openSheet()의 SafeArea(top:false) 래핑이 사라짐(회귀)');
  final sheetContainer = find
      .descendant(of: safeAreas, matching: find.byType(Container))
      .first;
  return tester.getRect(sheetContainer);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final insets = <double>[0, 24, 34, 48];
  const size = Size(360, 780);

  group('_openMoreSheet(더보기) — 시트 컨테이너가 제스처 인셋 영역을 침범하지 않음', () {
    for (final inset in insets) {
      testWidgets('bottomInset=$inset', (tester) async {
        await _pumpOtherRoom(tester, size: size, bottomInset: inset);
        final moreIcon = find.byIcon(Icons.more_horiz);
        expect(moreIcon, findsOneWidget);
        await tester.tap(moreIcon);
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);

        final rect = _measureSheetContainerRect(tester);
        final safeBottom = size.height - inset;
        expect(
          rect.bottom,
          lessThanOrEqualTo(safeBottom + 0.5),
          reason: 'bottomInset=$inset에서 더보기 시트 컨테이너 하단(${rect.bottom})이 '
              '안전영역 경계($safeBottom)를 넘었다(SafeArea 누락 회귀)',
        );
      });
    }
  });

  group('_openGiftSheet(복주머니 보내기) — 시트 컨테이너가 제스처 인셋 영역을 침범하지 않음', () {
    for (final inset in insets) {
      testWidgets('bottomInset=$inset', (tester) async {
        await _pumpOtherRoom(tester, size: size, bottomInset: inset);
        final pouchBtn = find.text('복주머니');
        expect(pouchBtn, findsOneWidget);
        await tester.tap(pouchBtn);
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);
        expect(find.text('복주머니 보내기'), findsOneWidget);

        final rect = _measureSheetContainerRect(tester);
        final safeBottom = size.height - inset;
        expect(
          rect.bottom,
          lessThanOrEqualTo(safeBottom + 0.5),
          reason: 'bottomInset=$inset에서 복주머니 보내기 시트 컨테이너 하단(${rect.bottom})이 '
              '안전영역 경계($safeBottom)를 넘었다(SafeArea 누락 회귀)',
        );
      });
    }
  });

  group('_openMessageSheet(응원 메시지) — 시트 컨테이너가 제스처 인셋 영역을 침범하지 않음', () {
    for (final inset in insets) {
      testWidgets('bottomInset=$inset', (tester) async {
        await _pumpOtherRoom(tester, size: size, bottomInset: inset);
        final msgBtn = find.text('💬 응원 메시지');
        expect(msgBtn, findsOneWidget);
        await tester.tap(msgBtn);
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);
        expect(find.text('응원 한 마디'), findsOneWidget);

        final rect = _measureSheetContainerRect(tester);
        final safeBottom = size.height - inset;
        expect(
          rect.bottom,
          lessThanOrEqualTo(safeBottom + 0.5),
          reason: 'bottomInset=$inset에서 응원 메시지 시트 컨테이너 하단(${rect.bottom})이 '
              '안전영역 경계($safeBottom)를 넘었다(SafeArea 누락 회귀)',
        );
      });
    }
  });

  group('_openVisitSheet(수호자 보내기) — 시트 컨테이너가 제스처 인셋 영역을 침범하지 않음', () {
    for (final inset in insets) {
      testWidgets('bottomInset=$inset', (tester) async {
        await _pumpOtherRoom(tester, size: size, bottomInset: inset);
        final visitBtn = find.text('☾ 수호자 보내기');
        expect(visitBtn, findsOneWidget);
        await tester.tap(visitBtn);
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);
        expect(find.text('누구를 보낼까요'), findsOneWidget);

        final rect = _measureSheetContainerRect(tester);
        final safeBottom = size.height - inset;
        expect(
          rect.bottom,
          lessThanOrEqualTo(safeBottom + 0.5),
          reason: 'bottomInset=$inset에서 수호자 보내기 시트 컨테이너 하단(${rect.bottom})이 '
              '안전영역 경계($safeBottom)를 넘었다(SafeArea 누락 회귀)',
        );
      });
    }
  });
}
