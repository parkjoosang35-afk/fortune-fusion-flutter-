// 귀인지도 소원방 · 390×844 기준 캔버스를 화면 크기에 맞춰 스케일하는 공용 래퍼.
// docs/FLUTTER_DETAIL.md §7: "기준 캔버스 390×844 → FittedBox/Transform.scale(screenW/390)로
// 기기 폭에 맞춤". RoomScene 및 각 SCR 화면의 방 장면 배경에 공통으로 사용한다.
//
// [반응형 화면 규격 통일 — 잘림 현상 수정, 공통 원인 ①] 기존엔 `scale`을 화면
// "폭" 기준으로만 계산해 세로(844)는 디자인 고정값을 그대로 썼다. 디자인
// 기준 비율(390:844, 세로로 긴 기기)보다 화면비가 짧은 대부분의 안드로이드
// 기기(18:9·19:9·20:9 등)에서는 폭에 맞춰 키운 캔버스의 실제 렌더링 높이가
// 화면의 가용 높이를 초과했고, 그 초과분을 `ClipRect`가 그대로 잘라버렸다
// — 소원방 메인화면의 "정성 버튼"(하단 도크, 디자인 기준 top:690)처럼 캔버스
// 하단부에 배치된 핵심 버튼이 가장 먼저 잘리는 구조였다. 폭과 높이 각각의
// 스케일 중 더 작은 값을 쓰면(표준 `BoxFit.contain`과 동일한 원리) 캔버스
// 전체가 항상 화면 안에 들어오고, 디자인 비율과 다른 화면에서는 잘림 대신
// 좌우(또는 하단)에 균등한 여백이 생긴다 — 디자인·색상·좌표·애니메이션은
// 전혀 바꾸지 않고 "화면에 맞추는 비율 계산 방식"만 보정한 것이다.
//
// [추가 수정 — OverflowBox 정렬 누락] 기존 코드는 `OverflowBox`에 alignment를
// 지정하지 않아 기본값(Alignment.center)이 적용됐다. 844(고정 높이) 자식을
// 실제 가용 높이 한가운데에 정렬하면, 가용 높이가 844보다 작은 화면에서는
// 캔버스 "위쪽"이 화면 밖으로 밀려 올라가 상단 UI(상태바 쪽 NavPill 등)가
// 보이지 않는 추가 문제가 있었다(위젯 테스트로 실측 확인:
// 360×720에서 top 마커가 화면 상단보다 62px 위에 가려짐). 아래
// `Transform.scale`과 동일하게 topCenter로 맞춰 캔버스 "상단"이 항상 화면
// 상단에 고정되도록 한다 — 스케일을 min()으로 보정한 것과 합쳐야 상단·하단
// 어느 쪽도 잘리지 않는다.
import 'dart:math' as math;
import 'package:flutter/material.dart';

const double wrCanvasW = 390, wrCanvasH = 844;

/// [레터박스 띠 전용 배경 — ClipPath 구조적 보장] `WrCanvasScaler`가 실제로
/// 캔버스를 그리는 화면 좌표 사각형(topCenter 정렬, scale 적용 후 크기)을
/// 계산한다. `WrCanvasScaler.build()`의 `scale`/정렬 공식과 **반드시 동일**해야
/// 캔버스 경계와 띠 배경의 클리핑 경계가 1px도 어긋나지 않는다 — 두 곳에서
/// 따로 계산하지 않고 이 함수 하나를 공유한다.
///
/// [배경 레이어가 "캔버스 뒤에 숨어도 안 보이지 않는" 문제 — 실측 확정]
/// 처음엔 배경을 캔버스 "뒤"에 깔면(Stack 순서상) 캔버스가 불투명하게 덮어
/// 안 보일 거라 가정했으나, 390×844(레터박스가 전혀 없어야 하는 기준
/// 비율)에서도 golden diff 93.6%(308,241px, 평균 ±5~8/255)가 발생했다.
/// 타이밍 문제(entering 카메라인 애니메이션)를 배제하기 위해 2500ms 뒤
/// (애니메이션 완전히 끝난 시점)에도 같은 diff가 재현됨을 확인했다 — 애니메이션
/// 중간 상태가 아니라 RoomScene 내부의 다수 반투명 레이어(광원 glow,
/// _AmbientPainter, 밝기 디밍 오버레이 등)가 Skia 컴포지팅 과정에서 그 "뒤"의
/// 내용에 따라 미세하게(서브픽셀 수준 그 이상) 다른 결과를 만들어내기
/// 때문으로 보인다(정확한 Skia 내부 메커니즘까지는 확정하지 못했다). 즉
/// "캔버스 뒤에 깔면 안 보인다"는 가정 자체가 이 특정 RoomScene 구조에서는
/// 성립하지 않는다.
///
/// 원인이 무엇이든 구조적으로 "캔버스 내부 0% 변경"을 보장하려면 캔버스
/// "뒤"에 전체를 깔지 말고, **캔버스 영역을 evenOdd ClipPath로 완전히
/// 도려낸 뒤 그 바깥(띠 영역)에만** 배경을 그려야 한다 — 그러면 캔버스 안쪽
/// 픽셀은 배경 레이어 자체가 그려지지 않으므로(클립으로 완전히 제외) 원인이
/// 무엇이든 diff가 구조적으로 0이 된다.
Rect wrCanvasScreenRect(
  Size size, {
  double? contentHeight,
  WrCanvasFit mode = WrCanvasFit.fit,
}) {
  final effectiveH = contentHeight ?? wrCanvasH;
  final fitW = size.width / wrCanvasW;
  final fitH = size.height / effectiveH;
  final scale = mode == WrCanvasFit.cover
      ? (size.height < _wrHeightFloor ? math.min(fitW, fitH) : fitW)
      : math.min(fitW, fitH);
  final w = wrCanvasW * scale;
  final h = wrCanvasH * scale;
  return Rect.fromLTWH((size.width - w) / 2, 0, w, h);
}

