// lib/core/responsive/adaptive_page.dart
//
// [Phase2 런북 STEP 4] 귀인지도-반응형-개발지시서-v1.md §4.4를 그대로
// 채택한다. "화면 하나를 만들 때 항상 이걸 감싼다"는 원문의 설계
// 의도대로, `spec.isShort`(HeightClass.compact — 키보드/힌지로 세로가
// 짧아진 상태) 또는 `spec.textScale > 1.0`(글자 확대)일 때 자동으로
// SingleChildScrollView로 전환한다. "textScale > 1.0이면 자동 스크롤.
// 글자가 커졌을 때 안 잘리게 하는 가장 값싼 보험이다"(§4.4 원문).
//
// 이 파일 작성 시점에는 lib/features/** 화면 코드를 참조·수정하지
// 않는다(1d — "화면 적용 0", Phase2 런북 §3 "lib/features diff 0줄 유지"
// 요구사항과 동일한 원칙). STEP 6에서 guinji_map_result_screen +
// 파일럿 2화면에 실제로 적용할 때만 lib/features diff가 발생한다.
import 'package:flutter/material.dart';

import 'content_column.dart';
import 'responsive_scope.dart';

/// 화면 바디를 감싸는 공통 레이아웃. `appBar`/`bottomCta`가 있으면
/// Scaffold 위젯 자체를 새로 만들지 않고 이미 화면이 들고 있는
/// Scaffold 안에서 `body`로만 쓸 수도 있도록, 이 위젯 자체는 Scaffold를
/// 반환한다(§4.4 원문 그대로) — 화면이 이미 자체 Scaffold를 갖고 있다면
/// `AdaptivePage`는 `body`에 들어가는 내용물만 감싸는 용도로, 그 Scaffold
/// 대신 이 위젯으로 교체해 쓴다.
class AdaptivePage extends StatelessWidget {
  const AdaptivePage({
    super.key,
    required this.child,
    this.appBar,
    this.bottomCta,
    this.alwaysScroll = false,
    this.maxWidth,
  });

  final Widget child;
  final PreferredSizeWidget? appBar;
  final Widget? bottomCta;

  /// true면 spec 판정과 무관하게 항상 스크롤 가능하게 만든다.
  final bool alwaysScroll;
  final double? maxWidth;

  @override
  Widget build(BuildContext context) {
    final spec = context.spec;
    // §4.4 규칙: 세로가 짧거나(isShort) 글자가 확대됐으면(textScale>1.0)
    // 무조건 스크롤 우선으로 전환한다.
    final needsScroll = alwaysScroll || spec.isShort || spec.textScale > 1.0;

    Widget body = needsScroll
        ? SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.only(bottom: bottomCta == null ? 0 : 88 + 24),
            child: child,
          )
        : child;

    body = ContentColumn(maxWidth: maxWidth, child: body);

    // [Dart 필드 타입 승격 한계] `bottomCta`는 인스턴스 필드(final)라서
    // `bottomCta == null` 분기 안에서도 컴파일러가 `Widget?`→`Widget`으로
    // 자동 승격해주지 않는다 — 지역 변수로 한 번 받아서 널 체크해야
    // SafeArea(child:)에 비-nullable로 전달할 수 있다.
    final cta = bottomCta;
    return Scaffold(
      appBar: appBar,
      body: SafeArea(child: body),
      bottomNavigationBar: cta == null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: cta,
            ),
    );
  }
}
