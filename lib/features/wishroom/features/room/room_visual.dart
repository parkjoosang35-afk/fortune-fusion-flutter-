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
import 'package:flutter/material.dart';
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

/// [레터박스 배경 채움 레이어 — 사용자 지시]
/// `WrCanvasScaler`는 390×844(또는 `contentHeight`) 캔버스를 화면비에 맞춰
/// `fit`(폭/높이 중 작은 배율)으로 스케일한다. 화면비가 디자인 비율
/// (390:844≈0.4875)과 다르면 캔버스 밖에 Scaffold 배경색이 그대로 드러나는
/// 여백(레터박스)이 생긴다 — 세로가 긴 화면(일반 폰)은 하단에, 가로가 넓은
/// 화면(폴드 와이드 펼침 등)은 좌우에 생긴다(`WrCanvasScaler`가 항상
/// `Alignment.topCenter`로 맞추므로 상단에는 생기지 않는다 —
/// docs/known_issues.md 참고).
///
/// 실측 결과(docs/known_issues.md): 테마별 방 아트 가장자리 평균색은
/// `WrC.bg2`와 16~158 차이가 나 레터박스가 또렷한 색 경계로 보인다. 테마당
/// `side`/`bottom` 2색을 하드코딩하는 방식은 (1) 아트가 텍스처라 평균색과
/// 여전히 이음새가 남고 (2) 테마 추가·아트 교체 시마다 색을 재추출해야
/// 한다 — 대신 **같은 방 아트를 저해상도로 확대해 어둡게 깔아 캔버스 밖까지
/// 자연스럽게 이어 보이게** 하는 배경 채움 레이어를 쓴다. 기기·비율·테마가
/// 바뀌어도 이 레이어 하나로 전부 대응되고, 새 테마가 추가돼도 코드 변경이
/// 필요 없다.
///
/// 캔버스(`WrCanvasScaler`) "뒤"에 깔아야 하므로, 호출부에서
/// `Stack(children: [RoomBackdrop(...), SafeArea(child: WrCanvasScaler(...))])`
/// 순서로 배치한다. `cacheWidth: 64`로 디코드 자체를 저해상도로 낮춰
/// `BoxFit.cover`로 확대했을 때 자연스러운 블러 효과를 내면서(별도
/// `ImageFiltered` 블러보다 저렴) 캔버스 앞 콘텐츠와 겹치지 않게 어둡게
/// 오버레이한다.
class RoomBackdrop extends StatelessWidget {
  const RoomBackdrop({super.key, required this.imageAsset});

  /// [RoomVisual.imageFor] 결과를 그대로 전달 — 전경 캔버스와 반드시 같은
  /// 소스를 써야 레터박스 배경과 방 아트가 다른 테마로 보이는 불일치가
  /// 생기지 않는다.
  final String imageAsset;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            imageAsset,
            fit: BoxFit.cover,
            cacheWidth: 64,
            filterQuality: FilterQuality.low,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          ),
          const ColoredBox(color: Color(0x73000000)),
        ],
      ),
    );
  }
}
