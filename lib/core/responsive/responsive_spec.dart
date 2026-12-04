// lib/core/responsive/responsive_spec.dart
//
// [Phase2 런북 STEP 4] 귀인지도-반응형-개발지시서-v1.md §4.1을 그대로
// 채택한다. 이 파일이 breakpoint·토큰·판정 로직의 유일한 상수 정의처다
// (§3 "표준 수치, 이후 변경 금지" 비협상 원칙). 이 파일 작성 시점에는
// lib/features/** 화면 코드를 일절 참조·수정하지 않는다(Phase1 §B-1과
// 동일한 1d 원칙 — "화면 적용 0").
import 'dart:ui' show DisplayFeature, DisplayFeatureType;
import 'package:flutter/widgets.dart';

/// §3.1 Material 3 Window Size Class — 너비.
enum WidthClass { compact, medium, expanded, large, extraLarge }

/// §3.1 Material 3 Window Size Class — 높이.
///
/// "너비만으로 판단하지 않는다. HeightClass == compact이면 너비와 무관하게
/// 스크롤 우선 모드로 진입한다." — 폴드 펼침(4:3)·가로모드·분할화면·
/// 키보드로 줄어든 세로를 한 번에 잡는 핵심 규칙(§3.1 원문).
enum HeightClass { compact, medium, expanded }

/// 한 시점의 반응형 판정에 필요한 모든 입력값과, 그로부터 파생되는
/// 판정 결과(WidthClass/HeightClass/gutter 등)를 묶은 불변 값 객체.
///
/// [size]는 **가용 크기**(SafeArea·viewInsets를 제외한 실제 콘텐츠 영역)이고
/// [viewport]는 원본 화면 전체 크기다 — 이 둘을 구분하는 것이 §3.1의
/// "가용 크기(SafeArea·시스템 UI 제외) 기준으로 판정한다"는 원칙의 핵심이다.
@immutable
class ResponsiveSpec {
  const ResponsiveSpec({
    required this.size,
    required this.viewport,
    required this.safeArea,
    required this.viewInsets,
    required this.textScale,
    required this.orientation,
    required this.displayFeatures,
  });

  final Size size;
  final Size viewport;
  final EdgeInsets safeArea;
  final EdgeInsets viewInsets;
  final double textScale;
  final Orientation orientation;
  final List<DisplayFeature> displayFeatures;

  /// §3.1 compact/medium 경계값(600). `ResponsiveScope`가 아직 앱 루트에
  /// 연결되지 않아(STEP4 "화면 적용 0" 범위 — `context.spec`을 쓰려면
  /// `ResponsiveScope.of()`의 `dependOnInheritedWidgetOfExactType<
  /// ResponsiveScope>()!`가 non-null을 보장해야 하는데 지금은 조상이
  /// 없어 즉시 크래시한다) `ResponsiveSpec` 인스턴스 없이도 breakpoint
  /// "값"만 단일 소스로 참조하고 싶은 화면 로컬 코드를 위해 정적
  /// 상수로 노출한다. `ResponsiveScope`가 루트에 연결되면 이 상수
  /// 대신 `context.spec.widthClass`로 전환할 것.
  static const double compactMaxWidth = 600;

  /// §3.1 표 그대로: 0–599 compact / 600–839 medium / 840–1199 expanded /
  /// 1200–1599 large / 1600+ extraLarge.
  WidthClass get widthClass => switch (size.width) {
    < compactMaxWidth => WidthClass.compact,
    < 840 => WidthClass.medium,
    < 1200 => WidthClass.expanded,
    < 1600 => WidthClass.large,
    _ => WidthClass.extraLarge,
  };

  /// §3.1 표 그대로: <480 compact / 480–899 medium / 900+ expanded.
  HeightClass get heightClass => switch (size.height) {
    < 480 => HeightClass.compact,
    < 900 => HeightClass.medium,
    _ => HeightClass.expanded,
  };

  /// 키보드·힌지로 세로가 짧아진 상태 = 무조건 스크롤 우선(§3.1).
  ///
  /// [Phase1-지시서 §C-4 보정사항] `heightClass == HeightClass.compact`
  /// 판정만으로는 "세로가 짧아짐"을 다 잡지 못한다 — 가용 높이([size])는
  /// 이미 [ResponsiveProvider]에서 `viewInsets.bottom`(키보드)만큼 deflate된
  /// 값이라 키보드가 올라오면 보통 `heightClass`가 compact로 자연히
  /// 떨어지지만, 태블릿/폴드처럼 원래 세로가 넉넉해 키보드가 떠도 여전히
  /// medium 이상으로 남는 기기가 있다. 그런 경우에도 "키보드가 떠 있다"는
  /// 사실 자체로 스크롤 우선 모드에 들어가야 하므로 `viewInsets.bottom > 0`을
  /// OR 조건으로 명시적으로 추가한다.
  bool get isShort =>
      heightClass == HeightClass.compact || viewInsets.bottom > 0;

  /// compact가 아니면(= medium 이상) "넓다"로 취급.
  bool get isWide => widthClass != WidthClass.compact;

  /// §3.2 좌우 여백(gutter) 토큰: compact 20 / medium 24 / expanded+ 32.
  double get gutter => switch (widthClass) {
    WidthClass.compact => 20,
    WidthClass.medium => 24,
    _ => 32,
  };

  /// §3.2 "긴 글(사주 해석, 운세 본문)은 Expanded에서도 절대 다열 금지" —
  /// 본문 콘텐츠의 최대 폭 상한. 목록형 화면은 [listMaxWidth]를 쓴다.
  double get contentMaxWidth => 640;

  /// §3.2 목록형(카드 목록, 타로 덱, 인연 목록) 최대 폭 상한.
  double get listMaxWidth => 840;

  /// 세로 힌지(폴드 펼침) 위치. 힌지가 화면 세로 길이의 80% 이상을
  /// 차지하고 좌우 끝이 아닐 때만 "세로 힌지"로 판정한다. 없으면 null.
  double? get verticalHinge {
    for (final f in displayFeatures) {
      if (f.bounds.left > 0 &&
          f.bounds.left < size.width &&
          f.bounds.height >= size.height * 0.8) {
        return f.bounds.center.dx;
      }
    }
    return null;
  }

  /// fold/hinge 타입의 displayFeature가 하나라도 있으면 폴더블로 판정.
  bool get isFolded => displayFeatures.any(
    (f) =>
        f.type == DisplayFeatureType.fold || f.type == DisplayFeatureType.hinge,
  );

  /// §3.4 "하단 고정 CTA ... 스크롤 하단 패딩 = CTA 높이 + 24dp" —
  /// 하단 고정 CTA가 있을 때 스크롤 콘텐츠 쪽에 확보해야 할 여유 높이.
  double scrollBottomInset(double ctaHeight) => ctaHeight + 24;
}
