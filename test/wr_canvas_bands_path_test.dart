// [사용자 지시 2단계 — "클리퍼 기하 단위 테스트, toImage() 불필요"]
// `RoomBackdrop`이 실제로 쓰는 clip 생성 함수(`wrBandsPath` ==
// `_OutsideCanvasClipper.getClip()`과 완전히 동일한 로직, room_visual.dart
// 참고)를 `Path.contains(Offset)`으로 직접 검증한다. `toImage()` 기반 픽셀
// 캡처가 샌드박스에서 불안정(PathNotFoundException, timeout)했던 문제와
// 무관하게, 순수 기하 연산이므로 렌더러·플랫폼에 의존하지 않고 결정적이다.
//
// [390×844 — "띠가 없다"는 사실 자체를 테스트로 고정] 실측(위젯 테스트로
// WrCanvasScaler의 실제 렌더 트랜스폼을 측정, 공식과 일치 확인) 결과
// 390×844에서는 scale=1.0이 나와 캔버스가 화면 전체(0,0,390,844)를 정확히
// 채우고, 좌우·상하 어디에도 띠가 생기지 않는다 — `contentHeight:800`은
// 캔버스 최종 높이가 아니라 scale 선택용 분모일 뿐이기 때문이다(wr_canvas.dart
// 상단 주석 참고). 이전 세션에서 "390×844에도 44px 하단 띠가 있을 것"이라는
// 가설이 있었으나, 이 테스트가 그 가설이 틀렸음을 기하학적으로 고정한다 —
// 즉 390×844에서는 화면의 *어떤 점*도 "띠"로 분류되지 않아야 정상이다.
//
// [320×568 / 900×1200 — 실제로 띠가 존재하는 케이스] main_room_screen은
// `contentHeight:800`을 쓰고, other_room_screen은 `contentHeight` 없이
// (기본 844) 쓴다 — 두 화면의 `scale` 계산이 달라 캔버스 rect도 다르므로
// 반드시 각각 따로 검증한다.
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/features/wishroom/core/wr_canvas.dart';
import 'package:flutter_app/features/wishroom/features/room/room_visual.dart';

