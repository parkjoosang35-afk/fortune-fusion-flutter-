// 귀인지도 소원방 · 방 배경 이미지 선택 로직 단일화.
//
// [중복 제거 — 사용자 지적] `sacred ? cat.roomImage(room.theme) : RoomLayout.roomImg`
// 삼항식이 room_scene.dart와 wallpaper_manifest.dart 두 곳에 똑같이 복제되어
// 있었다. 이번에 레터박스 배경 채움 레이어(RoomVisual.backdropImage)를
// 추가하면서 세 번째 사본이 생기면, 그중 하나만 고쳤을 때 캔버스와 배경이
// 서로 다른 방을 그리는 불일치가 생길 수 있다 — 한 곳(`RoomVisual`)으로
// 모아 이 문제를 원천 차단한다.
//
// `theme == WrTheme.free`(비sacred)이면 `WishRoom.sacred`가 항상 false이므로
// `WrCatalog.I.roomImage(WrTheme.free)`(assets/wishroom/rooms/room-free.jpg)는
// 어떤 조건에서도 선택되지 않는다 — 이 파일의 유일한 실사용 경로는
// `RoomLayout.roomImg`(room-empty.jpg)뿐이다(docs/known_issues.md 참고).
import 'dart:ui' show ImageFilter, TileMode;
import 'package:flutter/material.dart';
import '../../core/wr_canvas.dart';
import '../../data/models.dart';
import '../../data/wr_catalog.dart';
import 'room_layout.dart';

class RoomVisual {
  RoomVisual._();

  /// 방 Stack(RoomScene/배경화면 네이티브 레이어)에 그릴 전경 방 이미지.
  /// sacred(비-free 테마)면 테마별 방 그림, free면 기본 room-empty.jpg.
  static String imageFor(WishRoom room) =>
      room.sacred ? WrCatalog.I.roomImage(room.theme) : RoomLayout.roomImg;
}

/// [레터박스 띠 전용 배경 — 사용자 지시 v2: "뒤에 깔지 말고 띠 영역에만 칠하라"]
/// `WrCanvasScaler`는 390×844(또는 `contentHeight`) 캔버스를 화면비에 맞춰
/// `fit`(폭/높이 중 작은 배율)으로 스케일한다. 화면비가 디자인 비율
/// (390:844≈0.4875)과 다르면 캔버스 밖에 Scaffold 배경색이 그대로 드러나는
/// 여백(레터박스)이 생긴다 — 세로가 긴 화면(일반 폰)은 하단에, 가로가 넓은
/// 화면(폴드 와이드 펼침 등)은 좌우에 생긴다(`WrCanvasScaler`가 항상
/// `Alignment.topCenter`로 맞추므로 상단에는 생기지 않는다).
///
/// [v1(캔버스 "뒤" 전체 깔기) 폐기 이유 — 실측 확정] 처음엔 배경을 캔버스
/// Stack에서 먼저(뒤에) 두면 캔버스가 불투명하게 덮어 안 보일 거라
/// 가정했으나, 390×844(레터박스가 전혀 없어야 하는 기준 비율, 여백 자체가
/// 수학적으로 0이어야 함)에서도 golden diff 93.6%(308,241px, 평균 ±5~8/255)가
/// 발생했다. entering 카메라인 애니메이션의 중간 상태를 찍은 것인가 의심해
/// 2500ms(애니메이션 완전히 끝난 시점) 뒤에도 재측정했으나 diff가 동일하게
/// 재현됐다 — 타이밍 문제가 아니라, RoomScene 내부 다수의 반투명 레이어
/// (광원 glow, _AmbientPainter, 밝기 디밍 오버레이 등)가 Skia 컴포지팅
/// 과정에서 그 "뒤"에 무엇이 있는지에 따라(알파 블렌딩 체인 전체가 바뀌므로)
/// 미세하게 다른 최종 픽셀을 만들어내기 때문으로 보인다(Skia 내부의 정확한
/// 메커니즘까지는 확정하지 못했다 — 중요한 건 "뒤에 깔면 안 보인다"는 가정
/// 자체가 이 RoomScene 구조에서는 성립하지 않는다는 사실이다).
///
/// [v2: ClipPath evenOdd로 캔버스 영역을 통째로 도려내기] 원인이 무엇이든
/// 상관없이 "캔버스 내부 0% 변경"을 구조적으로 보장하려면, 배경을 캔버스
/// "뒤" 전체에 그리지 말고 **캔버스가 차지하는 사각형을 evenOdd ClipPath로
/// 완전히 제외한 뒤 그 바깥(띠 영역)에만** 그려야 한다. 캔버스 rect 안쪽은
/// 배경 레이어 자체가 그려지지 않으므로(클리핑으로 완전히 배제) 그 어떤
/// 컴포지팅 효과도 섞여 들어갈 수 없다 — diff는 수치가 아니라 구조로 0이
/// 된다. 캔버스 rect는 `wrCanvasScreenRect()`로 계산하며, `WrCanvasScaler`가
/// 쓰는 것과 **반드시 동일한 LayoutBuilder 제약**(SafeArea 안쪽 등)에서
/// 호출해야 경계가 1px도 어긋나지 않는다.
///
/// [v3: 배율 불일치 이음새 — 블러로 완화, 사용자 지시] 띠 배경은
/// `BoxFit.cover`로 화면 전체를 기준으로 덮는 반면, 캔버스는 `fit` 모드로
/// (대개 더 작은) 자체 배율을 쓴다 — 예: 900×1200(contentHeight:800)에서
/// 캔버스 배율은 1.5인데 배경 cover 배율은 900/390≈2.31로, 둘이 다른 크롭
/// 영역을 보여준다. 캔버스가 evenOdd로 완전히 도려내져 있어 두 레이어가
/// "맞닿는" 자리는 없지만(픽셀을 공유하지 않음), 같은 아트의 다른 배율
/// 크롭이 바로 옆에 붙어 있으면 육안상 이어지지 않는 것처럼 보일 수 있다.
/// `ImageFiltered(blur sigma 28)`로 띠 배경을 흐릿하게 만들면 특정 배율에
/// 종속된 디테일(경계선·윤곽)이 사라져, 캔버스 경계와의 배율 차이가
/// 시각적으로 두드러지지 않는다. `cacheWidth: 96`으로 디코드 해상도 자체를
/// 낮춰 저비용으로 "자연스럽게 뭉개진" 느낌을 더한다. `TileMode.decal`은
/// 블러가 이미지 경계 밖으로 번질 때 검은 테두리 대신 투명 처리한다.
class RoomBackdrop extends StatelessWidget {
  const RoomBackdrop({
    super.key,
    required this.imageAsset,
    this.contentHeight,
    this.mode = WrCanvasFit.fit,
  });

