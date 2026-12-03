// test/phase1b_lite_test.dart
//
// Phase 1 — 결정 2(1b-lite). 사용자 지시: "측정(1b)보다 74건 3분류가 먼저지만,
// 남은 예산은 1d가 아니라 1b-lite에 쓴다." 12화면 × kCritical(4케이스) =
// 48 pump로 예산을 최소화한다.
//
// 12화면 목록(사용자 지시 순서):
//   1~9  wishroom HIGH 9종 — 캔버스 하단 잘림 확인
//   10   guinji_intro_cinematic — 겹침 재발 여부
//   11   guinji_map_result_screen — 4:3 그래프 비율
//   12   saju_renewal/story_detail_screen — ClipRect+긴 글
//
// wishroom HIGH 9종 중 main_room_screen/complete_screen/link_invite_screen/
// wallpaper_screen 4종은 이미 전용 overflow 테스트가 kMatrix 5종 매트릭스로
// 320x568까지 검증을 마쳤다(docs/phase1_high10_recheck.md) — 여기서는
// kCritical의 나머지 조건(900x1200, 390x420+keyboard, 390x844@2.0)만
// 추가로 돌려 "12화면×4케이스" 표를 완성한다. shrine_v3_gate_screen/
// decor_screen/vault_screen/wish_light_screen 4종은 기존에 320x568만
// 확인했으므로(phase1_high_recheck_320x568_test.dart) 나머지 3케이스를
// 여기서 추가한다.
//
// 산출물 규칙: ✅/❌/⚠️/미측정만 쓰고 "정상"이라는 단어는 쓰지 않는다
// (docs/phase1b.md에서 집계). 이 파일은 "예외 발생 여부"만 본다 — 실제
// 텍스트 겹침(Rect 비교)까지 보는 전용 overflow 테스트와는 역할이 다르다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import 'package:flutter_app/core/theme/text_scale_provider.dart';
import 'package:flutter_app/features/auth/application/auth_provider.dart';
import 'package:flutter_app/features/auth/data/auth_repository.dart';
import 'package:flutter_app/features/guinji/application/guinji_provider.dart';
import 'package:flutter_app/features/guinji/data/guinji_repository.dart';
import 'package:flutter_app/features/guinji/widgets/guinji_intro_cinematic.dart';
import 'package:flutter_app/features/guinji/presentation/guinji_map_result_screen.dart';
import 'package:flutter_app/features/shrine_v3/presentation/screens/shrine_v3_gate_screen.dart';
import 'package:flutter_app/features/wishroom/application/wishroom_provider.dart';
import 'package:flutter_app/features/wishroom/data/models.dart';
import 'package:flutter_app/features/wishroom/data/wr_api.dart';
import 'package:flutter_app/features/wishroom/data/wr_catalog.dart';
import 'package:flutter_app/features/wishroom/features/decor/decor_screen.dart';
import 'package:flutter_app/features/wishroom/features/vault/vault_screen.dart';
import 'package:flutter_app/features/wishroom/features/compose/wish_light_screen.dart';

import 'support/critical_cases.dart';
import 'support/matrix.dart';
import 'support/story_detail_harness.dart';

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

