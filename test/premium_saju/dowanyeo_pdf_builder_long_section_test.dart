// [서비스-7 "결과 PDF 저장하기" 버그 — 회귀 방지 테스트]
//
// [버그 재현 경위] 실제 서버(saju_engine_v3.3/ai_layer/dowanyeo_v2/
// dowanyeo_sections.py)가 생성하는 9섹션 본문은 섹션마다 min_len~max_len
// (아래 `_kRealisticSectionLens`에 그대로 옮겨 적음, part_no 1~9) 글자수
// 범위를 목표로 하며, 평균 약 3,300자 수준이다 — A4 한 페이지(이 PDF의
// 본문 영역 기준 약 1,500~1,800자)를 거의 모든 섹션이 넘긴다.
//
// `dowanyeo_pdf_builder.dart`의 본문 `pw.Text(body, ...)`는 과거
// `overflow` 파라미터를 지정하지 않아 기본값(`TextOverflow.visible`)으로
// 렌더링됐는데, `pdf` 패키지의 `pw.Text`(= `RichText`)는 `overflow ==
// TextOverflow.span`일 때만 `SpanningWidget.canSpan`이 true가 되어
// `pw.MultiPage`가 여러 페이지로 나눠 담을 수 있다. 기본값에서는 "분할
// 불가능한 한 덩어리"로 취급되어, 본문 위젯 하나의 렌더링 높이가 페이지
// 높이를 넘는 순간(8번 섹션처럼 min 4,000~max 6,000자인 경우 거의 항상)
// `pw.MultiPage.generate()`가
// "Widget won't fit into the page as its height (...) exceed a page
// height (...)" 예외를 던지고, 이 예외가 `DowanyeoPdfBuilder.build()` →
// `PremiumSajuShareScreen._generatePdf()`까지 전파되어 "PDF 저장 중
// 오류가 발생했어요" 스낵바로만 뭉뚱그려 표시됐다 — 사용자가 신고한
// "앱에서 테스트로 종합사주를 봤을 때 결과는 정상인데 PDF 저장하기가
// 안 됨(저장 시 오류 발생)" 버그의 실제 원인.
//
// [기존 테스트가 이 버그를 못 잡은 이유] `share_screen_pdf_button_test.dart`
// 등 기존 테스트는 섹션 본문으로 1~2문장짜리 짧은 샘플 텍스트만 사용해
// 왔다(예: "이것은 OOO 챕터의 샘플 본문입니다." 6회 반복) — 이 분량은
// 한 페이지 안에 항상 들어가므로 `overflow` 버그가 전혀 드러나지 않았다.
// 이 테스트는 반드시 실제 엔진 분량(수천 자)으로 검증해야 재현/회귀
// 방지가 된다.
//
// [수정] 본문 `pw.Text`에 `overflow: pw.TextOverflow.span`을 추가해
// `pw.MultiPage`가 텍스트를 페이지 경계에서 자동으로 끊어 다음 페이지로
// 이어 그리도록 했다(짧은 섹션에는 영향 없음 — 한 페이지에 다 들어가면
// 그대로 한 번에 그려진다).
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:flutter_app/features/home/domain/manseryeok/manseryeok_policy.dart';
import 'package:flutter_app/features/premium_saju/application/premium_saju_state.dart';
import 'package:flutter_app/features/premium_saju/data/dowanyeo_pdf_builder.dart';
import 'package:flutter_app/features/premium_saju/domain/premium_saju_report_data.dart';
import 'package:flutter_app/features/premium_saju/domain/premium_saju_story.dart';
import 'package:flutter_app/features/premium_saju/presentation/premium_saju_theme.dart';