  /// [RoomVisual.imageFor] 결과를 그대로 전달 — 전경 캔버스와 반드시 같은
  /// 소스를 써야 띠 배경과 방 아트가 다른 테마로 보이는 불일치가 생기지
  /// 않는다.
  final String imageAsset;

  /// 같은 자리의 `WrCanvasScaler(contentHeight: ..., mode: ...)`와 반드시
  /// 동일한 값을 전달해야 캔버스 rect 계산이 일치한다.
  final double? contentHeight;
  final WrCanvasFit mode;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: LayoutBuilder(
        builder: (context, c) {
          final canvasRect = wrCanvasScreenRect(
            Size(c.maxWidth, c.maxHeight),
            contentHeight: contentHeight,
            mode: mode,
          );
            return ClipPath(
              clipper: _OutsideCanvasClipper(canvasRect),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ImageFiltered(
                    imageFilter: ImageFilter.blur(
                      sigmaX: 28,
                      sigmaY: 28,
                      tileMode: TileMode.decal,
                    ),
                    child: Image.asset(
                      imageAsset,
                      fit: BoxFit.cover,
                      cacheWidth: 96,
                      filterQuality: FilterQuality.low,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  ),
                  const ColoredBox(color: Color(0x73000000)),
                ],
              ),
            );
        },
      ),
    );
  }
}

/// [기하 단위 테스트 지원 — 사용자 지시] `_OutsideCanvasClipper.getClip()`과
/// 완전히 동일한 Path 생성 로직을 공개 top-level 함수로 추출했다. 위젯
/// 렌더링(`toImage()`)에 의존하지 않고 `Path.contains(Offset)`으로 "이 점이
/// 띠 영역인가/캔버스 내부인가"를 결정적으로(샌드박스 환경과 무관하게) 검증할
/// 수 있다 — test/wr_canvas_bands_path_test.dart 참고.
///
/// evenOdd 규칙: 전체 사각형(outer)과 canvasRect(inner)가 겹치는 영역(=캔버스
/// 내부)은 "두 번 덮인" 것으로 취급되어 구멍(제외)이 되고, 겹치지 않는 영역
/// (=띠)만 "한 번 덮인"것으로 남아 포함된다.
Path wrBandsPath(Size size, Rect canvasRect) {
  return Path()
    ..fillType = PathFillType.evenOdd
    ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
    ..addRect(canvasRect);
}

/// 전체 영역에서 [canvasRect]만 구멍을 뚫는(evenOdd) 클리퍼. 캔버스 내부는
/// 이 구멍을 통해 **아무것도 그려지지 않으므로**(클리핑 자체가 배제) 그
/// 뒤에 어떤 배경을 두든 캔버스 픽셀에 영향을 줄 수 없다.
class _OutsideCanvasClipper extends CustomClipper<Path> {
  _OutsideCanvasClipper(this.canvasRect);
  final Rect canvasRect;

  @override
  Path getClip(Size size) => wrBandsPath(size, canvasRect);

  @override
  bool shouldReclip(covariant _OutsideCanvasClipper oldClipper) =>
      oldClipper.canvasRect != canvasRect;
}
