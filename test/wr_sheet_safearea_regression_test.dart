// [버그수정 — 실기기 재현 2026-12-20, 사용자 분노 신고] 안드로이드 실기기
// 스크린샷 5장으로 재현된 3가지 버그 중 Bug A("방문 여쭤보기"/"복주머니
// 보내기" 시트 하단 CTA가 하단 제스처 네비게이션 바에 가려 잘림) 전용 회귀
// 테스트. 근본 원인은 other_room_screen.dart `_openSheet()` 공용 헬퍼를
// 비롯해 12개 showModalBottomSheet 호출부/공용 위젯이 builder 결과를
// SafeArea로 감싸지 않은 것 — guardian_detail_sheet.dart(line 326)의 올바른
// `SafeArea(top:false)` 패턴과 달리, 하단 안전영역(제스처 네비게이션 바 높이)을
// 전혀 고려하지 않았다.
//
// 브라우저(Playwright/Chromium) 기반 테스트로는 실제 안드로이드 제스처
// 네비게이션 바의 WindowInsets를 재현할 수 없다(네이티브 전용 값이라 브라우저
// viewport 에뮬레이션으로는 합성되지 않음) — 이 샌드박스에는 KVM/시스템
// 이미지가 없어 Android 에뮬레이터도 쓸 수 없다. 대신 Flutter 위젯 테스트
// 수준에서 `MediaQueryData(padding: EdgeInsets.only(bottom: N))`으로 안드로이드
// 제스처 인셋을 직접 주입해, 실제 레이아웃 엔진이 계산한 CTA 버튼의 화면상
// 위치(`tester.getRect()`)가 화면 경계 안에 완전히 들어오는지 실측한다 —
// 이 방식이 오히려 브라우저 뷰포트 흉내보다 결정적이고 신뢰도가 높다(Flutter
// 엔진이 실제로 SafeArea를 어떻게 적용하는지 그대로 검증하므로).
//
// 대표 사례로 사용자가 직접 겪은 두 시트(지갑 시트 openWalletSheet · 소원
// 고쳐쓰기 openWishEditSheet · 수호자에게 맡기기 openEntrustSheet)를 고정
// 회귀로 검증한다 — 이 3곳 모두 other_room_screen.dart의 4개 시트와 동일한
// "builder 결과를 SafeArea로 감싸지 않음" 결함이었고, 동일한 수정 패턴
// (SafeArea(top:false))을 적용했다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:flutter_app/features/wishroom/application/wishroom_provider.dart';
import 'package:flutter_app/features/wishroom/data/models.dart';
import 'package:flutter_app/features/wishroom/data/wr_api.dart';
import 'package:flutter_app/features/wishroom/data/wr_catalog.dart';
import 'package:flutter_app/features/wishroom/features/wallet/wallet_sheet.dart';
import 'package:flutter_app/features/wishroom/features/room/wish_edit_sheet.dart';
import 'package:flutter_app/features/wishroom/features/entrust/entrust_sheet.dart';

class _FakeWrRepository implements WrRepository {
  @override
  Future<List<Map<String, dynamic>>> ledger() async => [];
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}

Map<String, dynamic> _roomJson() => {
  'id': 'wr_1', 'ownerId': 'u',
  'text': '건강하고 행복하게 살고 싶어요',
  'char': 'F00', 'theme': 'free', 'outfitNow': 'free', 'visibility': 'PUBLIC',
  'status': 'ACTIVE',
  'devotionCount': 3, 'supportCount': 1, 'pouchReceived': 10,
  'level': 12, 'points': 40.0, 'levelName': '피어나는 소망', 'curLevelPts': 0, 'nextLevelPts': 100,
  'brightness': 1.0, 'isMine': true,
  'devotionsToday': 2, 'devotionsRemaining': 8, 'dailyLimit': 10, 'cooldownSec': 30, 'daysLit': 10,
  'wishColor': 'red', 'paper': 'hanji', 'dayN': 5,
};

