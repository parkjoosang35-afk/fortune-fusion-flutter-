/// [정통종합사주 · 도완녀 리포트 PDF] 인포그래픽 렌더링 — 디자인 핸드오프
/// `infographics.js`(SVG 도우미 + 9챕터 2종 시안)를 이 앱의 실제 데이터
/// ([PremiumSajuReportData])로 구동되는 Dart 위젯/SVG로 재구현한다.
///
/// [아키텍처 차이 — 중요] 원본 디자인(README §6)은 headless Chromium으로
/// HTML/CSS/SVG를 렌더하는 전제지만, 이 앱은 `pdf` 패키지(`pw.Document`)로
/// 네이티브 PDF를 직접 그린다. 따라서 `infographics.js`의 SVG 도우미
/// (ringSvg/pentaSvg/seesawSvg/curveSvg)는 좌표 수식은 그대로 가져오되,
/// **SVG 문자열을 실데이터로 만들어 `pw.SvgImage`로 삽입**하는 방식으로
/// 포팅한다(`pw.SvgImage`는 `customFontLookup`으로 한글 폰트를 그대로
/// 꽂을 수 있어 좌표 수식을 재구현하지 않고 1:1로 옮길 수 있다). 카드/
/// 그리드/체크리스트처럼 텍스트가 자유롭게 줄바꿈돼야 하는 요소는
/// `pw.Widget` 조합(Container/Row/Column/Wrap)으로 새로 짠다.
///
/// [절대 원칙] README §2 — 엔진이 계산하지 않은 값은 넣지 않는다(이
/// 리포트의 경우 "엔진 데이터를 만들면 된다"는 사용자 지시에 따라 모든
/// 가능한 값을 실제로 계산해 채웠으므로, 아래 "hide if empty" 분기는
/// 진짜로 데이터가 없는 극소수 경우에만 작동한다 — 예: 재성이 전혀 없어
/// 재물 비율이 0:0인 경우, 부동산 매매 적기 대운이 전혀 없는 경우).
library;

import 'dart:math' as math;

import 'package:flutter/material.dart' show Color;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:xml/xml.dart' show XmlDocument;

import '../domain/engines/chapter_card_engine.dart' show ChapterCard;
import '../domain/engines/health_engine.dart' show ElementWeight;
import '../domain/premium_saju_report_data.dart' show DaeunWithFavor;

/// 테마와 무관하게 항상 같은 색으로 그려지는 기능색(README §8 "강조
/// 노랑 #FFD23F") + 호출부가 이미 고른 테마 팔레트를 함께 담는 묶음.
class IgPalette {
  const IgPalette({
    required this.navy,
    required this.gold,
    required this.goldText,
    required this.ink,
    required this.paper,
    required this.mutedInk,
  });

  final PdfColor navy;
  final PdfColor gold;

  /// 작은 라벨용 짙은 금색 글자(README "금 글자 #9A7A1E").
  final PdfColor goldText;
  final PdfColor ink;
  final PdfColor paper;

  /// 설명(ig-d) 텍스트용 흐린 먹색.
  final PdfColor mutedInk;

  /// README "강조 노랑 #FFD23F" — 테마 무관 고정.
  static const PdfColor highlightYellow = PdfColor.fromInt(0xFFFFD23F);
}

/// 오행 1글자 → 고정 한글 이름(디자인 원본 `O` 배열 1번째 칸: 목=나무/
/// 화=불/토=흙/금=쇠/수=물).
const Map<String, String> kElementKoreanName = {
  '목': '나무',
  '화': '불',
  '토': '흙',
  '금': '쇠',
  '수': '물',
};

/// 십신 5대 범주 → "08 인생의 계절" 8칸 지도에 쓰는 짧은 대운 테마
/// 문구(고정 사전 — [SeunThisYearEngine]의 범주 대응과 같은 원리를
/// 10년 단위 대운에 적용한 것). 천간/지지 범주 중 더 "특징적인"(중립이
/// 아닌) 범주 하나를 골라 쓴다 — 관살=책임, 재성=재물, 식상=표현,
/// 비겁=관계, 인성=배움(README/SeunThisYearEngine과 동일 전통 대응표).
const Map<String, String> _daewoonThemePhrase = {
  '관살': '책임 확대기',
  '재성': '재물 확대기',
  '식상': '표현 활성기',
  '비겁': '관계 활성기',
  '인성': '배움 확충기',
};

/// README "몸 이야기" 하단 고정 고지(§2-④, 절대 생략 금지).
const String kHealthDisclaimer = '사주의 몸 이야기는 진단이 아닌 생활 참고예요. 불편이 계속되면 전문가와 상의하세요.';

/// SVG 안에 들어갈 한글 텍스트를 위해 XML 특수문자만 최소 이스케이프한다
/// (`pw.SvgImage`가 XML로 파싱하므로 `&`/`<`/`>`가 그대로 들어가면 실패).
String svgEsc(String s) =>
    s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');

String pdfColorHex(PdfColor c) =>
    '#${(c.toInt() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

String flutterColorHex(Color? c) {
  if (c == null) return '#999999';
  // ignore: deprecated_member_use
  final argb = c.value;
  return '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
}

/// 타임라인/링 1개 점의 강조 등급.
enum TimelineEmphasis { past, now, future }

class TimelinePoint {
  const TimelinePoint({
    required this.year,
    this.label,
    this.emphasis = TimelineEmphasis.future,
  });
  final int year;
  final String? label;
  final TimelineEmphasis emphasis;
}

/// 인포그래픽 공용 빌더 — 생성자에서 이미 로드된 폰트/팔레트를 받아
/// 모든 카드/그리드/SVG를 조립한다. [DowanyeoPdfBuilder]가 1회 생성해
/// 9개 챕터 전체에서 재사용한다.
class DowanyeoInfographics {
  const DowanyeoInfographics({
    required this.body,
    required this.bodyBold,
    required this.title,
    required this.palette,
  });

  final pw.Font body;
  final pw.Font bodyBold;
  final pw.Font title;
  final IgPalette palette;

  /// `pw.SvgImage`가 SVG 내부 `font-weight`별로 알맞은 한글 폰트를 찾도록
  /// 연결하는 콜백 — 800/900(굵게)이면 Bold, 그 외는 Regular.
  pw.Font? _fontLookup(String family, String style, String weight) {
    final w = int.tryParse(weight) ?? 400;
    return w >= 700 ? bodyBold : body;
  }

  pw.Widget _svg(String svg, {required double width, required double height}) {
    // 방어적 검증: 잘못된 보간으로 XML이 깨지면 그 인포그래픽만 조용히
    // 생략한다(페이지 전체를 깨뜨리지 않는다 — README "숨김" 원칙의
    // 안전망으로도 작동).
    try {
      XmlDocument.parse(svg);
    } catch (_) {
      return pw.SizedBox(width: width, height: height);
    }
    return pw.SvgImage(
      svg: svg,
      width: width,
      height: height,
      fit: pw.BoxFit.contain,
      customFontLookup: _fontLookup,
    );
  }

