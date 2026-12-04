// lib/core/responsive/two_pane.dart
//
// [Phase1 완결] 귀인지도-반응형-개발지시서-v1.md §4.6을 그대로 채택한다.
// 폴더블 힌지 대응: 힌지가 있으면 힌지 경계에서 정확히 분할하고(좌우 12dp
// 여백으로 힌지 위 인터랙티브 요소 배치를 피한다 — §14 "힌지 위에
// 인터랙티브 요소 배치 금지"), 힌지가 없고 폭이 breakpoint 이상이면
// 비율 분할(목록 40 : 상세 60), 그 외(좁은 화면)에는 detail 패널
// 하나만 보여주고 master→detail 전환은 화면이 자체 네비게이션(push)으로
// 처리한다 — 이 위젯 자체는 네비게이션을 하지 않는다.
//
// 이 파일 작성 시점에는 lib/features/** 화면 코드를 참조·수정하지
// 않는다(1d — "화면 적용 0").
import 'package:flutter/material.dart' show VerticalDivider;
import 'package:flutter/widgets.dart';

import 'responsive_scope.dart';

/// 마스터(목록)·상세 2분할 레이아웃. 폴더블 힌지를 인식해 힌지 경계에서
/// 정확히 나누고, 힌지가 없으면 `breakpoint` 이상일 때만 비율(40:60)로
/// 나눈다. 좁은 화면에서는 [detail]만 단일 패널로 노출한다.
class TwoPane extends StatelessWidget {
  const TwoPane({
    super.key,
    required this.master,
    required this.detail,
    this.breakpoint = 840,
  });

  final Widget master;
  final Widget detail;

  /// §3.1 WidthClass.expanded 경계값(840)과 동일한 기본값 — "폭이 충분할
  /// 때"의 단일 소스를 `responsive_spec.dart`의 판정과 맞춘다.
  final double breakpoint;

  @override
  Widget build(BuildContext context) {
    final spec = context.spec;
    final hinge = spec.verticalHinge;

    if (hinge != null) {
      // 힌지 경계에서 정확히 분할한다. 힌지 좌우 12dp씩(합 24dp)을
      // 인터랙티브 요소가 들어가지 않는 순수 여백으로 비워 둔다.
      return Row(
        children: [
          SizedBox(width: hinge - 12, child: master),
          const SizedBox(width: 24), // 힌지 회피 여백
          Expanded(child: detail),
        ],
      );
    }
    if (spec.size.width >= breakpoint) {
      return Row(
        children: [
          SizedBox(width: spec.size.width * 0.4, child: master),
          const VerticalDivider(width: 1),
          Expanded(child: detail),
        ],
      );
    }
    // 좁으면 단일 패널 + push 네비게이션(호출 측 책임).
    return detail;
  }
}
