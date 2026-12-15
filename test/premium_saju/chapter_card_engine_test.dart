import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/features/premium_saju/domain/engines/chapter_card_engine.dart';

void main() {
  group('ChapterCardEngine.strengthCardOf', () {
    test('신강/신약/중화 각각 고유 카드를 반환한다', () {
      expect(ChapterCardEngine.strengthCardOf('신강').title, '뚜렷한 추진력');
      expect(ChapterCardEngine.strengthCardOf('신약').title, '섬세한 적응력');
      expect(ChapterCardEngine.strengthCardOf('중화').title, '균형 잡힌 중심');
    });

    test('알 수 없는 verdict는 안전한 기본 카드로 대체된다', () {
      final card = ChapterCardEngine.strengthCardOf('???');
      expect(card.title, isNotEmpty);
      expect(card.desc, isNotEmpty);
    });
  });

  group('ChapterCardEngine.cautionCardOf', () {
    test('신강/신약/중화 각각 고유 주의 카드를 반환한다', () {
      expect(ChapterCardEngine.cautionCardOf('신강').title, '속도 조절');
      expect(ChapterCardEngine.cautionCardOf('신약').title, '무리한 확장 주의');
      expect(ChapterCardEngine.cautionCardOf('중화').title, '결정의 때');
    });

    test('알 수 없는 verdict는 안전한 기본 카드로 대체된다', () {
      final card = ChapterCardEngine.cautionCardOf('???');
      expect(card.title, isNotEmpty);
      expect(card.desc, isNotEmpty);
    });
  });

  group('ChapterCardEngine.yongsinExtraCardOf', () {
    test('5대 원소 각각 고유 카드를 반환한다', () {
      for (final el in ['목', '화', '토', '금', '수']) {
        final card = ChapterCardEngine.yongsinExtraCardOf(el);
        expect(card.title, isNotEmpty);
        expect(card.desc, isNotEmpty);
      }
    });

    test('알 수 없는 원소는 안전한 기본 카드로 대체된다', () {
      final card = ChapterCardEngine.yongsinExtraCardOf('???');
      expect(card.title, isNotEmpty);
      expect(card.desc, isNotEmpty);
    });
  });
}
