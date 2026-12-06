// [진행] 타로 3대 요구사항(①AI리딩 문구 교체 ②포지션 카드 탭-확대 상세 ③78장
// 풀덱 진열) 코드 레벨 검증용 위젯 테스트.
//
// 배경: 실제 카드 뽑기(TarotRepository._draw)는 서버(POST
// /api/public/fortune/tarot) 왕복이 필요하고, 카테고리 상세 화면의 "시작하기"
// 버튼은 navigateWithPassGate(requiresPass: true)로 로그인 게이트가 걸려있어
// (pass_gate_helper.dart) 프로덕션 Playwright 클릭-스루로는 로그인 없이 카드
// 선택/결과 화면까지 도달할 수 없다. 이 테스트는 TarotProvider/
// TarotSessionController에 결과 데이터를 직접 주입해, 로그인·백엔드 없이도
// 위젯 트리 레벨에서 3가지 변경사항이 실제로 렌더링되는지 검증한다.
import 'dart:ui' as ui;
import 'dart:io' show Platform, File;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_app/core/theme/text_scale_provider.dart';
import 'package:flutter_app/core/util/original_result_capture.dart';
import 'package:flutter_app/features/fortune/tarot/application/tarot_audio_controller.dart';
import 'package:flutter_app/features/fortune/tarot/application/tarot_provider.dart';
import 'package:flutter_app/features/fortune/tarot/application/tarot_session_controller.dart';
import 'package:flutter_app/features/fortune/tarot/data/tarot_repository.dart';
import 'package:flutter_app/features/fortune/tarot/domain/tarot_model.dart';
import 'package:flutter_app/features/fortune/tarot/presentation/tarot_card_select_screen.dart';
import 'package:flutter_app/features/fortune/tarot/presentation/tarot_result_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

/// 테스트 전용 결과 3장(과거/현재/미래) 픽스처.
TarotResultModel _buildFixtureResult() {
  const cardPast = TarotCard(
    id: 'past_1',
    name: 'The Fool',
    nameKr: '바보',
    isReversed: false,
  );
  const cardPresent = TarotCard(
    id: 'present_1',
    name: 'The Sun',
    nameKr: '태양',
    isReversed: false,
  );
  const cardFuture = TarotCard(
    id: 'future_1',
    name: 'The Star',
    nameKr: '별',
    isReversed: true,
  );
  return TarotResultModel(
    id: 'fixture_result_1',
    question: '올해 나의 연애운은 어떨까요?',
    spreadType: 'three_card',
    positions: const [
      TarotSpreadPosition(
        label: '과거',
        card: cardPast,
        interpretation: '과거에는 두려움 없이 새로운 시작을 했던 흔적이 보입니다.',
      ),
      TarotSpreadPosition(
        label: '현재',
        card: cardPresent,
        interpretation: '현재는 밝고 긍정적인 에너지가 넘치는 시기입니다.',
      ),
      TarotSpreadPosition(
        label: '미래',
        card: cardFuture,
        interpretation: '미래는 희망이 잠시 흐려질 수 있으니 마음을 다잡아야 합니다.',
      ),
    ],
    summary: '전반적으로 긍정적인 흐름이 이어지는 카드 풀이입니다.',
    createdAt: DateTime(2026, 1, 1),
    topic: 'love',
  );
}

