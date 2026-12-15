// [정통종합사주 · 도완녀 리포트 PDF] health_engine.dart 검증.
import 'package:flutter_app/features/premium_saju/domain/engines/health_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HealthEngine.analyze — birth.season', () {
    test('월지 寅(봄)이면 season은 "봄"이다', () {
      final profile = HealthEngine.analyze(
        monthBranchHanja: '寅',
        hiddenStemWeighted: const {'목': 1, '화': 1, '토': 1, '금': 1, '수': 1},
        yongsinElement: '목',
      );
      expect(profile.season, '봄');
    });

    test('월지 辰(환절기)이면 season에 "환절기"가 포함된다', () {
      final profile = HealthEngine.analyze(
        monthBranchHanja: '辰',
        hiddenStemWeighted: const {'목': 1, '화': 1, '토': 1, '금': 1, '수': 1},
        yongsinElement: '목',
      );
      expect(profile.season, contains('환절기'));
    });
  });

  group('HealthEngine.analyze — 저울(heavy/light)', () {
    test('가중치 상위 2개와 최하위 1개가 올바르게 뽑힌다', () {
      final profile = HealthEngine.analyze(
        monthBranchHanja: '寅',
        hiddenStemWeighted: const {
          '목': 1.0,
          '화': 0.5,
          '토': 3.5,
          '금': 1.5,
          '수': 3.0,
        },
        yongsinElement: '목',
      );
      expect(profile.heavyElements.length, 2);
      expect(profile.heavyElements[0].element, '토'); // 최댓값(3.5).
      expect(profile.heavyElements[1].element, '수'); // 2위(3.0).
      expect(profile.lightElement.element, '화'); // 최솟값(0.5).
    });
  });

  group('HealthEngine.analyze — foods(용신 원소 사전 재사용)', () {
    test('용신이 목이면 element_dictionary의 목 snack/tea/spice/habit이 4칸으로 나온다', () {
      final profile = HealthEngine.analyze(
        monthBranchHanja: '寅',
        hiddenStemWeighted: const {'목': 1, '화': 1, '토': 1, '금': 1, '수': 1},
        yongsinElement: '목',
      );
      expect(profile.foods, hasLength(4));
      expect(profile.foods.map((c) => c.title), [
        '간식',
        '차',
        '양념',
        '습관',
      ]);
      expect(profile.foods.first.desc, '푸른 과일(키위 등)');
    });

    test('알 수 없는 용신 원소면 foods는 빈 리스트로 안전하게 처리된다', () {
      final profile = HealthEngine.analyze(
        monthBranchHanja: '寅',
        hiddenStemWeighted: const {'목': 1, '화': 1, '토': 1, '금': 1, '수': 1},
        yongsinElement: '없는원소',
      );
      expect(profile.foods, isEmpty);
    });
  });

  group('HealthEngine.analyze — routines(체크리스트 3개 고정)', () {
    test('오행 5종 모두에 체크리스트 3개가 존재한다', () {
      for (final el in ['목', '화', '토', '금', '수']) {
        final profile = HealthEngine.analyze(
          monthBranchHanja: '寅',
          hiddenStemWeighted: const {'목': 1, '화': 1, '토': 1, '금': 1, '수': 1},
          yongsinElement: el,
        );
        expect(profile.routines, hasLength(3), reason: '원소=$el');
      }
    });

    test('알 수 없는 용신 원소면 routines는 빈 리스트다', () {
      final profile = HealthEngine.analyze(
        monthBranchHanja: '寅',
        hiddenStemWeighted: const {'목': 1, '화': 1, '토': 1, '금': 1, '수': 1},
        yongsinElement: '없는원소',
      );
      expect(profile.routines, isEmpty);
    });
  });
}
