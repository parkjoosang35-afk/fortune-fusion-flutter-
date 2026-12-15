/// [정통종합사주 · 도완녀 리포트 PDF] 9개 챕터별 인포그래픽 조합.
///
/// README §5의 챕터별 매핑 테이블과 `infographics.js`의 시안 레이아웃을
/// [DowanyeoInfographics] primitives + [PremiumSajuReportData] 실제 값으로
/// 연결한다. 이 파일은 새 산식을 정의하지 않는다 — 오직 이미 계산된 엔진
/// 값을 올바른 위젯에 배선(wiring)하는 역할만 한다(사용자 지시: "엔진
/// 데이터를 만들면 된다 — 숨기지 말고 그대로 연결").
///
/// 각 `chapterN()` 메서드는 해당 챕터의 "본문 텍스트 뒤에 덧붙일" 위젯
/// 목록을 반환한다 — [DowanyeoPdfBuilder]가 `pw.MultiPage.build()`의
/// 콘텐츠 리스트 끝에 그대로 이어 붙인다.
library;

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../home/domain/manseryeok/saju_profile.dart' show DaewoonEntry;
import '../../home/domain/manseryeok/strength_engine.dart'
    show tenGodCategoryOf;
import '../domain/premium_saju_report_data.dart'
    show DaeunWithFavor, PremiumSajuReportData, birthSeasonOf;
import '../domain/engines/element_dictionary.dart' show kElementDictionary;
import '../presentation/premium_saju_theme.dart' show kPremiumSajuFiveElements;
import 'dowanyeo_pdf_infographics.dart';

/// 9개 챕터 인포그래픽 조립기 — [DowanyeoPdfBuilder]가 1회 생성해
/// 챕터 루프에서 번호별로 호출한다.
class DowanyeoPdfChapters {
  DowanyeoPdfChapters({
    required this.ig,
    required this.data,
    required this.timeKnown,
    int? asOfYear,
  }) : asOfYear = asOfYear ?? DateTime.now().year;

  final DowanyeoInfographics ig;
  final PremiumSajuReportData data;

  /// README §5 "02" "시간 미상→'시간 미상' 점선 테두리" — 시주 카드 처리에
  /// 쓰인다([PremiumSajuState.timeKnown]을 호출부가 그대로 전달).
  final bool timeKnown;

  /// 연표/달력류(04/05/06/08) 계산 기준 "현재 연도"(기본값: 오늘).
  final int asOfYear;

  /// [daewoon] 중 "현재" 대운의 인덱스 — 시작 연도가 [asOfYear] 이하인
  /// 것 중 가장 늦은 것(없으면 0).
  int _currentDaewoonIndex(List<DaeunWithFavor> daewoon) {
    var idx = 0;
    for (var i = 0; i < daewoon.length; i++) {
      if (daewoon[i].entry.startYear <= asOfYear) idx = i;
    }
    return idx;
  }

  /// 십신 5대 범주 기준 대운 테마 문구 — [daewoonThemePhraseOf]가 모르는
  /// 범주면(이론상 없음) 일반 문구로 안전 폴백한다.
  String _themePhraseOf(DaewoonEntry entry) {
    final category = tenGodCategoryOf(entry.tenGodStem);
    return daewoonThemePhraseOf(category) ?? '흐름이 이어지는 10년';
  }