  /// "완전히 둥근 알약(pill)" 테두리 반경 계산 — [fontSize]+[vPadding]*2로
  /// 상자의 대략적인 실측 높이를 추정해 그 절반만 반경으로 쓴다.
  ///
  /// [절대 금지] `pw.BorderRadius.circular(999)`처럼 상자보다 훨씬 큰
  /// 반경을 직접 쓰지 않는다 — `pdf` 3.11.3의 `BorderRadius.paint()`는
  /// Flutter/CSS와 달리 반경을 상자 크기로 clamp하지 않아서, 작은 상자에
  /// 큰 반경을 주면 베지어 제어점이 상자 밖으로 멀리 튀어나가 자기교차하는
  /// 거대한 다이아몬드/연 모양으로 페이지 전체를 뒤덮는 렌더링 버그가
  /// 생긴다(실제 PDF를 pdftoppm으로 이미지 변환해 육안 확인하는 과정에서
  /// 발견 — 단위 테스트의 바이트 길이 검증만으로는 잡히지 않았다).
  pw.BorderRadius _pillRadius({required double fontSize, required double vPadding}) {
    // 한글 폰트 기준 라인 높이는 대략 fontSize*1.25 — 보수적으로
    // fontSize를 그대로 더해 실제보다 약간 작게(더 안전하게) 잡는다.
    final approxHeight = fontSize + vPadding * 2;
    return pw.BorderRadius.circular(approxHeight / 2);
  }

  /// `<b>...</b>` 최소 인라인 볼드 마크업 파서 — 진짜 HTML이 아니라, 이
  /// 리포트 전용 문자열에 쓰인 단일 레벨 `<b>`/`</b>` 쌍만 인식해
  /// [bold] 스타일 [pw.TextSpan]으로, 나머지는 [normal] 스타일로 바꾼다.
  /// 태그가 없으면 전체를 [normal] 스타일 span 1개로 반환한다(안전 폴백).
  List<pw.TextSpan> _parseInlineBold(
    String text, {
    required pw.TextStyle normal,
    required pw.TextStyle bold,
  }) {
    final spans = <pw.TextSpan>[];
    final pattern = RegExp(r'<b>(.*?)</b>', dotAll: true);
    var last = 0;
    for (final m in pattern.allMatches(text)) {
      if (m.start > last) {
        spans.add(pw.TextSpan(text: text.substring(last, m.start), style: normal));
      }
      spans.add(pw.TextSpan(text: m.group(1), style: bold));
      last = m.end;
    }
    if (last < text.length) {
      spans.add(pw.TextSpan(text: text.substring(last), style: normal));
    }
    if (spans.isEmpty) {
      spans.add(pw.TextSpan(text: text, style: normal));
    }
    return spans;
  }

  // ────────────────────────────────────────────────────────────────────
  // 공용 위젯 조각(infographics.js의 head/card/grid/tl/yearGrid/checks 대응)
  // ────────────────────────────────────────────────────────────────────

