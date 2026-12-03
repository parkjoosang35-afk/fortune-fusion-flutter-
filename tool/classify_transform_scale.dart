// tool/classify_transform_scale.dart
//
// Phase 1 (1a) — `Transform.scale` 99회 분류 스크립트.
// 귀인지도-반응형-Phase1-지시서.md §A-2②, §C-3①:
//   "Transform.scale 99회는 '위반'이 아니라 '미분류'다. 애니메이션 연출
//    (AnimatedBuilder/Tween 내부)은 정상이고, 화면 본문 전체를 감싸는
//    것만 위반이다. ... 분류 스크립트로 나눈다."
//   판정 기준(§C-3 표): "상위 5줄 내 AnimationController/Tween/
//   AnimatedBuilder 존재 여부. 없으면 '레이아웃 스케일' 후보 → 목록화"
//
// 실행:
//   dart run tool/classify_transform_scale.dart [--lib=lib] [--csv=OUT.csv]
//
// 출력: 콘솔 요약 표 + (옵션) CSV.
//
// 주의(1a 범위 준수): 이 스크립트는 **읽기 전용**이다. lib/ 안의 어떤
// 파일도 수정하지 않는다.

import 'dart:io';

class TransformScaleHit {
  TransformScaleHit({
    required this.filePath,
    required this.lineNumber,
    required this.contextAbove,
    required this.isAnimationLikely,
  });

  final String filePath;
  final int lineNumber; // 1-based, Transform.scale( 이 등장한 줄
  final List<String> contextAbove; // 판정에 사용한 위쪽 5줄
  final bool isAnimationLikely;
}

const _animationMarkers = [
  'AnimationController',
  'Tween',
  'AnimatedBuilder',
  'TweenAnimationBuilder', // Tween 계열 빌더 — 지시서가 든 3개 마커의 실질적 확장
];

/// [lines] 중 0-based [hitIndex] 줄(=Transform.scale( 이 등장한 줄) 기준
/// 위쪽 최대 5줄(§C-3 "상위 5줄")을 본다. 주석 줄도 포함해서 본다 — 애니메이션
/// 빌더의 builder 콜백 시그니처가 주석 바로 아래 오는 경우가 흔하기 때문에
/// 코드만 보면 과소분류될 수 있다(보수적으로 "애니메이션"쪽으로 더 많이
/// 잡아 레이아웃 스케일 후보를 놓치지 않는 방향).
bool _hasAnimationMarkerAbove(List<String> lines, int hitIndex) {
  final start = (hitIndex - 5).clamp(0, lines.length);
  final window = lines.sublist(start, hitIndex + 1);
  for (final line in window) {
    for (final marker in _animationMarkers) {
      if (line.contains(marker)) return true;
    }
  }
  return false;
}

List<TransformScaleHit> scanFile(File file) {
  final hits = <TransformScaleHit>[];
  final lines = file.readAsLinesSync();
  for (var i = 0; i < lines.length; i++) {
    if (lines[i].contains('Transform.scale')) {
      final start = (i - 5).clamp(0, lines.length);
      final context = lines.sublist(start, i + 1);
      final isAnim = _hasAnimationMarkerAbove(lines, i);
      hits.add(
        TransformScaleHit(
          filePath: file.path,
          lineNumber: i + 1,
          contextAbove: context,
          isAnimationLikely: isAnim,
        ),
      );
    }
  }
  return hits;
}

List<TransformScaleHit> scanLib(String libRoot) {
  final hits = <TransformScaleHit>[];
  final dir = Directory(libRoot);
  if (!dir.existsSync()) {
    stderr.writeln('lib root not found: $libRoot');
    return hits;
  }
  final files =
      dir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  for (final f in files) {
    hits.addAll(scanFile(f));
  }
  return hits;
}

String _csvEscape(String s) {
  if (s.contains(',') || s.contains('"') || s.contains('\n')) {
    return '"${s.replaceAll('"', '""')}"';
  }
  return s;
}

void main(List<String> args) {
  var libRoot = 'lib';
  String? csvOut;
  for (final a in args) {
    if (a.startsWith('--lib=')) libRoot = a.substring('--lib='.length);
    if (a.startsWith('--csv=')) csvOut = a.substring('--csv='.length);
  }

  final hits = scanLib(libRoot);
  final animation = hits.where((h) => h.isAnimationLikely).toList();
  final layoutCandidate = hits.where((h) => !h.isAnimationLikely).toList();

  stdout.writeln('=== Transform.scale 분류 결과 (Phase1 §C-3①) ===');
  stdout.writeln('전체 발견: ${hits.length}건');
  stdout.writeln(
    '애니메이션(정상, 상위5줄 내 AnimationController/Tween/AnimatedBuilder 발견): ${animation.length}건',
  );
  stdout.writeln('레이아웃 스케일 후보(미발견 — 수동 재확인 필요): ${layoutCandidate.length}건');
  stdout.writeln('');
  stdout.writeln('--- 레이아웃 스케일 후보 목록 ---');
  for (final h in layoutCandidate) {
    stdout.writeln('${h.filePath}:${h.lineNumber}');
  }

  if (csvOut != null) {
    final buffer = StringBuffer();
    buffer.writeln('file,line,classification,context_above');
    for (final h in hits) {
      final cls = h.isAnimationLikely ? 'animation' : 'layout_candidate';
      final ctx = h.contextAbove.join(' | ');
      buffer.writeln(
        '${_csvEscape(h.filePath)},${h.lineNumber},$cls,${_csvEscape(ctx)}',
      );
    }
    File(csvOut).writeAsStringSync(buffer.toString());
    stdout.writeln('');
    stdout.writeln('CSV 저장: $csvOut');
  }
}
