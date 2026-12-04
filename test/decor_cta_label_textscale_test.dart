// [대표님 지적 — "overflow 0은 글자가 다 보인다는 증거가 아니다"] decor_screen
// 2차 재작업(커밋 06f9a841)에서 RenderFlex overflow가 0건임을 확인했지만,
// CTA 버튼은 `SizedBox(height: 50)` 안에 텍스트가 들어있어 배율이 커지면
// `RenderFlex overflow` 예외 없이 "조용히 잘릴" 수 있다(RenderParagraph는
// 자기 박스 안에서 clip되고 예외를 던지지 않는다).
//
// 이 테스트는 "레이아웃이 안 터진다"가 아니라 "CTA 라벨이 실제로 다
// 보인다"를 직접 검증한다. `tester.getSize()`는 부모 제약으로 clamp된
// 값일 수 있어, `TextPainter`로 텍스트의 **내재적**(제약 없는) 높이를
// 직접 계산해 박스 높이(50)와 비교한다 — 내재적 높이가 더 크면 그 차이가
// 곧 "조용히 잘린 픽셀 수"다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:flutter_app/features/wishroom/application/wishroom_provider.dart';
import 'package:flutter_app/features/wishroom/data/models.dart';
import 'package:flutter_app/features/wishroom/data/wr_api.dart';
import 'package:flutter_app/features/wishroom/data/wr_catalog.dart';
import 'package:flutter_app/features/wishroom/features/decor/decor_screen.dart';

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
  'id': 'wr_1',
  'ownerId': 'u',
  'text': '건강하고 행복하게 오래오래오래 살고 싶어요',
  'char': 'F00',
  'theme': 'free',
  'outfitNow': 'free',
  'devotionCount': 3,
  'supportCount': 1,
  'pouchReceived': 10,
  'level': 2,
  'points': 40.0,
  'levelName': '피어나는 소망입니다만',
  'curLevelPts': 0,
  'nextLevelPts': 100,
  'brightness': 1.0,
  'isMine': true,
  'decayBadge': false,
  'absentDays': 0,
  'devotionsToday': 2,
  'devotionsRemaining': 8,
  'dailyLimit': 10,
  'cooldownSec': 30,
  'daysLit': 5,
};

Me _buildMe() => Me.fromJson({
  'id': 'u',
  'nick': '검증',
  'repChar': 'F00',
  'pouch': 1000,
  'ownedChars': ['F00', 'M00'],
});

WishRoomProvider _buildProvider() => WishRoomProvider(_FakeWrRepository())
  ..room = WishRoom.fromJson(_roomJson())
  ..me = _buildMe()
  ..catalogLoaded = true
  ..characters = WrCatalog.I.characters
  ..items = WrCatalog.I.items;

// CTA 버튼의 고정 높이. decor_screen.dart `_decorCta()`의
// `SizedBox(height: 50)`과 반드시 동일하게 유지한다.
const double _kCtaBoxHeight = 50.0;
const String _kCtaLabel = '적용하고 소원방 보기';
const TextStyle _kCtaTextStyle = TextStyle(
  color: Colors.white,
  fontWeight: FontWeight.w700,
  fontSize: 15,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final scale in [1.0, 1.3, 1.5, 2.0, 2.5]) {
    testWidgets('decor CTA 라벨 잘림 검사 @390x844 scale=$scale', (tester) async {
      final size = const Size(390, 844);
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
            textScaler: TextScaler.linear(scale),
          ),
          child: ChangeNotifierProvider<WishRoomProvider>.value(
            value: _buildProvider(),
            child: const MaterialApp(home: DecorScreen()),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final textFinder = find.text(_kCtaLabel);
      expect(textFinder, findsOneWidget, reason: 'CTA 라벨 위젯 자체가 없음');

      // 렌더된(=부모 제약으로 clamp됐을 수 있는) 높이.
      final renderedH = tester.getSize(textFinder).height;

      // 제약 없는 "내재적" 높이 — TextPainter로 직접 계산.
      final painter = TextPainter(
        text: TextSpan(
          text: _kCtaLabel,
          style: _kCtaTextStyle.copyWith(
            fontFamily: Theme.of(
              tester.element(textFinder),
            ).textTheme.bodyMedium?.fontFamily,
          ),
        ),
        textDirection: TextDirection.ltr,
        textScaler: TextScaler.linear(scale),
      )..layout();
      final intrinsicH = painter.height;

      // ignore: avoid_print
      print(
        '[scale=$scale] intrinsicH=$intrinsicH renderedH=$renderedH '
        'boxH=$_kCtaBoxHeight',
      );

      expect(
        intrinsicH,
        lessThanOrEqualTo(_kCtaBoxHeight),
        reason:
            'CTA 라벨의 내재적 높이($intrinsicH)가 고정 박스 높이'
            '($_kCtaBoxHeight)를 넘으면 overflow 예외 없이 "조용히"'
            ' 잘린다 — scale=$scale에서 SizedBox 고정 높이를 minHeight로'
            ' 바꿀 시점.',
      );
    });
  }
}