void main() {
  group('390x844 — 캔버스가 화면 전체를 채워 "띠가 존재하지 않아야" 정상', () {
    for (final contentHeight in [800.0, null]) {
      test('contentHeight=$contentHeight', () {
        const size = Size(390, 844);
        final canvas = wrCanvasScreenRect(size, contentHeight: contentHeight);
        // 실측(위젯 테스트)과 일치: scale=1.0, 캔버스=화면 전체.
        expect(canvas, const Rect.fromLTWH(0, 0, 390, 844));

        final path = wrBandsPath(size, canvas);
        // 화면 안의 임의 점(코너 포함) 전부가 "캔버스 내부"로 제외되어야
        // 한다 — 즉 띠로 분류되는 점이 단 하나도 없어야 한다.
        for (final p in [
          const Offset(1, 1), // 좌상단 코너
          const Offset(389, 1), // 우상단 코너
          const Offset(1, 843), // 좌하단 코너 — "44px 하단 띠" 가설의 핵심 반례
          const Offset(389, 843), // 우하단 코너
          const Offset(195, 820), // 이전 세션에서 "하단 띠"로 의심했던 점
          const Offset(195, 400), // 중앙
        ]) {
          expect(
            path.contains(p),
            isFalse,
            reason: '390x844(contentHeight=$contentHeight)엔 띠가 없어야 함: $p',
          );
        }
      });
    }
  });

  group('320x568 — main_room(contentHeight:800): 좌우 띠만 존재(세로는 overflow)', () {
    test('캔버스 내부 3점=false, 좌우 띠 3점=true', () {
      const size = Size(320, 568);
      final canvas = wrCanvasScreenRect(size, contentHeight: 800);
      // 실측 공식: scale=0.71, rect=(21.55,0)-(298.45,599.24) — 세로가 화면
      // (568)보다 커서(599.24) 하단은 화면 밖으로 넘치고(ClipRect로 가려짐),
      // 좌우에만 띠(21.55px, 21.55px)가 생긴다.
      expect(canvas.left, closeTo(21.55, 0.1));
      expect(canvas.width, closeTo(276.9, 0.1));
      expect(canvas.height, greaterThan(size.height)); // 세로 overflow 확정

      final path = wrBandsPath(size, canvas);
      for (final p in [
        Offset(canvas.center.dx, 284), // 캔버스 내부 중앙
        canvas.topLeft + const Offset(5, 5), // 캔버스 내부, 좌상단 근처
        Offset(canvas.right - 5, 563), // 캔버스 내부, 화면 하단 근처
      ]) {
        expect(path.contains(p), isFalse, reason: '캔버스 내부는 제외되어야 함: $p');
      }
      for (final p in [
        const Offset(10, 300), // 좌측 띠
        const Offset(310, 300), // 우측 띠
        const Offset(10, 5), // 좌측 띠, 상단 근처
      ]) {
        expect(path.contains(p), isTrue, reason: '좌우 띠는 포함되어야 함: $p');
      }
    });
  });

  group('900x1200 — main_room(contentHeight:800): 좌우 띠만 존재(세로는 overflow)', () {
    test('캔버스 내부 3점=false, 좌우 띠 3점=true', () {
      const size = Size(900, 1200);
      final canvas = wrCanvasScreenRect(size, contentHeight: 800);
      // 실측 공식: scale=1.5, rect=(157.5,0)-(742.5,1266) — 세로가 화면
      // (1200)보다 커서(1266) 좌우에만 띠(157.5px)가 생긴다. 사용자가 제시한
      // "585x1200(세로 정확히 맞음)" 모델은 contentHeight 없이(기본 844) 계산한
      // other_room_screen 쪽 수치이며, main_room_screen(contentHeight:800)과는
      // 다른 결과다 — 두 화면을 섞어 비교하면 안 된다.
      expect(canvas.left, closeTo(157.5, 0.1));
      expect(canvas.width, closeTo(585.0, 0.1));
      expect(canvas.height, greaterThan(size.height));

      final path = wrBandsPath(size, canvas);
      for (final p in [
        canvas.center,
        canvas.topLeft + const Offset(5, 5),
        Offset(canvas.right - 5, 1195),
      ]) {
        expect(path.contains(p), isFalse, reason: '캔버스 내부는 제외되어야 함: $p');
      }
      for (final p in [
        const Offset(50, 600), // 좌측 띠
        const Offset(850, 600), // 우측 띠
      ]) {
        expect(path.contains(p), isTrue, reason: '좌우 띠는 포함되어야 함: $p');
      }
    });
  });

  group('320x568 — other_room(contentHeight 없음=844): 좌우 띠, 세로는 정확히 일치', () {
    test('캔버스 내부 3점=false, 좌우 띠 3점=true', () {
      const size = Size(320, 568);
      final canvas = wrCanvasScreenRect(size);
      // scale=min(320/390, 568/844)=0.6730, 캔버스 높이=844*0.673=568.0 —
      // 화면 높이와 정확히 일치(세로 overflow/띠 모두 없음), 좌우에만 띠.
      expect(canvas.height, closeTo(568.0, 0.1));
      expect(canvas.left, closeTo(28.77, 0.1));

      final path = wrBandsPath(size, canvas);
      for (final p in [
        canvas.center,
        canvas.topLeft + const Offset(5, 5),
        canvas.bottomRight - const Offset(5, 5),
      ]) {
        expect(path.contains(p), isFalse, reason: '캔버스 내부는 제외되어야 함: $p');
      }
      for (final p in [
        const Offset(10, 300),
        const Offset(310, 300),
      ]) {
        expect(path.contains(p), isTrue, reason: '좌우 띠는 포함되어야 함: $p');
      }
    });
  });

  group('900x1200 — other_room(contentHeight 없음=844): 좌우 띠, 세로는 정확히 일치', () {
    test('캔버스 내부 3점=false, 좌우 띠 3점=true', () {
      const size = Size(900, 1200);
      final canvas = wrCanvasScreenRect(size);
      // scale=min(900/390, 1200/844)=1.4218, 캔버스 높이=844*1.4218≈1200.0 —
      // 화면 높이와 정확히 일치, 좌우에만 띠(172.7px씩).
      expect(canvas.height, closeTo(1200.0, 0.1));
      expect(canvas.left, closeTo(172.75, 0.1));

      final path = wrBandsPath(size, canvas);
      for (final p in [
        canvas.center,
        canvas.topLeft + const Offset(5, 5),
        canvas.bottomRight - const Offset(5, 5),
      ]) {
        expect(path.contains(p), isFalse, reason: '캔버스 내부는 제외되어야 함: $p');
      }
      for (final p in [
        const Offset(50, 600),
        const Offset(850, 600),
      ]) {
        expect(path.contains(p), isTrue, reason: '좌우 띠는 포함되어야 함: $p');
      }
    });
  });

  test('evenOdd 규칙 자체 확인 — fillType 누락 시 회귀 방지', () {
    // wrBandsPath가 PathFillType.evenOdd를 쓰지 않으면(nonZero 기본값) 두
    // addRect가 같은 방향으로 감겨 "구멍"이 아니라 "합집합"이 되어 캔버스
    // 내부도 포함되어 버린다 — 이 회귀를 직접 잡는다.
    const size = Size(900, 1200);
    final canvas = wrCanvasScreenRect(size, contentHeight: 800);
    final path = wrBandsPath(size, canvas);
    // Path 생성 시 fillType을 명시했는지 직접 확인(evenOdd여야 함).
    expect(path.fillType, ui.PathFillType.evenOdd);
  });
}
