// lib/core/responsive/responsive_scope.dart
//
// [Phase2 런북 STEP 4] 귀인지도-반응형-개발지시서-v1.md §4.2를 그대로
// 채택한다. "루트 1곳만 MediaQuery.of를 쓰고 나머지는 context.spec을
// 쓴다 — 이렇게 하면 리사이즈 시 리빌드 지점이 통제된다"는 원문의 핵심
// 설계 이유를 그대로 따른다. 이 파일 역시 화면 코드를 참조·수정하지
// 않는다(1d — "화면 적용 0").
import 'package:flutter/widgets.dart';

import 'responsive_spec.dart';

/// [ResponsiveSpec]을 서브트리에 전파하는 InheritedWidget.
class ResponsiveScope extends InheritedWidget {
  const ResponsiveScope({super.key, required this.spec, required super.child});

  final ResponsiveSpec spec;

  static ResponsiveSpec of(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<ResponsiveScope>()!.spec;

  @override
  bool updateShouldNotify(ResponsiveScope old) => old.spec != spec;
}

/// `context.spec` / `context.wc` / `context.hc`로 짧게 접근하기 위한
/// BuildContext 확장.
extension ResponsiveContext on BuildContext {
  ResponsiveSpec get spec => ResponsiveScope.of(this);
  WidthClass get wc => spec.widthClass;
  HeightClass get hc => spec.heightClass;
}

/// 앱 루트에 1회 배치한다. **여기서만** `MediaQuery.of`를 읽어
/// [ResponsiveSpec]을 계산하고, 그 아래 서브트리는 [ResponsiveScope]를
/// 통해 전파받는다.
///
/// `mq.size - mq.padding.topLeft - mq.padding.bottomRight -
/// mq.viewInsets.bottomLeft - mq.viewInsets.topRight` 계산은 §4.2 원문
/// 그대로다 — SafeArea(상단 padding.top + 하단 padding.bottom)와 키보드
/// (viewInsets.bottom)를 모두 뺀 "실제 가용 크기"를 구하는 식이며, 좌우
/// padding/viewInsets(노치가 측면에 있는 가로모드 등)까지 함께 뺀다.
class ResponsiveProvider extends StatelessWidget {
  const ResponsiveProvider({super.key, required this.builder});

  final Widget Function(BuildContext, ResponsiveSpec) builder;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context); // 루트 1곳만 허용
    // [Dart Size - Offset 연산자 주의] `Size.operator-`의 반환 타입이
    // `OffsetBase`로 선언돼 있어(sky_engine ui/geometry.dart) 그 결과를
    // 다시 `-`로 체이닝할 수 없다(`OffsetBase`에는 `-` 연산자가 없음) —
    // §4.2 원문의 `mq.size - a - b - c - d` 한 줄 체이닝은 그대로 컴파일
    // 되지 않는다. 대신 `EdgeInsets.deflateSize`로 동일한 계산(상하좌우
    // SafeArea + 키보드만큼 Size를 줄이는 것)을 한다 — padding과
    // viewInsets을 더한 뒤 한 번에 deflate하면 §4.2 원문과 수학적으로
    // 동일한 결과를 얻는다.
    final insets = mq.padding + mq.viewInsets;
    final size = insets.deflateSize(mq.size);
    final spec = ResponsiveSpec(
      size: Size(
        size.width < 0 ? 0 : size.width,
        size.height < 0 ? 0 : size.height,
      ),
      viewport: mq.size,
      safeArea: mq.padding,
      viewInsets: mq.viewInsets,
      textScale: mq.textScaler.scale(16) / 16,
      orientation: mq.orientation,
      displayFeatures: mq.displayFeatures,
    );
    return ResponsiveScope(spec: spec, child: builder(context, spec));
  }
}
