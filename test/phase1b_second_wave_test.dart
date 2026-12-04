// test/phase1b_second_wave_test.dart
//
// "진행 너 이번에는 정말 반응형 앱 잘 개발해줘" 지시에 따른 Phase 1b(2차)
// 실측. docs/phase0_baseline.md 24화면 중 WrCanvasScaler/FixedAspectCanvas/
// TwoPane/AdaptiveScaffold 등 반응형 처리나 전용 overflow 테스트가 전혀
// 없던 "진짜 미착수 9화면"을 kMatrix(15케이스, test/support/matrix.dart)로
// 실측해 실패 매트릭스를 확정한다.
//
// 9화면(사용자 승인 목록 순서):
//   1. palm_result_screen
//   2. face_result_screen
//   3. face_history_screen
//   4. palm_analyzing_screen
//   5. tarot_intro_screen
//   6. tarot_loading_screen
//   7. gunghap_result_screen
//   8. tour21_screen
//   9. wallet_minimal_screen
//
// [금지 사항] 이 파일은 순수 측정 테스트다. 실패가 발견되어도 이 파일
// 안에서 lib/features/** 코드를 고치지 않는다 — 먼저 15케이스×9화면
// 전체를 측정해 실패 매트릭스를 확정한 뒤, 화면별로 개별 커밋에서
// 수정한다(사용자 승인 작업 순서, TodoWrite 항목 3→4~8).
//
// [네트워크 호출에 대한 주의] 일부 화면(gunghap_result_screen/
// wallet_minimal_screen)은 initState의 addPostFrameCallback에서 실제
// Repository.load()/fetchResult()를 호출한다. 샌드박스에는 외부
// 네트워크가 없으므로 이 호출은 실패하지만, 각 Repository가 예외를
// ApiResult.fail(...)로 감싸 반환하도록 이미 구현되어 있어(기존 코드,
// 이 파일에서 변경하지 않음) FlutterError로 번지지 않는다 — 기존
// test/gunghap_result_blank_screen_test.dart가 이미 이 전제로 동작한다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:flutter_app/core/sound/guinji_sound_service.dart';
import 'package:flutter_app/features/fortune/face/application/face_provider.dart';
import 'package:flutter_app/features/fortune/face/presentation/face_history_screen.dart';
import 'package:flutter_app/features/fortune/face/presentation/face_result_screen.dart';
import 'package:flutter_app/features/fortune/palm/presentation/palm_analyzing_screen.dart';
import 'package:flutter_app/features/fortune/palm/application/palm_provider.dart';
import 'package:flutter_app/features/fortune/palm/presentation/palm_result_screen.dart';
import 'package:flutter_app/features/fortune/tarot/application/tarot_provider.dart';
import 'package:flutter_app/features/fortune/tarot/application/tarot_session_controller.dart';
import 'package:flutter_app/features/fortune/tarot/presentation/tarot_intro_screen.dart';
import 'package:flutter_app/features/fortune/tarot/presentation/tarot_loading_screen.dart';
import 'package:flutter_app/features/gunghap/application/gunghap_provider.dart';
import 'package:flutter_app/features/gunghap/presentation/gunghap_result_screen.dart';
import 'package:flutter_app/features/wallet/presentation/wallet_minimal_screen.dart';
import 'package:flutter_app/features/wishroom/application/wishroom_provider.dart';
import 'package:flutter_app/features/wishroom/core/wr_canvas.dart';
import 'package:flutter_app/features/wishroom/data/wr_api.dart';
import 'package:flutter_app/features/wishroom/features/room/tour21_screen.dart';

import 'support/fortune_fixtures.dart';
import 'support/matrix.dart';

/// tour21_screen 전용 — WishRoomProvider는 실제 네트워크 Repository가
/// 필요 없다(Tour21Screen은 room/me를 직접 읽지 않고 requestTab()만
/// 호출하며, 이 테스트는 탭을 누르지 않으므로 room이 비어 있어도 안전).
class _UnusedWrRepository implements WrRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}

/// 측정 결과 1건(화면 × 케이스).
class _Cell {
  _Cell(this.screen, this.caseName, this.result, [this.detail]);
  final String screen;
  final String caseName;
  final MatrixResult result;
  final String? detail;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  ensureSharedPreferencesMock();

  final cells = <_Cell>[];

  /// 공통 측정 루프. [build]는 매 케이스마다 새로 호출해 Provider 상태가
  /// 케이스 간 오염되지 않게 한다(특히 PalmProvider/FaceProvider 등은
  /// StatefulWidget 내부에서 변이될 수 있음).
  void runMatrix(
    String screenName,
    Widget Function() build, {
    List<dynamic> Function()? providers,
    Duration settle = const Duration(milliseconds: 400),
  }) {
    group(screenName, () {
      for (final c in kMatrix) {
        testWidgets(c.name, (tester) async {
          final errors = await pumpScreen(
            tester,
            build,
            c,
            settle: settle,
            providers: (providers?.call() ?? const []).cast(),
          );
          final overflowErrors = errors.where(isOverflow).toList();
          final otherErrors = errors.where((e) => !isOverflow(e)).toList();
          final MatrixResult result;
          String? detail;
          if (overflowErrors.isNotEmpty) {
            result = MatrixResult.overflowFail;
            detail = overflowErrors.first.exceptionAsString();
          } else if (otherErrors.isNotEmpty) {
            result = MatrixResult.otherFail;
            detail = otherErrors.first.exceptionAsString();
          } else {
            result = MatrixResult.pass;
          }
          cells.add(_Cell(screenName, c.name, result, detail));
          // 이 파일은 "측정"만 한다 — overflow/기타 예외가 나와도 테스트
          // 자체를 fail 처리하지 않고 결과만 수집한다(수정은 다음 단계).
        });
      }
    });
  }

