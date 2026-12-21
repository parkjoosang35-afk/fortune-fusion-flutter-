// [Bug B 전용 회귀 테스트 — 메인 소원방 화면 레터박스(필러박싱) 수정]
// 사용자 지시 "고정크기 스크롤 방식으로 하면 돼잔아 참나" 구현(커밋 db67f1eb)의
// 핵심 불변식 2가지를 실제 렌더링된 위젯 좌표를 직접 측정해 검증한다.
//
// [중요 — 왜 getRect()로 직접 측정하는가] 이 모듈의 wrCanvasScaleFor()
// 함수를 테스트 코드에서 "다시 호출"해 기대값과 비교하는 방식은 동어반복
// (tautology)이다 — 그 함수 자체가 버그여도 테스트가 자기 자신과 비교해
// 항상 통과한다. 그래서 이 테스트는 반드시 화면에 실제로 렌더링된
// RoomScene 위젯의 Rect를 tester.getRect()로 측정해, 그 좌측 여백이 0에
// 가까운지를 직접 수치로 확인한다.
//
// [수정 전(WrCanvasFit.cover + contentHeight:820) 실측 필러박싱 — revert-
// fail 단계에서 git worktree로 aeb4b1d3(Bug B 수정 직전 커밋)을 체크아웃해
// 직접 측정, 발명 금지 원칙상 추측하지 않고 재현했다]:
//   320×568 → RoomScene 좌측 여백 24.9px (7.8%)
//   360×640 → RoomScene 좌측 여백 27.8px (7.7%)
//   390×844 → 여백 0px (디자인 기준 비율이라 영향 없음, 제어군)
//   900×1200(폴더블 펼침) → RoomScene 좌측 여백 164.6px (18.3%, 가장 심각)
// Bug B 수정(wrCanvasScaleFor, 폭 기준 고정 배율) 후에는 세로 >= 540인 모든
// 화면에서 scale이 항상 maxWidth/390이므로 좌측 여백이 구조적으로 0이어야
// 한다.
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:flutter_app/features/wishroom/application/wishroom_provider.dart';
import 'package:flutter_app/features/wishroom/core/wr_canvas.dart';
import 'package:flutter_app/features/wishroom/data/models.dart';
import 'package:flutter_app/features/wishroom/data/wr_api.dart';
import 'package:flutter_app/features/wishroom/data/wr_catalog.dart';
import 'package:flutter_app/features/wishroom/features/room/main_room_screen.dart';
import 'package:flutter_app/features/wishroom/features/room/room_scene.dart';

class _FakeWrRepository implements WrRepository {
  @override
  Future<WallpaperStatus> wallpaperStatus() async => const WallpaperStatus.empty();
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}

