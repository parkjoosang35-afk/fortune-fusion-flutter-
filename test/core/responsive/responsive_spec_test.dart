// test/core/responsive/responsive_spec_test.dart
//
// [Phase2 런북 STEP 4] 1d 공통 시스템 4파일 중 responsive_spec.dart의
// breakpoint 판정 로직만 순수 단위 테스트로 검증한다(화면 코드 없이).
// §3.1 표(compact/medium/expanded/large/extraLarge,
// compact/medium/expanded)의 경계값이 지시서와 정확히 일치하는지만 본다.
import 'package:flutter/widgets.dart' show Orientation, EdgeInsets, Size;
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_app/core/responsive/responsive_spec.dart';

ResponsiveSpec _spec(double w, double h, {double textScale = 1.0}) =>
    ResponsiveSpec(
      size: Size(w, h),
      viewport: Size(w, h),
      safeArea: EdgeInsets.zero,
      viewInsets: EdgeInsets.zero,
      textScale: textScale,
      orientation: Orientation.portrait,
      displayFeatures: const [],
    );

void main() {
  group('WidthClass 경계값 (§3.1)', () {
    test('599 -> compact, 600 -> medium', () {
      expect(_spec(599, 800).widthClass, WidthClass.compact);
      expect(_spec(600, 800).widthClass, WidthClass.medium);
    });
    test('839 -> medium, 840 -> expanded', () {
      expect(_spec(839, 800).widthClass, WidthClass.medium);
      expect(_spec(840, 800).widthClass, WidthClass.expanded);
    });
    test('1199 -> expanded, 1200 -> large', () {
      expect(_spec(1199, 800).widthClass, WidthClass.expanded);
      expect(_spec(1200, 800).widthClass, WidthClass.large);
    });
    test('1599 -> large, 1600 -> extraLarge', () {
      expect(_spec(1599, 800).widthClass, WidthClass.large);
      expect(_spec(1600, 800).widthClass, WidthClass.extraLarge);
    });
  });

  group('HeightClass 경계값 (§3.1)', () {
    test('479 -> compact, 480 -> medium', () {
      expect(_spec(390, 479).heightClass, HeightClass.compact);
      expect(_spec(390, 480).heightClass, HeightClass.medium);
    });
    test('899 -> medium, 900 -> expanded', () {
      expect(_spec(390, 899).heightClass, HeightClass.medium);
      expect(_spec(390, 900).heightClass, HeightClass.expanded);
    });
  });

  group('isShort / isWide', () {
    test('HeightClass.compact일 때만 isShort', () {
      expect(_spec(390, 420).isShort, isTrue); // 390x420+keyboard 케이스
      expect(_spec(390, 844).isShort, isFalse);
    });
    test('WidthClass.compact가 아니면 isWide', () {
      expect(_spec(390, 844).isWide, isFalse);
      expect(_spec(900, 1200).isWide, isTrue); // 폴드8 와이드 펼침
    });
  });

  group('gutter 토큰 (§3.2)', () {
    test('compact=20, medium=24, expanded+=32', () {
      expect(_spec(390, 844).gutter, 20);
      expect(_spec(700, 900).gutter, 24);
      expect(_spec(900, 1200).gutter, 32);
    });
  });

  test('contentMaxWidth=640, listMaxWidth=840 (§3.2)', () {
    final s = _spec(1200, 800);
    expect(s.contentMaxWidth, 640);
    expect(s.listMaxWidth, 840);
  });

  test('scrollBottomInset = ctaHeight + 24 (§3.4)', () {
    expect(_spec(390, 844).scrollBottomInset(56), 80);
  });
}