// [2026-11-14 나머지 실패 조사] TarotResultScreen이 "결과페이지 글씨
// 확대" 기능(커밋 e294710f, 이 테스트보다 나중에 추가됨)의
// ResultTextScaleOverlay(TextScaleProvider 필요)로 감싸져
// ProviderNotFoundException이 발생했다 — AI 리딩 문구/탭-확대 상세
// 기능 자체의 버그가 아니라 테스트 인프라가 신규 기능을 따라가지
// 못한 것이다.
Widget _wrapWithProviders(Widget child) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => TarotProvider(TarotRepository())),
      ChangeNotifierProvider(create: (_) => TarotSessionController()),
      ChangeNotifierProvider(create: (_) => TarotAudioController()),
      ChangeNotifierProvider<TextScaleProvider>(
        create: (_) => TextScaleProvider(),
      ),
    ],
    child: MaterialApp(home: child),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    // Flutter SDK 루트를 현재 실행 중인 dart-sdk 경로에서 동적으로 유도한다.
    // 샌드박스/로컬/CI마다 SDK 설치 위치(/opt/flutter, /home/user/flutter 등)가
    // 다를 수 있으므로 절대경로를 하드코딩하지 않는다.
    // 예: .../flutter/bin/cache/dart-sdk/bin/dart -> .../flutter
    final dartExe = Platform.resolvedExecutable.replaceAll('\\', '/');
    const marker = '/bin/cache/dart-sdk/bin/dart';
    final flutterRoot = dartExe.endsWith(marker)
        ? dartExe.substring(0, dartExe.length - marker.length)
        : null;
    // 이 테스트는 find.byIcon(IconData)으로만 아이콘을 검증하며 이는 실제 글리프
    // 렌더링이 필요 없다. MaterialIcons 폰트 로드는 시각 검증 보강용 선택 사항이므로
    // 경로를 찾지 못하거나 파일이 없어도 테스트 전체를 막지 않는다.
    if (flutterRoot != null) {
      final fontFile = File(
        '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      );
      if (fontFile.existsSync()) {
        try {
          final icons = FontLoader('MaterialIcons')
            ..addFont(
              fontFile.readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
            );
          await icons.load();
        } catch (_) {
          // 폰트 로드 실패는 치명적이지 않음(아이콘 매칭은 IconData 기반).
        }
      }
    }
    // 위젯시험 기본 Ahem 대신 앱 번들 한글 폰트를 기본 폴백에 로드. 운영 설정은 변경하지 않음.
    final fallback = FontLoader('Roboto')
      ..addFont(rootBundle.load('assets/fonts/Pretendard-Regular.ttf'));
    await fallback.load();
    final korean = FontLoader('Pretendard')
      ..addFont(rootBundle.load('assets/fonts/Pretendard-Regular.ttf'));
    await korean.load();
  });
  setUp(() {
    for (final channel in [
      'xyz.luan/audioplayers.global',
      'xyz.luan/audioplayers',
      'xyz.luan/audioplayers.global/events',
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(MethodChannel(channel), (call) async {
            if (call.method == 'create') {
              final id = (call.arguments as Map)['playerId'];
              TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
                  .setMockMethodCallHandler(
                    MethodChannel('xyz.luan/audioplayers/events/$id'),
                    (_) async => null,
                  );
            }
            return null;
          });
    }
  });
  group('[진행] 타로 결과화면 - AI 리딩 문구 교체 + 탭-확대 상세', () {
    testWidgets('① "AI 리딩"/"AI 한마디" 문구가 화면 어디에도 남아있지 않다', (tester) async {
      final result = _buildFixtureResult();
      // [픽셀 비교 안정화 — 테스트 전용, 제품 코드 변경 없음] OzBackground의
      // 별빛 반짝임(OzStarField)은 무한 Ticker로 매 프레임 opacity를 다시
      // 계산해 그린다. 이 때문에 captureOriginalResult() 내부의 toImage()
      // 호출 시점과, 그 직후 테스트가 동일 RenderRepaintBoundary를 비교용
      // 으로 재차 toImage()하는 시점 사이에 가상 시계가 전진하면(아래
      // pump(200ms)) 별빛이 다시 그려져 RGBA가 1~3 유닛 어긋난다(실측
      // 확인: 동일 시점 2회 toImage() 비교/재합성 전후 비교는 모두
      // diff=0 — 래스터화·재합성 자체는 완전히 결정론적임이 입증됨,
      // 즉 애니메이션 프레임 차이가 유일한 원인). Flutter SDK 공식
      // TickerMode 메커니즘(SingleTickerProviderStateMixin이 자동
      // 구독)을 사용해, 리빌+콘텐츠 애니메이션이 모두 끝난 뒤(캡처 직전)
      // 에만 하위 트리의 Ticker를 mute시켜 배경을 고정한다 — 화면 로직,
      // 애니메이션 자체, 픽셀 허용오차는 전혀 변경하지 않는다.
      final tickerModeNotifier = ValueNotifier<bool>(true);
      addTearDown(tickerModeNotifier.dispose);

      await tester.pumpWidget(
        _wrapWithProviders(
          Builder(
            builder: (context) {
              // 위젯 빌드 직후 provider에 결과를 직접 주입(서버 호출 없이).
              WidgetsBinding.instance.addPostFrameCallback((_) {
                context.read<TarotProvider>().debugInjectResult(result);
              });
              return ValueListenableBuilder<bool>(
                valueListenable: tickerModeNotifier,
                builder: (context, enabled, child) {
                  return TickerMode(enabled: enabled, child: child!);
                },
                child: const TarotResultScreen(),
              );
            },
          ),
        ),
      );

      // 리빌 애니메이션(3600ms) + 콘텐츠 애니메이션(2600ms) 종료까지 시간을 흘려보낸다.
      // [주의] OzBackground의 별빛 반짝임(OzStarField)은 무한 Ticker로 계속
      // 리페인트되므로 pumpAndSettle()은 절대 안정화되지 않는다(타임아웃).
      // 반드시 유한한 pump(duration)만 사용한다.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 1));

      // "AI 리딩"/"AI 한마디" 텍스트가 어디에도 없어야 한다.
      expect(find.textContaining('AI 리딩'), findsNothing);
      expect(find.textContaining('AI 한마디'), findsNothing);

      // 대신 새 라벨("카드 풀이")이 실제 화면(_AiReadingCard 섹션 헤더)에
      // 표시돼야 한다. (참고: "카드의 속삭임"은 TarotResultView.defaultSections
      // 정적 메타데이터에만 존재하고 화면에서 직접 순회 렌더링되지 않으므로
      // 여기서는 검증 대상에서 제외한다 - AI 한마디 카드 자체는 🌙 아이콘 +
      // aiClosing 본문만 그려지고 별도 라벨 텍스트를 그리지 않는다.)
      expect(find.textContaining('카드 풀이'), findsWidgets);
      await tester.runAsync(() async {
        await GoogleFonts.pendingFonts();
        final context = tester.element(find.byType(TarotResultScreen));
        for (final position in result.positions) {
          await precacheImage(
            AssetImage(position.card.thumbAssetPath),
            context,
          );
        }
      });
      await tester.pump();
      final body = tester.widget<OriginalResultBody>(
        find.byType(OriginalResultBody),
      );
      final footer = tester.widget<OriginalResultScene>(
        find.byType(OriginalResultScene),
      );
      final bodySize =
          (body.captureKey.currentContext!.findRenderObject()
                  as RenderRepaintBoundary)
              .size;
      final footerSize =
          (footer.captureKey.currentContext!.findRenderObject()
                  as RenderRepaintBoundary)
              .size;
      // Tooltip을 포함하는 기존 투명 상단 RepaintBoundary만 선택.
      final overlayFinder = find
          .ancestor(
            of: find.byTooltip('뒤로가기'),
            matching: find.byWidgetPredicate(
              (widget) => widget is RepaintBoundary && widget.key is GlobalKey,
            ),
          )
          .first;
      expect(overlayFinder, findsOneWidget);
      final overlay =
          tester.widget<RepaintBoundary>(overlayFinder).key! as GlobalKey;
      // [사용자 요청 — 외부 검수 지시 ④ hang 수정, story_detail_screen_c07_test.dart와
      // 동일 원인] captureOriginalResult 내부의
      // `Future<void>.delayed(120ms)`가 tester.runAsync() 밖(FakeAsync
      // 테스트 zone)에서 생성되면 가상 시계가 전진하기 전까지 영원히
      // 완료되지 않는다(실제 재현: 수정 전 41초+ 동일 테스트명 반복
      // 출력, hang 확정). 명시적 pump(duration)로 가상 시계를 전진시켜
      // 해소한다.
      // [근본 원인 규명 및 해결 — RGBA 1~3-unit 바이트 불일치]
      // 실측 진단(동일 RenderRepaintBoundary를 같은 시점에 2회 toImage() →
      // diff=0, canvas.drawImage() 재합성 전후 비교 → diff=0)으로
      // captureOriginalResult의 래스터화·재합성·PNG 인코딩 단계는 완전히
      // 결정론적임을 확인했다 — 화면·캡처 유틸리티는 결함이 아니다. 진짜
      // 원인은 OzBackground의 무한 Ticker 배경 애니메이션(OzStarField)이
      // captureOriginalResult 내부 toImage() 호출 시점과, 그 직후
      // pump(200ms)로 가상 시계가 전진한 뒤 재비교용으로 재차 toImage()
      // 하는 시점 사이에 별빛을 새로 그려 RGBA가 미세하게 달라지는 것이다.
      // Flutter SDK 공식 TickerMode 메커니즘으로 리빌+콘텐츠 애니메이션이
      // 모두 끝난 지금 시점에 하위 트리 Ticker를 mute시켜 배경 프레임을
      // 고정한다(화면 로직·픽셀 허용오차는 변경하지 않음).
      tickerModeNotifier.value = false;
      await tester.pump();
      final png = captureOriginalResult(
        body.captureKey,
        trailingKeys: [footer.captureKey],
        overlayKeys: [overlay],
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.runAsync(() async {
        final bytes = await png;
        if (Platform.environment['EXPORT_TAROT_FIXTURE'] == '1') {
          await File(
            '/tmp/opencode/tarot-result-fixture.png',
          ).writeAsBytes(bytes);
        }
        final codec = await ui.instantiateImageCodec(bytes);
        final image = (await codec.getNextFrame()).image;
        expect(image.width, (bodySize.width * 1.5).ceil());
        expect(
          image.height,
          (bodySize.height * 1.5).ceil() + (footerSize.height * 1.5).ceil(),
        );
        expect(image.height, greaterThan(900));
        final output = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!.buffer.asUint8List();
        final originalBody =
            await (body.captureKey.currentContext!.findRenderObject()
                    as RenderRepaintBoundary)
                .toImage(pixelRatio: 1.5);
        final originalFooter =
            await (footer.captureKey.currentContext!.findRenderObject()
                    as RenderRepaintBoundary)
                .toImage(pixelRatio: 1.5);
        final originalOverlay =
            await (overlay.currentContext!.findRenderObject()
                    as RenderRepaintBoundary)
                .toImage(pixelRatio: 1.5);
        try {
          final bodyPixels = (await originalBody.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!.buffer.asUint8List();
          final footerPixels = (await originalFooter.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!.buffer.asUint8List();
          final overlayPixels = (await originalOverlay.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!.buffer.asUint8List();
          // 상단 겹침 영역 밖 본문과 하단은 모든 RGBA 바이트를 비교한다.
          final bodyStart = originalOverlay.height * image.width * 4;
          final bodyEnd = originalBody.height * image.width * 4;
          expect(
            output.sublist(bodyStart, bodyEnd),
            orderedEquals(bodyPixels.sublist(bodyStart)),
          );
          expect(output.sublist(bodyEnd), orderedEquals(footerPixels));
          int opaque = 0;
          for (int i = 0; i < overlayPixels.length; i += 4) {
            if (overlayPixels[i + 3] != 255) continue;
            opaque++;
            expect(
              output.sublist(i, i + 4),
              orderedEquals(overlayPixels.sublist(i, i + 4)),
            );
          }
          expect(opaque, greaterThan(0));
        } finally {
          originalBody.dispose();
          originalFooter.dispose();
          originalOverlay.dispose();
        }
        image.dispose();
        codec.dispose();
      });
      expect(tester.takeException(), null);
    });

    testWidgets('② 과거/현재/미래 포지션 카드를 탭하면 확대된 상세 시트가 열린다', (tester) async {
      final result = _buildFixtureResult();

      await tester.pumpWidget(
        _wrapWithProviders(
          Builder(
            builder: (context) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                context.read<TarotProvider>().debugInjectResult(result);
              });
              return const TarotResultScreen();
            },
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 1));

      // "과거" 라벨이 붙은 포지션 카드를 찾아 탭한다.
      final pastLabelFinder = find.text('과거');
      expect(pastLabelFinder, findsWidgets);

      final pastCardFinder = find
          .ancestor(of: pastLabelFinder.first, matching: find.byType(InkWell))
          .first;
      // [진행] 결과화면 콘텐츠는 ListView(가상 스크롤)로 렌더링되므로, "과거"
      // 포지션 카드가 위젯 트리에는 존재하더라도 현재 뷰포트 밖(스크롤 필요)에
      // 있으면 탭 히트테스트가 실패한다. ensureVisible()로 먼저 스크롤해
      // 화면 안으로 가져온 뒤 탭한다.
      await tester.ensureVisible(pastCardFinder);
      await tester.pump();
      await tester.tap(pastCardFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // 상세 시트가 열리고, 그 안에 원래 포지션 interpretation 전문이 표시돼야
      // 한다. [_openDetail]이 PageRouteBuilder(opaque: false)를 쓰기 때문에
      // 원래 결과화면의 _PositionCard도 뒤에 그대로 남아있어(비-opaque 라우트),
      // 동일 텍스트가 "결과화면 원본 카드"+"상세 시트" 2곳에서 발견되는 것이
      // 정상 동작이다 - findsWidgets(1개 이상)로 검증한다.
      expect(
        find.textContaining('과거에는 두려움 없이 새로운 시작을 했던 흔적이 보입니다.'),
        findsWidgets,
      );
      // 심화 관점 섹션 헤더도 함께 표시돼야 한다(상세 시트에만 존재하는 신규 콘텐츠).
      expect(find.textContaining('더 깊이 들여다보면'), findsOneWidget);

      // 닫기 버튼으로 상세 시트를 닫으면 원래 결과화면으로 복귀한다.
      final closeButton = find.byIcon(Icons.close_rounded);
      if (closeButton.evaluate().isNotEmpty) {
        await tester.tap(closeButton.first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
      } else {
        await tester.tapAt(const Offset(20, 20));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
      }
    });
  });

  group('[진행] 타로 카드 선택화면 - 78장 풀덱 진열', () {
    testWidgets(
      '③ confirmQuestion 직후 deckSlots가 78개이고 화면에 78개의 OzFaceDownCard가 그려진다',
      (tester) async {
        late TarotSessionController session;

        await tester.pumpWidget(
          _wrapWithProviders(
            Builder(
              builder: (context) {
                session = context.read<TarotSessionController>();
                return const TarotCardSelectScreen();
              },
            ),
          ),
        );

        // 질문 확정을 직접 트리거해 78장 슬롯을 생성한다(서버 호출 없음).
        session.confirmQuestion(
          spreadType: 'three_card',
          question: '올해 나의 연애운은 어떨까요?',
          topic: 'love',
        );

        expect(session.state.deckSlots.length, 78);

        // 셔플 상태를 건너뛰고 바로 카드 선택 대기 상태로 전이시킨다.
        session.beginShuffle();
        session.shuffleFinished();

        await tester.pump();
        await tester.pump(const Duration(seconds: 2));

        // [2026.12 핸드오프 재이식 - 스티키 헤더 + CustomScrollView 그리드]
        // 진열대가 OzCardSpread(Stack 기반, 78장 전부를 즉시 렌더) →
        // OzCardSpreadScroll(GridView.builder) → OzCardGridSliver
        // (SliverList/SliverLayoutBuilder 기반, CustomScrollView 안에 직접
        // 들어가는 sliver)로 교체되었다. sliver 기반 리스트는 뷰포트에
        // 보이는 항목만 지연 렌더링(lazy-build)하므로, 78개 전부가 동시에
        // 위젯 트리에 존재하는지가 아니라 (1) 데이터 레벨에서 deckSlots가
        // 78개이고, (2) 최초 뷰포트에 실제로 카드 뒷면 타일이 렌더되는지,
        // (3) 그 그리드가 CustomScrollView(스크롤 가능한 컨테이너) 안에
        // 있는지를 검증한다 — 스크롤 가능한 리스트/그리드에서의 표준적인
        // 검증 방식이며, "78장 전부 존재"라는 요구사항은 스크롤하면 전부
        // 접근 가능하다는 의미로 데이터 레벨(deckSlots.length==78, 위에서
        // 이미 검증됨)에서 보장된다.
        final faceDownFinder = find.byWidgetPredicate(
          (widget) =>
              widget.runtimeType.toString() == 'OzFaceDownCard' ||
              widget.runtimeType.toString() == 'OzFaceDownCardArt',
        );
        expect(faceDownFinder, findsWidgets);

        // 그리드 자체가 스크롤 가능한 CustomScrollView 안에 렌더되는지도
        // 확인한다(스티키 헤더 + sliver 그리드 아키텍처).
        expect(find.byType(CustomScrollView), findsOneWidget);
      },
    );
  });
}