  // ── 1. palm_result_screen ──
  runMatrix(
    'palm_result_screen',
    () => const PalmResultScreen(),
    providers: () => [
      ChangeNotifierProvider<PalmProvider>.value(value: buildPalmProvider()),
      ChangeNotifierProvider<GuinjiSoundService>(
        create: (_) => GuinjiSoundService(),
      ),
    ],
  );

  // ── 2. face_result_screen ──
  runMatrix(
    'face_result_screen',
    () => const FaceResultScreen(),
    providers: () => [
      ChangeNotifierProvider<FaceProvider>.value(value: buildFaceProvider()),
      ChangeNotifierProvider<GuinjiSoundService>(
        create: (_) => GuinjiSoundService(),
      ),
    ],
  );

  // ── 3. face_history_screen ──
  runMatrix(
    'face_history_screen',
    () => const FaceHistoryScreen(),
    providers: () => [
      ChangeNotifierProvider<FaceProvider>.value(
        value: buildFaceProvider(withResult: false),
      ),
    ],
  );

  // ── 4. palm_analyzing_screen ──
  runMatrix(
    'palm_analyzing_screen',
    () => const PalmAnalyzingScreen(),
    providers: () => [
      ChangeNotifierProvider<PalmProvider>.value(
        value: buildPalmProvider(withResult: false),
      ),
    ],
  );

  // ── 5. tarot_intro_screen (Provider 불필요) ──
  runMatrix('tarot_intro_screen', () => const TarotIntroScreen());

  // ── 6. tarot_loading_screen ──
  // settle을 4500ms로 늘린다: 화면 내부의 `Future.delayed(_minRitualDuration
  // =4400ms, ...)`가 참조를 보관하지 않아 dispose에서 취소할 수 없고
  // (lib/ 코드 자체는 "최소 노출 시간 보장"을 위한 정상 설계이며 이 테스트
  // 때문에 변경하지 않는다), settle이 그보다 짧으면 테스트 종료 시점에
  // 해당 타이머가 여전히 pending 상태로 남아
  // `AutomatedTestWidgetsFlutterBinding._verifyInvariants`의
  // `!timersPending` 단언에 걸린다. 4500ms로 충분히 플러시한다.
  runMatrix(
    'tarot_loading_screen',
    () => const TarotLoadingScreen(),
    providers: () => [
      ChangeNotifierProvider<TarotProvider>.value(value: buildTarotProvider()),
      ChangeNotifierProvider<TarotSessionController>.value(
        value: buildTarotSessionController(),
      ),
    ],
    settle: const Duration(milliseconds: 4500),
  );

  // ── 7. gunghap_result_screen ──
  runMatrix(
    'gunghap_result_screen',
    () => const GunghapResultScreen(resultId: 'gr_77'),
    providers: () => [
      ...commonFortuneProviders(),
      ChangeNotifierProvider<GunghapProvider>.value(
        value: buildGunghapProvider(),
      ),
    ],
    settle: const Duration(milliseconds: 500),
  );

  // ── 8. tour21_screen (이미 main_room_screen 안에서 WrCanvasScaler로
  //     감싸져 호출되므로, 측정도 동일한 래핑 조건을 재현한다) ──
  runMatrix(
    'tour21_screen',
    () =>
        WrCanvasScaler(contentHeight: 800, child: Tour21Screen(onEnd: (_) {})),
    providers: () => [
      ChangeNotifierProvider<WishRoomProvider>(
        create: (_) => WishRoomProvider(_UnusedWrRepository()),
      ),
    ],
  );

  // ── 9. wallet_minimal_screen ──
  runMatrix(
    'wallet_minimal_screen',
    () => const WalletMinimalScreen(),
    providers: () => walletMinimalProviders(),
    settle: const Duration(milliseconds: 500),
  );

  tearDownAll(() {
    // ignore: avoid_print
    print('\n=== Phase1b 2차(9화면×15케이스) 실측 결과 ===');
    final byScreen = <String, List<_Cell>>{};
    for (final c in cells) {
      byScreen.putIfAbsent(c.screen, () => []).add(c);
    }
    for (final entry in byScreen.entries) {
      // ignore: avoid_print
      print('\n[${entry.key}]');
      for (final c in entry.value) {
        // ignore: avoid_print
        print(
          '  ${c.caseName}: ${c.result.mark}'
          '${c.detail != null ? ' — ${c.detail!.split('\n').first}' : ''}',
        );
      }
    }
    final fails = cells.where((c) => c.result != MatrixResult.pass).toList();
    // ignore: avoid_print
    print('\n=== 실패 요약 (${fails.length}/${cells.length}) ===');
    for (final f in fails) {
      // ignore: avoid_print
      print('  ${f.screen} / ${f.caseName}: ${f.result.mark}');
    }
  });
}
