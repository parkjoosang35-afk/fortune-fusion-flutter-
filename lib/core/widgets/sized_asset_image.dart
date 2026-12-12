import 'package:flutter/material.dart';

/// [이미지 순차 로딩("팝업") 버그 공용 수정]
///
/// 문제: 앱 전역에서 로컬 asset 이미지(특히 타로 카드/귀인지도/신당부적
/// 등 큰 원본 해상도의 WebP/JPG)를 `Image.asset(path, fit: BoxFit.cover)`
/// 형태로만 쓰고 있었다. `cacheWidth`/`cacheHeight`를 지정하지 않으면
/// Flutter 이미지 디코더가 "실제 화면에 몇 픽셀로 그려질지" 모르는 채
/// 원본 전체 해상도로 디코딩한다 — 타로 카드 1장이 500~600px인데 화면
/// 표시는 60~150px인 식이라, 그리드/캐러셀에 여러 장이 있으면 각 이미지
/// 디코딩이 끝나는 순서대로 하나씩 "팝" 하고 나타나 보인다(사용자 체감:
/// "이미지들이 한번에 안 나오고 한 장씩 로딩하듯 나온다").
///
/// 해결: 이 위젯은 `LayoutBuilder`로 실제 레이아웃 폭을 알아낸 뒤
/// `cacheWidth`(디바이스 픽셀비 반영)를 지정해, 디코더가 표시 크기에 맞는
/// 축소본만 디코딩하도록 강제한다 — 디코딩 비용이 크게 줄어 여러 이미지가
/// 체감상 동시에(또는 훨씬 빠르게 순차적으로) 나타난다. 화질 저하는 없다
/// (표시 크기 × 디바이스 픽셀비만큼은 그대로 유지).
///
/// 사용법: 기존 `Image.asset(path, width: w, height: h, fit: BoxFit.cover)`를
/// `SizedAssetImage(path: path, width: w, height: h, fit: BoxFit.cover)`로
/// 교체하면 된다. width/height 중 유한한 값이 있으면 그 값을 캐시 크기로
/// 쓰고, 둘 다 없으면(Positioned.fill 등) LayoutBuilder의 constraints를
/// 사용한다.
class SizedAssetImage extends StatelessWidget {
  const SizedAssetImage({
    super.key,
    required this.path,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.errorBuilder,
  });

  final String path;
  final double? width;
  final double? height;
  final BoxFit fit;
  final AlignmentGeometry alignment;
  final Widget Function(BuildContext, Object, StackTrace?)? errorBuilder;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    if (width != null || height != null) {
      return Image.asset(
        path,
        width: width,
        height: height,
        fit: fit,
        alignment: alignment,
        cacheWidth: width != null ? (width! * dpr).round() : null,
        cacheHeight: height != null ? (height! * dpr).round() : null,
        errorBuilder: errorBuilder,
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final cw = constraints.maxWidth.isFinite
            ? (constraints.maxWidth * dpr).round()
            : null;
        final ch = constraints.maxHeight.isFinite
            ? (constraints.maxHeight * dpr).round()
            : null;
        return Image.asset(
          path,
          fit: fit,
          alignment: alignment,
          cacheWidth: cw,
          cacheHeight: ch,
          errorBuilder: errorBuilder,
        );
      },
    );
  }
}
