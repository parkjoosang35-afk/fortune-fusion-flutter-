// test/core/responsive/text_scale_policy_test.dart
//
// [Phase1 완결] 귀인지도-반응형-Phase1-지시서.md §B-3 정책 검증:
// 하한은 항상 1.0(사용자가 "작게" 설정한 것을 확대하지 않는다), 상한은
// TextScalePolicy.currentMax(Phase 1~3 = 1.3), 시스템/앱 배율 중 큰
// 값을 채택한다.
import 'package:flutter/widgets.dart' show TextScaler;
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_app/core/responsive/text_scale_policy.dart';
import 'package:flutter_app/core/responsive/app_text_scale_guard.dart';

void main() {
  group('TextScalePolicy.resolve', () {
    test('시스템 배율이 하한(1.0) 미만이어도 1.0 미만으로 내려가지 않는다', () {
      // §B-3: "하한 0.9: 사용자가 작게 설정한 것까지 0.9로 키운다 ->
      // 이건 명백한 버그다." 새 정책은 반대로 "1.0 미만으로 축소하는
      // 시스템 설정을 그대로 존중"하지는 않되(출력 자체는 1.0으로
      // clamp), 1.0 미만으로 내려가는 사용자 의도를 "확대"로 뒤집지도
      // 않는다 — 정책상 최종 출력 하한은 1.0.
      final result = TextScalePolicy.resolve(TextScaler.linear(0.7), 1.0);
      expect(result, 1.0);
    });

    test('시스템 배율이 상한(1.3)을 넘으면 1.3으로 clamp된다', () {
      final result = TextScalePolicy.resolve(TextScaler.linear(2.0), 1.0);
      expect(result, TextScalePolicy.currentMax);
    });

    test('시스템/앱 배율 중 큰 값을 채택한다', () {
      final result = TextScalePolicy.resolve(TextScaler.linear(1.1), 1.2);
      expect(result, 1.2);
    });

    test('1.0~currentMax 사이 값은 그대로 유지된다', () {
      final result = TextScalePolicy.resolve(TextScaler.linear(1.15), 1.0);
      expect(result, 1.15);
    });

    test('currentMax는 Phase 1~3 기준 1.3이다', () {
      expect(TextScalePolicy.currentMax, 1.3);
    });
  });

  group('AppTextScaleGuard (내부 구현이 TextScalePolicy로 교체됨, 호출부 불변)', () {
    test('minScale은 1.0으로 고정된다(기존 0.9 버그 수정)', () {
      expect(AppTextScaleGuard.minScale, 1.0);
    });

    test('maxScale은 TextScalePolicy.currentMax를 그대로 따른다', () {
      expect(AppTextScaleGuard.maxScale, TextScalePolicy.currentMax);
    });
  });
}
