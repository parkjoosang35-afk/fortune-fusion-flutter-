// [버그수정 — 실기기 재현 2026-12-20, 사용자 분노 신고] Bug A 전용 회귀 테스트 ·
// 12개 SafeArea 누락 수정(커밋 f4f50d26) 중 나머지 7곳을 커버한다. 이미
// wr_sheet_safearea_regression_test.dart(지갑/소원고쳐쓰기/맡기기, 3곳)와
// other_room_sheets_safearea_regression_test.dart(더보기/복주머니 보내기/
// 응원 메시지/수호자 보내기, 4곳)가 7/12를 다뤘으므로, 이 파일은 남은
// 5개 호출부 7개 시나리오(guide3_sheet.dart가 showGuide3Sheet/
// showGuide3LockSheet 2개 진입점을 가짐)를 다룬다:
//   - received_sheet.dart openReceivedSheet()
//   - guide3_sheet.dart showGuide3Sheet()
//   - guide3_sheet.dart showGuide3LockSheet()
//   - tab_guide_sheet.dart showTabGuideSheet()
//   - care_menu_info_sheet.dart showCareMenuInfoSheet()
//   - wr_nav_pill.dart _showExitAskSheet()(wrBackOrAskExit() 경유)
//   - guide_sheet.dart GuideBook(decor_screen.dart/main_room_screen.dart/
//     vault_screen.dart 3곳에서 호출되는 공용 위젯 — 호출부 3곳이 모두
//     같은 GuideBook.build()를 거치므로 위젯 자체를 pump하는 것으로
//     3곳 모두를 대표 검증한다)
//
// 근본 원인·수정 패턴·검증 방법론은 wr_sheet_safearea_regression_test.dart
// 상단 주석 및 커밋 8cee53aa 설명과 동일 — 이 7곳 모두 이미 f4f50d26에서
// `SafeArea(top: false, child: ...)`로 감싸는 수정이 커밋되어 있고, 이
// 파일은 그 수정에 대한 자동 회귀 테스트가 없던 공백을 메운다.
//
// [측정 대상 선정] 이 7곳은 모두(guide_sheet.dart의 GuideBook만 예외) 호출부
// builder에서 SafeArea로 감싸는 패턴이고, GuideBook은 자신의 build() 루트가
// SafeArea를 직접 반환한다 — 어느 쪽이든 SafeArea 위젯 자체의 RenderBox는
// 항상 화면 전체를 차지하므로(패딩을 자식에게 위임) 다른 두 테스트 파일과
// 동일하게 `find.descendant(of: safeArea, matching: find.byType(Container))`로
// SafeArea의 Container 자손을 측정한다.
//
// [회귀 탐지력 검증 완료 — 본 파일 작성 시 디버그 하네스로 먼저 7곳 모두
// 독립적으로 렌더 가능함(예외 없음, SafeArea 1개, 기대 텍스트 존재)을 확인한
// 뒤 이 파일을 작성했고, 아래에서 각 호출부의 SafeArea 래핑을 임시로 제거해
// 7/7 전부 `findsOneWidget` 단언에서 즉시 실패함을 확인했다(상세 결과는
// 커밋 메시지 참고).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:flutter_app/features/wishroom/application/wishroom_provider.dart';
import 'package:flutter_app/features/wishroom/data/models.dart';
import 'package:flutter_app/features/wishroom/data/wr_api.dart';
import 'package:flutter_app/features/wishroom/data/wr_catalog.dart';
import 'package:flutter_app/features/wishroom/features/entrust/received_sheet.dart';
import 'package:flutter_app/features/wishroom/features/guide/guide3_data.dart';
import 'package:flutter_app/features/wishroom/features/guide/guide3_sheet.dart';
import 'package:flutter_app/features/wishroom/features/guide/guide_sheet.dart';
import 'package:flutter_app/features/wishroom/features/guide/tab_guide_sheet.dart';
import 'package:flutter_app/features/wishroom/features/room/care_menu_info.dart';
import 'package:flutter_app/features/wishroom/features/room/care_menu_info_sheet.dart';
import 'package:flutter_app/features/wishroom/core/wr_nav_pill.dart';

/// 7곳 모두 공통으로 쓰는 최소 Fake — 각 시트가 initState/build에서 실제로
/// 건드리는 메서드만 오버라이드하고, 그 외는 호출되면(= 예상치 못한
/// 의존성이 생기면) 즉시 테스트가 실패하도록 UnsupportedError를 던진다.
class _FakeWrRepository implements WrRepository {
  @override
  Future<List<VisitorIn>> visitors() async => [];
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}

Future<WishRoomProvider> _buildProvider() async {
  await WrCatalog.load();
  return WishRoomProvider(_FakeWrRepository())
    ..catalogLoaded = true
    ..characters = WrCatalog.I.characters
    ..items = WrCatalog.I.items;
}

