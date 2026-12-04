// [버그수정 재작업 — wish_light_screen 100px overflow] ph3(암전+문구+CTA)
// 영역의 `Stack(fit:StackFit.expand)` 안 `Column(mainAxisSize:max,
// mainAxisAlignment:end)`가 부모 높이를 무조건 다 쓰려 하는데 스크롤이
// 없어 초과분이 갈 곳이 없던 구조를, decor_screen 2차 재작업(커밋
// 06f9a841)과 같은 패턴 — "CTA는 non-flex 형제, 나머지는 딱 하나의
// Expanded(+SingleChildScrollView)" — 으로 고쳤다.
//
// `phase2_step5_baseline_result.md` §9-4(남은 과제)에서 이어지는 단일
// 커밋 작업이다. 이 테스트는 3항목(overflow px / 마지막 콘텐츠 도달 /
// CTA 탭 반응)을 390×420(viewInsets=0, kb조건과 분리) × 배율 1.0/2.0에서
// 검증한다. kb조건(viewInsets.bottom:300) 자체는
// `test/responsive/_diag_step2_overflow_test.dart`에서 별도로 다룬다
// (이 파일은 그 조건과 섞지 않는다).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_app/features/wishroom/core/theme/wr_theme.dart';
import 'package:flutter_app/features/wishroom/data/wr_catalog.dart';
import 'package:flutter_app/features/wishroom/features/compose/wish_light_screen.dart';

// [대표님 지적 — decor와 같은 기준] overflow=0은 "레이아웃이 안 터진다"일 뿐
// "글자가 다 보인다"가 아니다. 이 CTA는 `Container(height: WrSize.btnH)`
// 안에 텍스트가 들어있어 배율이 커지면 RenderFlex overflow 예외 없이
// "조용히" 잘릴 수 있다. decor_cta_label_textscale_test.dart와 동일하게
// TextPainter로 내재적(제약 없는) 높이를 계산해 박스 높이(WrSize.btnH=54)
// 와 비교한다.
const String _kCtaLabel = '🙏 첫 기도 올리러 가기';
const TextStyle _kCtaTextStyle = TextStyle(
  fontWeight: FontWeight.w700,
  color: Color(0xFF4A2A10),
);

Future<void> _pumpToPh3(
  WidgetTester tester, {
  required Size size,
  required double textScale,
  required VoidCallback onGo,
}) async {
  tester.view.physicalSize = size * 3.0;
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);

  await tester.runAsync(() async {
    await WrCatalog.load();
  });

  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: size,
        // [조건 분리 — 대표님 지시] kb조건(viewInsets.bottom:300)과 섞지
        // 않는다. 이 테스트는 viewInsets=0만 다룬다.
        viewInsets: EdgeInsets.zero,
        textScaler: TextScaler.linear(textScale),
      ),
      child: MaterialApp(
        home: WishLightScreen(
          text: '건강하고 행복하게 오래오래 살고 싶어요',
          wishColor: 'red',
          onGo: onGo,
        ),
      ),
    ),
  );
  await tester.pump();
  // ph0→ph1→ph2→ph3(1.3s/1.9s/3.3s) 전환을 전부 지나 ph3 안정 상태로.
  await tester.pump(const Duration(milliseconds: 3500));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final scale in [1.0, 2.0]) {
    group('wish_light_screen @390x420 scale=$scale (viewInsets=0)', () {
      testWidgets('1) overflow px = 0', (tester) async {
        final errors = <FlutterErrorDetails>[];
        final original = FlutterError.onError;
        FlutterError.onError = errors.add;

        await _pumpToPh3(
          tester,
          size: const Size(390, 420),
          textScale: scale,
          onGo: () {},
        );

        FlutterError.onError = original;

        // ignore: avoid_print
        print('[scale=$scale] overflow errors: ${errors.length}');
        for (final e in errors) {
          // ignore: avoid_print
          print('  -> ${e.exceptionAsString().split('\n').first}');
        }
        expect(
          errors,
          isEmpty,
          reason: 'ph3 Column이 RenderFlex overflow를 던지면 안 됨',
        );

        // [테스트 위생] WrBurst/WrPetalRain 내부 FX 타이머 정리.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      });

      testWidgets('2) 마지막 콘텐츠(CTA 버튼)까지 도달 가능', (tester) async {
        await _pumpToPh3(
          tester,
          size: const Size(390, 420),
          textScale: scale,
          onGo: () {},
        );

        // CTA 라벨이 화면 안(0 <= top, bottom <= 420)에 실제로 존재해야
        // "마지막 콘텐츠까지 도달 가능"하다고 본다 — 스크롤 영역이 있어도
        // CTA는 그 밖에 고정이므로 항상 보여야 한다.
        final ctaFinder = find.text(_kCtaLabel);
        expect(ctaFinder, findsOneWidget, reason: 'CTA 라벨이 존재하지 않음');
        final ctaRect = tester.getRect(ctaFinder);
        expect(
          ctaRect.bottom <= 420.0,
          isTrue,
          reason: 'CTA(bottom=${ctaRect.bottom})가 화면(420) 밖으로 밀려남',
        );
        expect(
          ctaRect.top >= 0.0,
          isTrue,
          reason: 'CTA(top=${ctaRect.top})가 화면 위로 밀려남',
        );

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      });

      testWidgets('3) CTA 탭 반응 — onGo 콜백이 정확히 1회 호출됨', (tester) async {
        var tapped = 0;
        await _pumpToPh3(
          tester,
          size: const Size(390, 420),
          textScale: scale,
          onGo: () => tapped++,
        );

        final ctaFinder = find.text(_kCtaLabel);
        expect(ctaFinder, findsOneWidget);
        await tester.tap(ctaFinder, warnIfMissed: false);
        await tester.pump();

        expect(tapped, 1, reason: 'CTA 탭 시 onGo가 정확히 1회 호출돼야 함(응답성 확인)');
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      });

      testWidgets('4) CTA 라벨 잘림 검사 — intrinsicH <= WrSize.btnH', (
        tester,
      ) async {
        await _pumpToPh3(
          tester,
          size: const Size(390, 420),
          textScale: scale,
          onGo: () {},
        );

        final ctaFinder = find.text(_kCtaLabel);
        expect(ctaFinder, findsOneWidget, reason: 'CTA 라벨 위젯 자체가 없음');

        final painter = TextPainter(
          text: TextSpan(
            text: _kCtaLabel,
            style: _kCtaTextStyle.copyWith(
              fontSize: WrSize.btnFont,
              fontFamily: Theme.of(
                tester.element(ctaFinder),
              ).textTheme.bodyMedium?.fontFamily,
            ),
          ),
          textDirection: TextDirection.ltr,
          textScaler: TextScaler.linear(scale),
        )..layout();
        final intrinsicH = painter.height;

        // ignore: avoid_print
        print('[scale=$scale] CTA intrinsicH=$intrinsicH boxH=${WrSize.btnH}');

        expect(
          intrinsicH,
          lessThanOrEqualTo(WrSize.btnH),
          reason:
              'CTA 라벨의 내재적 높이($intrinsicH)가 고정 박스 높이'
              '(${WrSize.btnH})를 넘으면 overflow 예외 없이 "조용히"'
              ' 잘린다 — scale=$scale에서 Container 고정 높이를 재검토할 시점.',
        );

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      });
    });
  }
}
