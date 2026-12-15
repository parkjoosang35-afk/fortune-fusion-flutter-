// 수동 시각 검증 스크립트(DowanyeoPdfBuilder.build() 직접 호출)와는 달리,
// 이 테스트는 실제 화면(PremiumSajuShareScreen)을 그대로 pump하고 실제
// "⇩ 기기에 PDF 저장" 버튼을 tap()해서, 화면의 버튼 핸들러
// (_handleSave → _generatePdf → Printing.sharePdf)가 실제로 실행되는
// 전체 경로를 검증한다. — 사용자 지적: "스크립트로 호출한 것"과
// "실제 화면 버튼을 눌렀을 때"는 다른 검증이므로 분리해서 확인.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
// ignore: implementation_imports
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:printing/printing.dart';
// ignore: implementation_imports
import 'package:printing/src/interface.dart';
import 'package:provider/provider.dart';

import 'package:flutter_app/features/auth/application/auth_provider.dart';
import 'package:flutter_app/features/auth/data/auth_repository.dart';
import 'package:flutter_app/features/auth/domain/user_model.dart';
import 'package:flutter_app/features/premium_saju/application/premium_saju_state.dart';
import 'package:flutter_app/features/premium_saju/domain/premium_saju_story.dart';
import 'package:flutter_app/features/premium_saju/presentation/screens/premium_saju_share_screen.dart';

