// [서비스-8 "결과 화면 스크롤(내려보기)" 버그 — 회귀 테스트]
//
// 사용자 신고: "앱에서 결과 내용을 보려고 아래로 내려보기(스크롤)할 때
// 화면이 다시 처음으로 돌아가는 버그 발생".
//
// 근본 원인: `PremiumSajuReadingScreen`은 스크롤 중 "지금 읽는 중"인
// 이야기(활성 칩)가 바뀔 때마다 `_scrollChipIntoView()`를 호출해 상단
// 고정 칩 바(가로 `ListView`, `pinned: true`인 `SliverPersistentHeader`
// 안)에서 해당 칩이 보이도록 자동 스크롤했다. 수정 전에는 이때
// `Scrollable.ensureVisible(chipContext, alignment: 0.5)`(정적 메서드)를
// 썼는데 — 이 메서드는 `scrollable.dart`의
// `while (scrollable != null) { ...; scrollable = Scrollable.maybeOf(context); }`
// 루프대로 "context를 감싼 가장 가까운 Scrollable 하나"가 아니라 **그
// 위에 중첩된 모든 조상 Scrollable까지 전부** 타고 올라가며 각각에
// ensureVisible을 적용한다. 칩(가로 리스트의 자식)은 pinned
// SliverPersistentHeader 안에 있고, 그 Sliver는 바깥쪽 세로
// CustomScrollView의 자식이므로 — 칩을 "보이게" 하려는 호출이 가로
// 리스트뿐 아니라 바깥쪽 세로 스크롤까지 전파되어, 핀 고정된 헤더
// 영역을 화면 중앙(`alignment: 0.5`)에 두려고 시도하면서 **세로 스크롤
// 위치를 강제로 앞쪽(처음 쪽)으로 되돌려 버렸다** — 최소 재현 테스트로
// 직접 확인(세로 위치 1200→0까지 역행, 또는 실제 화면에서는 최대
// 300px 이상의 역행이 반복적으로 발생해 사실상 끝까지 스크롤이 불가능).
//
// 수정: 칩 바(가로 `ListView`)에 전용 `ScrollController`
// (`_chipBarController`)를 달고, `Scrollable.ensureVisible(context)`
// (상위로 전파) 대신 이 컨트롤러의 `position.ensureVisible()`을 직접
// 호출하도록 바꿨다 — 이 호출은 이 컨트롤러가 연결된 가로
// `ScrollPosition` 단 하나에만 적용되고 조상 Scrollable로는 전혀
// 전파되지 않으므로, 바깥쪽 세로 스크롤 위치는 항상 그대로 유지된다
// (`premium_saju_reading_screen.dart`의 `_chipBarController` 필드 설명
// 참고).
//
// 이 테스트는 실제 엔진 분량에 가까운 긴 본문(섹션당 약 3,000자)으로
// 9섹션 전체를 끝까지 연속 드래그하며, 활성 칩이 여러 번 바뀌는 동안
// 세로 스크롤 위치가 단 한 번도 뒤로(이전 값보다 3px 이상) 역행하지
// 않는지 프레임 단위로 검증한다 — 수정 전 코드로 되돌려서 돌려보면
// (git stash로 확인 완료) 최대 약 323px의 역행이 반복적으로 발생하며
// 끝까지 스크롤하는 데 실패한다(reachedEnd == false).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:flutter_app/features/auth/application/auth_provider.dart';
import 'package:flutter_app/features/auth/data/auth_repository.dart';
import 'package:flutter_app/features/auth/domain/user_model.dart';
import 'package:flutter_app/features/premium_saju/application/premium_saju_state.dart';
import 'package:flutter_app/features/premium_saju/domain/premium_saju_story.dart';
import 'package:flutter_app/features/premium_saju/presentation/screens/premium_saju_reading_screen.dart';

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

// 실제 엔진 길이에 가까운 분량(섹션당 약 3000자)으로 늘려, 9개 섹션
// 전체를 스크롤하는 동안 활성 칩이 실제로 여러 번 바뀌도록 한다.
String _buildSectionsJson() {
  final sections = [
    for (final story in kPremiumSajuStories)
      {
        'part_no': story.no,
        'pdf_title': story.title,
        'source': 'llm',
        'text': '이것은 ${story.title} 챕터의 실제 길이에 가까운 본문입니다. ' * 120,
      },
  ];
  final buf = StringBuffer('{"sections":[');
  for (var i = 0; i < sections.length; i++) {
    final s = sections[i];
    if (i > 0) buf.write(',');
    buf.write('{"part_no":${s['part_no']},');
    buf.write('"pdf_title":"${s['pdf_title']}",');
    buf.write('"source":"${s['source']}",');
    buf.write('"text":"${s['text']}"}');
  }
  buf.write(']}');
  return buf.toString();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('[서비스-8 수정 검증] 풀이 열람 화면 전체를 끝까지(9섹션 모두) 연속 '
      '드래그하며, 활성 칩이 여러 번 바뀌어도 메인 세로 스크롤 위치가 뒤로(처음 '
      '쪽으로) 튀지 않는다', (tester) async {
    final repo = _FakeUserAuthRepository();
    final auth = AuthProvider(repo);
    await auth.restoreSession();

    final premiumState = PremiumSajuState();
    premiumState.reportResult = _buildSectionsJson();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<PremiumSajuState>.value(value: premiumState),
        ],
        child: const MaterialApp(home: PremiumSajuReadingScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    final scrollableFinder = find.byType(Scrollable).first;
    final scrollableState = tester.state<ScrollableState>(scrollableFinder);

    double prev = scrollableState.position.pixels;
    double maxExtentSeen = scrollableState.position.maxScrollExtent;
    var sawDrop = false;
    double maxDrop = 0;
    var reachedEnd = false;

    // CustomScrollView는 지연(lazy) 렌더링이라 maxScrollExtent가 스크롤이
    // 진행됨에 따라 점점 더 정확해진다 — 끝에 도달(atEdge)할 때까지
    // 충분히 많이 반복 드래그한다.
    for (var drag = 0; drag < 80; drag++) {
      await tester.drag(scrollableFinder, const Offset(0, -350));
      for (var i = 0; i < 15; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        final pos = scrollableState.position.pixels;
        if (pos < prev - 3) {
          final drop = prev - pos;
          if (drop > maxDrop) maxDrop = drop;
          debugPrint(
            '⚠️ DROP at drag#$drag frame$i: $prev -> $pos (Δ=-${drop.toStringAsFixed(1)})',
          );
          sawDrop = true;
        }
        prev = pos;
      }
      final extent = scrollableState.position.maxScrollExtent;
      if (extent > maxExtentSeen) maxExtentSeen = extent;
      if (scrollableState.position.atEdge &&
          scrollableState.position.pixels > 0) {
        reachedEnd = true;
        debugPrint(
          'reached bottom edge at drag#$drag, pos=${scrollableState.position.pixels}',
        );
        break;
      }
    }
    debugPrint(
      'final pos: ${scrollableState.position.pixels}, '
      'maxExtentSeen=$maxExtentSeen, maxDrop=$maxDrop, reachedEnd=$reachedEnd',
    );

    expect(reachedEnd, isTrue, reason: '전체 스크롤 끝까지 도달하지 못함 — 반복 횟수 부족');
    expect(
      sawDrop,
      isFalse,
      reason:
          '스크롤 중 위치가 뒤로(처음 쪽으로) 튀는 현상이 감지됐다(최대 역행 ${maxDrop}px) '
          '— 서비스-8 버그 재현(수정 실패)!',
    );
  });
}