/// 공용 pump 헬퍼 — `openButton`을 누르면 대상 시트가 열리는 최소 화면을
/// 구성한다. SafeArea 측정을 위해 MediaQuery로 bottomInset을 주입한다.
Future<WishRoomProvider> _pumpTrigger(
  WidgetTester tester, {
  required Size size,
  required double bottomInset,
  required Widget Function(BuildContext context) buttonBuilder,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  late WishRoomProvider provider;
  await tester.runAsync(() async {
    provider = await _buildProvider();
  });

  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: size,
        padding: EdgeInsets.only(bottom: bottomInset),
      ),
      child: ChangeNotifierProvider<WishRoomProvider>.value(
        value: provider,
        child: MaterialApp(
          home: Scaffold(body: Builder(builder: buttonBuilder)),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  return provider;
}

/// `find.descendant(of: SafeArea(top:false), matching: Container)`의 하단
/// 경계를 잰다 — SafeArea 자신의 RenderBox는 항상 화면 전체를 차지하므로
/// (패딩을 자식에게 위임) 그 아래 실제로 줄어드는 Container를 재야 한다
/// (wr_sheet_safearea_regression_test.dart / other_room_sheets_safearea_
/// regression_test.dart와 동일한 교훈).
Rect _measureSheetContainerRect(WidgetTester tester) {
  final safeAreas = find.byWidgetPredicate((w) => w is SafeArea && w.top == false);
  expect(
    safeAreas,
    findsOneWidget,
    reason: '시트를 감싸는 SafeArea(top:false)가 사라짐(회귀)',
  );
  final sheetContainer = find
      .descendant(of: safeAreas, matching: find.byType(Container))
      .first;
  return tester.getRect(sheetContainer);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final insets = <double>[0, 24, 34, 48];
  const size = Size(360, 780);

  group('received_sheet.dart openReceivedSheet() — 시트 컨테이너가 제스처 인셋을 침범하지 않음', () {
    for (final inset in insets) {
      testWidgets('bottomInset=$inset', (tester) async {
        await _pumpTrigger(
          tester,
          size: size,
          bottomInset: inset,
          buttonBuilder: (context) => ElevatedButton(
            onPressed: () => openReceivedSheet(context),
            child: const Text('open'),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);
        expect(find.text('찾아온 수호자'), findsOneWidget);

        final rect = _measureSheetContainerRect(tester);
        final safeBottom = size.height - inset;
        expect(
          rect.bottom,
          lessThanOrEqualTo(safeBottom + 0.5),
          reason: 'bottomInset=$inset에서 찾아온 수호자 시트 컨테이너 하단(${rect.bottom})이 '
              '안전영역 경계($safeBottom)를 넘었다(SafeArea 누락 회귀)',
        );
      });
    }
  });

  group('guide3_sheet.dart showGuide3Sheet() — 시트 컨테이너가 제스처 인셋을 침범하지 않음', () {
    for (final inset in insets) {
      testWidgets('bottomInset=$inset', (tester) async {
        final key = kGuide3.keys.first;
        await _pumpTrigger(
          tester,
          size: size,
          bottomInset: inset,
          buttonBuilder: (context) => ElevatedButton(
            onPressed: () => showGuide3Sheet(context, key),
            child: const Text('open'),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);
        expect(find.text('알겠어요'), findsOneWidget);

        final rect = _measureSheetContainerRect(tester);
        final safeBottom = size.height - inset;
        expect(
          rect.bottom,
          lessThanOrEqualTo(safeBottom + 0.5),
          reason: 'bottomInset=$inset에서 처음 동작 안내(guide3) 시트 컨테이너 하단(${rect.bottom})이 '
              '안전영역 경계($safeBottom)를 넘었다(SafeArea 누락 회귀)',
        );
      });
    }
  });

  group('guide3_sheet.dart showGuide3LockSheet() — 시트 컨테이너가 제스처 인셋을 침범하지 않음', () {
    for (final inset in insets) {
      testWidgets('bottomInset=$inset', (tester) async {
        final item = kGuide3.values.first;
        await _pumpTrigger(
          tester,
          size: size,
          bottomInset: inset,
          buttonBuilder: (context) => ElevatedButton(
            onPressed: () => showGuide3LockSheet(
              context,
              item: item,
              lock: const Guide3Lock(day: 5, left: 2, dayN: 3),
            ),
            child: const Text('open'),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);
        expect(find.text('기다릴게요'), findsOneWidget);

        final rect = _measureSheetContainerRect(tester);
        final safeBottom = size.height - inset;
        expect(
          rect.bottom,
          lessThanOrEqualTo(safeBottom + 0.5),
          reason: 'bottomInset=$inset에서 잠금 안내(guide3 lock) 시트 컨테이너 하단(${rect.bottom})이 '
              '안전영역 경계($safeBottom)를 넘었다(SafeArea 누락 회귀)',
        );
      });
    }
  });

  group('tab_guide_sheet.dart showTabGuideSheet() — 시트 컨테이너가 제스처 인셋을 침범하지 않음', () {
    for (final inset in insets) {
      testWidgets('bottomInset=$inset', (tester) async {
        await _pumpTrigger(
          tester,
          size: size,
          bottomInset: inset,
          buttonBuilder: (context) => ElevatedButton(
            onPressed: () => showTabGuideSheet(context),
            child: const Text('open'),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);
        expect(find.text('소원방 쓰는 법, 한 장으로'), findsOneWidget);

        final rect = _measureSheetContainerRect(tester);
        final safeBottom = size.height - inset;
        expect(
          rect.bottom,
          lessThanOrEqualTo(safeBottom + 0.5),
          reason: 'bottomInset=$inset에서 탭 가이드 시트 컨테이너 하단(${rect.bottom})이 '
              '안전영역 경계($safeBottom)를 넘었다(SafeArea 누락 회귀)',
        );
      });
    }
  });

  group('care_menu_info_sheet.dart showCareMenuInfoSheet() — 시트 컨테이너가 제스처 인셋을 침범하지 않음', () {
    for (final inset in insets) {
      testWidgets('bottomInset=$inset', (tester) async {
        final info = kCareMenuInfos.first;
        await _pumpTrigger(
          tester,
          size: size,
          bottomInset: inset,
          buttonBuilder: (context) => ElevatedButton(
            onPressed: () => showCareMenuInfoSheet(
              context,
              info: info,
              lock: false,
              need: 0,
              dayN: 1,
              onGo: () {},
            ),
            child: const Text('open'),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);
        expect(find.text(info.title), findsOneWidget);

        final rect = _measureSheetContainerRect(tester);
        final safeBottom = size.height - inset;
        expect(
          rect.bottom,
          lessThanOrEqualTo(safeBottom + 0.5),
          reason: 'bottomInset=$inset에서 돌보기 메뉴 안내 시트 컨테이너 하단(${rect.bottom})이 '
              '안전영역 경계($safeBottom)를 넘었다(SafeArea 누락 회귀)',
        );
      });
    }
  });

  group('wr_nav_pill.dart _showExitAskSheet() (wrBackOrAskExit 경유) — 시트 컨테이너가 제스처 인셋을 침범하지 않음', () {
    for (final inset in insets) {
      testWidgets('bottomInset=$inset', (tester) async {
        await _pumpTrigger(
          tester,
          size: size,
          bottomInset: inset,
          buttonBuilder: (context) => ElevatedButton(
            // wrBackOrAskExit()은 먼저 Navigator.maybePop()을 시도하는데,
            // 이 테스트 화면은 네비게이션 스택의 바닥(= pop할 곳이 없음)이므로
            // maybePop()이 항상 실패해 즉시 exitAsk 시트로 이어진다(실제
            // 운영 코드의 "탭 루트에서 뒤로가기" 경로와 동일한 조건).
            onPressed: () => wrBackOrAskExit(context),
            child: const Text('open'),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);
        expect(find.text('귀인지도 홈으로 갈까요'), findsOneWidget);

        final rect = _measureSheetContainerRect(tester);
        final safeBottom = size.height - inset;
        expect(
          rect.bottom,
          lessThanOrEqualTo(safeBottom + 0.5),
          reason: 'bottomInset=$inset에서 "귀인지도 홈으로 갈까요" 시트 컨테이너 하단(${rect.bottom})이 '
              '안전영역 경계($safeBottom)를 넘었다(SafeArea 누락 회귀)',
        );
      });
    }
  });

  group(
    'guide_sheet.dart GuideBook (decor_screen.dart/main_room_screen.dart/vault_screen.dart 3곳 공용) — '
    '시트 컨테이너가 제스처 인셋을 침범하지 않음',
    () {
      for (final inset in insets) {
        testWidgets('bottomInset=$inset', (tester) async {
          // GuideBook은 build() 루트 자체가 SafeArea(top:false)를 반환한다
          // (호출부 3곳을 각각 고치는 대신 공용 위젯 레벨에서 수정됨 — 상단
          // 주석 및 guide_sheet.dart 자체 주석 참고). 따라서 showModalBottomSheet의
          // builder가 SafeArea로 한 번 더 감싸지 않더라도 이 위젯 자체가
          // 검증 대상이다.
          await _pumpTrigger(
            tester,
            size: size,
            bottomInset: inset,
            buttonBuilder: (context) => ElevatedButton(
              onPressed: () => showModalBottomSheet(
                context: context,
                backgroundColor: Colors.transparent,
                isScrollControlled: true,
                builder: (_) => const GuideBook(),
              ),
              child: const Text('open'),
            ),
          );
          await tester.tap(find.text('open'));
          await tester.pump(const Duration(milliseconds: 400));
          await tester.pump(const Duration(milliseconds: 400));
          expect(tester.takeException(), isNull);
          expect(find.text('처음 오셨나요'), findsOneWidget);

          final rect = _measureSheetContainerRect(tester);
          final safeBottom = size.height - inset;
          expect(
            rect.bottom,
            lessThanOrEqualTo(safeBottom + 0.5),
            reason: 'bottomInset=$inset에서 안내서(GuideBook) 컨테이너 하단(${rect.bottom})이 '
                '안전영역 경계($safeBottom)를 넘었다(SafeArea 누락 회귀)',
          );
        });
      }
    },
  );
}
