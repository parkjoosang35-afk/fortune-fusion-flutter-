// ═══════════════════════════════════════════════════════════════
// [궁합지도 "결과 공유" 화면 완전 빈 화면 버그 — 회귀 방지 테스트]
// 사용자 리포트: 궁합지도 결과 화면에서 공유 아이콘을 눌러 「결과 공유」
// 화면(GunghapShareCardScreen)으로 들어가면 AppBar 타이틀만 보이고
// 본문(세그먼트/카드/Footer 버튼)이 전혀 렌더링되지 않는 완전 빈 화면이
// 뜬다(스크린샷 첨부 — 짙은 네이비 배경에 "결과 공유" 제목만 있고 그
// 아래는 아무것도 없음, 하단 버튼도 없음).
//
// [근본 원인] Footer "이미지 저장 / 링크 복사" 2버튼 Row가
// `crossAxisAlignment: CrossAxisAlignment.stretch`를 쓰는데, 이 Row는
// footer Column(비-flex 자식)의 직계 자식이라 세로 방향으로
// 0~Infinity(루즈) 제약을 받는다. `stretch`가 그 무한 높이를 자식
// (Expanded→GHButton)에게 그대로 강제(tight)하려다
// "BoxConstraints forces an infinite height" 레이아웃 예외를 던지고,
// 이 예외가 화면 전체 레이아웃을 실패시켜 릴리즈 모드에서는 에러
// 오버레이 없이 그냥 빈 화면으로 보인다(위젯 테스트로 동일 예외 최초
// 재현 — `flutter test`가 그대로 던지는 것을 확인). 수정: 해당 Row의
// `crossAxisAlignment: stretch`를 제거(다른 화면의 동일 2버튼 Row
// 패턴 — gunghap_invite_screen.dart 등 — 과 동일하게 기본값 center로
// 복귀, GHButton이 이미 expand:true로 가로 폭을 꽉 채우므로 시각적
// 차이 없음).
//
// [부수 발견 — 같은 조사 중 추가로 찾은 실버그] 정사각(1:1) 포맷으로
// 전환하면 카드 본문(헤더+점수링+하단박스)이 300×300 카드 안에 다
// 들어가지 못해 RenderFlex 오버플로우(최대 ~50px, 인용구 길이에 따라
// 가변)가 발생했다 — 완전 빈 화면은 아니지만(릴리즈에서는 아래쪽이
// 잘려 보임) 실제 사용 경로(세그먼트 토글)에서 항상 재현되는 레이아웃
// 버그라 함께 수정했다. 정사각 모드 전용으로 링 크기(96→78)·패딩·
// 줄간격을 축소해 여유를 확보했다(세로형 수치는 변경 없음).
// ═══════════════════════════════════════════════════════════════
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_app/features/gunghap/domain/gunghap_data.dart';
import 'package:flutter_app/features/gunghap/presentation/gunghap_share_card_screen.dart';

void main() {
  Future<void> pumpScreen(
    WidgetTester tester, {
    int? score,
    String? relationTypeDesc,
  }) => tester.pumpWidget(
    MaterialApp(
      home: GunghapShareCardScreen(
        resultId: 'gr_test',
        ownerName: '나',
        guestName: '상대방',
        major: ghMajorById('love'),
        subDisplay: '연애 궁합',
        score: score,
        relationTypeDesc: relationTypeDesc,
      ),
    ),
  );

  testWidgets('결과 공유 화면이 빈 화면이 아니라 실제 콘텐츠를 렌더링한다', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      score: 82,
      relationTypeDesc: '서로를 이해하는 깊은 인연이 느껴지는 특별한 관계입니다',
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 2));

    // 레이아웃 예외 없이 렌더링됐는지(= 빈 화면 버그 재발 방지).
    expect(tester.takeException(), isNull);

    // AppBar + 세그먼트 + 카드 본문 + Footer 버튼이 전부 실제로 존재.
    expect(find.text('결과 공유'), findsOneWidget);
    expect(find.text('세로형 9:16'), findsOneWidget);
    expect(find.text('정사각 1:1'), findsOneWidget);
    expect(find.text('카카오톡으로 공유'), findsOneWidget);
    expect(find.text('이미지 저장'), findsOneWidget);
    expect(find.text('링크 복사'), findsOneWidget);
    expect(find.textContaining('나 ✦ 상대방'), findsOneWidget);
    expect(find.text('82'), findsOneWidget);
  });

  testWidgets('정사각(1:1) 포맷으로 전환해도 오버플로우 없이 렌더링된다', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      score: 82,
      relationTypeDesc: '서로를 이해하는 깊은 인연이 느껴지는 아주 길고 긴 특별한 관계입니다 정말로요',
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 2));

    await tester.tap(find.text('정사각 1:1'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
    expect(find.text('카카오톡으로 공유'), findsOneWidget);

    // 세로형으로 되돌려도 여전히 정상.
    await tester.tap(find.text('세로형 9:16'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('점수/인용구가 없는 경계 케이스도 오버플로우 없이 렌더링된다', (
    tester,
  ) async {
    await pumpScreen(tester, score: null, relationTypeDesc: null);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('정사각 1:1'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
  });
}
