// lib/core/responsive/content_column.dart
//
// [Phase2 런북 STEP 4] 귀인지도-반응형-개발지시서-v1.md §4.3을 그대로
// 채택한다. §3.2 "다열 금지 규칙"(긴 글은 Expanded에서도 절대 다열
// 금지)을 지키기 위한 최대 폭 + 중앙 정렬 + gutter 래퍼. 화면 코드를
// 참조·수정하지 않는다(1d — "화면 적용 0").
import 'package:flutter/widgets.dart';

import 'responsive_scope.dart';

/// 콘텐츠를 [maxWidth](기본값은 `context.spec.contentMaxWidth` = 640dp)로
/// 제한하고 가운데 정렬한 뒤, 좌우에 `context.spec.gutter`만큼 여백을 둔다.
class ContentColumn extends StatelessWidget {
  const ContentColumn({
    super.key,
    required this.child,
    this.maxWidth,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final double? maxWidth;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final spec = context.spec;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: spec.gutter).add(padding),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: maxWidth ?? spec.contentMaxWidth,
          ),
          child: child,
        ),
      ),
    );
  }
}
