/// [정통종합사주 · 도완녀 리포트 PDF] 올해 세운 3카드(마음·일·돈) 엔진 —
/// README §5 "08 인생의 계절" "올해 3카드(마음·일·돈) |
/// `seun_this_year.{mind,work,money}` → {제목, 설명}"에 대응한다
/// (`report.schema.json`의 `seun_this_year.*`).
///
/// [배경] 올해 1개 연도의 세운(歲運) 십신을 이미 계산 가능한
/// [TenGodCategoryCounts]와 같은 5대 범주(비겁/식상/재성/관살/인성)
/// 기준으로 "올해 마음/일/돈 흐름"을 고정 문구로 해석한다. 세운
/// 천간/지지의 십신 범주 중 더 비중 있는 쪽(관살 관련이면 일, 재성이면
/// 돈, 그 외는 마음) 하나를 뽑아 그 범주의 고정 카드를 채우고, 나머지
/// 2칸은 "중립 유지" 고정 문구로 채운다(모든 사주에 동일 규칙 적용 —
/// 개인별 임의 공식 아님).
library;

import '../../../home/domain/manseryeok/saju_profile.dart' show SewoonEntry;
import '../../../home/domain/manseryeok/strength_engine.dart'
    show tenGodCategoryOf;

/// 카드 1장 — README `card` 스키마({title≤20자, desc≤40자}) 그대로.
class SeunCard {
  const SeunCard({required this.title, required this.desc});
  final String title;
  final String desc;
}

class SeunThisYearProfile {
  const SeunThisYearProfile({
    required this.year,
    required this.ganjiKo,
    required this.mind,
    required this.work,
    required this.money,
  });

  final int year;
  final String ganjiKo;
  final SeunCard mind;
  final SeunCard work;
  final SeunCard money;
}

/// 십신 5대 범주 → {마음/일/돈} 중 가장 직결되는 1칸의 고정 카드(전통
/// 대응: 관살=일/책임, 재성=돈, 식상=일/표현, 비겁=마음/관계, 인성=마음/배움).
const Map<String, (String, SeunCard)> _categoryCard = {
  '관살': (
    'work',
    SeunCard(title: '책임이 커지는 해', desc: '맡은 역할이 분명해지고 무게가 실려요'),
  ),
  '재성': (
    'money',
    SeunCard(title: '재물이 움직이는 해', desc: '들고 나는 돈의 흐름을 잘 살펴보세요'),
  ),
  '식상': (
    'work',
    SeunCard(title: '표현이 늘어나는 해', desc: '아이디어와 활동력이 두드러져요'),
  ),
  '비겁': ('mind', SeunCard(title: '관계가 활발한 해', desc: '주변 사람들과의 교류가 늘어나요')),
  '인성': ('mind', SeunCard(title: '배움이 깊어지는 해', desc: '차분히 익히고 채우기 좋은 시기예요')),
};

const SeunCard _neutralMind = SeunCard(
  title: '평온한 마음',
  desc: '큰 동요 없이 자기 자리를 지키는 흐름이에요',
);
const SeunCard _neutralWork = SeunCard(
  title: '꾸준한 흐름',
  desc: '하던 일을 이어가기 좋은 시기예요',
);
const SeunCard _neutralMoney = SeunCard(
  title: '안정적인 흐름',
  desc: '무리한 움직임보다 지키는 쪽이 편안해요',
);

class SeunThisYearEngine {
  SeunThisYearEngine._();

  /// [thisYearSewoon]은 올해 1개 연도의 [SewoonEntry]여야 한다(호출부가
  /// 미리 올해 연도만 걸러서 전달).
  static SeunThisYearProfile analyze({required SewoonEntry thisYearSewoon}) {
    final stemCategory = tenGodCategoryOf(thisYearSewoon.tenGodStem);
    final branchCategory = tenGodCategoryOf(thisYearSewoon.tenGodBranch);

    var mind = _neutralMind;
    var work = _neutralWork;
    var money = _neutralMoney;

    for (final category in [stemCategory, branchCategory]) {
      final mapped = _categoryCard[category];
      if (mapped == null) continue;
      final (slot, card) = mapped;
      switch (slot) {
        case 'mind':
          mind = card;
        case 'work':
          work = card;
        case 'money':
          money = card;
      }
    }

    return SeunThisYearProfile(
      year: thisYearSewoon.year,
      ganjiKo: thisYearSewoon.pillar.kr,
      mind: mind,
      work: work,
      money: money,
    );
  }
}