/// [핵심 교차검증] `printing` 패키지는 실제 OS 공유 시트를 네이티브
/// `MethodChannel('net.nfet.printing')`로 호출한다 — 위젯 테스트 VM에는
/// 이 플러그인의 네이티브 구현이 없어 그대로 두면 `Printing.sharePdf()`
/// 호출 자체가 `MissingPluginException`을 던지고, 화면의 `_handleSave()`는
/// 이를 "PDF 생성 실패"와 똑같은 catch 블록·스낵바로 처리해버려서
/// "버튼을 눌렀는데 에러 스낵바가 안 떴다"만으로는 실제 PDF 바이트가
/// `DowanyeoPdfBuilder.build()`에서 제대로 만들어졌는지 증명할 수 없다.
///
/// 그래서 `PrintingPlatform.instance`를 이 테스트 전용 Fake 구현으로
/// 교체해 네이티브 채널을 완전히 우회하고, `_handleSave()`가 실제로
/// 넘기는 PDF bytes/filename을 가로채 직접 검증한다. 이러면
/// "버튼 탭 → _handleSave → _generatePdf → DowanyeoPdfBuilder.build() →
/// Printing.sharePdf(bytes: ...)"라는 실제 코드 경로 전체가, 네이티브
/// 플러그인 유무와 무관하게 "진짜 PDF 바이트가 나왔는지"까지 확정적으로
/// 검증된다.
class _FakePrintingPlatform extends PrintingPlatform
    with MockPlatformInterfaceMixin {
  Uint8List? capturedBytes;
  String? capturedFilename;

  @override
  Future<PrintingInfo> info() async => const PrintingInfo(canShare: true);

  @override
  Future<bool> layoutPdf(
    Printer? printer,
    LayoutCallback onLayout,
    String name,
    PdfPageFormat format,
    bool dynamicLayout,
    bool usePrinterSettings,
    OutputType outputType,
    bool forceCustomPrintPaper,
  ) async => true;

  @override
  Future<List<Printer>> listPrinters() async => [];

  @override
  Future<Printer?> pickPrinter(Rect bounds) async => null;

  @override
  Future<bool> sharePdf(
    Uint8List bytes,
    String filename,
    Rect bounds,
    String? subject,
    String? body,
    List<String>? emails,
  ) async {
    capturedBytes = bytes;
    capturedFilename = filename;
    return true;
  }

  @override
  Future<Uint8List> convertHtml(
    String html,
    String? baseUrl,
    PdfPageFormat format,
  ) async => Uint8List(0);

  @override
  Stream<PdfRaster> raster(Uint8List document, List<int>? pages, double dpi) =>
      const Stream.empty();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    '공유 화면에서 "⇩ 기기에 PDF 저장" 버튼을 직접 탭하면 _handleSave가 '
    '실행되어 DowanyeoPdfBuilder.build()까지 실제로 호출된다(크래시 없음)',
    (tester) async {
      // 1990-05-14 · 남성 · 10:30 양력 회원 — 실제 로그인 사용자와 동일한
      // 형태의 UserModel을 AuthProvider.state에 직접 주입한다(네트워크
      // 호출 없이 "로그인된 상태"를 재현 — AuthRepository는 사용되지
      // 않으므로 실제 네트워크를 타지 않는다).
      // AuthProvider에 공개 setter가 없으므로, LoadState.success(user)를
      // 직접 만들 수 있는 테스트 전용 리플렉션 대신 — 실제로 존재하는
      // 유일한 공개 경로인 restoreSession()을 모킹하기보다, 내부 _state가
      // private이라 직접 접근이 불가능하다. 대신 AuthRepository를
      // 서브클래싱해 restoreSession()이 즉시 테스트 사용자 UserModel을
      // 반환하도록 하고, AuthProvider.restoreSession()을 호출해 간접
      // 주입한다 — 이것이 코드베이스가 실제로 로그인 상태를 만드는
      // 유일한 공개 경로다.
      final fakePrinting = _FakePrintingPlatform();
      PrintingPlatform.instance = fakePrinting;

      final repo = _FakeUserAuthRepository();
      final auth = AuthProvider(repo);
      await auth.restoreSession();
      expect(auth.isLoggedIn, isTrue, reason: '테스트 사용자 로그인 상태 주입 실패');

      final premiumState = PremiumSajuState();
      premiumState.timeKnown = true;
      // sections getter는 reportResult(JSON 문자열)를 파싱한 결과이므로,
      // 서버 응답과 동일한 포맷으로 9섹션을 채운다.
      premiumState.reportResult = _buildSectionsJson();
      expect(
        premiumState.sections.length,
        9,
        reason: 'reportResult 파싱 실패 — sections가 비어있으면 _generatePdf가 '
            '조기 반환하여 실제 빌드 경로를 타지 않는다',
      );

      // [GoldButton 유의] 이 위젯은 무한 반복 sheen 애니메이션
      // (`AnimationController(...)..repeat()`)을 갖고 있어 pumpAndSettle()이
      // 영원히 끝나지 않는다 — PDF 로직과 무관한 UI 애니메이션 특성이므로
      // 이 테스트 전체에서 pumpAndSettle 대신 고정 시간 pump()만 사용한다.
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider<PremiumSajuState>.value(value: premiumState),
          ],
          child: const MaterialApp(home: PremiumSajuShareScreen()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));

      // 실제 화면에 노출되는 정확한 라벨로 버튼을 찾는다(premium_saju_share_screen.dart
      // GoldButton(label: '⇩ 기기에 PDF 저장') — 하드코딩 문자열 그대로).
      final saveButtonFinder = find.text('⇩ 기기에 PDF 저장');
      expect(saveButtonFinder, findsOneWidget, reason: '저장 버튼이 화면에 없음');

      await tester.tap(saveButtonFinder);
      // _handleSave 내부에서 setState(_busy = true) → PDF 생성(비동기, 폰트
      // 로드+9챕터 렌더링이라 수백 ms 소요) → Printing.sharePdf(플러그인
      // MethodChannel, 테스트 환경에서는 플러그인 바인딩이 없어
      // MissingPluginException이 발생할 수 있음 — 이는 PDF *생성*이 아니라
      // OS 공유 시트 호출 단계의 한계이므로 별도로 허용). sheen 애니메이션이
      // 무한 반복이라 pumpAndSettle을 쓸 수 없으므로 고정 pump 여러 번으로
      // PDF 생성 Future가 완료될 시간을 확보한다.
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }

      // 버튼을 눌렀는데도 화면이 크래시하지 않고 여전히 렌더링되고
      // 있다는 것 자체가 1차 검증 포인트 — _generatePdf()가 예외를
      // 던졌다면 catch 블록에서 스낵바를 띄우고 정상 종료한다(앱이
      // 죽지 않는다).
      expect(find.byType(PremiumSajuShareScreen), findsOneWidget);

      // [핵심 검증] 네이티브 플러그인을 Fake로 완전히 대체했으므로,
      // 이제는 "에러 스낵바가 안 떴다"는 간접 신호가 아니라 —
      // Printing.sharePdf()에 실제로 넘어온 bytes를 직접 확정적으로
      // 검증한다. 이 값이 채워져 있다는 것은 버튼 탭 →
      // _handleSave() → _generatePdf() → DowanyeoPdfBuilder.build()가
      // 예외 없이 끝까지 실행되어 진짜 PDF 바이트를 만들어냈고, 그
      // 바이트가 그대로 Printing.sharePdf()까지 전달됐다는 뜻이다
      // (네이티브 플러그인 유무와 무관 — Fake가 네이티브 채널을
      // 완전히 대체했기 때문).
      expect(
        find.text('PDF 저장 중 오류가 발생했어요. 다시 시도해주세요.'),
        findsNothing,
        reason:
            '네이티브 플러그인을 Fake로 대체했는데도 오류 스낵바가 떴다면 '
            '_generatePdf()(=DowanyeoPdfBuilder.build() 포함) 자체가 '
            '실패했다는 뜻 — 진짜 버그.',
      );
      expect(
        fakePrinting.capturedBytes,
        isNotNull,
        reason:
            'Printing.sharePdf()에 bytes가 전달되지 않았다 — _handleSave()가 '
            'PDF 생성 전에 조기 반환했거나 배선이 끊어졌다는 뜻.',
      );
      final bytes = fakePrinting.capturedBytes!;
      // 실제 PDF 파일의 매직 바이트("%PDF-")로 시작하는지 확인 —
      // 이것이 "빈 바이트 배열"이나 "에러 placeholder"가 아니라 진짜
      // pdf 패키지가 렌더링한 PDF 문서임을 바이트 레벨에서 증명한다.
      expect(bytes.length, greaterThan(1000), reason: 'PDF가 비정상적으로 작다');
      final header = String.fromCharCodes(bytes.take(5));
      expect(header, '%PDF-', reason: 'Printing.sharePdf()에 전달된 바이트가 PDF 포맷이 아니다');
      expect(
        fakePrinting.capturedFilename,
        contains('정통종합사주'),
        reason: '파일명이 예상 패턴과 다르다',
      );
    },
  );
}

