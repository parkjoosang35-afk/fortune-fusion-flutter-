// [반응형 화면 규격 통일 — 잘림 현상 수정] 소원방 메인화면(MainRoomScreen)의
// 핵심 버튼인 "둥근 정성 버튼"(지름 66px 고정 원형, 소원방 하단 도크)이
// 좁은 화면 + 글자 확대 조합에서 잘리지 않는지 실측한다. 이 버튼은 평상시
// (정성/오늘 완료)·머금는 중(쿨다운)·촛불이 약해짐(다시 밝히기) 3가지 상태를
// 모두 가지므로 각 상태를 전부 커버한다.
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

Map<String, dynamic> _roomJson({
  int devotionsToday = 2,
  int devotionsRemaining = 8,
  bool decayBadge = false,
  double brightness = 1.0,
}) => {
  'id': 'wr_1', 'ownerId': 'u', 'text': '건강하고 행복하게 오래오래오래오래 살고 싶어요 정말정말', 'char': 'F00',
  'theme': 'free', 'outfitNow': 'free',
  'devotionCount': 3, 'supportCount': 1, 'pouchReceived': 10,
  'level': 2, 'points': 40.0, 'levelName': '피어나는 소망입니다만', 'curLevelPts': 0, 'nextLevelPts': 100,
  'brightness': brightness, 'isMine': true, 'decayBadge': decayBadge, 'absentDays': decayBadge ? 5 : 0,
  'devotionsToday': devotionsToday, 'devotionsRemaining': devotionsRemaining, 'dailyLimit': 10,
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

Future<void> _pump(
  WidgetTester tester, {
  required Size size,
  required double textScale,
  required Map<String, dynamic> roomJson,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  // [버그수정 — other_room_screen_sheets_overflow_test.dart와 동일 사유]
  // WrCatalog.load()는 rootBundle.loadString()으로 실제 비동기 I/O를
  // 수행하므로 testWidgets()의 fake-async 환경에서 직접 await하면 테스트가
  // 영원히 멈춘다. 반드시 tester.runAsync()로 감싼다. 폰트도 같은 이유로
  // real I/O이므로 함께 묶는다.
  await tester.runAsync(() async {
    await WrCatalog.load();
    await _loadFontsOnce();
  });

  final provider = WishRoomProvider(_FakeWrRepository())
    ..room = WishRoom.fromJson(roomJson)
    ..me = _buildMe()
    ..catalogLoaded = true
    ..characters = WrCatalog.I.characters
    ..items = WrCatalog.I.items;

  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(size: size, textScaler: TextScaler.linear(textScale)),
      child: ChangeNotifierProvider<WishRoomProvider>.value(
        value: provider,
        child: const MaterialApp(home: MainRoomScreen()),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final conditions = <(Size, double)>[
    (const Size(390, 844), 1.0),
    (const Size(360, 640), 1.3),
    (const Size(320, 568), 1.5),
    (const Size(320, 568), 2.0),
    (const Size(320, 568), 2.5),
    // [사용자 지적 — contentHeight vs 캔버스 실제 844 불일치 검증]
    // WrCanvasScaler(contentHeight:820)는 "캔버스 844 전체가 화면에 들어옴"을
    // 보장하지 않는다(의도적 트레이드업 — wr_canvas.dart 128-141번 줄 참고:
    // 실제 콘텐츠만 보존하고 배율을 키워 필러박싱을 줄인다). 높이가 병목인
    // 화면(900x1200, 320x568)에서 캔버스 바닥은 844×scale/820×scale만큼
    // 화면 밖으로 밀려난다 — 아래 '정성 버튼이 잘리지 않는다' 테스트가 그
    // 영역에 실제 UI가 없음을 bottomDock 실측으로 직접 검증한다.
    //
    // [버그수정 — 폴드8급(900×1200) bottomDock 여유 부족, docs/phase2_step5_
    // baseline_result.md §8-2/§14] contentHeight가 800이던 시절엔 이 케이스의
    // bottomDock 하단 여유가 21px까지 떨어져(간신히 걸침, 별도 티켓으로 보류)
    // 실기기 제스처 내비게이션 바에 잠식될 위험이 있었다. main_room_screen.dart의
    // 8곳 WrCanvasScaler(contentHeight)를 800→820으로 일괄 상향해(bottomDock
    // 좌표 자체는 top:690 그대로, 좌표계 공유 원칙 유지) 이 케이스의 여유를
    // 79px로 늘렸다 — 390×844(폭이 병목이라 이 값의 영향을 받지 않는 기준
    // 비율)의 골든/rect 기준선은 그대로 유지된다.
    (const Size(900, 1200), 1.0),
  ];

  for (final (size, textScale) in conditions) {
    testWidgets(
      '정성 버튼(평상시)이 ${size.width.toInt()}x${size.height.toInt()}@$textScale에서 오버플로 없이 뜬다',
      (tester) async {
        await _pump(tester, size: size, textScale: textScale, roomJson: _roomJson());
        {final ex = tester.takeException(); if (ex != null) debugDumpRenderTree(); expect(ex, isNull);}
      },
    );

    testWidgets(
      '정성 버튼(머금는 중)이 ${size.width.toInt()}x${size.height.toInt()}@$textScale에서 오버플로 없이 뜬다',
      (tester) async {
        // devotionsRemaining < dailyLimit 이고 쿨다운 중일 때(머금는 중) 표시되는
        // "{초} / 머금는 중" 2줄 레이블 — _cooldownRemain은 내부 state라 직접
        // 세팅할 수 없으므로, 쿨다운 트리거 조건(devotionsToday>0)만 맞춘 뒤
        // 1초 뒤 티커가 값을 채우도록 pump한다.
        await _pump(tester, size: size, textScale: textScale,
          roomJson: _roomJson(devotionsToday: 1, devotionsRemaining: 9));
        await tester.pump(const Duration(seconds: 1));
        {final ex = tester.takeException(); if (ex != null) debugDumpRenderTree(); expect(ex, isNull);}
      },
    );

    testWidgets(
      '정성 버튼(오늘 완료)이 ${size.width.toInt()}x${size.height.toInt()}@$textScale에서 오버플로 없이 뜬다',
      (tester) async {
        await _pump(tester, size: size, textScale: textScale,
          roomJson: _roomJson(devotionsToday: 10, devotionsRemaining: 0));
        {final ex = tester.takeException(); if (ex != null) debugDumpRenderTree(); expect(ex, isNull);}
      },
    );

    testWidgets(
      '정성 버튼(촛불 약해짐·다시 밝히기)이 ${size.width.toInt()}x${size.height.toInt()}@$textScale에서 오버플로 없이 뜬다',
      (tester) async {
        await _pump(tester, size: size, textScale: textScale,
          roomJson: _roomJson(decayBadge: true, brightness: .3));
        {final ex = tester.takeException(); if (ex != null) debugDumpRenderTree(); expect(ex, isNull);}
      },
    );

    // [사용자 지적 대응 — "캔버스 844 전체가 화면 안" 대신 "실제 UI가 화면
    // 안"을 직접 검증] WrCanvasScaler(contentHeight:800)는 캔버스 추상
    // 사각형(390×844) 전체가 화면에 들어온다는 보장을 하지 않는다(의도적
    // 설계 — wr_canvas.dart 128-141번 줄). 따라서 "캔버스가 화면을 넘지
    // 않는다"는 불변식은 이 설계와 맞지 않는다. 대신 사용자가 실제로 보고
    // 조작하는 bottomDock(소원 한 줄 + 정성 버튼)이 화면 안에 완전히
    // 들어오는지를 직접 실측한다 — 이게 "잘리지 않는다"의 진짜 의미다.
    testWidgets(
      'bottomDock(정성 버튼 포함)이 ${size.width.toInt()}x${size.height.toInt()}@$textScale 화면 안에 완전히 들어온다',
      (tester) async {
        await _pump(tester, size: size, textScale: textScale, roomJson: _roomJson());
        expect(tester.takeException(), isNull);

        final dockRect = tester.getRect(find.byKey(const ValueKey('bottomDock')));
        expect(
          dockRect.bottom,
          lessThanOrEqualTo(size.height + 0.5),
          reason: 'bottomDock 하단이 화면 밖으로 잘림: $dockRect vs 화면높이 ${size.height}',
        );
        expect(
          dockRect.top,
          greaterThanOrEqualTo(-0.5),
          reason: 'bottomDock 상단이 화면 밖으로 잘림: $dockRect',
        );
      },
    );
  }
}
