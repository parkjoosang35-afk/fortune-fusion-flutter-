import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../application/premium_saju_state.dart';
import '../domain/premium_saju_report_data.dart';
import '../domain/premium_saju_story.dart';
import '../presentation/premium_saju_theme.dart';
import 'dowanyeo_pdf_chapters.dart';
import 'dowanyeo_pdf_infographics.dart';

/// [Task D2 — PDF 생성/다운로드/공유 연동] 정통종합사주(도완녀) 9섹션
/// 리포트를 실제 PDF 바이트로 렌더링한다.
///
/// [범위] 이 파일은 `PremiumSajuState.reportResult`(saju_engine이 이미
/// 생성해 둔 9섹션 텍스트)를 **그대로 소비만** 한다 — 두 계산 엔진
/// (ManseryeokCoreEngine, saju_engine_v3.3)과 dowanyeo_v2의 본문 생성
/// 로직은 전혀 건드리지 않는다. 여기서 하는 일은 오직 "이미 만들어진
/// 텍스트를 보기 좋은 PDF 레이아웃에 앉히는 것"뿐이다.
///
/// [테마 반영] 06h/13c에서 고른 `reportTheme`의 팔레트(`kPremiumSajuPalettes`)를
/// 그대로 PdfColor로 변환해 표지/본문 포인트 색에 적용한다 — 공유 화면의
/// 기존 안내 문구("고른 색은 앱 화면과 내려받는 PDF에 똑같이 적용돼요")를
/// 처음으로 실제 동작으로 만든다.
///
/// [폰트] 한글 렌더링을 위해 Pretendard(본문)·NotoSerifKR(제목) TTF를
/// 에셋에서 그대로 읽어 임베드한다(새 폰트 파일 추가 없음 — 기존
/// pubspec.yaml 등록 파일 재사용).
class DowanyeoPdfBuilder {
  DowanyeoPdfBuilder._();

  static pw.Font? _bodyFont;
  static pw.Font? _bodyFontBold;
  static pw.Font? _titleFont;

  static Future<void> _ensureFonts() async {
    _bodyFont ??= pw.Font.ttf(
      await rootBundle.load('assets/fonts/Pretendard-Regular.ttf'),
    );
    _bodyFontBold ??= pw.Font.ttf(
      await rootBundle.load('assets/fonts/Pretendard-Bold.ttf'),
    );
    _titleFont ??= pw.Font.ttf(
      await rootBundle.load('assets/fonts/wish_room/NotoSerifKR-Bold.ttf'),
    );
  }

  /// Flutter `Color` → `pdf` 패키지 `PdfColor` 변환. `toARGB32()`로 ARGB
  /// 32bit 정수를 얻은 뒤(Flutter 3.35.4 기준 비권장 API가 아닌 공식 접근자)
  /// `PdfColor.fromInt()`로 그대로 넘긴다.
  static PdfColor _pdf(dynamic flutterColor) {
    // ignore: avoid_dynamic_calls
    final argb = flutterColor.toARGB32() as int;
    return PdfColor.fromInt(argb);
  }

