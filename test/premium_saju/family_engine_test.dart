// [정통종합사주 · 도완녀 리포트 PDF] family_engine.dart 검증.
import 'package:flutter_app/features/premium_saju/domain/engines/family_engine.dart';
import 'package:flutter_app/features/premium_saju/domain/engines/ten_god_category_counts.dart';
import 'package:flutter_test/flutter_test.dart';

TenGodCategoryCounts _counts({
  int siksang = 0,
  int bigeop = 0,
  int inseong = 0,
}) {
  return TenGodCategoryCounts(
    counts: {'비겁': bigeop, '식상': siksang, '재성': 0, '관살': 0, '인성': inseong},
    jeongjaeCount: 0,
    pyeonjaeCount: 0,
  );
}

void main() {
  group('FamilyEngine.analyze', () {
    test('식상 2개 이상이면 자녀 카드는 "활발한 인연"이다', () {
      final profile = FamilyEngine.analyze(tenGodCounts: _counts(siksang: 2));
      expect(profile.children.title, '활발한 인연');
    });

    test('식상 1개면 자녀 카드는 "안정적인 인연"이다', () {
      final profile = FamilyEngine.analyze(tenGodCounts: _counts(siksang: 1));
      expect(profile.children.title, '안정적인 인연');
    });

    test('식상 0개면 자녀 카드는 "천천히 쌓는 인연"이다', () {
      final profile = FamilyEngine.analyze(tenGodCounts: _counts(siksang: 0));
      expect(profile.children.title, '천천히 쌓는 인연');
    });

    test('비겁 개수에 따라 형제 카드가 달라진다', () {
      expect(
        FamilyEngine.analyze(tenGodCounts: _counts(bigeop: 2)).siblings.title,
        '활발한 인연',
      );
      expect(
        FamilyEngine.analyze(tenGodCounts: _counts(bigeop: 1)).siblings.title,
        '든든한 인연',
      );
      expect(
        FamilyEngine.analyze(tenGodCounts: _counts(bigeop: 0)).siblings.title,
        '독립적인 인연',
      );
    });

    test('인성 개수에 따라 부모 카드가 달라진다', () {
      expect(
        FamilyEngine.analyze(tenGodCounts: _counts(inseong: 2)).parents.title,
        '배움이 많은 통로',
      );
      expect(
        FamilyEngine.analyze(tenGodCounts: _counts(inseong: 1)).parents.title,
        '든든한 통로',
      );
      expect(
        FamilyEngine.analyze(tenGodCounts: _counts(inseong: 0)).parents.title,
        '자수성가형',
      );
    });

    test('모든 카드의 title/desc는 비어있지 않다(README 20/30자 카드 요건)', () {
      final profile = FamilyEngine.analyze(
        tenGodCounts: _counts(siksang: 1, bigeop: 1, inseong: 1),
      );
      for (final card in [profile.children, profile.siblings, profile.parents]) {
        expect(card.title, isNotEmpty);
        expect(card.desc, isNotEmpty);
      }
    });
  });
}