Map<String, dynamic> _roomJson() => {
  'id': 'wr_1', 'ownerId': 'u', 'text': '건강하고 행복하게 오래오래오래오래 살고 싶어요 정말정말', 'char': 'F00',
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

Future<void> _pump(WidgetTester tester, {required Size size}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  // [버그수정 — fake-async 환경에서 real I/O는 tester.runAsync()로 감싸야
  // 함, main_room_screen_overflow_test.dart와 동일 사유]
  await tester.runAsync(() async {
    await WrCatalog.load();
    await _loadFontsOnce();
  });

  final provider = WishRoomProvider(_FakeWrRepository())
    ..room = WishRoom.fromJson(_roomJson())
    ..me = _buildMe()
    ..catalogLoaded = true
    ..characters = WrCatalog.I.characters
    ..items = WrCatalog.I.items;

  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(size: size, textScaler: TextScaler.noScaling),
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

  // [실기기/구형 기기 재현 비율] 320×568, 360×640은 위 주석에 기록한
  // revert-fail 실측(각각 24.9px/27.8px 좌측 여백)으로 확인된 실제 회귀
  // 재현 케이스다. 390×844는 디자인 기준 비율(여백 0, 제어군). 900×1200은
  // 폴더블 펼침 화면으로 가장 심각했던 케이스(164.6px, 18.3%)이자 세로가
  // 디자인(390:844)보다 짧아 스크롤이 발동해야 하는 케이스이기도 하다.
  final sizes = <Size>[
    const Size(320, 568),
    const Size(360, 640),
    const Size(390, 844),
    const Size(900, 1200),
  ];

  for (final size in sizes) {
    final label = '${size.width.toInt()}x${size.height.toInt()}';

    testWidgets(
      '[$label] RoomScene이 실제 렌더링에서 좌우 필러박싱 없이 화면 폭을 꽉 채운다',
      (tester) async {
        await _pump(tester, size: size);
        expect(tester.takeException(), isNull);

        // [핵심 — 동어반복 방지] wrCanvasScaleFor()를 재호출해 기대값과
        // 비교하지 않는다. 실제로 화면에 그려진 RoomScene 위젯의 Rect를
        // 직접 측정해 좌측 여백이 거의 0인지 확인한다 — 이것이 "좌우
        // 필러박싱이 없다"는 사용자 체감과 1:1 대응되는 유일한 측정 방법.
        final rect = tester.getRect(find.byType(RoomScene));
        expect(
          rect.left,
          moreOrLessEquals(0, epsilon: 1.0),
          reason:
              'RoomScene 좌측에 필러박싱 여백 발생: left=${rect.left} '
              '(화면폭 ${size.width}의 ${(rect.left / size.width * 100).toStringAsFixed(1)}%) '
              '— Bug B(고정폭 스케일) 회귀',
        );
        expect(
          rect.right,
          moreOrLessEquals(size.width, epsilon: 1.0),
          reason:
              'RoomScene 우측에 필러박싱 여백 발생: right=${rect.right} vs 화면폭 ${size.width}',
        );
      },
    );

    testWidgets(
      '[$label] bottomDock(정성 버튼 포함)이 캔버스 배율·스크롤 여부와 무관하게 화면 안에 완전히 들어온다',
      (tester) async {
        await _pump(tester, size: size);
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
        expect(
          dockRect.left,
          greaterThanOrEqualTo(-0.5),
          reason: 'bottomDock 좌측이 화면 밖으로 잘림: $dockRect',
        );
        expect(
          dockRect.right,
          lessThanOrEqualTo(size.width + 0.5),
          reason: 'bottomDock 우측이 화면 밖으로 잘림: $dockRect',
        );
      },
    );
  }

  // [900x1200 전용 — 스크롤 발동 케이스 명시적 검증] 디자인(390:844)보다
  // 세로가 짧은 비율이라 wrCanvasScaleFor()가 계산한 캔버스 세로(scaledH)가
  // 화면 가용 높이(maxHeight)를 넘는다 — 이 경우 roomScene은
  // SingleChildScrollView(ClampingScrollPhysics)를 반환해야 한다(코드:
  // main_room_screen.dart `if (scaledH <= c.maxHeight) return canvas; else
  // return SingleChildScrollView(...)`). 이 테스트는 "Bug B 수정 이전에는
  // 이런 케이스에서 스크롤 자체가 아예 없었다"(revert-fail 단계에서
  // SingleChildScrollView 위젯이 0개로 실측 확인)는 사실과 대비해, 수정
  // 후에는 반드시 스크롤 가능 위젯이 트리에 존재해야 함을 검증한다.
  testWidgets(
    '[900x1200] 세로가 디자인(390:844)보다 짧아 캔버스가 화면을 넘치므로 스크롤 위젯이 존재해야 한다',
    (tester) async {
      const size = Size(900, 1200);
      await _pump(tester, size: size);
      expect(tester.takeException(), isNull);

      final scale = wrCanvasScaleFor(size);
      final scaledH = wrCanvasH * scale;
      // SafeArea(bottom:false)가 상단 여백을 약간 소비하므로 maxHeight는
      // size.height보다 약간 작을 수 있다 — 그래도 scaledH가 size.height
      // 자체보다 크면 가용 높이보다 반드시 크므로 스크롤이 발동한다는
      // 전제가 성립한다. (이 부분만은 wrCanvasScaleFor를 "전제 조건"
      // 검증용으로 쓴 것이지 필러박싱 검증 자체는 위에서 이미 실측으로
      // 끝냈다.)
      expect(
        scaledH,
        greaterThan(size.height),
        reason:
            '900x1200에서 scaledH($scaledH)가 화면 높이(${size.height})를 넘지 않음 — '
            '이 테스트가 검증하려는 "스크롤 발동 케이스" 전제가 깨짐(화면비 조정 필요)',
      );

      expect(find.byType(SingleChildScrollView), findsWidgets);
    },
  );
}