  /// 9섹션 리포트 전체를 PDF 바이트로 빌드한다.
  ///
  /// [sections]는 `PremiumSajuState.sections`(part_no → 결과) 맵, [name]은
  /// 표지에 새길 이름, [birthSummary]는 "1990-05-15(양력) · 여성 · 10:30"
  /// 형태의 한 줄 생년월일 요약, [themeId]는 06h/13c에서 고른 색 테마다.
  ///
  /// [reportData]가 주어지면(= [PremiumSajuReportDataBuilder.build] 결과)
  /// 각 챕터 본문 뒤에 README §5가 정의한 인포그래픽을 덧붙인다 — null이면
  /// (아직 호출부가 엔진 데이터를 준비하지 못한 과거 경로) 기존처럼 본문
  /// 텍스트만 렌더링해 하위 호환을 유지한다. [timeKnown]은 01 챕터의
  /// 시주(시간) 카드 표시 여부에 쓰인다.
  static Future<Uint8List> build({
    required Map<int, PremiumSajuSectionResult> sections,
    required String name,
    required String birthSummary,
    required PremiumSajuThemeId themeId,
    PremiumSajuReportData? reportData,
    bool timeKnown = true,
  }) async {
    await _ensureFonts();
    final palette = kPremiumSajuPalettes[themeId]!;
    final navy = _pdf(palette.navy);
    final gold = _pdf(palette.gold);
    final ivory2 = _pdf(palette.ivory2);
    final paper = _pdf(palette.paper);
    final ink = _pdf(palette.ink);

    final doc = pw.Document(
      title: '$name 님의 정통종합사주',
      author: '귀인지도 · 도완녀',
    );

    final theme = pw.ThemeData.withFont(
      base: _bodyFont!,
      bold: _bodyFontBold!,
    );

    final igPalette = IgPalette(
      navy: navy,
      gold: gold,
      goldText: const PdfColor.fromInt(0xFF9A7A1E),
      ink: ink,
      paper: paper,
      mutedInk: const PdfColor.fromInt(0x8C202634),
    );
    final infographics = DowanyeoInfographics(
      body: _bodyFont!,
      bodyBold: _bodyFontBold!,
      title: _titleFont!,
      palette: igPalette,
    );
    final chapters = reportData == null
        ? null
        : DowanyeoPdfChapters(
            ig: infographics,
            data: reportData,
            timeKnown: timeKnown,
          );

    // ── 표지 ──────────────────────────────────────────────────────────
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        theme: theme,
        margin: pw.EdgeInsets.zero,
        build: (context) {
          return pw.Container(
            color: navy,
            width: double.infinity,
            height: double.infinity,
            child: pw.Column(
              mainAxisAlignment: pw.MainAxisAlignment.center,
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Text(
                  '정통종합사주',
                  style: pw.TextStyle(
                    font: _titleFont,
                    fontFallback: [_bodyFont!],
                    fontSize: 22,
                    color: ivory2,
                  ),
                ),
                pw.SizedBox(height: 18),
                pw.Text(
                  name,
                  style: pw.TextStyle(
                    font: _titleFont,
                    fontFallback: [_bodyFont!],
                    fontSize: 48,
                    color: gold,
                  ),
                ),
                pw.SizedBox(height: 10),
                pw.Text(
                  birthSummary,
                  style: pw.TextStyle(
                    font: _bodyFont,
                    fontSize: 13,
                    color: ivory2,
                  ),
                ),
                pw.SizedBox(height: 60),
                pw.Container(
                  width: 42,
                  height: 1,
                  color: gold,
                ),
                pw.SizedBox(height: 60),
                pw.Text(
                  '도완녀의 아홉 이야기',
                  style: pw.TextStyle(
                    font: _bodyFont,
                    fontSize: 12,
                    color: ivory2,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  '귀인지도',
                  style: pw.TextStyle(
                    font: _bodyFont,
                    fontSize: 11,
                    color: ivory2,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    // ── 차례 ──────────────────────────────────────────────────────────
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        theme: theme,
        margin: const pw.EdgeInsets.fromLTRB(44, 56, 44, 56),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                '차례',
                style: pw.TextStyle(
                  font: _titleFont,
                  fontFallback: [_bodyFont!],
                  fontSize: 22,
                  color: ink,
                ),
              ),
              pw.SizedBox(height: 24),
              for (final story in kPremiumSajuStories)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 14),
                  child: pw.Row(
                    children: [
                      pw.SizedBox(
                        width: 28,
                        child: pw.Text(
                          '${story.no}',
                          style: pw.TextStyle(
                            font: _bodyFontBold,
                            fontSize: 13,
                            color: gold,
                          ),
                        ),
                      ),
                      pw.Expanded(
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              story.title,
                              style: pw.TextStyle(
                                font: _bodyFontBold,
                                fontSize: 13.5,
                                color: ink,
                              ),
                            ),
                            pw.Text(
                              story.ordinal,
                              style: pw.TextStyle(
                                font: _bodyFont,
                                fontSize: 10.5,
                                color: PdfColors.grey600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );

    // ── 본문 9섹션 ────────────────────────────────────────────────────
    for (final story in kPremiumSajuStories) {
      final section = sections[story.no];
      final body = (section != null && section.text.trim().isNotEmpty)
          ? section.text.trim()
          : story.teaser;
      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          theme: theme,
          margin: const pw.EdgeInsets.fromLTRB(44, 56, 44, 56),
          header: (context) => pw.Container(
            alignment: pw.Alignment.centerRight,
            margin: const pw.EdgeInsets.only(bottom: 12),
            child: pw.Text(
              '정통종합사주 · $name',
              style: pw.TextStyle(
                font: _bodyFont,
                fontSize: 9,
                color: PdfColors.grey500,
              ),
            ),
          ),
          footer: (context) => pw.Container(
            alignment: pw.Alignment.center,
            margin: const pw.EdgeInsets.only(top: 12),
            child: pw.Text(
              '${context.pageNumber}',
              style: pw.TextStyle(
                font: _bodyFont,
                fontSize: 9,
                color: PdfColors.grey500,
              ),
            ),
          ),
          build: (context) => [
            pw.Text(
              story.ordinal,
              style: pw.TextStyle(font: _bodyFont, fontSize: 11, color: gold),
            ),
            pw.SizedBox(height: 6),
            pw.Text(
              story.title,
              style: pw.TextStyle(
                font: _titleFont,
                fontFallback: [_bodyFont!],
                fontSize: 20,
                color: ink,
              ),
            ),
            pw.SizedBox(height: 18),
            // [서비스-7 PDF 저장 오류 수정] `pw.Text`는 내부적으로
            // `RichText`를 상속하는데, `RichText.canSpan`은
            // `overflow == TextOverflow.span`일 때만 true가 되어
            // `pw.MultiPage`가 이 위젯을 여러 페이지로 나눠 담을 수
            // 있게 해준다 — 기본값(`TextOverflow.visible`)으로는
            // "분할 불가능한 한 덩어리"로 취급된다.
            //
            // dowanyeo_v2(`dowanyeo_sections.py`)의 실제 섹션 본문은
            // 최소 1,100자~최대 6,000자(평균 약 3,300자)로, A4 한
            // 페이지(이 문서의 본문 영역 높이 약 730pt, 11.5pt 폰트
            // 기준 대략 1,500~1,800자 분량)를 수시로 넘긴다. 분량이
            // 많은 섹션(특히 8번 "min 4,000~max 6,000자")에서는 본문
            // 텍스트 1개 위젯의 렌더링 높이가 페이지 높이를 초과해
            // `pw.MultiPage.generate()`가
            // "Widget won't fit into the page as its height (...)
            // exceed a page height (...)" 예외를 던지고, 그 예외가
            // `DowanyeoPdfBuilder.build()` → `_generatePdf()`까지
            // 전파되어 공유 화면의 넓은 `catch (_)`에서 "PDF 저장
            // 중 오류가 발생했어요"로만 뭉뚱그려 표시됐다 — 사용자가
            // 신고한 "저장 시 오류 발생" 버그의 실제 원인.
            //
            // `overflow: TextOverflow.span`을 지정하면 `canSpan`이
            // true가 되어 `pw.MultiPage`가 텍스트를 페이지 경계에서
            // 자동으로 끊어 다음 페이지로 이어서 그려준다(짧은
            // 섹션에는 아무 영향 없음 — 한 페이지에 다 들어가면
            // 그대로 한 번에 그려짐).
            pw.Text(
              body,
              style: pw.TextStyle(
                font: _bodyFont,
                fontSize: 11.5,
                lineSpacing: 5,
                color: ink,
              ),
              overflow: pw.TextOverflow.span,
            ),
            pw.SizedBox(height: 18),
            ..._chapterInfographicsOf(chapters, story.no, name),
          ],
        ),
      );
    }

    // ── 마지막 페이지(개인정보 안내) ───────────────────────────────────
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        theme: theme,
        margin: const pw.EdgeInsets.fromLTRB(44, 56, 44, 56),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            mainAxisAlignment: pw.MainAxisAlignment.end,
            children: [
              pw.Container(
                padding: const pw.EdgeInsets.all(16),
                decoration: pw.BoxDecoration(
                  color: paper,
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Text(
                  '이 파일은 $name 님 개인 소장용으로 제작되었습니다. '
                  '내용을 무단으로 복제·재배포하지 말아 주세요.',
                  style: pw.TextStyle(
                    font: _bodyFont,
                    fontSize: 10,
                    color: PdfColors.grey700,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );

    return doc.save();
  }

  /// 챕터 번호(1~9) → [DowanyeoPdfChapters]의 해당 조합 함수 호출. [chapters]가
  /// null이면(엔진 데이터 미전달 경로) 빈 리스트를 반환해 기존처럼 본문
  /// 텍스트만 나오게 한다.
  static List<pw.Widget> _chapterInfographicsOf(
    DowanyeoPdfChapters? chapters,
    int storyNo,
    String name,
  ) {
    if (chapters == null) return const [];
    switch (storyNo) {
      case 1:
        return chapters.chapter1();
      case 2:
        return chapters.chapter2();
      case 3:
        return chapters.chapter3();
      case 4:
        return chapters.chapter4();
      case 5:
        return chapters.chapter5();
      case 6:
        return chapters.chapter6();
      case 7:
        return chapters.chapter7();
      case 8:
        return chapters.chapter8();
      case 9:
        return chapters.chapter9(name);
      default:
        return const [];
    }
  }
}