/// 서버 호출 없이 restoreSession()이 즉시 테스트 사용자를 반환하도록
/// 하는 테스트 전용 서브클래스 — 실제 네트워크 I/O 없이 "로그인된
/// AuthProvider.currentUser"를 공식 공개 API(restoreSession)로 만든다.
class _FakeUserAuthRepository extends AuthRepository {
  @override
  Future<UserModel?> restoreSession() async {
    return const UserModel(
      id: 'test-user-1',
      nickname: '홍길동',
      realName: '홍길동',
      birthDate: '1990-05-14',
      birthTime: '10:30',
      isLunar: false,
      isLeapMonth: false,
      birthTimeUnknown: false,
      gender: 'male',
    );
  }
}

String _buildSectionsJson() {
  final sections = [
    for (final story in kPremiumSajuStories)
      {
        'part_no': story.no,
        'pdf_title': story.title,
        'source': 'llm',
        'text': '이것은 ${story.title} 챕터의 샘플 본문입니다. ' * 6,
      },
  ];
  // dart:convert 없이 간단한 수동 JSON 조립(섹션 텍스트에 특수문자 없음 —
  // 한글/마침표/공백만 포함되므로 안전).
  final buf = StringBuffer('{"sections":[');
  for (var i = 0; i < sections.length; i++) {
    final s = sections[i];
    if (i > 0) buf.write(',');
    buf.write('{"part_no":${s['part_no']},');
    buf.write('"pdf_title":${_jsonStr(s['pdf_title'] as String)},');
    buf.write('"source":${_jsonStr(s['source'] as String)},');
    buf.write('"text":${_jsonStr(s['text'] as String)}}');
  }
  buf.write(']}');
  return buf.toString();
}

String _jsonStr(String s) {
  final escaped = s.replaceAll('\\', r'\\').replaceAll('"', '\\"');
  return '"$escaped"';
}