/// 주어진 가용 영역(size)에 390×844 캔버스를 잘림 없이 맞추기 위한 배율.
/// [WrCanvasScaler]와 동일한 좌표계를 쓰는 다른 위젯(예: 꾸미기 화면의 드래그
/// 배치 좌표, 격자 배경 간격 계산)도 반드시 이 함수로 배율을 구해야
/// WrCanvasScaler가 실제로 그리는 캔버스와 좌표가 어긋나지 않는다.
///
/// [필러박싱 긴급 수정] 아래 [WrCanvasScaler]의 기본(contentHeight 없음) 모드와
/// 반드시 동일한 공식을 써야 한다 — 하나만 바뀌면 꾸미기 화면의 드래그 핸들이
/// 실제로 그려지는 RoomScene과 어긋난다.
double wrCanvasScaleFor(Size size) => size.height < _wrHeightFloor
    ? math.min(size.width / wrCanvasW, size.height / wrCanvasH)
    : size.width / wrCanvasW;

const double _wrHeightFloor = 540.0;

/// [STEP5 신규] WrCanvasScaler의 기본(legacyFitWidth가 아닌) 모드 선택.
/// - [fit]: 폭/높이 중 더 작은 배율(표준 BoxFit.contain과 동일) — 캔버스
///   전체가 항상 화면 안에 들어오고, 디자인 비율과 다른 화면에서는 여백이
///   생긴다. 완료/배경화면/초대장 등 "내용 전체를 보여줘야 하는" 화면의
///   기본값.
/// - [cover]: 기존 main_room_screen 전용 동작(폭 기준, 세로가
///   `_wrHeightFloor` 미만일 때만 세로 보정) — 방 배경이 여백 없이 화면을
///   꽉 채워야 하는 연출에만 쓴다.
enum WrCanvasFit { fit, cover }

/// 390×844 Stack을 화면 크기에 맞춰 스케일해 보여준다. 폭/높이 중 더 작은
/// 배율을 적용해(= `BoxFit.contain`과 동일한 원리) 캔버스가 잘리지 않고
/// 항상 전체가 화면 안에 보이도록 한다(디자인 비율과 다른 화면에서는 대신
/// 좌우 또는 하단에 균등한 여백이 생긴다).
///
/// [반응형 화면 규격 통일 — 꾸미기 미리보기 예외] 위 "전체가 잘리지 않게"
/// 규칙은 전체화면(또는 전체화면에 준하는) 사용처에만 맞는 규칙이다. 꾸미기
/// 화면의 고정 높이(400px) 미리보기 "뷰파인더"(decor_screen.dart)는 애초에
/// 캔버스 전체를 다 보여주려는 게 아니라, `camTop`으로 특정 좌표를 센터로
/// 당겨 "확대해서 일부만 보여주는" 의도된 카메라 연출이다. 여기에 min-scale
/// 규칙을 그대로 적용하면 좁은 뷰파인더 안에 캔버스 전체가 축소되어 들어가
/// 버려 당겨보기 효과 자체가 사라진다(골든 테스트로 회귀 확인:
/// goldens/decor_clip_preview.png, 10.19% diff). 이런 "고정 비율이 아닌
/// 작은 박스에서 일부만 확대해 보여주는" 특수 화면은 `legacyFitWidth: true`로
/// 과거 동작(폭 기준 스케일 + OverflowBox 기본 center 정렬)을 그대로 쓴다 —
/// 디자인·애니메이션은 전혀 바꾸지 않는다.
class WrCanvasScaler extends StatelessWidget {
  const WrCanvasScaler({
    super.key,
    required this.child,
    this.legacyFitWidth = false,
    this.contentHeight,
    this.mode = WrCanvasFit.fit,
  });
  final Widget child;
  final bool legacyFitWidth;

