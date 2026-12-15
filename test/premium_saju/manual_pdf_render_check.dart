// 수동 시각 검증용 — DowanyeoPdfBuilder 9챕터 인포그래픽이 실제로
// PDF 바이트를 생성하는지 확인하기 위한 1회성 스크립트 테스트.
// (영구 유닛 테스트 모음에는 포함하지 않음 — 커밋 직전 삭제 예정)
import 'dart:io';

import 'package:flutter_app/features/home/domain/manseryeok/manseryeok_policy.dart';
import 'package:flutter_app/features/premium_saju/application/premium_saju_state.dart';
import 'package:flutter_app/features/premium_saju/data/dowanyeo_pdf_builder.dart';
import 'package:flutter_app/features/premium_saju/domain/premium_saju_report_data.dart';
import 'package:flutter_app/features/premium_saju/domain/premium_saju_story.dart';
import 'package:flutter_app/features/premium_saju/presentation/premium_saju_theme.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('manual: render full 9-chapter PDF with real engine data', () async {
    final reportData = PremiumSajuReportDataBuilder.build(
      year: 1990,
      month: 5,
      day: 14,
      hour: 10,
      minute: 30,
      gender: 'male',
      calendarType: CalendarInputType.solar,
      asOfYear: 2025,
    );

    final sections = <int, PremiumSajuSectionResult>{
      for (final story in kPremiumSajuStories)
        story.no: PremiumSajuSectionResult(
          partNo: story.no,
          pdfTitle: story.title,
          source: 'llm',
          text:
              '이것은 ${story.title} 챕터의 샘플 본문입니다. ' * 6,
        ),
    };

    final bytes = await DowanyeoPdfBuilder.build(
      sections: sections,
      name: '홍길동',
      birthSummary: '1990년 5월 14일 10:30 · 남',
      themeId: PremiumSajuThemeId.sintong,
      reportData: reportData,
      timeKnown: true,
    );

    final outFile = File('/home/user/flutter_app/manual_check_output.pdf');
    await outFile.writeAsBytes(bytes);
    // ignore: avoid_print
    print('PDF written: ${outFile.path} (${bytes.length} bytes)');
    expect(bytes.length, greaterThan(1000));
  });
}
