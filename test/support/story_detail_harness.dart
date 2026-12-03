// test/support/story_detail_harness.dart
//
// [Phase2 런북 STEP 3] "HTTP 모킹을 새로 짜지 마라. 이미 있는 테스트를
// 재사용한다" — test/story_detail_screen_c07_test.dart의 `wrap()` /
// `pumpToDetail()` / mock response 헬퍼들을 **그대로(로직 변경 없이)**
// 이 공용 파일로 옮긴 것이다. 새 모킹 금지 원칙을 지키기 위해 기존
// 테스트가 검증해 온 요청/응답 포맷을 1바이트도 바꾸지 않았다.
//
// story_detail_screen_c07_test.dart는 이 파일의 함수를 import해서 쓰도록
// 바뀌었다(중복 제거) — 기존 C-07a/c/d 테스트는 그대로 통과해야 한다.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

import 'package:flutter_app/core/theme/text_scale_provider.dart';
import 'package:flutter_app/features/auth/application/auth_provider.dart';
import 'package:flutter_app/features/auth/data/auth_repository.dart';
import 'package:flutter_app/features/saju_renewal/data/saju_renewal_api.dart';
import 'package:flutter_app/features/saju_renewal/screens/story_detail_screen.dart';
import 'package:flutter_app/features/saju_renewal/state/saju_renewal_provider.dart';

http.Response storyDetailTopicsSelectResponse() {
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

http.Response storyDetailInterpretSummaryResponse() {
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

/// n=4(시기) 블록까지 전부 포함한 5블록 detail 응답.
http.Response storyDetailInterpretFullResponse() {
  final body = {
    'success': true,
    'data': {
      'topic_id': 'MONEY_001',
      'title': '테스트 이야기 제목',
      'blocks': [
        {'n': 1, 'body': '핵심 블록 본문'},
        {
          'n': 2,
          'body': '왜 블록 본문',
          'evidence': {'type': 'elements', 'text': '근거 텍스트'},
        },
        {'n': 3, 'body': '생활 블록 본문'},
        {
          'n': 4,
          'body': '시기 블록 본문',
          'timing': {'luck_index': 2},
        },
        {'n': 5, 'body': '포인트 블록 본문'},
      ],
      'source': 'template',
    },
  };
  return http.Response(
    jsonEncode(body),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

/// n=4(시기) 블록이 없는(Fact 못 찾음) 4블록 detail 응답 — C-07c용.
http.Response storyDetailInterpretNoTimingResponse() {
  final body = {
    'success': true,
    'data': {
      'topic_id': 'MONEY_001',
      'title': '테스트 이야기 제목',
      'blocks': [
        {'n': 1, 'body': '핵심 블록 본문'},
        {
          'n': 2,
          'body': '왜 블록 본문',
          'evidence': {'type': 'elements', 'text': '근거 텍스트'},
        },
        {'n': 3, 'body': '생활 블록 본문'},
        {'n': 5, 'body': '포인트 블록 본문'},
      ],
      'source': 'template',
    },
  };
  return http.Response(
    jsonEncode(body),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

/// [1b-lite 전용 신규 추가] 긴 본문 블록 5개 — ClipRect+긴 글 overflow
/// 측정용(귀인지도-Phase2-런북.md 12화면 목록 §12). 기존 3개 response
/// 함수(topics/summary/full/noTiming)는 1바이트도 바꾸지 않았고, 이
/// 함수만 1b-lite 측정을 위해 신규로 추가했다.
http.Response storyDetailInterpretLongBodyResponse() {
  const long =
      '이 블록은 1b-lite 긴 글 측정을 위해 의도적으로 아주 길게 작성한 '
      '본문입니다. ClipRect로 감싸인 상단 헤더 블러 영역과는 별개로, '
      '본문 Column 자체가 좁은 화면과 글자 확대 조합에서 넘치는지를 '
      '확인하기 위한 문단입니다. 문장을 계속 이어서 충분히 길게 만들어야 '
      '실제 좁은 뷰포트에서 스크롤 없이는 다 보이지 않는 분량이 됩니다. '
      '사주 해석 블록은 보통 이 정도 길이이거나 그보다 더 긴 경우도 '
      '흔하므로, 이 문단 길이는 과장이 아니라 실제 사용 사례에 가깝게 '
      '맞춘 것입니다.';
  final body = {
    'success': true,
    'data': {
      'topic_id': 'MONEY_001',
      'title': '테스트 이야기 제목(긴 본문)',
      'blocks': [
        {'n': 1, 'body': long},
        {
          'n': 2,
          'body': long,
          'evidence': {'type': 'elements', 'text': '근거 텍스트'},
        },
        {'n': 3, 'body': long},
        {
          'n': 4,
          'body': long,
          'timing': {'luck_index': 2},
        },
        {'n': 5, 'body': long},
      ],
      'source': 'template',
    },
  };
  return http.Response(
    jsonEncode(body),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

MockClient storyDetailClientWith(http.Response Function() detailResponse) {
  return MockClient((request) async {
    if (request.url.path.contains('/topics/select')) {
      return storyDetailTopicsSelectResponse();
    }
    if (request.url.path.contains('/interpret')) {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      if (body['mode'] == 'detail') {
        return detailResponse();
      }
      return storyDetailInterpretSummaryResponse();
    }
    return http.Response('not found', 404);
  });
}

// [2026-11-14 나머지 실패 조사] StoryDetailScreen이 "결과페이지 글씨
// 확대" 기능(커밋 e294710f)의 ResultTextScaleOverlay(TextScaleProvider
// 필요)로 감싸져 ProviderNotFoundException이 발생했다 — 레이아웃/로직
// 버그가 아니라 테스트 인프라가 신규 기능을 따라가지 못한 것이다.
Widget storyDetailWrap() {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => AuthProvider(AuthRepository())),
      ChangeNotifierProvider(
        create: (_) => SajuRenewalProvider(SajuRenewalApi()),
      ),
      ChangeNotifierProvider<TextScaleProvider>(
        create: (_) => TextScaleProvider(),
      ),
    ],
    child: const MaterialApp(home: StoryDetailScreen()),
  );
}

/// StoryDetailScreen에 도달하기까지 필요한 Provider 상태(currentTopic +
/// detailState=success)를 실제 HTTP 흐름(startCalculating →
/// onAccessGranted)으로 만든다.
///
/// [mediaQueryData]는 [Phase2 런북 STEP 3] 1b-lite 4케이스 측정을 위해
/// 추가한 선택 인자다 — 기본값 null이면 기존 C-07 테스트와 완전히 동일하게
/// 동작한다(로직 변경 없음). 값을 주면 test/support/matrix.dart의
/// pumpScreen()과 동일하게 MaterialApp **바깥**에 MediaQuery를 둔다.
Future<void> pumpToStoryDetail(
  WidgetTester tester,
  http.Response Function() detailResponse, {
  MediaQueryData? mediaQueryData,
}) async {
  final app = storyDetailWrap();
  await tester.pumpWidget(
    mediaQueryData == null
        ? app
        : MediaQuery(data: mediaQueryData, child: app),
  );
  final context = tester.element(find.byType(StoryDetailScreen));
  final provider = context.read<SajuRenewalProvider>();
  unawaited(provider.startCalculating());
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump();
  await provider.onAccessGranted();
  await tester.pump();
  await tester.pump();
}
