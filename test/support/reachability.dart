// test/support/reachability.dart
//
// Phase 1 (1a) — 라우트 도달성 검사 헬퍼.
// 귀인지도-반응형-Phase1-지시서.md §C-3③:
//   "라우트 도달성: AppRouter named route 88개 + MaterialPageRoute grep →
//    화면 클래스 역매핑. 미도달 화면 목록 별도 표기, 리팩터링 제외"
//
// 설계 메모 (왜 "네비게이션 그래프 전수 실행"이 아니라 "정적 grep"인가):
//   - 167개 화면 전부를 실제로 앱을 띄워 도달시키는 것은 로그인/딥링크
//     토큰/서버 상태 등 외부 의존성이 커서 Phase1 범위(1a=하네스만)를
//     벗어난다.
//   - 대신 "화면 클래스 식별자가 코드베이스 어디에서도 생성자 호출되지
//     않는다"는 사실을 static하게 확인하는 것으로 "강한 신호의 dead
//     screen 후보"를 추려낸다. 이것은 "도달 가능 증명"이 아니라
//     "도달 불가능 후보 선별"이며, 최종 판단(실제로 안 쓰는지)은 Phase 2
//     이후 해당 화면을 작업할 때 담당자가 확인한다 — Phase1-지시서
//     §C-3③ "미도달 화면 목록 별도 표기, 리팩터링 제외"의 의도와 일치.
//
// 이 파일은 순수 Dart(테스트 프레임워크 비의존)라서 tool/ 스크립트에서도
// import 가능하지만, test/support/ 에 두어 위젯 테스트에서도 재사용할 수
// 있게 한다(§C-1 신규 파일 목록이 test/support/reachability.dart로 명시).

import 'dart:io';

/// lib/ 아래 .dart 파일 중 화면(Screen) 클래스 하나를 표현한다.
class ScreenClassInfo {
  const ScreenClassInfo({required this.filePath, required this.className});

  final String filePath;
  final String className;

  @override
  String toString() => '$className ($filePath)';
}

/// [filePath]의 소스에서 `class Xxx extends StatelessWidget/StatefulWidget`
/// 선언을 찾아 첫 번째 "화면급" 클래스(위젯 이름이 파일명과 느슨하게
/// 일치하거나, 가장 먼저 선언된 public 클래스)를 반환한다.
/// 못 찾으면 null.
ScreenClassInfo? extractPrimaryScreenClass(String filePath) {
  final file = File(filePath);
  if (!file.existsSync()) return null;
  final content = file.readAsStringSync();
  final re = RegExp(
    r'class\s+(\w+)\s+extends\s+(?:StatelessWidget|StatefulWidget|ConsumerWidget|ConsumerStatefulWidget|HookWidget)',
  );
  final matches = re.allMatches(content).toList();
  if (matches.isEmpty) return null;
  // 파일명(스네이크케이스)을 파스칼케이스로 변환해 가장 근접한 클래스를
  // 우선 선택한다. 못 찾으면 첫 매치를 사용한다.
  final base = filePath.split('/').last.replaceAll('.dart', '');
  final pascal = base
      .split('_')
      .map((s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1))
      .join();
  for (final m in matches) {
    final name = m.group(1)!;
    if (name.toLowerCase() == pascal.toLowerCase()) {
      return ScreenClassInfo(filePath: filePath, className: name);
    }
  }
  return ScreenClassInfo(
    filePath: filePath,
    className: matches.first.group(1)!,
  );
}

/// `lib/` 전체에서 [className] 생성자 호출(예: `ClassName(`)이
/// 등장하는 모든 파일 경로를 반환한다. 자기 자신의 선언 파일
/// ([declaringFile])은 제외한다 — 클래스 정의 자체에서 생성자가
/// 보이는 것(드물게 내부 factory 패턴)은 "다른 곳에서 참조됨"으로
/// 치지 않는다.
List<String> findReferencingFiles({
  required String libRoot,
  required String className,
  required String declaringFile,
}) {
  final references = <String>[];
  final callRe = RegExp('(?<![A-Za-z0-9_])${RegExp.escape(className)}\\s*\\(');
  final dir = Directory(libRoot);
  for (final entity in dir.listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    if (entity.path == declaringFile) continue;
    final content = entity.readAsStringSync();
    if (callRe.hasMatch(content)) {
      references.add(entity.path);
    }
  }
  return references;
}

/// AppRouter 소스에서 `case '/route':` 패턴으로 선언된 모든 named route
/// 문자열을 추출한다.
List<String> extractNamedRoutes(String appRouterPath) {
  final content = File(appRouterPath).readAsStringSync();
  final re = RegExp(r"case\s+'([^']+)'\s*:");
  return re.allMatches(content).map((m) => m.group(1)!).toList();
}

/// 도달성 판정 결과.
enum ReachabilityVerdict {
  /// named route case에서 직접 생성됨
  namedRoute,

  /// 다른 lib/ 파일에서 `MaterialPageRoute`/직접 생성자 호출로 참조됨
  directReference,

  /// 위 두 경로 모두에서 참조를 찾지 못함 — dead screen 후보
  noReferenceFound,
}

class ReachabilityResult {
  const ReachabilityResult({
    required this.screen,
    required this.verdict,
    required this.referencingFiles,
  });

  final ScreenClassInfo screen;
  final ReachabilityVerdict verdict;
  final List<String> referencingFiles;
}

/// CSV 인벤토리(화면 파일 목록)를 받아 각 화면의 도달성을 판정한다.
/// [screenFiles]는 `docs/phase0_screen_inventory.csv`의 `file` 컬럼 값들.
List<ReachabilityResult> computeReachability({
  required List<String> screenFiles,
  required String libRoot,
  required String appRouterPath,
}) {
  final results = <ReachabilityResult>[];
  for (final filePath in screenFiles) {
    final screen = extractPrimaryScreenClass(filePath);
    if (screen == null) {
      // CSV에 있지만 화면 클래스를 못 찾은 경우 — Phase0 투자조사 당시
      // "missing files: 0" 확인을 전제로 하므로 정상 흐름에서는 발생하지
      // 않아야 한다. 발생하면 noReferenceFound로 표시해 후속 검토 대상에
      // 올린다.
      results.add(
        ReachabilityResult(
          screen: ScreenClassInfo(filePath: filePath, className: '(unknown)'),
          verdict: ReachabilityVerdict.noReferenceFound,
          referencingFiles: const [],
        ),
      );
      continue;
    }
    final refs = findReferencingFiles(
      libRoot: libRoot,
      className: screen.className,
      declaringFile: filePath,
    );
    // app_router.dart 자신이 참조 목록에 있으면 named route 또는
    // MaterialPageRoute 직접 생성 중 하나로 라우팅된 것으로 간주한다.
    final referencedFromRouter = refs.any((p) => p == appRouterPath);
    final verdict = referencedFromRouter
        ? ReachabilityVerdict.namedRoute
        : (refs.isNotEmpty
              ? ReachabilityVerdict.directReference
              : ReachabilityVerdict.noReferenceFound);
    results.add(
      ReachabilityResult(
        screen: screen,
        verdict: verdict,
        referencingFiles: refs,
      ),
    );
  }
  return results;
}