/// 열려는 시트를 누르면 여는 호스트 화면 — 실제 호출부(main_room_screen.dart
/// "⋯ 소원방 돌보기" 메뉴 등)와 동일하게 Builder 안에서 context로 연다.
Future<void> _pumpAndOpen(
  WidgetTester tester, {
  required void Function(BuildContext) open,
  required Size size,
  required double bottomInset,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.runAsync(() async { await WrCatalog.load(); });

  final provider = WishRoomProvider(_FakeWrRepository())
    ..catalogLoaded = true
    ..characters = WrCatalog.I.characters
    ..items = WrCatalog.I.items
    ..room = WishRoom.fromJson(_roomJson());

  await tester.pumpWidget(
    // [안드로이드 제스처 네비게이션 바 실측 재현] MediaQueryData.padding.bottom은
    // Flutter 엔진이 네이티브 WindowInsets로부터 실제로 받는 값과 동일한
    // 자리이며, SafeArea 위젯은 오직 이 값만 보고 하단 여백을 계산한다 —
    // 즉 이 주입은 "브라우저 흉내"가 아니라 실기기에서 Flutter 엔진에게
        // 실제로 전달되는 것과 동일한 신호를 직접 넣는 것이다.
    MediaQuery(
      data: MediaQueryData(size: size, padding: EdgeInsets.only(bottom: bottomInset)),
      child: ChangeNotifierProvider<WishRoomProvider>.value(
        value: provider,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => open(context),
                  child: const Text('열기'),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.tap(find.text('열기'));
  // [주의] WalletSheet의 _BobbingPouchIcon은 반복(repeat) AnimationController를
  // 쓰므로 pumpAndSettle()이 영원히 끝나지 않는다(안정화 조건 성립 불가) —
  // 이 시트와는 무관한 테스트 인프라 이슈이므로, 모달이 열리는 데 필요한
  // 만큼만 고정 시간으로 pump한다.
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // 실기기 안드로이드 제스처 네비게이션 바 인셋 실측값 범위 — 기기별로
  // 24~48px 수준이 일반적이다(삼성 One UI 기본 제스처 바 체감 폭 포함).
  final insets = <double>[0, 24, 34, 48];
  const size = Size(360, 780); // 실기기 스크린샷(SKT, 비율상 좁은 화면) 근사치

  // [검증 방법론 — 1차 시도 실패 교훈] 처음에는 시트 "안쪽" 텍스트
  // (예: "적립·사용 내역")의 화면상 y좌표를 비교했으나, 이는 가짜 양성
  // (false positive)이었다 — DraggableScrollableSheet는 initialChildSize
  // 비율(.84)로 자기 "컨테이너"의 높이에 맞춰 스스로 줄어들고, 내부
  // ListView 콘텐츠는 그 축소된 영역 안에서 그대로 유지되므로, 헤더
  // 텍스트처럼 맨 아래가 아닌 요소는 SafeArea 유무와 무관하게 같은
  // 좌표에 그려진다(실측: 수정 전/후, inset=0/48 전부 동일한 670~690).
  // 실제로 SafeArea 유무에 따라 달라지는 것은 "시트 컨테이너 자체"의
  // 하단 경계(DraggableScrollableSheet의 RenderBox 사각형)다 — SafeArea가
  // 있으면 컨테이너가 인셋만큼 줄어 화면 하단보다 위에서 끝나고,
  // 없으면 인셋과 무관하게 화면 맨 아래(size.height)까지 그대로
  // 뻗는다. 이 가설은 디버그 스크립트로 직접 실측해 확인했다:
  //   - 수정됨(SafeArea 있음): inset=0 → bottom=780.0 / inset=48 → bottom=732.0 (48 줄어듦)
  //   - 수정 되돌림(SafeArea 없음): inset=0 → bottom=780.0 / inset=48 → bottom=780.0 (변화 없음 = 버그 재현)
  // 따라서 올바른 단언은 "시트 컨테이너의 bottom이 (화면높이 - 인셋)과
  // 정확히 일치(또는 그 안쪽)하는지"다.
  group('openWalletSheet(지갑 시트) — 시트 컨테이너가 제스처 인셋 영역을 침범하지 않음', () {
    for (final inset in insets) {
      testWidgets('bottomInset=$inset', (tester) async {
        await _pumpAndOpen(
          tester,
          open: (ctx) => openWalletSheet(ctx),
          size: size,
          bottomInset: inset,
        );
        expect(tester.takeException(), isNull);
        final sheetFinder = find.byType(DraggableScrollableSheet);
        expect(sheetFinder, findsOneWidget);
        final rect = tester.getRect(sheetFinder);
        final safeBottom = size.height - inset;
        expect(
          rect.bottom,
          lessThanOrEqualTo(safeBottom + 0.5),
          reason: 'bottomInset=$inset에서 지갑 시트 컨테이너 하단(${rect.bottom})이 '
              '안전영역 경계($safeBottom)를 넘어 안드로이드 제스처 네비게이션 바 '
              '영역까지 그려졌다(SafeArea 누락 회귀)',
        );
      });
    }
  });

  group('openWishEditSheet(소원 고쳐쓰기) — 시트 컨테이너가 제스처 인셋 영역을 침범하지 않음', () {
    for (final inset in insets) {
      testWidgets('bottomInset=$inset', (tester) async {
        await _pumpAndOpen(
          tester,
          open: (ctx) => openWishEditSheet(ctx),
          size: size,
          bottomInset: inset,
        );
        expect(tester.takeException(), isNull);
        final saveBtn = find.text('저장하기');
        expect(saveBtn, findsOneWidget);
        final rect = tester.getRect(saveBtn);
        final safeBottom = size.height - inset;
        expect(
          rect.bottom,
          lessThanOrEqualTo(safeBottom + 0.5),
          reason: 'bottomInset=$inset에서 "저장하기" 버튼 하단(${rect.bottom})이 '
              '안전영역 경계($safeBottom)를 넘어 제스처 네비게이션 바 영역까지 '
              '그려졌다(SafeArea 누락 회귀)',
        );
      });
    }
  });

  group('openEntrustSheet(수호자에게 맡기기) — 시트 컨테이너가 제스처 인셋 영역을 침범하지 않음', () {
    for (final inset in insets) {
      testWidgets('bottomInset=$inset', (tester) async {
        await _pumpAndOpen(
          tester,
          open: (ctx) => openEntrustSheet(ctx),
          size: size,
          bottomInset: inset,
        );
        expect(tester.takeException(), isNull);
        // entrust_sheet.dart가 SizedBox(width: double.infinity)로 감싼 맨
        // 아래 CTA 버튼 하나를 가장 가까운 공용 식별자로 찾는다 — 텍스트는
        // 상태에 따라 달라질 수 있으므로 시트 컨테이너 자체로 검증한다.
        final sheetFinder = find.byType(SingleChildScrollView).last;
        final rect = tester.getRect(sheetFinder);
        final safeBottom = size.height - inset;
        expect(
          rect.bottom,
          lessThanOrEqualTo(safeBottom + 0.5),
          reason: 'bottomInset=$inset에서 맡기기 시트 콘텐츠 하단(${rect.bottom})이 '
              '안전영역 경계($safeBottom)를 넘어 제스처 네비게이션 바 영역까지 '
              '그려졌다(SafeArea 누락 회귀)',
        );
      });
    }
  });
}