  /// "한눈에 보기" 라벨 + 제목(+부제) — 모든 첫머리 인포그래픽 공통 헤더.
  pw.Widget head(String titleText, [String? subtitle]) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          '한눈에 보기',
          style: pw.TextStyle(
            font: bodyBold,
            fontSize: 9.5,
            color: palette.goldText,
          ),
        ),
        pw.SizedBox(height: 3),
        pw.Text(
          titleText,
          style: pw.TextStyle(
            font: title,
            fontFallback: [body],
            fontSize: 16,
            color: palette.ink,
          ),
        ),
        if (subtitle != null) ...[
          pw.SizedBox(height: 3),
          pw.Text(
            subtitle,
            style: pw.TextStyle(
              font: body,
              fontSize: 9.5,
              color: palette.mutedInk,
            ),
          ),
        ],
        pw.SizedBox(height: 10),
      ],
    );
  }

  /// `pdf` 패키지에는 Flutter의 `FractionallySizedBox`가 없어
  /// `pw.LayoutBuilder`로 부모 폭을 받아 직접 `width`를 계산한다
  /// (막대그래프/게이지가 공용으로 쓰는 "트랙+채움 막대" 패턴).
  pw.Widget _fractionalBar({
    required double ratio,
    required double height,
    required PdfColor trackColor,
    required PdfColor barColor,
  }) {
    return pw.LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints?.maxWidth ?? 100.0;
        return pw.Stack(
          children: [
            pw.Container(
              width: maxWidth,
              height: height,
              decoration: pw.BoxDecoration(
                color: trackColor,
                borderRadius: pw.BorderRadius.circular(height / 2),
              ),
            ),
            pw.Container(
              width: maxWidth * ratio.clamp(0.0, 1.0),
              height: height,
              decoration: pw.BoxDecoration(
                color: barColor,
                borderRadius: pw.BorderRadius.circular(height / 2),
              ),
            ),
          ],
        );
      },
    );
  }

  pw.BoxDecoration _cardDecoration({PdfColor? borderColor, double borderWidth = 1}) =>
      pw.BoxDecoration(
        gradient: const pw.LinearGradient(
          colors: [PdfColor.fromInt(0xFFFFFAF0), PdfColor.fromInt(0xFFF6EFE0)],
          begin: pw.Alignment.topCenter,
          end: pw.Alignment.bottomCenter,
        ),
        border: pw.Border.all(
          color: borderColor ?? const PdfColor.fromInt(0x8CD4AF37),
          width: borderWidth,
        ),
        borderRadius: pw.BorderRadius.circular(10),
      );

  /// 카드 1장(ig-k/ig-v/ig-d) — [warm]이면 금빛 포인트 테두리를 더 강조.
  pw.Widget card({
    required String k,
    required String v,
    String? d,
    bool warm = false,
    double fontSizeV = 13.5,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: warm
          ? _cardDecoration(borderColor: palette.gold, borderWidth: 1.4)
          : _cardDecoration(),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            k,
            style: pw.TextStyle(
              font: bodyBold,
              fontSize: 9,
              color: palette.goldText,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            v,
            style: pw.TextStyle(
              font: bodyBold,
              fontSize: fontSizeV,
              color: palette.ink,
            ),
          ),
          if (d != null && d.isNotEmpty) ...[
            pw.SizedBox(height: 3),
            pw.Text(
              d,
              style: pw.TextStyle(
                font: body,
                fontSize: 9,
                color: palette.mutedInk,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// [ChapterCard]/유사 {title, desc} 값 객체를 바로 [card]로 그린다.
  pw.Widget cardOf(String title, String desc, {bool warm = false}) =>
      card(k: title, v: title, d: desc, warm: warm);

  /// N열 그리드 — 카드 목록을 균등 폭으로 배치.
  pw.Widget grid(List<pw.Widget> cards, {int columns = 2, double gap = 8}) {
    final rows = <pw.Widget>[];
    for (var i = 0; i < cards.length; i += columns) {
      final rowItems = cards.sublist(
        i,
        (i + columns > cards.length) ? cards.length : i + columns,
      );
      rows.add(
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            for (var j = 0; j < rowItems.length; j++) ...[
              if (j > 0) pw.SizedBox(width: gap),
              pw.Expanded(child: rowItems[j]),
            ],
            // 마지막 줄의 빈 칸 채우기(정렬 유지).
            for (var j = rowItems.length; j < columns; j++) ...[
              pw.SizedBox(width: gap),
              pw.Expanded(child: pw.SizedBox()),
            ],
          ],
        ),
      );
      if (i + columns < cards.length) rows.add(pw.SizedBox(height: gap));
    }
    return pw.Column(children: rows);
  }

  /// "지금" 강조 바(nowBar) — 금색 태그 + 본문 한 줄.
  ///
  /// [text]는 `<b>...</b>` 최소 인라인 볼드 마크업을 지원한다(호출부가
  /// 강조하고 싶은 구간을 감싸는 용도 — 진짜 HTML이 아니므로 다른 태그는
  /// 해석하지 않고 글자 그대로 남는다). 실제 변환은 [_parseInlineBold]가
  /// 맡는다.
  pw.Widget nowBar(String text, {String tag = '지금'}) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: pw.BoxDecoration(
        color: palette.navy,
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: pw.BoxDecoration(
              color: IgPalette.highlightYellow,
              // README "완전히 둥근 알약" 모양 의도 — 단, `pdf` 패키지의
              // BorderRadius.paint()는 CSS처럼 반경을 상자 높이로 clamp하지
              // 않는다. 999처럼 상자보다 훨씬 큰 반경을 주면 베지어 제어점이
              // 상자 밖으로 튀어나가 자기교차하며 페이지를 뒤덮는 거대한
              // 다이아몬드로 깨진다(실제 렌더 확인으로 발견한 버그 —
              // 아래 _pillRadius로 상자 실측 높이의 절반만큼만 둥글게 한다).
              borderRadius: _pillRadius(fontSize: 8, vPadding: 3),
            ),
            child: pw.Text(
              tag,
              style: pw.TextStyle(
                font: bodyBold,
                fontSize: 8,
                color: palette.navy,
              ),
            ),
          ),
          pw.SizedBox(width: 8),
          pw.Expanded(
            child: pw.RichText(
              text: pw.TextSpan(
                children: _parseInlineBold(
                  text,
                  normal: pw.TextStyle(
                    font: body,
                    fontSize: 9.5,
                    color: PdfColors.white,
                  ),
                  bold: pw.TextStyle(
                    font: bodyBold,
                    fontSize: 9.5,
                    color: PdfColors.white,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 가로 타임라인(tl) — 점 + 연도 + 라벨.
  pw.Widget timeline(List<TimelinePoint> items) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0)
            pw.Expanded(
              child: pw.Divider(color: palette.goldText, height: 1),
            ),
          pw.Column(
            children: [
              pw.Container(
                width: items[i].emphasis == TimelineEmphasis.now ? 11 : 7,
                height: items[i].emphasis == TimelineEmphasis.now ? 11 : 7,
                decoration: pw.BoxDecoration(
                  shape: pw.BoxShape.circle,
                  color: items[i].emphasis == TimelineEmphasis.now
                      ? IgPalette.highlightYellow
                      : items[i].emphasis == TimelineEmphasis.future
                      ? palette.gold
                      : PdfColors.white,
                  border: pw.Border.all(
                    color: items[i].emphasis == TimelineEmphasis.past
                        ? palette.mutedInk
                        : palette.navy,
                    width: 1.4,
                  ),
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                '${items[i].year}',
                style: pw.TextStyle(
                  font: bodyBold,
                  fontSize: 9,
                  color: items[i].emphasis == TimelineEmphasis.past
                      ? palette.mutedInk
                      : palette.ink,
                ),
              ),
              if (items[i].label != null) ...[
                pw.SizedBox(height: 1),
                pw.Text(
                  items[i].label!,
                  style: pw.TextStyle(
                    font: body,
                    fontSize: 7.5,
                    color: palette.mutedInk,
                  ),
                  textAlign: pw.TextAlign.center,
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }

  /// 연도 격자(yearGrid) — [from]~[to] 연속 연도를 [cols]열로, [mark]에
  /// 포함된 해는 강조색, [now]에 포함된 해는 "지금" 표시.
  pw.Widget yearGrid(
    int from,
    int to,
    List<int> mark,
    List<int> now, {
    int cols = 8,
    PdfColor? markColor,
  }) {
    final years = [for (var y = from; y <= to; y++) y];
    final rows = <pw.Widget>[];
    for (var i = 0; i < years.length; i += cols) {
      final rowYears = years.sublist(
        i,
        (i + cols > years.length) ? years.length : i + cols,
      );
      rows.add(
        pw.Row(
          children: [
            for (final y in rowYears)
              pw.Expanded(
                child: pw.Container(
                  margin: const pw.EdgeInsets.all(2),
                  padding: const pw.EdgeInsets.symmetric(vertical: 5),
                  alignment: pw.Alignment.center,
                  decoration: pw.BoxDecoration(
                    color: now.contains(y)
                        ? palette.navy
                        : mark.contains(y)
                        ? (markColor ?? palette.gold).shade(0.15)
                        : PdfColors.white,
                    border: pw.Border.all(
                      color: now.contains(y)
                          ? palette.navy
                          : mark.contains(y)
                          ? (markColor ?? palette.gold)
                          : PdfColors.grey300,
                      width: mark.contains(y) || now.contains(y) ? 1.2 : 0.6,
                    ),
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Text(
                    '$y',
                    style: pw.TextStyle(
                      font: now.contains(y) || mark.contains(y)
                          ? bodyBold
                          : body,
                      fontSize: 7.5,
                      color: now.contains(y)
                          ? IgPalette.highlightYellow
                          : mark.contains(y)
                          ? palette.ink
                          : palette.mutedInk,
                    ),
                  ),
                ),
              ),
            for (var j = rowYears.length; j < cols; j++)
              pw.Expanded(child: pw.SizedBox()),
          ],
        ),
      );
    }
    return pw.Column(children: rows);
  }

  /// 체크리스트(checks) — 제목 + 설명 1줄씩, 점 불릿.
  pw.Widget checklist(List<(String, String)> rows) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) pw.SizedBox(height: 7),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Container(
                width: 5,
                height: 5,
                margin: const pw.EdgeInsets.only(top: 4, right: 7),
                decoration: pw.BoxDecoration(
                  shape: pw.BoxShape.circle,
                  color: palette.gold,
                ),
              ),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      rows[i].$1,
                      style: pw.TextStyle(
                        font: bodyBold,
                        fontSize: 10,
                        color: palette.ink,
                      ),
                    ),
                    pw.Text(
                      rows[i].$2,
                      style: pw.TextStyle(
                        font: body,
                        fontSize: 9,
                        color: palette.mutedInk,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  /// 배지(badge) 한 줄 — Wrap으로 자동 줄바꿈.
  pw.Widget badgeRow(List<String> labels, {bool ok = false}) {
    return pw.Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final l in labels)
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: pw.BoxDecoration(
              color: ok ? palette.gold.shade(0.1) : PdfColors.orange50,
              border: pw.Border.all(
                color: ok ? palette.gold : PdfColors.orange200,
                width: 0.8,
              ),
              borderRadius: _pillRadius(fontSize: 8, vPadding: 4),
            ),
            child: pw.Text(
              l,
              style: pw.TextStyle(
                font: bodyBold,
                fontSize: 8,
                color: ok ? palette.goldText : PdfColors.orange900,
              ),
            ),
          ),
      ],
    );
  }

  pw.Widget note(String text) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 10),
      padding: const pw.EdgeInsets.all(9),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey100,
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          font: body,
          fontSize: 8.5,
          color: PdfColors.grey700,
        ),
      ),
    );
  }

  /// 인포그래픽 전체를 감싸는 공통 박스(옅은 카드 톤 배경 + 여백).
  pw.Widget wrap(pw.Widget child) {
    return pw.Container(
      width: double.infinity,
      margin: const pw.EdgeInsets.only(bottom: 16),
      padding: const pw.EdgeInsets.all(14),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey50,
        border: pw.Border.all(color: PdfColors.grey300, width: 0.8),
        borderRadius: pw.BorderRadius.circular(10),
      ),
      child: child,
    );
  }

  // ────────────────────────────────────────────────────────────────────
  // SVG 도우미(infographics.js 좌표 수식 1:1 포팅 — 색/수치만 실데이터로 교체)
  // ────────────────────────────────────────────────────────────────────

  /// ringSvg — N개(가변) 점을 원형으로 배치한 "10년 문턱 고리".
  pw.Widget ringSvg(List<TimelinePoint> items) {
    const c = 120.0, r = 72.0;
    final n = items.length;
    if (n == 0) return pw.SizedBox();
    final navyHex = pdfColorHex(palette.navy);
    final goldHex = pdfColorHex(palette.gold);
    final inkHex = pdfColorHex(palette.ink);
    final buf = StringBuffer()
      ..writeln(
        '<svg xmlns="http://www.w3.org/2000/svg" width="240" height="240" viewBox="0 0 240 240">',
      )
      ..writeln(
        '<circle cx="$c" cy="$c" r="$r" fill="none" stroke="#C8CCD4" stroke-width="3"/>',
      );
    for (var i = 0; i < n; i++) {
      final a = -math.pi / 2 + i * 2 * math.pi / n;
      final x = c + r * math.cos(a);
      final y = c + r * math.sin(a);
      final lx = c + (r + 28) * math.cos(a);
      final ly = c + (r + 28) * math.sin(a);
      final p = items[i];
      final dotFill = p.emphasis == TimelineEmphasis.now
          ? '#FFD23F'
          : p.emphasis == TimelineEmphasis.future
          ? goldHex
          : '#ffffff';
      final dotStroke = p.emphasis == TimelineEmphasis.now
          ? navyHex
          : p.emphasis == TimelineEmphasis.future
          ? goldHex
          : 'rgba(32,38,52,0.4)';
      final radius = p.emphasis == TimelineEmphasis.now ? 11 : 7;
      final textFill = p.emphasis == TimelineEmphasis.past
          ? 'rgba(32,38,52,0.5)'
          : inkHex;
      buf.writeln(
        '<circle cx="$x" cy="$y" r="$radius" fill="$dotFill" stroke="$dotStroke" stroke-width="2.4"/>'
        '<text x="$lx" y="${ly + 4}" text-anchor="middle" font-weight="900" font-size="13" fill="$textFill">${svgEsc('${p.year}')}</text>',
      );
    }
    buf
      ..writeln(
        '<text x="$c" y="${c - 4}" text-anchor="middle" font-weight="900" font-size="15" fill="$inkHex">10년마다</text>',
      )
      ..writeln(
        '<text x="$c" y="${c + 16}" text-anchor="middle" font-weight="700" font-size="12" fill="${pdfColorHex(palette.goldText)}">한 번씩 오는 문턱</text>',
      )
      ..writeln('</svg>');
    return _svg(buf.toString(), width: 200, height: 200);
  }

  /// pentaSvg — 오행 5개를 오각형으로 배치하고, 원 크기를 가중치에 비례시킨다.
  pw.Widget pentaSvg(
    Map<String, double> weighted,
    Map<String, Color> elementColors,
  ) {
    const c = 130.0, r = 88.0;
    const order = ['목', '화', '토', '금', '수'];
    final maxV = weighted.values.isEmpty
        ? 1.0
        : weighted.values.reduce((a, b) => a > b ? a : b).clamp(1.0, 999.0);
    final buf = StringBuffer()
      ..writeln(
        '<svg xmlns="http://www.w3.org/2000/svg" width="260" height="260" viewBox="0 0 260 260">',
      );
    final pts = <List<double>>[];
    for (var i = 0; i < 5; i++) {
      final a = -math.pi / 2 + i * 2 * math.pi / 5;
      pts.add([c + r * math.cos(a), c + r * math.sin(a)]);
    }
    for (var i = 0; i < 5; i++) {
      final p = pts[i];
      final q = pts[(i + 1) % 5];
      final mx = (p[0] + q[0]) / 2, my = (p[1] + q[1]) / 2;
      final qx = c + (mx - c) * 1.35, qy = c + (my - c) * 1.35;
      buf.writeln(
        '<path d="M${p[0]},${p[1]} Q$qx,$qy ${q[0]},${q[1]}" fill="none" stroke="rgba(154,122,30,0.45)" stroke-width="1.6" stroke-dasharray="4 4"/>',
      );
    }
    for (var i = 0; i < 5; i++) {
      final el = order[i];
      final v = weighted[el] ?? 0.0;
      final isEmpty = v <= 0.001;
      final radius = 16 + (v / maxV) * 24;
      final hex = flutterColorHex(elementColors[el]);
      final p = pts[i];
      buf.writeln(
        '<circle cx="${p[0]}" cy="${p[1]}" r="$radius" fill="$hex" fill-opacity="${isEmpty ? 0.1 : 0.24}" stroke="$hex" stroke-width="2"${isEmpty ? ' stroke-dasharray="4 3"' : ''}/>'
        '<text x="${p[0]}" y="${p[1] - 2}" text-anchor="middle" font-weight="900" font-size="15" fill="${pdfColorHex(palette.ink)}">${svgEsc(kElementKoreanName[el] ?? el)}</text>'
        '<text x="${p[0]}" y="${p[1] + 15}" text-anchor="middle" font-weight="800" font-size="12" fill="$hex">${v.toStringAsFixed(2)}</text>',
      );
    }
    buf
      ..writeln(
        '<text x="$c" y="${c + 5}" text-anchor="middle" font-weight="700" font-size="11" fill="rgba(32,38,52,0.55)">서로 살리는 순환</text>',
      )
      ..writeln('</svg>');
    return _svg(buf.toString(), width: 210, height: 210);
  }

  /// seesawSvg — 저울(무거운 기운 ≤2개 왼쪽, 가벼운 기운 1개 오른쪽).
  pw.Widget seesawSvg(
    List<ElementWeight> heavy,
    ElementWeight light,
    Map<String, Color> elementColors,
  ) {
    final navyHex = pdfColorHex(palette.navy);
    final goldHex = pdfColorHex(palette.gold);
    final buf = StringBuffer()
      ..writeln(
        '<svg xmlns="http://www.w3.org/2000/svg" width="300" height="150" viewBox="0 0 300 150">',
      )
      ..writeln('<polygon points="150,98 132,138 168,138" fill="$navyHex"/>')
      ..writeln('<g transform="rotate(10 150 98)">')
      ..writeln(
        '<rect x="20" y="92" width="260" height="10" rx="5" fill="$goldHex"/>',
      );
    const heavyX = [62.0, 112.0];
    const heavyY = [64.0, 72.0];
    for (var i = 0; i < heavy.length && i < 2; i++) {
      final el = heavy[i].element;
      final hex = flutterColorHex(elementColors[el]);
      final r = i == 0 ? 26.0 : 22.0;
      buf.writeln(
        '<circle cx="${heavyX[i]}" cy="${heavyY[i]}" r="$r" fill="$hex"/>'
        '<text x="${heavyX[i]}" y="${heavyY[i] - 2}" text-anchor="middle" font-weight="900" font-size="13" fill="#fff">${svgEsc(kElementKoreanName[el] ?? el)}</text>'
        '<text x="${heavyX[i]}" y="${heavyY[i] + 13}" text-anchor="middle" font-weight="800" font-size="10.5" fill="#fff">${heavy[i].value.toStringAsFixed(2)}</text>',
      );
    }
    final lightHex = flutterColorHex(elementColors[light.element]);
    buf
      ..writeln(
        '<circle cx="244" cy="80" r="13" fill="#fff" stroke="$lightHex" stroke-width="2.5" stroke-dasharray="3 2"/>'
        '<text x="244" y="84" text-anchor="middle" font-weight="900" font-size="11" fill="$lightHex">${svgEsc(kElementKoreanName[light.element] ?? light.element)}</text>',
      )
      ..writeln('</g>')
      ..writeln(
        '<text x="244" y="40" text-anchor="middle" font-weight="800" font-size="12" fill="$lightHex">${light.value.toStringAsFixed(2)} · 채워 주기</text>',
      )
      ..writeln(
        '<text x="80" y="148" text-anchor="middle" font-weight="700" font-size="11" fill="rgba(32,38,52,0.6)">무거운 쪽 · 덜어 내기</text>',
      )
      ..writeln('</svg>');
    return _svg(buf.toString(), width: 280, height: 140);
  }

  /// curveSvg — 대운 8칸의 favor(0~100)를 베지어 곡선으로 연결한다.
  /// [hasMeaningfulFavorSignal]이 false인 경우 호출부가 애초에 이 함수를
  /// 쓰지 않고 대운 8칸 지도만 그려야 한다(README "엔진에 지수가 없으면
  /// 곡선 시안을 쓰지 말고 대운 8칸만 표시").
  pw.Widget curveSvg(List<DaeunWithFavor> entries, {required int currentIndex}) {
    if (entries.isEmpty) return pw.SizedBox();
    const w = 620.0, h = 170.0, px = 40.0;
    final n = entries.length;
    double x(int i) => n <= 1 ? px : px + i * (w - px * 2) / (n - 1);
    double y(int v) => h - 34 - v / 100 * (h - 60);
    final lv = [for (final e in entries) e.favor];

    // 과거 중 가장 낮은 favor(README "붉은 점(신중했던 시기)").
    var lowestPastIdx = -1;
    var lowestVal = 101;
    for (var i = 0; i < n && i < currentIndex; i++) {
      if (lv[i] < lowestVal) {
        lowestVal = lv[i];
        lowestPastIdx = i;
      }
    }

    final goldHex = pdfColorHex(palette.gold);
    final navyHex = pdfColorHex(palette.navy);
    final inkHex = pdfColorHex(palette.ink);
    var d = 'M${x(0)},${y(lv[0])}';
    for (var i = 1; i < n; i++) {
      final x0 = x(i - 1), x1 = x(i);
      d +=
          ' C${(x0 + x1) / 2},${y(lv[i - 1])} ${(x0 + x1) / 2},${y(lv[i])} $x1,${y(lv[i])}';
    }
    final buf = StringBuffer()
      ..writeln(
        '<svg xmlns="http://www.w3.org/2000/svg" width="$w" height="$h" viewBox="0 0 $w $h">',
      )
      ..writeln(
        '<defs><linearGradient id="cvg" x1="0" y1="0" x2="0" y2="1">'
        '<stop offset="0" stop-color="$goldHex" stop-opacity="0.35"/>'
        '<stop offset="1" stop-color="$goldHex" stop-opacity="0"/></linearGradient></defs>',
      )
      ..writeln(
        '<path d="$d L${x(n - 1)},${h - 34} L${x(0)},${h - 34} Z" fill="url(#cvg)"/>',
      )
      ..writeln('<path d="$d" fill="none" stroke="$goldHex" stroke-width="3"/>');
    for (var i = 0; i < n; i++) {
      final e = entries[i];
      final isNow = i == currentIndex;
      final isLowPast = i == lowestPastIdx;
      final dotFill = isNow ? '#FFD23F' : (isLowPast ? '#C2553F' : '#ffffff');
      final dotStroke = isNow ? navyHex : goldHex;
      final radius = isNow ? 8 : 5;
      buf.writeln(
        '<circle cx="${x(i)}" cy="${y(lv[i])}" r="$radius" fill="$dotFill" stroke="$dotStroke" stroke-width="2.5"/>'
        '<text x="${x(i)}" y="${h - 16}" text-anchor="middle" font-weight="900" font-size="13" fill="$inkHex">${svgEsc(e.entry.pillar.kr)}</text>'
        '<text x="${x(i)}" y="${h - 2}" text-anchor="middle" font-weight="700" font-size="10.5" fill="rgba(32,38,52,0.55)">${e.entry.startAge}세~</text>',
      );
    }
    if (currentIndex >= 0 && currentIndex < n) {
      final cx = x(currentIndex) - 38, cy = y(lv[currentIndex]) - 34;
      buf.writeln(
        '<g transform="translate($cx,$cy)"><rect width="76" height="22" rx="11" fill="$navyHex"/>'
        '<text x="38" y="15" text-anchor="middle" font-weight="900" font-size="11" fill="#FFD23F">${svgEsc('지금 · ${entries[currentIndex].entry.pillar.kr}')}</text></g>',
      );
    }
    buf.writeln('</svg>');
    return _svg(buf.toString(), width: 480, height: 480 * h / w);
  }

  // ────────────────────────────────────────────────────────────────────
  // 챕터 전용 신규 공용 위젯(infographics.js의 oh-bar/donut/gauge/path/
  // season/du-grid 대응 — 원본에 SVG 도우미가 없는 조각은 `pw.Widget`
  // 조합으로 짠다).
  // ────────────────────────────────────────────────────────────────────

  /// 오행 막대그래프(03) — 가중치를 [divisor](기본 최소 3.5)로 나눠 길이를
  /// 정하고, 옆에 실제 가중치 값과 개수를 함께 표기한다. [badgeOf]가
  /// 반환하는 문자열이 있으면(최소/최대 표시) 막대 끝에 작은 배지를 단다.
  pw.Widget ohangBarChart({
    required List<String> order,
    required Map<String, double> weighted,
    required Map<String, int> count,
    required Map<String, Color> elementColors,
    String? Function(String element)? badgeOf,
  }) {
    final maxV = weighted.values.isEmpty
        ? 0.0
        : weighted.values.reduce((a, b) => a > b ? a : b);
    final divisor = maxV > 3.5 ? maxV : 3.5;
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < order.length; i++) ...[
          if (i > 0) pw.SizedBox(height: 9),
          _ohangBarRow(
            element: order[i],
            value: weighted[order[i]] ?? 0,
            count: count[order[i]] ?? 0,
            divisor: divisor,
            color: elementColors[order[i]],
            badge: badgeOf?.call(order[i]),
          ),
        ],
      ],
    );
  }

  pw.Widget _ohangBarRow({
    required String element,
    required double value,
    required int count,
    required double divisor,
    Color? color,
    String? badge,
  }) {
    final hex = flutterColorHex(color);
    final pdfColor = PdfColor.fromInt(
      int.parse(hex.substring(1), radix: 16) | 0xFF000000,
    );
    final ratio = divisor <= 0 ? 0.0 : (value / divisor).clamp(0.0, 1.0);
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.SizedBox(
          width: 28,
          child: pw.Text(
            kElementKoreanName[element] ?? element,
            style: pw.TextStyle(font: bodyBold, fontSize: 11, color: pdfColor),
          ),
        ),
        pw.Expanded(
          child: _fractionalBar(
            ratio: ratio <= 0 ? 0.02 : ratio,
            height: 14,
            trackColor: PdfColors.grey200,
            barColor: pdfColor,
          ),
        ),
        pw.SizedBox(width: 8),
        pw.SizedBox(
          width: 54,
          child: pw.Text(
            '${value.toStringAsFixed(2)}  개수 $count',
            style: pw.TextStyle(font: body, fontSize: 7.5, color: palette.mutedInk),
          ),
        ),
        if (badge != null) ...[
          pw.SizedBox(width: 4),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: pw.BoxDecoration(
              color: palette.gold.shade(0.15),
              borderRadius: _pillRadius(fontSize: 7, vPadding: 2),
            ),
            child: pw.Text(
              badge,
              style: pw.TextStyle(
                font: bodyBold,
                fontSize: 7,
                color: palette.goldText,
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// 도넛(링) 비율 차트(04 "재물 지도") — a:b 비율을 금/적 2색 링으로 표시.
  pw.Widget donutSvg({
    required int a,
    required int b,
    required PdfColor colorA,
    required PdfColor colorB,
    required String centerBig,
    required String centerSmall,
  }) {
    final total = a + b;
    if (total <= 0) return pw.SizedBox();
    const size = 170.0, r = 62.0, stroke = 26.0;
    const c = size / 2;
    final circumference = 2 * math.pi * r;
    final aLen = circumference * (a / total);
    final hexA = pdfColorHex(colorA);
    final hexB = pdfColorHex(colorB);
    final inkHex = pdfColorHex(palette.ink);
    final buf = StringBuffer()
      ..writeln(
        '<svg xmlns="http://www.w3.org/2000/svg" width="$size" height="$size" viewBox="0 0 $size $size">',
      )
      ..writeln(
        '<circle cx="$c" cy="$c" r="$r" fill="none" stroke="$hexB" stroke-width="$stroke"/>',
      )
      ..writeln(
        '<circle cx="$c" cy="$c" r="$r" fill="none" stroke="$hexA" stroke-width="$stroke" '
        'stroke-dasharray="$aLen ${circumference - aLen}" transform="rotate(-90 $c $c)"/>',
      )
      ..writeln(
        '<text x="$c" y="${c - 4}" text-anchor="middle" font-weight="900" font-size="20" fill="$inkHex">${svgEsc(centerBig)}</text>'
        '<text x="$c" y="${c + 16}" text-anchor="middle" font-weight="700" font-size="10" fill="rgba(32,38,52,.6)">${svgEsc(centerSmall)}</text>',
      )
      ..writeln('</svg>');
    return _svg(buf.toString(), width: 150, height: 150);
  }

  /// 적극성/점수 게이지(0~100) — 막대 위에 현재 위치 마커 + 좌우 라벨.
  pw.Widget gaugeBar({
    required int value,
    required String leftLabel,
    required String rightLabel,
    required String caption,
  }) {
    final v = value.clamp(0, 100) / 100;
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              leftLabel,
              style: pw.TextStyle(font: body, fontSize: 8, color: palette.mutedInk),
            ),
            pw.Text(
              '적극성 $value',
              style: pw.TextStyle(
                font: bodyBold,
                fontSize: 9,
                color: palette.goldText,
              ),
            ),
            pw.Text(
              rightLabel,
              style: pw.TextStyle(font: body, fontSize: 8, color: palette.mutedInk),
            ),
          ],
        ),
        pw.SizedBox(height: 4),
        _fractionalBar(
          ratio: v < 0.02 ? 0.02 : v,
          height: 8,
          trackColor: PdfColors.grey200,
          barColor: palette.gold,
        ),
        pw.SizedBox(height: 5),
        pw.Text(
          caption,
          style: pw.TextStyle(font: body, fontSize: 8.5, color: palette.mutedInk),
        ),
      ],
    );
  }

  /// 가로 3단계 경로(05 "일의 길") — 번호 원 + 화살표로 연결.
  pw.Widget pathSteps(List<String> steps) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < steps.length; i++) ...[
          if (i > 0)
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(horizontal: 4),
              child: pw.Text(
                '›',
                style: pw.TextStyle(
                  font: bodyBold,
                  fontSize: 16,
                  color: palette.gold,
                ),
              ),
            ),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Container(
                  width: 20,
                  height: 20,
                  alignment: pw.Alignment.center,
                  decoration: pw.BoxDecoration(
                    color: i == steps.length - 1 ? palette.gold : palette.navy,
                    shape: pw.BoxShape.circle,
                  ),
                  child: pw.Text(
                    '${i + 1}',
                    style: pw.TextStyle(
                      font: bodyBold,
                      fontSize: 10,
                      color: i == steps.length - 1
                          ? palette.navy
                          : IgPalette.highlightYellow,
                    ),
                  ),
                ),
                pw.SizedBox(height: 5),
                pw.Text(
                  steps[i],
                  style: pw.TextStyle(
                    font: bodyBold,
                    fontSize: 10,
                    color: palette.ink,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  /// 계절 4칸(07 "몸") — [current]와 일치하는 칸만 강조한다. [current]가
  /// 4계절 어디에도 없으면(환절기 등) 강조 없이 아래에 원문을 그대로 덧붙인다.
  pw.Widget seasonRow(String current) {
    const seasons = ['봄', '여름', '가을', '겨울'];
    final matched = seasons.contains(current);
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          children: [
            for (final s in seasons) ...[
              pw.Expanded(
                child: pw.Container(
                  margin: const pw.EdgeInsets.symmetric(horizontal: 2),
                  padding: const pw.EdgeInsets.symmetric(vertical: 8),
                  alignment: pw.Alignment.center,
                  decoration: pw.BoxDecoration(
                    color: matched && s == current
                        ? palette.navy
                        : PdfColors.white,
                    border: pw.Border.all(
                      color: matched && s == current
                          ? palette.navy
                          : PdfColors.grey300,
                    ),
                    borderRadius: pw.BorderRadius.circular(6),
                  ),
                  child: pw.Column(
                    children: [
                      pw.Text(
                        s,
                        style: pw.TextStyle(
                          font: bodyBold,
                          fontSize: 10,
                          color: matched && s == current
                              ? IgPalette.highlightYellow
                              : palette.ink,
                        ),
                      ),
                      if (matched && s == current) ...[
                        pw.SizedBox(height: 2),
                        pw.Text(
                          '태어난 계절',
                          style: pw.TextStyle(
                            font: body,
                            fontSize: 6.5,
                            color: PdfColors.white,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
        if (!matched) ...[
          pw.SizedBox(height: 6),
          pw.Text(
            '태어난 절기: $current',
            style: pw.TextStyle(
              font: bodyBold,
              fontSize: 9,
              color: palette.goldText,
            ),
          ),
        ],
      ],
    );
  }

  /// 대운 8칸 지도(08 "인생의 계절") — [hasFavor]가 true면 [curveSvg]를
  /// 함께 쓰는 게 README 원칙(곡선용 지수가 있을 때만). 이 위젯 자체는
  /// 지수 유무와 무관하게 항상 쓰는 8칸 그리드다.
  pw.Widget daeunBoxGrid(
    List<DaeunWithFavor> entries, {
    required int currentIndex,
    required String Function(DaeunWithFavor e) themeOf,
  }) {
    final cards = <pw.Widget>[];
    for (var i = 0; i < entries.length; i++) {
      final e = entries[i];
      final isNow = i == currentIndex;
      cards.add(
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          decoration: pw.BoxDecoration(
            color: isNow ? palette.navy : PdfColors.white,
            border: pw.Border.all(
              color: isNow ? palette.navy : PdfColors.grey300,
              width: isNow ? 1.4 : 0.8,
            ),
            borderRadius: pw.BorderRadius.circular(8),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                '${e.entry.startAge}세~',
                style: pw.TextStyle(
                  font: body,
                  fontSize: 7.5,
                  color: isNow ? PdfColors.grey300 : palette.mutedInk,
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                e.entry.pillar.kr,
                style: pw.TextStyle(
                  font: bodyBold,
                  fontSize: 11,
                  color: isNow ? IgPalette.highlightYellow : palette.ink,
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                themeOf(e),
                style: pw.TextStyle(
                  font: body,
                  fontSize: 7,
                  color: isNow ? PdfColors.white : palette.mutedInk,
                ),
              ),
              if (isNow) ...[
                pw.SizedBox(height: 3),
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  decoration: pw.BoxDecoration(
                    color: IgPalette.highlightYellow,
                    borderRadius: _pillRadius(fontSize: 6.5, vPadding: 1),
                  ),
                  child: pw.Text(
                    '지금',
                    style: pw.TextStyle(
                      font: bodyBold,
                      fontSize: 6.5,
                      color: palette.navy,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }
    return grid(cards, columns: 4, gap: 6);
  }

  /// 번호가 매겨진 단계 설명(01 "읽는 법" STEPS 고정 3단계).
  pw.Widget numberedSteps(List<(String, String)> steps) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < steps.length; i++) ...[
          if (i > 0) pw.SizedBox(height: 8),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Container(
                width: 18,
                height: 18,
                alignment: pw.Alignment.center,
                margin: const pw.EdgeInsets.only(right: 8, top: 1),
                decoration: pw.BoxDecoration(
                  color: palette.gold.shade(0.15),
                  shape: pw.BoxShape.circle,
                ),
                child: pw.Text(
                  '${i + 1}',
                  style: pw.TextStyle(
                    font: bodyBold,
                    fontSize: 9,
                    color: palette.goldText,
                  ),
                ),
              ),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      steps[i].$1,
                      style: pw.TextStyle(
                        font: bodyBold,
                        fontSize: 10,
                        color: palette.ink,
                      ),
                    ),
                    pw.Text(
                      steps[i].$2,
                      style: pw.TextStyle(
                        font: body,
                        fontSize: 9,
                        color: palette.mutedInk,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  /// 오행 색/방향/숫자 카드(09 "처방전") — 스와치 2개 + 라벨.
  pw.Widget elementCard({
    required String k,
    required List<Color> swatches,
    required String v,
    required String d,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: _cardDecoration(borderColor: palette.gold, borderWidth: 1.2),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            k,
            style: pw.TextStyle(
              font: bodyBold,
              fontSize: 9,
              color: palette.goldText,
            ),
          ),
          pw.SizedBox(height: 5),
          pw.Row(
            children: [
              for (final c in swatches)
                pw.Container(
                  width: 16,
                  height: 16,
                  margin: const pw.EdgeInsets.only(right: 4),
                  decoration: pw.BoxDecoration(
                    color: PdfColor.fromInt(
                      int.parse(
                            flutterColorHex(c).substring(1),
                            radix: 16,
                          ) |
                          0xFF000000,
                    ),
                    shape: pw.BoxShape.circle,
                    border: pw.Border.all(color: PdfColors.white, width: 1),
                  ),
                ),
            ],
          ),
          pw.SizedBox(height: 5),
          pw.Text(
            v,
            style: pw.TextStyle(font: bodyBold, fontSize: 13, color: palette.ink),
          ),
          pw.SizedBox(height: 3),
          pw.Text(
            d,
            style: pw.TextStyle(font: body, fontSize: 9, color: palette.mutedInk),
          ),
        ],
      ),
    );
  }

  /// 일간(갑~계) 10종 상징 그림 — README §5-1 "일간 상징 그림(SVG)은
  /// 10종(갑~계) 필요합니다 ··· 같은 스타일(남색 실루엣 + 금색 바닥선 +
  /// 노란 점)로" 요구를 그대로 구현한다. 원본 `infographics.js`의
  /// `mountainSvg()`(戊=큰 산 1종만 구현돼 있었음)를 10종 전체로 확장한
  /// 것 — 실루엣 모양만 일간별로 바꾸고 바닥선/강조점 스타일은 동일하게
  /// 맞춰 톤을 통일한다.
  pw.Widget daymasterSymbolSvg(String dayStemHanja) {
    final navyHex = pdfColorHex(palette.navy);
    const goldHex = '#D4AF37';
    const yellowHex = '#FFD23F';
    const w = 180.0, h = 120.0;

    // 실루엣(path)만 일간별로 교체 — 나머지(바닥선/강조점)는 공통.
    final String silhouette;
    final String accent;
    switch (dayStemHanja) {
      case '甲': // 큰 나무 — 곧은 기둥 + 둥근 수관.
        silhouette =
            '<circle cx="90" cy="46" r="34" fill="$navyHex"/>'
            '<rect x="80" y="64" width="20" height="46" fill="$navyHex"/>';
        accent = '<circle cx="104" cy="32" r="7" fill="$yellowHex"/>';
        break;
      case '乙': // 풀·덩굴 — 구불구불한 넝쿨 라인.
        silhouette =
            '<path d="M30,110 C50,70 20,55 40,30 C55,12 75,34 60,55 C45,76 85,70 95,40 '
            'C102,20 128,20 128,45 C128,70 100,78 110,110" fill="none" '
            'stroke="$navyHex" stroke-width="9" stroke-linecap="round"/>';
        accent = '<circle cx="128" cy="30" r="6" fill="$yellowHex"/>';
        break;
      case '丙': // 태양 — 원 + 광선.
        silhouette =
            '<circle cx="90" cy="54" r="30" fill="$navyHex"/>'
            '${[for (var i = 0; i < 8; i++) i].map((i) {
          final a = i * 3.14159 / 4;
          final x1 = 90 + 40 * math.cos(a), y1 = 54 + 40 * math.sin(a);
          final x2 = 90 + 54 * math.cos(a), y2 = 54 + 54 * math.sin(a);
          return '<line x1="${x1.toStringAsFixed(1)}" y1="${y1.toStringAsFixed(1)}" '
              'x2="${x2.toStringAsFixed(1)}" y2="${y2.toStringAsFixed(1)}" '
              'stroke="$navyHex" stroke-width="5" stroke-linecap="round"/>';
        }).join()}';
        accent = '<circle cx="90" cy="54" r="10" fill="$yellowHex"/>';
        break;
      case '丁': // 촛불·별빛 — 촛대 + 불꽃.
        silhouette =
            '<rect x="78" y="62" width="24" height="48" fill="$navyHex"/>'
            '<path d="M90,20 C100,34 100,48 90,54 C80,48 80,34 90,20 Z" fill="$navyHex"/>';
        accent = '<circle cx="90" cy="32" r="6" fill="$yellowHex"/>'
            '<circle cx="130" cy="44" r="3" fill="$yellowHex" opacity=".85"/>'
            '<circle cx="54" cy="56" r="2.4" fill="$yellowHex" opacity=".7"/>';
        break;
      case '戊': // 큰 산 — 원본 mountainSvg 그대로.
        silhouette =
            '<path d="M8,112 L70,30 L92,54 L112,22 L172,112 Z" fill="$navyHex"/>'
            '<path d="M112,22 L124,40 L114,38 L104,44 Z M70,30 L80,43 L72,42 L63,47 Z" '
            'fill="#F5F5F0" opacity=".9"/>';
        accent = '<circle cx="150" cy="26" r="12" fill="$yellowHex" opacity=".9"/>';
        break;
      case '己': // 밭 흙 — 이랑(물결) 라인 여러 줄.
        silhouette =
            '<path d="M8,100 Q45,78 82,100 T156,100" fill="none" stroke="$navyHex" stroke-width="9" stroke-linecap="round"/>'
            '<path d="M8,112 Q45,92 82,112 T156,112" fill="none" stroke="$navyHex" stroke-width="9" stroke-linecap="round"/>';
        accent = '<circle cx="130" cy="70" r="6" fill="$yellowHex"/>';
        break;
      case '庚': // 큰 쇠·도끼 — 도끼 날 모양.
        silhouette =
            '<path d="M60,20 C100,20 118,42 112,66 C108,82 90,88 76,82 L66,108 L50,102 L58,78 '
            'C46,70 44,50 60,20 Z" fill="$navyHex"/>'
            '<rect x="64" y="86" width="10" height="26" fill="$navyHex"/>';
        accent = '<circle cx="104" cy="40" r="6" fill="$yellowHex"/>';
        break;
      case '辛': // 보석·칼 — 다이아몬드 컷 보석.
        silhouette =
            '<path d="M90,24 L120,52 L90,110 L60,52 Z" fill="$navyHex"/>'
            '<path d="M60,52 L120,52 M78,52 L90,110 M102,52 L90,110" '
            'stroke="#F5F5F0" stroke-width="2" opacity=".7"/>';
        accent = '<circle cx="90" cy="38" r="6" fill="$yellowHex"/>';
        break;
      case '壬': // 바다 — 겹친 물결.
        silhouette =
            '<path d="M8,70 Q40,50 72,70 T136,70 T172,70 L172,112 L8,112 Z" fill="$navyHex"/>'
            '<path d="M8,86 Q40,66 72,86 T136,86 T172,86" fill="none" stroke="#F5F5F0" '
            'stroke-width="2.5" opacity=".6"/>';
        accent = '<circle cx="146" cy="40" r="10" fill="$yellowHex" opacity=".9"/>';
        break;
      case '癸': // 이슬·비 — 빗방울 여러 개.
        silhouette = [
          for (final p in const [
            [50.0, 40.0],
            [90.0, 24.0],
            [130.0, 46.0],
            [70.0, 76.0],
            [110.0, 92.0],
          ])
            '<path d="M${p[0]},${p[1]} C${p[0] + 9},${p[1] + 14} ${p[0] + 9},${p[1] + 26} '
                '${p[0]},${p[1] + 30} C${p[0] - 9},${p[1] + 26} ${p[0] - 9},${p[1] + 14} '
                '${p[0]},${p[1]} Z" fill="$navyHex"/>',
        ].join();
        accent = '<circle cx="130" cy="38" r="5" fill="$yellowHex"/>';
        break;
      default:
        silhouette =
            '<path d="M8,112 L70,30 L92,54 L112,22 L172,112 Z" fill="$navyHex"/>';
        accent = '';
    }

    final buf = StringBuffer()
      ..writeln(
        '<svg xmlns="http://www.w3.org/2000/svg" width="$w" height="$h" viewBox="0 0 $w $h">',
      )
      ..writeln(silhouette)
      ..writeln(accent)
      ..writeln('<path d="M8,112 L172,112" stroke="$goldHex" stroke-width="3"/>')
      ..writeln('</svg>');
    return _svg(buf.toString(), width: w, height: h);
  }

  /// 일간 상징 그림 + 키워드 배지 묶음(본문 보완 인포그래픽 — README §5
  /// "`daymaster.image` + `daymaster.keywords[]`(챕터 2 첫 문단 앞)").
  pw.Widget daymasterSymbolCard({
    required String dayStemHanja,
    required String imageLabel,
    required List<String> keywords,
    String? caption,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: _cardDecoration(),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          daymasterSymbolSvg(dayStemHanja),
          pw.SizedBox(width: 14),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  '타고난 모습',
                  style: pw.TextStyle(
                    font: bodyBold,
                    fontSize: 9,
                    color: palette.goldText,
                  ),
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  imageLabel,
                  style: pw.TextStyle(
                    font: bodyBold,
                    fontSize: 15,
                    color: palette.ink,
                  ),
                ),
                pw.SizedBox(height: 6),
                badgeRow(keywords, ok: true),
                if (caption != null && caption.isNotEmpty) ...[
                  pw.SizedBox(height: 4),
                  pw.Text(
                    caption,
                    style: pw.TextStyle(
                      font: body,
                      fontSize: 9,
                      color: palette.mutedInk,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 역할 3칸(본문 보완 — README §5 "`career.work_style[]`" + 일간 상징
  /// 배지) — `workStyle` 라벨 각각에 간단한 한 줄 설명을 고정 사전에서
  /// 붙여 카드로 그린다.
  pw.Widget workStyleCards(List<String> workStyle) {
    const desc = {
      '전문가': '한 분야를 깊이 파고드는 실력',
      '조력자': '곁에서 힘을 보태고 정돈하는 손',
      '기획형': '큰 그림을 보고 순서를 짜는 눈',
      '독립형': '스스로 판을 짜고 책임지는 힘',
      '현장형': '직접 뛰며 기회를 붙잡는 힘',
    };
    return grid(
      [
        for (final w in workStyle)
          card(k: w == workStyle.first ? '일하는 방식' : '', v: w, d: desc[w]),
      ],
      columns: workStyle.length.clamp(1, 3),
    );
  }

  /// 재물 구조 3칸(본문 보완 — README §5 "`wealth.structure`, `wealth.grade`,
  /// `wealth.combo` → 3칸 카드").
  pw.Widget wealthStructureCards({
    required String structure,
    required String grade,
    required String combo,
  }) {
    const structureDesc = {
      '재다신약': '기회는 많고, 붙드는 힘을 길러야 해요',
      '재다신강': '들어오는 기회를 그대로 소화할 힘이 있어요',
      '재소신강': '적은 기회도 알차게 불려 가는 힘이 있어요',
      '재물과 균형을 맞춰가는 구조': '무리 없이 꾸준히 쌓아 가는 모습이에요',
    };
    const comboDesc = {
      '재물과 명예를 함께': '성과와 이름이 같이 들어와요',
      '꾸준함이 재물로 이어짐': '서두르지 않는 걸음이 재물로 돌아와요',
    };
    return grid([
      card(k: '재물 구조', v: structure, d: structureDesc[structure]),
      card(k: '평생 재물 그릇', v: grade, d: '큰 그릇으로 판단돼요', warm: true),
      card(k: '함께 오는 것', v: combo, d: comboDesc[combo]),
    ], columns: 3);
  }

  /// 저축/투자 체질 3칸(본문 보완 — README §5 "`wealth.saving_type` → 3칸
  /// 카드") — 성향별 고정 문구 3칸을 붙인다(엔진이 계산하는 값은
  /// [savingType] 라벨 자체뿐이므로, 설명 카드 3개는 라벨에 맞춰 고정
  /// 사전에서 선택한다 — "엔진 데이터를 숨기지 않고 그대로 보여준다"는
  /// 원칙에 따라 두 라벨 모두 동등하게 풀세트로 준비해 둔다).
  pw.Widget savingTypeCards(String savingType) {
    final isSaving = savingType == '저축 · 근로형';
    final title = isSaving
        ? '저축 · 근로형 재물 — 체질에 맞는 모으기'
        : '투자 · 사업형 재물 — 체질에 맞는 불리기';
    final cards = isSaving
        ? [
            card(k: '월급', v: '정기적으로 들어오는 돈', d: ''),
            card(k: '정기적금', v: '들어온 날 먼저 떼어 두기', d: ''),
            card(k: '연금', v: '오래 이어 가는 안정 자산', d: ''),
          ]
        : [
            card(k: '사업 자금', v: '기회를 보면 움직이는 돈', d: ''),
            card(k: '분산 투자', v: '한 곳에 쏠리지 않게', d: ''),
            card(k: '종잣돈', v: '기회가 왔을 때 바로 쓰도록', d: ''),
          ];
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          title,
          style: pw.TextStyle(font: bodyBold, fontSize: 9, color: palette.goldText),
        ),
        pw.SizedBox(height: 6),
        grid(cards, columns: 3),
      ],
    );
  }
}

/// 십신 5대 범주(관살/재성/식상/비겁/인성) → 대운 테마 문구 조회(public
/// helper — [DowanyeoPdfBuilder]가 ten_god_category_of 결과로 바로 조회).
String? daewoonThemePhraseOf(String category) => _daewoonThemePhrase[category];