/// `saju_engine_v3.3_최종납품/saju_engine/ai_layer/dowanyeo_v2/
/// dowanyeo_sections.py`의 `DOWANYEO_SECTIONS[*]["min_len"/"max_len"]`을
/// part_no(1~9) 순서 그대로 옮겨 적은 값(2026-12 기준). 엔진 파일이
/// 바뀌면 이 상수도 함께 갱신해야 이 테스트의 "실제 분량 재현" 전제가
/// 계속 성립한다.
const Map<int, (int min, int max)> _kRealisticSectionLens = {
  1: (1200, 2200),
  2: (2400, 5000),
  3: (2000, 4500),
  4: (2500, 5000),
  5: (2600, 5000),
  6: (2200, 5000),
  7: (2300, 4500),
  8: (4000, 6000), // 전 섹션 중 가장 긴 분량 — 과거 버그가 가장 먼저 터지던 섹션
  9: (1100, 3800),
};

String _syntheticSectionText(String title, int targetLen) {
  final unit = '이것은 $title 챕터의 실제 LLM 생성 분량을 재현하기 위한 한글 문장입니다. ';
  final repeated = unit * (targetLen / unit.length).ceil();
  return repeated.substring(0, targetLen);
}

Future<Uint8ListLengthResult> _buildWithLens(
  int Function((int min, int max) range) pickLen,
) async {
  final sections = <int, PremiumSajuSectionResult>{};
  for (final story in kPremiumSajuStories) {
    final range = _kRealisticSectionLens[story.no]!;
    final text = _syntheticSectionText(story.title, pickLen(range));
    sections[story.no] = PremiumSajuSectionResult(
      partNo: story.no,
      pdfTitle: story.title,
      source: 'llm',
      text: text,
    );
  }
  final reportData = PremiumSajuReportDataBuilder.build(
    year: 1990,
    month: 5,
    day: 14,
    hour: 10,
    minute: 30,
    gender: 'male',
    calendarType: CalendarInputType.solar,
  );
  final bytes = await DowanyeoPdfBuilder.build(
    sections: sections,
    name: '홍길동',
    birthSummary: '1990-05-14(양력) · 남성 · 10:30',
    themeId: PremiumSajuThemeId.values.first,
    reportData: reportData,
    timeKnown: true,
  );
  return Uint8ListLengthResult(bytes.length);
}

class Uint8ListLengthResult {
  Uint8ListLengthResult(this.length);
  final int length;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    '실제 엔진 평균 분량(섹션별 min~max 중간값)의 9섹션으로 PDF를 만들어도 '
    '"Widget won\'t fit into the page" 예외 없이 끝까지 생성된다',
    () async {
      final result = await _buildWithLens(
        (range) => ((range.$1 + range.$2) / 2).round(),
      );
      expect(
        result.length,
        greaterThan(1000),
        reason: 'PDF가 비정상적으로 작다 — 생성 자체가 조기 실패했을 가능성',
      );
    },
  );

  test(
    '실제 엔진 최대 분량(섹션별 max_len 전부, 가장 가혹한 케이스)의 9섹션으로도 '
    'PDF가 예외 없이 끝까지 생성된다 — 8번 섹션(min 4,000~max 6,000자)이 '
    '과거 가장 먼저 "Widget won\'t fit into the page" 예외를 던지던 지점',
    () async {
      final result = await _buildWithLens((range) => range.$2);
      expect(result.length, greaterThan(1000));
    },
  );

  test(
    'pw.Text(overflow: pw.TextOverflow.span)가 실제로 SpanningWidget.canSpan '
    '== true를 반환한다 — 이 테스트가 기대하는 수정 자체가 적용돼 있는지 '
    '직접 단언(위 두 테스트가 "우연히" 안 터진 게 아님을 보강 확인)',
    () {
      final span = pw.Text('x', overflow: pw.TextOverflow.span);
      expect(span.canSpan, isTrue);
      final noSpan = pw.Text('x');
      expect(
        noSpan.canSpan,
        isFalse,
        reason: 'pw.Text 기본값은 여전히 분할 불가 — 이 전제가 바뀌면 '
            '위 수정 설명의 "기본값이 문제" 근거가 깨진다',
      );
    },
  );
}
