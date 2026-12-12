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
///
/// [치명적 버그 수정 — 2026-12 "정통종합사주 배너 이미지 찌그러짐"]
/// 사용자 리포트: "전통종합사주 이미지가 왜 이렇게됐어?" — 세로로 긴
/// 인물 원본(1792×2400)이 가로로 넓은 배너(약 370×176)에서 얼굴과
/// 배경 만다라까지 옆으로 넓적하게 늘어나 보임.
///
/// 근본 원인: Flutter의 `cacheWidth`/`cacheHeight`는 기본적으로
/// `ResizeImagePolicy.exact`로 동작하는데, 이 정책은 **둘 다** 지정하면
/// 원본 가로세로 비율을 무시하고 정확히 그 크기로 "강제로 늘리거나
/// 줄여서" 디코딩한다(공식 문서: width/height 중 하나만 널(null)이어야
/// 나머지 축이 원본 비율에 맞춰 자동 계산된다). 이전 버전은 박스의
/// 가로/세로를 둘 다 cacheWidth/cacheHeight에 동시에 넘겨서, 박스
/// 비율과 원본 이미지 비율이 다를 때마다(정확히 일치하지 않는 거의
/// 모든 경우) 이미지가 찌그러지는 치명적 결함이 있었다.
///
/// 해결: 가로/세로 중 "더 큰 쪽" 하나만 cacheWidth 또는 cacheHeight로
/// 넘기고 나머지는 null로 둔다 — 엔진이 원본 비율대로 다른 쪽을 자동
/// 계산하므로 찌그러짐이 원천적으로 불가능해진다(단일 축만 지정하면
/// 절대 비율이 깨지지 않음). 더 큰 쪽을 기준으로 삼는 이유는, 실제
/// 디자인 자산은 대체로 담길 박스와 비슷한 비율로 제작되어 있어
/// "더 큰 쪽 기준 축소"가 대부분의 경우 화질 손실 없이 충분한 해상도를
/// 보장하기 때문이다(완벽한 cover 전용 크롭 해상도 계산은 원본
/// 가로세로 비율을 알아야 하는데, 동기적으로 알 수 없으므로 포기).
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

  Widget _buildSized(BuildContext context, double? w, double? h) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final validW = (w != null && w.isFinite) ? w : null;
    final validH = (h != null && h.isFinite) ? h : null;
    int? cacheW;
    int? cacheH;
    // 가로/세로 둘 다 cacheWidth+cacheHeight로 동시에 넘기면 비율이
    // 깨지므로, 더 큰 쪽 단 하나만 지정한다.
    if (validW != null && (validH == null || validW >= validH)) {
      cacheW = (validW * dpr).round();
    } else if (validH != null) {
      cacheH = (validH * dpr).round();
    }
    return Image.asset(
      path,
      width: w,
      height: h,
      fit: fit,
      alignment: alignment,
      cacheWidth: cacheW,
      cacheHeight: cacheH,
      errorBuilder: errorBuilder,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (width != null || height != null) {
      return _buildSized(context, width, height);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth.isFinite ? constraints.maxWidth : null;
        final h = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : null;
        return _buildSized(context, w, h);
      },
    );
  }
}