  // ────────────────────────────────────────────────────────────────────
  // 01 · 여는 글 — 한 그루 나무로 보는 네 기둥
  // ────────────────────────────────────────────────────────────────────
  List<pw.Widget> chapter1() {
    final p = data.profile.pillarsByPosition;
    final rows = <(String, String, String, bool)>[
      ('열매', '시주', timeKnown ? p['hour']!.kr : '시간 미상', !timeKnown),
      ('꽃 · 나', '일주', p['day']!.kr, false),
      ('줄기', '월주', p['month']!.kr, false),
      ('뿌리', '연주', p['year']!.kr, false),
    ];
    return [
      ig.wrap(
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            ig.head('한 그루 나무로 보는 네 기둥', '뿌리에서 열매까지, 아래에서 위로 자라요'),
            for (final r in rows) ...[
              pw.Container(
                margin: const pw.EdgeInsets.only(bottom: 6),
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: pw.BoxDecoration(
                  color: PdfColors.white,
                  border: pw.Border.all(
                    color: r.$4 ? PdfColors.grey400 : PdfColors.grey300,
                    width: r.$4 ? 1.1 : 0.8,
                    style: r.$4 ? pw.BorderStyle.dashed : pw.BorderStyle.solid,
                  ),
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Row(
                  children: [
                    pw.SizedBox(
                      width: 52,
                      child: pw.Text(
                        r.$1,
                        style: pw.TextStyle(
                          font: ig.bodyBold,
                          fontSize: 10,
                          color: ig.palette.goldText,
                        ),
                      ),
                    ),
                    pw.SizedBox(
                      width: 60,
                      child: pw.Text(
                        r.$3,
                        style: pw.TextStyle(
                          font: ig.bodyBold,
                          fontSize: 13,
                          color: r.$4
                              ? ig.palette.mutedInk
                              : ig.palette.ink,
                        ),
                      ),
                    ),
                    pw.Expanded(
                      child: pw.Text(
                        r.$2,
                        style: pw.TextStyle(
                          font: ig.body,
                          fontSize: 9,
                          color: ig.palette.mutedInk,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            pw.SizedBox(height: 10),
            ig.numberedSteps(const [
              ('정보예요', '여덟 글자는 선생님을 규정하는 표지가 아니라 이해를 돕는 정보예요'),
              ('흐름이에요', '물결의 방향을 알아도, 배를 어디로 움직일지는 선생님이 정해요'),
              ('한 문장부터', '모든 답을 한 번에 찾지 말고, 마음에 남는 한 문장부터 품어 보세요'),
            ]),
          ],
        ),
      ),
    ];
  }

  // ────────────────────────────────────────────────────────────────────
  // 02 · 선생님은 이런 분입니다 — 10년 문턱 고리
  // ────────────────────────────────────────────────────────────────────
  List<pw.Widget> chapter2() {
    final daewoon = data.daewoonWithFavor;
    if (daewoon.isEmpty) return const [];
    final curIdx = _currentDaewoonIndex(daewoon);
    final from = (curIdx - 4).clamp(0, daewoon.length - 1);
    final to = (curIdx + 2).clamp(0, daewoon.length - 1);
    final ring = <TimelinePoint>[
      for (var i = from; i <= to; i++)
        TimelinePoint(
          year: daewoon[i].entry.startYear,
          emphasis: i == curIdx
              ? TimelineEmphasis.now
              : i < curIdx
              ? TimelineEmphasis.past
              : TimelineEmphasis.future,
        ),
    ];
    final current = daewoon[curIdx].entry;
    final dayStemHanja = data.profile.dayStemHanja;
    return [
      // 본문 보완 인포그래픽("daymaster.image + daymaster.keywords[]",
      // 챕터 2 첫 문단 앞) — 일간 상징 그림 + 키워드 배지.
      if (data.daymasterImage.isNotEmpty && data.daymasterKeywords.isNotEmpty)
        ig.wrap(
          ig.daymasterSymbolCard(
            dayStemHanja: dayStemHanja,
            imageLabel: data.daymasterImage,
            keywords: data.daymasterKeywords,
            caption: '선생님의 타고난 기운을 상징으로 먼저 살펴봐요',
          ),
        ),
      ig.wrap(
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            ig.head('돌고 도는 10년의 고리', '노란 점이 지금, 금빛 점이 앞으로 올 문턱이에요'),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                ig.ringSvg(ring),
                pw.SizedBox(width: 16),
                pw.Expanded(
                  child: ig.nowBar(
                    '<b>${current.startYear}년부터 10년 · ${current.pillar.kr}</b>',
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 10),
            ig.grid([
              ig.cardOf(
                data.strengthCard.title,
                data.strengthCard.desc,
                warm: true,
              ),
              ig.cardOf(data.cautionCard.title, data.cautionCard.desc),
            ]),
          ],
        ),
      ),
    ];
  }

  // ────────────────────────────────────────────────────────────────────
  // 03 · 선생님 안의 다섯 기운 — 오행 막대그래프 + 오각형 순환도
  // ────────────────────────────────────────────────────────────────────
  List<pw.Widget> chapter3() {
    const order = ['목', '화', '토', '금', '수'];
    final fe = data.profile.fiveElements;
    if (fe == null) return const [];
    final weighted = fe.hiddenStemCount;
    final count = fe.totalCount;
    final yongsin = data.profile.yongsin;
    String? badgeOf(String el) {
      if (weighted.isEmpty) return null;
      final maxEl = weighted.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
      final minEl = weighted.entries.reduce((a, b) => a.value <= b.value ? a : b).key;
      if (el == maxEl) return '가장 많음';
      if (el == minEl) return '가장 부족';
      return null;
    }

    final dictYong = yongsin != null ? kElementDictionary[yongsin.yongsin] : null;
    final dictHee = yongsin != null ? kElementDictionary[yongsin.heesin] : null;

    return [
      ig.wrap(
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            ig.head('선생님 안의 다섯 기운', '막대 = 무게를 반영한 값 · 작은 숫자 = 드러난 개수'),
            ig.ohangBarChart(
              order: order,
              weighted: weighted,
              count: count,
              elementColors: kPremiumSajuFiveElements,
              badgeOf: badgeOf,
            ),
            pw.SizedBox(height: 12),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                ig.pentaSvg(weighted, kPremiumSajuFiveElements),
                pw.SizedBox(width: 12),
                pw.Expanded(
                  child: ig.grid([
                    if (dictYong != null)
                      ig.card(
                        k: '채우면 좋은 기운',
                        v: '${kElementKoreanName[dictYong.element] ?? dictYong.element} · ${dictYong.colorNames}',
                        d: dictYong.foodSummary,
                        warm: true,
                      ),
                    if (dictHee != null)
                      ig.card(
                        k: '곁에서 돕는 기운',
                        v: kElementKoreanName[dictHee.element] ?? dictHee.element,
                        d: dictHee.foodSummary,
                      ),
                  ], columns: 1),
                ),
              ],
            ),
          ],
        ),
      ),
    ];
  }

  // ────────────────────────────────────────────────────────────────────
  // 04 · 돈 이야기 — 재물 지도
  // ────────────────────────────────────────────────────────────────────
  List<pw.Widget> chapter4() {
    final w = data.wealth;
    final daewoon = data.daewoonWithFavor;
    final curIdx = daewoon.isEmpty ? -1 : _currentDaewoonIndex(daewoon);
    final timeline = <TimelinePoint>[
      if (curIdx >= 0)
        TimelinePoint(
          year: daewoon[curIdx].entry.startYear,
          label: '${daewoon[curIdx].entry.pillar.kr} 시작',
          emphasis: TimelineEmphasis.now,
        ),
      for (final y in w.realestateYears)
        TimelinePoint(year: y, label: '검토', emphasis: TimelineEmphasis.future),
    ];
    return [
      ig.wrap(
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            ig.head('선생님의 재물 지도', '정재 · 편재의 비율로 보는 돈의 모습'),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                ig.donutSvg(
                  a: w.jeongjaeCount,
                  b: w.pyeonjaeCount,
                  colorA: const PdfColor.fromInt(0xFFB38B3E),
                  colorB: const PdfColor.fromInt(0xFFC2553F),
                  centerBig: '${w.jeongjaeCount} : ${w.pyeonjaeCount}',
                  centerSmall: '돈의 모습',
                ),
                pw.SizedBox(width: 16),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        '정재 ${w.jeongjaeCount} · 차곡차곡 쌓는 돈',
                        style: pw.TextStyle(
                          font: ig.bodyBold,
                          fontSize: 10,
                          color: ig.palette.ink,
                        ),
                      ),
                      pw.SizedBox(height: 3),
                      pw.Text(
                        '편재 ${w.pyeonjaeCount} · 크게 들어왔다 움직이는 돈',
                        style: pw.TextStyle(
                          font: ig.bodyBold,
                          fontSize: 10,
                          color: ig.palette.ink,
                        ),
                      ),
                      pw.SizedBox(height: 8),
                      ig.gaugeBar(
                        value: w.investAggressiveness,
                        leftLabel: '안정형',
                        rightLabel: '공격형',
                        caption: w.investType,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (timeline.length > 1) ...[
              pw.SizedBox(height: 12),
              pw.Text(
                '집과 땅 매매를 검토해 볼 시기',
                style: pw.TextStyle(
                  font: ig.bodyBold,
                  fontSize: 10,
                  color: ig.palette.goldText,
                ),
              ),
              pw.SizedBox(height: 6),
              ig.timeline(timeline),
            ],
            pw.SizedBox(height: 10),
            ig.badgeRow(w.cautions),
            pw.SizedBox(height: 6),
            ig.badgeRow(w.tips, ok: true),
          ],
        ),
      ),
      // 본문 보완 인포그래픽("wealth.structure", "wealth.grade",
      // "wealth.combo" → 3칸 카드).
      ig.wrap(
        ig.wealthStructureCards(
          structure: w.structure,
          grade: w.grade,
          combo: w.combo,
        ),
      ),
      // 본문 보완 인포그래픽("wealth.saving_type" → 3칸 카드).
      ig.wrap(ig.savingTypeCards(w.savingType)),
    ];
  }

  // ────────────────────────────────────────────────────────────────────
  // 05 · 일 이야기 — 일의 길
  // ────────────────────────────────────────────────────────────────────
  List<pw.Widget> chapter5() {
    final c = data.career;
    final dayStemHanja = data.profile.dayStemHanja;
    final steps = c.pathDescription
        .split('→')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    return [
      ig.wrap(
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            ig.head('빛이 나는 일의 조합', '기본 축과 보완 분야를 함께 살펴요'),
            ig.pathSteps(steps),
            pw.SizedBox(height: 14),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        '기본 축',
                        style: pw.TextStyle(
                          font: ig.bodyBold,
                          fontSize: 9,
                          color: ig.palette.goldText,
                        ),
                      ),
                      pw.SizedBox(height: 6),
                      ig.badgeRow(c.baseIndustries, ok: true),
                    ],
                  ),
                ),
                pw.SizedBox(width: 12),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        '보완 분야',
                        style: pw.TextStyle(
                          font: ig.bodyBold,
                          fontSize: 9,
                          color: ig.palette.goldText,
                        ),
                      ),
                      pw.SizedBox(height: 6),
                      ig.badgeRow(c.supplementIndustries),
                    ],
                  ),
                ),
              ],
            ),
            if (c.moveYears.isNotEmpty) ...[
              pw.SizedBox(height: 14),
              pw.Text(
                '이직 · 이동을 살펴볼 해',
                style: pw.TextStyle(
                  font: ig.bodyBold,
                  fontSize: 10,
                  color: ig.palette.goldText,
                ),
              ),
              pw.SizedBox(height: 6),
              ig.yearGrid(
                asOfYear,
                asOfYear + 20,
                c.moveYears,
                [asOfYear],
                cols: 7,
              ),
            ],
          ],
        ),
      ),
      // 본문 보완 인포그래픽("career.work_style[]" + "daymaster.image" →
      // 역할 3칸 + 일간 상징 배지).
      if (c.workStyle.isNotEmpty) ...[
        ig.wrap(ig.workStyleCards(c.workStyle)),
        if (data.daymasterImage.isNotEmpty)
          ig.wrap(
            ig.daymasterSymbolCard(
              dayStemHanja: dayStemHanja,
              imageLabel: data.daymasterImage,
              keywords: data.daymasterKeywords,
              caption: '안정된 조직에서 능력을 발휘해요',
            ),
          ),
      ],
    ];
  }

  // ────────────────────────────────────────────────────────────────────
  // 06 · 사람과 사랑 이야기 — 인연
  // ────────────────────────────────────────────────────────────────────
  List<pw.Widget> chapter6() {
    final love = data.love;
    final family = data.family;
    final daewoon = data.daewoonWithFavor;
    final bandLabels = <String>[
      for (final d in daewoon)
        if (d.entry.startYear >= asOfYear - 9 &&
            d.entry.startYear <= asOfYear + 20)
          '${d.entry.pillar.kr}의 10년',
    ];
    return [
      ig.wrap(
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            ig.head('스무 해의 인연 달력', '강조 칸 = 인연이 한층 또렷해지는 해'),
            if (bandLabels.isNotEmpty) ...[
              pw.Wrap(
                spacing: 10,
                children: [
                  for (final l in bandLabels)
                    pw.Text(
                      l,
                      style: pw.TextStyle(
                        font: ig.bodyBold,
                        fontSize: 9,
                        color: ig.palette.goldText,
                      ),
                    ),
                ],
              ),
              pw.SizedBox(height: 6),
            ],
            if (love.highlightYears.isNotEmpty)
              ig.yearGrid(
                asOfYear,
                asOfYear + 19,
                love.highlightYears,
                [asOfYear],
                cols: 10,
                markColor: const PdfColor.fromInt(0xFFF0A9BC),
              )
            else
              pw.Text(
                '현재 시점 기준 향후 20년 내 뚜렷한 인연의 해는 계산되지 않았어요.',
                style: pw.TextStyle(
                  font: ig.body,
                  fontSize: 9,
                  color: ig.palette.mutedInk,
                ),
              ),
            pw.SizedBox(height: 12),
            ig.grid([
              ig.cardOf(love.spouse.title, love.spouse.desc, warm: true),
              ig.cardOf(family.children.title, family.children.desc),
              ig.cardOf(family.siblings.title, family.siblings.desc),
              ig.cardOf(family.parents.title, family.parents.desc),
            ]),
          ],
        ),
      ),
    ];
  }

  // ────────────────────────────────────────────────────────────────────
  // 07 · 몸 이야기
  // ────────────────────────────────────────────────────────────────────
  List<pw.Widget> chapter7() {
    final h = data.health;
    final season = h.season.isNotEmpty ? h.season : birthSeasonOf(data.profile);
    return [
      ig.wrap(
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            ig.head('태어난 계절과 몸을 다스리는 습관'),
            ig.seasonRow(season),
            pw.SizedBox(height: 12),
            if (h.heavyElements.isNotEmpty)
              ig.seesawSvg(h.heavyElements, h.lightElement, kPremiumSajuFiveElements),
            pw.SizedBox(height: 12),
            if (h.foods.isNotEmpty) ...[
              pw.Text(
                '식탁에 더해 보면 좋은 것',
                style: pw.TextStyle(
                  font: ig.bodyBold,
                  fontSize: 10,
                  color: ig.palette.goldText,
                ),
              ),
              pw.SizedBox(height: 6),
              ig.grid(
                [for (final f in h.foods) ig.cardOf(f.title, f.desc)],
                columns: 2,
              ),
              pw.SizedBox(height: 12),
            ],
            if (h.routines.isNotEmpty)
              ig.checklist([for (final r in h.routines) (r.title, r.desc)]),
            ig.note(kHealthDisclaimer),
          ],
        ),
      ),
    ];
  }

  // ────────────────────────────────────────────────────────────────────
  // 08 · 인생의 계절
  // ────────────────────────────────────────────────────────────────────
  List<pw.Widget> chapter8() {
    final daewoon = data.daewoonWithFavor;
    if (daewoon.isEmpty) return const [];
    final eight = daewoon.take(8).toList();
    final curIdx = _currentDaewoonIndex(eight);
    final seun = data.seunThisYear;
    return [
      ig.wrap(
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            ig.head('여덟 번의 인생 계절', '금빛 = 지금 · 힘이 가장 잘 살아나는 흐름'),
            ig.daeunBoxGrid(
              eight,
              currentIndex: curIdx,
              themeOf: (e) => _themePhraseOf(e.entry),
            ),
            if (data.hasMeaningfulFavorSignal) ...[
              pw.SizedBox(height: 14),
              ig.curveSvg(eight, currentIndex: curIdx),
            ],
            if (seun != null) ...[
              pw.SizedBox(height: 14),
              pw.Text(
                '${seun.year}년 ${seun.ganjiKo} · 올해의 세 가지',
                style: pw.TextStyle(
                  font: ig.bodyBold,
                  fontSize: 10,
                  color: ig.palette.goldText,
                ),
              ),
              pw.SizedBox(height: 6),
              ig.grid([
                ig.card(k: '마음', v: seun.mind.title, d: seun.mind.desc, warm: true),
                ig.card(k: '일', v: seun.work.title, d: seun.work.desc),
                ig.card(k: '돈', v: seun.money.title, d: seun.money.desc),
              ], columns: 3),
            ],
          ],
        ),
      ),
    ];
  }

  // ────────────────────────────────────────────────────────────────────
  // 09 · 도완녀의 살림 처방 · 마지막 당부
  // ────────────────────────────────────────────────────────────────────
  List<pw.Widget> chapter9(String name) {
    final yongsin = data.profile.yongsin;
    if (yongsin == null) return const [];
    final dict = kElementDictionary[yongsin.yongsin];
    if (dict == null) return const [];
    final numbersText = dict.numbers.join(' · ');
    final extra = data.yongsinExtraCard;

    return [
      ig.wrap(
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            ig.head(
              '도완녀의 살림 처방 · ${kElementKoreanName[dict.element] ?? dict.element}의 기운을 들이는 법',
            ),
            ig.grid([
              ig.elementCard(
                k: '색',
                swatches: dict.swatchColors,
                v: dict.colorNames,
                d: '손수건 · 컵 같은 소품 하나',
              ),
              ig.card(
                k: '방향',
                v: dict.direction,
                d: '일을 시작할 때 그쪽을 향해',
              ),
              ig.card(
                k: '숫자',
                v: numbersText,
                d: '중요한 날 마음을 가다듬는 작은 표시',
                fontSizeV: 16,
              ),
            ]),
            pw.SizedBox(height: 10),
            ig.nowBar(
              '<b>가장 중요한 처방</b> 다른 사람을 품는 그 품 안에, $name 님 자신도 넣어 주세요',
              tag: '처방',
            ),
            pw.SizedBox(height: 14),
            pw.Text(
              '오늘부터 하는 살림 처방 체크리스트',
              style: pw.TextStyle(
                font: ig.bodyBold,
                fontSize: 10,
                color: ig.palette.goldText,
              ),
            ),
            pw.SizedBox(height: 8),
            ig.checklist([
              ('따뜻한 색 소품', '${dict.colorNames} 손수건이나 컵'),
              ('그쪽 방향 향하기', '${dict.direction}쪽을 향해 일을 시작해요'),
              ('숫자 $numbersText', '중요한 날 마음을 가다듬는 표시'),
              ('차 한 잔', dict.tea),
              ('식탁 위 작은 변화', dict.foodSummary),
              (extra.title, extra.desc),
            ]),
          ],
        ),
      ),
    ];
  }
}
