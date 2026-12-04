// lib/core/responsive/fixed_aspect_canvas.dart
//
// [Phase1 완결] 귀인지도-반응형-개발지시서-v1.md §5.2를 그대로 채택한다.
// WrCanvasScaler의 "A분류(유지)" 대상 — 인트로 시네마틱, 부적/전자부적
// 연출, 스플래시처럼 고정 비율이 디자인 본질인 화면 전용 대체 구현이다.
//
// ⚠️ A분류 전용(§5.2 경고 원문): 여기에 텍스트 입력·스크롤 목록·버튼을
// 넣지 않는다. 터치 좌표와 스케일이 어긋나는 사고의 근원이다. A분류에서도
// 인터랙티브 요소가 필요하면 캔버스 밖 Stack으로 꺼낸다.
//
// 이 파일 작성 시점에는 lib/features/** 화면 코드를 참조·수정하지 않는다
// (Phase1 §C-4 "1d" 원칙 — 공통 시스템은 화면 적용 0으로 유지).
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 390×844 같은 디자인 캔버스를 "자르지 않고" 맞춘다.
/// - fit: contain -> 여백 발생(잘림 없음). [background]가 여백을 채운다.
/// - 세로가 너무 짧으면 스크롤 폴백(clip 금지, §5.2 "scrollFallback" 원칙).
class FixedAspectCanvas extends StatelessWidget {
  const FixedAspectCanvas({
    super.key,
    required this.designSize,
    required this.child,
    this.background = const Color(0xFF0B1020),
    this.minScale = 0.62,
    this.scrollFallback = true,
  });

  final Size designSize;
  final Widget child;
  final Color background;
  final double minScale;

  /// A분류에서도 세로가 극단적으로 짧으면 스크롤이 답이다(clip 금지
  /// 원칙, Phase1-지시서 §C-4 추가 지시). 기본값 true 유지.
  final bool scrollFallback;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final fit = math.min(
          c.maxWidth / designSize.width,
          c.maxHeight / designSize.height,
        );
        final scale = fit.clamp(minScale, 1.35);

        final canvas = SizedBox(
          width: designSize.width,
          height: designSize.height,
          child: child,
        );

        final scaledCanvas = Center(
          child: Transform.scale(
            scale: scale,
            // Transform은 레이아웃 박스를 바꾸지 않으므로 부모 크기를
            // 디자인 크기 * scale 로 직접 확보해 둔다.
            child: SizedBox(
              width: designSize.width * scale,
              height: designSize.height * scale,
              child: FittedBox(fit: BoxFit.fill, child: canvas),
            ),
          ),
        );

        if (!scrollFallback) {
          return ColoredBox(color: background, child: scaledCanvas);
        }

        // 스케일을 적용해도 디자인 영역 전체가 보이도록 스크롤 허용.
        // fit < 1(화면이 디자인보다 작음)일 때만 스크롤이 의미 있다 —
        // fit >= 1이면 이미 전체가 다 보이므로 스크롤을 잠근다(원문
        // NeverScrollableScrollPhysics 분기 그대로).
        return ColoredBox(
          color: background,
          child: SingleChildScrollView(
            physics: fit < 1
                ? const ClampingScrollPhysics()
                : const NeverScrollableScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: c.maxHeight,
                minWidth: c.maxWidth,
              ),
              child: scaledCanvas,
            ),
          ),
        );
      },
    );
  }
}