  /// [STEP5 신규] `legacyFitWidth`가 false일 때만 적용되는 배율 방식.
  /// 기본값 [WrCanvasFit.fit] — 캔버스 전체가 항상 보이도록 폭/높이 중
  /// 작은 배율을 쓴다(390×844 기준에서는 기존과 동일). main_room_screen만
  /// [WrCanvasFit.cover]를 명시해 기존 "폭 꽉 채우기" 동작을 유지한다.
  final WrCanvasFit mode;

  /// [필러박싱 버그 근본 수정 — 좁은 뷰포트 대응] 기본값(null)이면 기존과
  /// 동일하게 디자인 전체 높이(844)를 기준으로 min-scale을 계산한다.
  ///
  /// 모바일 브라우저 주소창은 `scrollTo()` 같은 프로그래밍 방식 트릭으로는
  /// 더 이상 접히지 않는다(최신 Chrome/Samsung Internet은 보안상 실제 사용자
  /// 스크롤 제스처에만 반응하도록 의도적으로 제한함 — 이전 시도들이 전부
  /// 효과가 없었던 이유). 즉 "가용 뷰포트 높이가 디자인(844)보다 작게
  /// 고정된 상태"는 피할 수 없는 전제로 받아들여야 한다.
  ///
  /// 화면에 따라 844 전체가 아니라 "실제로 보존해야 하는 콘텐츠 영역"만
  /// 더 작은 값으로 넘기면(예: 버튼까지만 보이면 되고 그 아래는 여백/배경
  /// 뿐인 화면), min-scale 계산이 그 값을 기준으로 이뤄져 배율이 커지고
  /// 좌우 여백이 줄어든다 — 844 중 contentHeight를 넘는 하단 부분은 화면
  /// 밖으로 밀려나지만, 애초에 그 영역엔 UI가 없으므로 체감상 문제없다.
  /// 디자인 좌표·스타일은 전혀 바뀌지 않는다(OverflowBox 자식은 여전히
  /// 844 전체 레이아웃으로 그려지고, 보이는 범위만 줄어든다).
  final double? contentHeight;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        if (legacyFitWidth) {
          final scale = c.maxWidth / wrCanvasW;
          return ClipRect(
            child: OverflowBox(
              minWidth: wrCanvasW,
              maxWidth: wrCanvasW,
              minHeight: wrCanvasH,
              maxHeight: wrCanvasH,
              child: Transform.scale(
                scale: scale,
                alignment: Alignment.topCenter,
                child: child,
              ),
            ),
          );
        }
        // [STEP5 — 4:3류 폴드/태블릿 하단 잘림 수정] 기존 "폭 기준, 세로
        // 540 미만일 때만 min 보정" 방식(WrCanvasFit.cover)은 main_room의
        // 방 연출(배경이 화면을 항상 꽉 채워야 하는 cover 성격)에는 맞지만,
        // 다른 화면(완료·배경화면·초대장 등 일반 콘텐츠 화면)에서는 화면비가
        // 디자인(390:844)보다 훨씬 짧은 기기(4:3 펼친 폴더블 등)에서 폭
        // 기준으로 키운 캔버스 높이가 가용 높이를 넘어 하단 UI가 잘렸다
        // (실측: 900×1200에서 하단 버튼이 화면 밖으로 밀림). `mode` 기본값을
        // `WrCanvasFit.fit`(폭/높이 중 작은 배율 — 표준 BoxFit.contain과
        // 동일)으로 바꿔 모든 화면비에서 캔버스 전체가 항상 보이게 하고,
        // main_room_screen.dart만 명시적으로 `mode: WrCanvasFit.cover`를
        // 지정해 기존 동작(여백 없이 화면을 꽉 채우되 세로가 아주 짧을
        // 때만 보정)을 그대로 유지한다 — 390×844 기준(디자인 비율과 동일)
        // 에서는 fit과 cover 둘 다 scale=1.0으로 같은 결과를 내므로 기존
        // 10개 화면의 골든 이미지는 바뀌지 않는다.
        final effectiveH = contentHeight ?? wrCanvasH;
        final fitW = c.maxWidth / wrCanvasW;
        final fitH = c.maxHeight / effectiveH;
        final scale = mode == WrCanvasFit.cover
            ? (c.maxHeight < _wrHeightFloor ? math.min(fitW, fitH) : fitW)
            : math.min(fitW, fitH);
        return ClipRect(
          child: OverflowBox(
            alignment: Alignment.topCenter,
            minWidth: wrCanvasW,
            maxWidth: wrCanvasW,
            minHeight: wrCanvasH,
            maxHeight: wrCanvasH,
            child: Transform.scale(
              scale: scale,
              alignment: Alignment.topCenter,
              child: child,
            ),
          ),
        );
      },
    );
  }
}
