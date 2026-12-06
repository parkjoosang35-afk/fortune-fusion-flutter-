// test/phase3_saju_result_matrix_test.dart
//
// 귀인지도-반응형-개발지시서-v1.md §7 Phase 3(긴 글 P1) 사전 실측.
//
// [대상 재확정 — 중복 작업 방지]
// 지시서 원문의 Phase 3 "4화면"(정통사주 결과·사주 상세 해석·관상·손금)을
// 실제 코드베이스에 매핑한 결과:
//   - 관상(face_result_screen) / 손금(palm_result_screen) / 사주 상세 해석
//     (story_detail_screen, 화면⑦)은 이미 과거 세션(Phase1b 2차, Phase2
//     런북 STEP3)에서 kMatrix(15케이스) 또는 kCritical(4케이스)로 실측을
//     마치고 A(유지)/종결 판정을 받았다 — "검증된 코드 유지, 중복 작업
//     금지" 원칙에 따라 이번 Phase 3에서는 재측정만 하고(회귀 확인),
//     수정하지 않는다.
//   - "정통사주 결과"에 1:1 대응하는 화면은 없다(69종 그리드 jeontong_eighty
//     UI가 완전히 삭제되고 saju_renewal 플로우로 통합됨). 가장 가까운
//     후보 2개 — analysis_complete_screen(화면④, 분석완료 연출)과
//     story_preview_screen(화면⑤/⑨, 이야기 미리보기, 긴 글 요약문 포함) —
//     는 반응형 측정 이력이 전혀 없는 **진짜 미착수 화면**이다. 이번 파일은
//     이 2화면을 kMatrix 15케이스로 처음 실측한다.
//
// [측정 먼저, 수정은 그 다음] 이 파일은 순수 측정 테스트다. 실패가
// 발견되어도 이 파일 안에서 lib/features/** 코드를 고치지 않는다.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_app/core/auth/auth_token_store.dart';
import 'package:flutter_app/core/theme/text_scale_provider.dart';
import 'package:flutter_app/features/auth/application/auth_provider.dart';
import 'package:flutter_app/features/auth/data/auth_repository.dart';
import 'package:flutter_app/features/saju_renewal/data/saju_renewal_api.dart';
import 'package:flutter_app/features/saju_renewal/screens/analysis_complete_screen.dart';
import 'package:flutter_app/features/saju_renewal/screens/story_preview_screen.dart';
import 'package:flutter_app/features/saju_renewal/state/saju_renewal_provider.dart';

import 'support/matrix.dart';

