// [정통종합사주 · 도완녀 리포트 PDF] element_dictionary.dart 검증.
import 'package:flutter_app/features/premium_saju/domain/engines/element_dictionary.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('kElementDictionary', () {
    test('5개 오행 전부 등록되어 있다', () {
      for (final el in ['목', '화', '토', '금', '수']) {
        expect(kElementDictionary.containsKey(el), isTrue, reason: el);
      }
    });

    test('각 항목은 업종 4개, 색 스와치 2개, 숫자 2개를 갖는다', () {
      for (final entry in kElementDictionary.values) {
        expect(entry.industries, hasLength(4));
        expect(entry.swatchColors, hasLength(2));
        expect(entry.numbers, hasLength(2));
        expect(entry.snack, isNotEmpty);
        expect(entry.tea, isNotEmpty);
        expect(entry.spice, isNotEmpty);
        expect(entry.habit, isNotEmpty);
      }
    });
  });

  group('daymasterImageOfElement', () {
    test('목→甲(큰 나무) 설명을 반환한다', () {
      expect(daymasterImageOfElement('목'), '큰 나무');
    });

    test('화→丙(태양) 설명을 반환한다', () {
      expect(daymasterImageOfElement('화'), '태양');
    });

    test('알 수 없는 오행이면 null을 반환한다', () {
      expect(daymasterImageOfElement('없는원소'), isNull);
    });
  });

  group('kDayStemImage', () {
    test('10개 일간 전부에 상징 설명이 있다', () {
      for (final stem in ['甲', '乙', '丙', '丁', '戊', '己', '庚', '辛', '壬', '癸']) {
        expect(kDayStemImage.containsKey(stem), isTrue, reason: stem);
        expect(kDayStemImage[stem], isNotEmpty);
      }
    });
  });
}