Future<void> _applyCase(WidgetTester tester, MatrixCase c) async {
  tester.view.physicalSize = c.size * c.devicePixelRatio;
  tester.view.devicePixelRatio = c.devicePixelRatio;
  addTearDown(tester.view.reset);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('1b-lite: shrine_v3_gate_screen (900x1200/kb/@2.0)', () {
    for (final c in kCritical.where((c) => c.name != '320x568')) {
      testWidgets(c.name, (tester) async {
        await _applyCase(tester, c);
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(
              size: c.size,
              textScaler: TextScaler.linear(c.textScale),
              viewInsets: c.viewInsets,
            ),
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
    }
  });

  group('1b-lite: decor_screen (900x1200/kb/@2.0)', () {
    for (final c in kCritical.where((c) => c.name != '320x568')) {
      testWidgets(c.name, (tester) async {
        await _applyCase(tester, c);
        await tester.runAsync(() async {
          await WrCatalog.load();
        });
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(
              size: c.size,
              textScaler: TextScaler.linear(c.textScale),
              viewInsets: c.viewInsets,
            ),
            child: ChangeNotifierProvider<WishRoomProvider>.value(
              value: _buildProvider(),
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
    }
  });

  group('1b-lite: vault_screen (900x1200/kb/@2.0)', () {
    for (final c in kCritical.where((c) => c.name != '320x568')) {
      testWidgets(c.name, (tester) async {
        await _applyCase(tester, c);
        await tester.runAsync(() async {
          await WrCatalog.load();
        });
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(
              size: c.size,
              textScaler: TextScaler.linear(c.textScale),
              viewInsets: c.viewInsets,
            ),
            child: ChangeNotifierProvider<WishRoomProvider>.value(
              value: _buildProvider(),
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
    }
  });

  group('1b-lite: wish_light_screen (900x1200/kb/@2.0)', () {
    for (final c in kCritical.where((c) => c.name != '320x568')) {
      testWidgets(c.name, (tester) async {
        await _applyCase(tester, c);
        await tester.runAsync(() async {
          await WrCatalog.load();
        });
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(
              size: c.size,
              textScaler: TextScaler.linear(c.textScale),
              viewInsets: c.viewInsets,
            ),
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
        final ex = tester.takeException();
        if (ex != null) debugDumpRenderTree();
        expect(ex, isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      });
    }
  });

  group('1b-lite: guinji_intro_cinematic (전체 4케이스 — 겹침 재발 여부)', () {
    for (final c in kCritical) {
      testWidgets(c.name, (tester) async {
        await _applyCase(tester, c);
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(
              size: c.size,
              textScaler: TextScaler.linear(c.textScale),
              viewInsets: c.viewInsets,
            ),
            child: MaterialApp(
              home: GuinjiIntroCinematic(onStart: () async {}),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 800));
        final ex = tester.takeException();
        if (ex != null) debugDumpRenderTree();
        expect(ex, isNull);
      });
    }
  });

  // [Phase2 런북 STEP 1] 1b-lite 최초 측정(2026-xx-xx)에서 4케이스 전부
  // 실패한 원인은 화면 버그가 아니라 하네스 결함(Provider 누락)이었다 —
  // test/responsive/_diag_map_result_test.dart로 확정(docs/
  // phase2_step1_step2_diag.md). GuinjiMapResultScreen은
  // AuthProvider/GuinjiProvider/TextScaleProvider를 요구하므로, 여기서는
  // 그 Provider들을 MultiProvider로 감싼 뒤 재측정한다(화면 코드는 1줄도
  // 바꾸지 않았다).
  group('1b-lite: guinji_map_result_screen (전체 4케이스 — 4:3 그래프 비율)', () {
    for (final c in kCritical) {
      testWidgets(c.name, (tester) async {
        await _applyCase(tester, c);
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(
              size: c.size,
              textScaler: TextScaler.linear(c.textScale),
              viewInsets: c.viewInsets,
            ),
            child: MultiProvider(
              providers: [
                ChangeNotifierProvider(
                  create: (_) => AuthProvider(AuthRepository()),
                ),
                ChangeNotifierProvider(
                  create: (_) => GuinjiProvider(GuinjiRepository()),
                ),
                ChangeNotifierProvider<TextScaleProvider>(
                  create: (_) => TextScaleProvider(),
                ),
              ],
              child: const MaterialApp(home: GuinjiMapResultScreen()),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        final ex = tester.takeException();
        if (ex != null) debugDumpRenderTree();
        expect(ex, isNull);
      });
    }
  });

  // [Phase2 런북 STEP 3] "4케이스 루프를 그 위에 얹는다" — 새 모킹을
  // 만들지 않고 test/support/story_detail_harness.dart의 기존
  // pumpToStoryDetail()을 그대로 재사용한다. 다만 detail 응답만
  // storyDetailInterpretLongBodyResponse()(5블록 전부 긴 본문)로 바꿔
  // ClipRect+긴 글 overflow 여부를 kCritical 4케이스로 측정한다.
  group('1b-lite: story_detail_screen (전체 4케이스 — ClipRect+긴 글)', () {
    for (final c in kCritical) {
      testWidgets(c.name, (tester) async {
        await _applyCase(tester, c);
        await http.runWithClient(() async {
          await pumpToStoryDetail(
            tester,
            storyDetailInterpretLongBodyResponse,
            mediaQueryData: MediaQueryData(
              size: c.size,
              devicePixelRatio: c.devicePixelRatio,
              textScaler: TextScaler.linear(c.textScale),
              viewInsets: c.viewInsets,
              padding: c.safeArea,
            ),
          );
          await tester.pump(const Duration(milliseconds: 300));
        }, () => storyDetailClientWith(storyDetailInterpretLongBodyResponse));
        final ex = tester.takeException();
        if (ex != null) debugDumpRenderTree();
        expect(ex, isNull);
      });
    }
  });
}