/// 일반(짧은) topics/select 응답 — analysis_complete_screen 측정용.
http.Response _topicsSelectResponse() {
  final body = {
    'success': true,
    'data': {
      'first_topic': {
        'topic_id': 'MONEY_001',
        'scene': 'money',
        'title': '테스트 이야기 제목',
        'is_timing': false,
        'evidence_fact_keys': <String>[],
      },
      'candidates': <Map<String, dynamic>>[],
      'key_facts': <String>['wood', 'fire'],
      'fact_schema_version': 'v1',
    },
  };
  return http.Response(
    jsonEncode(body),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

/// 일반(짧은) interpret(summary) 응답.
http.Response _interpretSummaryShortResponse() {
  final body = {
    'success': true,
    'data': {
      'topic_id': 'MONEY_001',
      'title': '테스트 이야기 제목',
      'summary': '테스트 요약 내용입니다. 이것은 마지막 문장입니다.',
      'evidence': {'type': 'elements', 'text': '테스트 근거'},
      'source': 'template',
    },
  };
  return http.Response(
    jsonEncode(body),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

/// [최장 케이스] 실제 서버가 보낼 수 있는 가장 긴 사주 이야기 요약문을
/// 흉내낸다 — P1(긴 글) 패턴의 "최장 케이스로 스크롤 끝까지 도달"
/// 요구(§7 Phase 3)를 충족하기 위해, 일부러 여러 문장·용어 마크업
/// (`[[term|쉬운말]]`)을 포함한 긴 본문을 구성했다.
http.Response _interpretSummaryLongResponse() {
  final longSummary = List.generate(14, (i) {
    return '당신의 사주에서 [[term$i|용어$i]]은(는) 제${i + 1}번째로 중요한 '
        '기운의 흐름을 보여줍니다. 이 흐름은 특히 대인관계와 재물운, '
        '그리고 건강운에 걸쳐 복합적으로 작용하며, 시기에 따라 강약이 '
        '달라지는 특징을 가지고 있습니다.';
  }).join(' ');
  final body = {
    'success': true,
    'data': {
      'topic_id': 'MONEY_001',
      'title': '테스트 이야기 제목(최장)',
      'summary': longSummary,
      'evidence': {
        'type': 'elements',
        'text': '테스트 근거 ' * 20,
      },
      'source': 'template',
    },
  };
  return http.Response(
    jsonEncode(body),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

MockClient _clientWith(http.Response Function() interpretResponse) {
  return MockClient((request) async {
    if (request.url.path.contains('/topics/select')) {
      return _topicsSelectResponse();
    }
    if (request.url.path.contains('/interpret')) {
      return interpretResponse();
    }
    return http.Response('not found', 404);
  });
}

List<SingleChildWidget> _sajuProviders() => [
  ChangeNotifierProvider(create: (_) => AuthProvider(AuthRepository())),
  ChangeNotifierProvider(
    create: (_) => SajuRenewalProvider(SajuRenewalApi()),
  ),
  ChangeNotifierProvider<TextScaleProvider>(create: (_) => TextScaleProvider()),
];

/// kMatrix 각 케이스를 돌며 [build]를 pump하고 overflow 여부를 모은다.
/// 화면이 Provider 비동기 로딩을 필요로 하므로, pumpScreen 내부 settle과
/// 별개로 `startCalculating()` 완료를 기다리는 추가 pump를 거친다.
Future<Map<String, List<FlutterErrorDetails>>> _runMatrix(
  WidgetTester tester,
  Widget Function() build,
  http.Response Function() interpretResponse,
) async {
  final results = <String, List<FlutterErrorDetails>>{};
  for (final c in kMatrix) {
    await http.runWithClient(() async {
      final errors = await pumpScreen(
        tester,
        build,
        c,
        providers: _sajuProviders(),
        settle: const Duration(milliseconds: 50),
      );
      // Provider 비동기 응답을 기다린 뒤 추가 settle.
      final ctx = tester.element(find.byType(MaterialApp));
      unawaited(ctx.read<SajuRenewalProvider>().startCalculating());
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pump(const Duration(milliseconds: 400));
      results[c.name] = errors;
    }, () => _clientWith(interpretResponse));
  }
  return results;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AuthTokenStore.save(token: 'test-token-phase3', userId: 1);
  });

  tearDown(() async {
    await AuthTokenStore.clear();
  });

  group('Phase3 사전실측 — analysis_complete_screen (kMatrix 15케이스)', () {
    testWidgets('짧은 요약 — overflow 0건이어야 한다', (tester) async {
      final results = await _runMatrix(
        tester,
        () => const AnalysisCompleteScreen(),
        _interpretSummaryShortResponse,
      );
      final failures = <String>[];
      results.forEach((name, errors) {
        final overflows = errors.where(isOverflow).toList();
        if (overflows.isNotEmpty) {
          failures.add(
            '[$name]\n${overflows.map((e) => e.toString()).join('\n---\n')}',
          );
        }
      });
      // [Phase2 런북 STEP2] 실패 원문(위젯명/파일:줄/픽셀수)을 그대로
      // 콘솔에 남긴다 — "실패"만 기록하지 않는다.
      // ignore: avoid_print
      if (failures.isNotEmpty) print(failures.join('\n===\n'));
      expect(
        failures,
        isEmpty,
        reason: 'analysis_complete_screen overflow 발견:\n${failures.join('\n')}',
      );
    });
  });

  group('Phase3 사전실측 — story_preview_screen (kMatrix 15케이스, 짧은 요약)', () {
    testWidgets('짧은 요약 — overflow 0건이어야 한다', (tester) async {
      final results = await _runMatrix(
        tester,
        () => const StoryPreviewScreen(),
        _interpretSummaryShortResponse,
      );
      final failures = <String>[];
      results.forEach((name, errors) {
        final overflows = errors.where(isOverflow).toList();
        if (overflows.isNotEmpty) {
          failures.add(
            '[$name]\n${overflows.map((e) => e.toString()).join('\n---\n')}',
          );
        }
      });
      // ignore: avoid_print
      if (failures.isNotEmpty) print(failures.join('\n===\n'));
      expect(
        failures,
        isEmpty,
        reason: 'story_preview_screen(짧은 요약) overflow 발견:\n${failures.join('\n')}',
      );
    });
  });

  group('Phase3 사전실측 — story_preview_screen (kMatrix 15케이스, 최장 케이스)', () {
    testWidgets('최장 요약(14문장+마크업) — overflow 0건, 스크롤 가능해야 한다', (
      tester,
    ) async {
      final results = await _runMatrix(
        tester,
        () => const StoryPreviewScreen(),
        _interpretSummaryLongResponse,
      );
      final failures = <String>[];
      results.forEach((name, errors) {
        final overflows = errors.where(isOverflow).toList();
        if (overflows.isNotEmpty) {
          failures.add(
            '[$name]\n${overflows.map((e) => e.toString()).join('\n---\n')}',
          );
        }
      });
      // ignore: avoid_print
      if (failures.isNotEmpty) print(failures.join('\n===\n'));
      expect(
        failures,
        isEmpty,
        reason:
            'story_preview_screen(최장 케이스) overflow 발견:\n${failures.join('\n')}',
      );
    });

    testWidgets('최장 요약 — 390x844 기준선에서 스크롤로 CTA 영역까지 도달 가능', (
      tester,
    ) async {
      // [Phase2 런북 STEP1 패턴] 최초 시도에서 `pumpAndSettle()`이
      // timeout 났다 — 원인 진단 결과 `SajuSceneBg`
      // (lib/features/saju_renewal/widgets/saju_story_widgets.dart:902-905)
      // 가 `AnimationController(duration: 9초)..repeat()`로 상시 루프
      // 하는 배경 연출이라, 절대 settle되지 않는 것이 당연했다.
      // → **화면 버그가 아니라 테스트 하네스(=pumpAndSettle 오용) 결함.**
      // `pumpAndSettle()` 대신 고정 pump로 교체해 1회성 애니메이션
      // (`_StaggerIn`, 600ms)만 끝나길 기다린다.
      await http.runWithClient(() async {
        await tester.pumpWidget(
          MultiProvider(
            providers: _sajuProviders(),
            child: const MaterialApp(home: StoryPreviewScreen()),
          ),
        );
        final ctx = tester.element(find.byType(StoryPreviewScreen));
        unawaited(ctx.read<SajuRenewalProvider>().startCalculating());
        await tester.pump(const Duration(milliseconds: 80));
        await tester.pump(const Duration(milliseconds: 400));
        // _StaggerIn 최대 delay(270ms) + 자체 600ms 애니메이션 완주 대기.
        await tester.pump(const Duration(milliseconds: 1000));

        // 본문 SingleChildScrollView를 찾아 끝까지 드래그.
        final scrollable = find.byType(Scrollable).first;
        await tester.fling(scrollable, const Offset(0, -2000), 3000);
        // SajuSceneBg가 상시 반복 애니메이션이므로 pumpAndSettle 대신
        // 고정 pump 반복으로 스크롤 관성만 가라앉힌다.
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }

        // 안내 문구(스크롤 최하단 요소)가 화면에 도달 가능해야 한다.
        expect(
          find.text('더 자세한 이유와 시기를 확인해보세요.'),
          findsOneWidget,
          reason: 'D4(긴 콘텐츠 스크롤 가능) 위반: 최장 케이스에서 스크롤 끝까지 '
              '도달해도 마지막 안내 문구를 찾을 수 없음',
        );
      }, () => _clientWith(_interpretSummaryLongResponse));
    });
  });
}
