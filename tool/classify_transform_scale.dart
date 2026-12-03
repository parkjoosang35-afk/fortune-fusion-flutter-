// tool/classify_transform_scale.dart
//
// Phase 1 (1a/재작업) — `Transform.scale` 3분류 스크립트.
//
// 사용자 결정 1(대화 기록)의 지시대로 2단(애니메이션/후보) 대신
// **3단**으로 분류한다:
//   A. 애니메이션 — AnimationController/Tween/AnimatedBuilder/
//      TweenAnimationBuilder 조상 존재. 정상, 제외.
//   B. 비주얼 연출 — Text 자손이 없는 장식/아이콘/이미지 확대·축소
//      (ClipOval/ClipRRect 장식, IgnorePointer, 히어로 이미지 등).
//      N2(전역 스케일 금지) 위반 아님, 허용.
//   C. 레이아웃 스케일 — Transform.scale(...)이 감싸는 서브트리 안에
//      `Text(` 리터럴이 있거나, `child: child`처럼 외부에서 주입된
//      임의 서브트리(화면 전체일 수 있음)를 그대로 감싸는 경우.
//      위반 후보 → 수정 대상.
//
// v1(초판)의 치명적 결함과 수정 내역:
//   1) **주석을 코드로 오인**: 초판은 raw 소스 라인에서 단순 문자열
//      검색을 했기 때문에, `// Transform.scale로 확대한다` 같은 **주석
//      문장**을 실제 호출로 오탐했다(`web_mobile_frame.dart`의 5건
//      전부가 이 오탐이었음 — 실제 코드에는 Transform.scale이 전혀
//      없고 FittedBox로 이미 교체되어 있었다). 이번 버전은 스캔 전에
//      라인 주석(`//`)과 블록 주석(`/* */`)을 공백으로 치환해 코드만
//      남긴다(줄 번호 보존을 위해 문자 단위 치환, 줄바꿈은 유지).
//   2) **2단 분류만 가능**: "애니메이션이 아니면 전부 위반 후보"로
//      묶었더니 B(정상 비주얼 연출)와 C(진짜 레이아웃 스케일)가 섞여
//      74건이 그대로 "위반 후보"로 보고되었다. 이번 버전은 각
//      Transform.scale(...) 호출의 **괄호 균형이 맞는 전체 인자 블록**을
//      추출해 그 안에 `Text(` 리터럴 또는 `child: child` 패턴이 있는지로
//      B/C를 가른다.
//
// 실행:
//   dart run tool/classify_transform_scale.dart [--lib=lib] [--csv=OUT.csv]
//
// 주의: 이 스크립트는 **읽기 전용**이다. lib/ 안의 어떤 파일도 수정하지
// 않는다.

import 'dart:io';

enum ScaleClass { animation, visualDecoration, layoutScaleCandidate }

class TransformScaleHit {
  TransformScaleHit({
    required this.filePath,
    required this.lineNumber,
    required this.classification,
    required this.reason,
  });

  final String filePath;
  final int lineNumber; // 1-based, Transform.scale( 이 등장한 줄(코드 기준)
  final ScaleClass classification;
  final String reason; // 판정 근거 1줄 요약
}

const _animationMarkers = [
  'AnimationController',
  'Tween',
  'AnimatedBuilder',
  'TweenAnimationBuilder',
];

/// Dart 소스에서 라인 주석(`//`)과 블록 주석(`/* ... */`)을 공백으로
/// 치환한다. 문자열 리터럴 안의 `//`/`/*`는 보존해야 하므로 아주 단순한
/// 상태 기계로 처리한다(문자열 안에서는 주석 마커를 인식하지 않음).
/// 줄 수·줄 길이는 보존한다(개행만 그대로 두고 나머지 문자만 공백 처리).
String stripComments(String source) {
  final buffer = StringBuffer();
  var i = 0;
  final n = source.length;
  var inLineComment = false;
  var inBlockComment = false;
  String? stringQuote; // 현재 문자열 리터럴을 열고 있는 따옴표(단일/삼중 구분은 생략)
  var escapeNext = false;

  while (i < n) {
    final ch = source[i];
    final next = (i + 1 < n) ? source[i + 1] : '';

    if (inLineComment) {
      if (ch == '\n') {
        buffer.write('\n');
        inLineComment = false;
      } else {
        buffer.write(' ');
      }
      i++;
      continue;
    }

    if (inBlockComment) {
      if (ch == '*' && next == '/') {
        buffer.write('  ');
        i += 2;
        inBlockComment = false;
      } else if (ch == '\n') {
        buffer.write('\n');
        i++;
      } else {
        buffer.write(' ');
        i++;
      }
      continue;
    }

    if (stringQuote != null) {
      buffer.write(ch);
      if (escapeNext) {
        escapeNext = false;
      } else if (ch == r'\') {
        escapeNext = true;
      } else if (ch == stringQuote) {
        stringQuote = null;
      }
      i++;
      continue;
    }

    // 주석/문자열 밖
    if (ch == "'" || ch == '"') {
      stringQuote = ch;
      buffer.write(ch);
      i++;
      continue;
    }
    if (ch == '/' && next == '/') {
      inLineComment = true;
      buffer.write('  ');
      i += 2;
      continue;
    }
    if (ch == '/' && next == '*') {
      inBlockComment = true;
      buffer.write('  ');
      i += 2;
      continue;
    }
    buffer.write(ch);
    i++;
  }
  return buffer.toString();
}

/// [source]에서 [openParenIndex]가 가리키는 '(' 문자와 짝이 맞는 ')'의
/// 인덱스를 찾는다(괄호 균형 매칭, 문자열/보간식 내부 괄호는 무시 —
/// Dart 위젯 트리 코드에서 Transform.scale( 인자 블록 추출 목적으로는
/// 충분히 안전한 근사치).
int findMatchingParen(String source, int openParenIndex) {
  var depth = 0;
  for (var i = openParenIndex; i < source.length; i++) {
    final ch = source[i];
    if (ch == '(') depth++;
    if (ch == ')') {
      depth--;
      if (depth == 0) return i;
    }
  }
  return -1; // 못 찾음(비정상 소스) — 호출부에서 안전하게 처리
}

bool _hasAnimationMarkerAbove(List<String> codeLines, int hitLineIdx0) {
  final start = (hitLineIdx0 - 5).clamp(0, codeLines.length);
  final window = codeLines.sublist(start, hitLineIdx0 + 1);
  for (final line in window) {
    for (final marker in _animationMarkers) {
      if (line.contains(marker)) return true;
    }
  }
  return false;
}

List<TransformScaleHit> scanFile(File file) {
  final hits = <TransformScaleHit>[];
  final raw = file.readAsStringSync();
  final stripped = stripComments(raw);
  final codeLines = stripped.split('\n');

  // 코드(주석 제거본) 안에서 'Transform.scale(' 전체 발생 위치를 찾는다.
  final pattern = RegExp(r'Transform\.scale\s*\(');
  for (final m in pattern.allMatches(stripped)) {
    // 몇 번째 줄인지 계산(0-based)
    final before = stripped.substring(0, m.start);
    final lineIdx0 = '\n'.allMatches(before).length;

    final animHit = _hasAnimationMarkerAbove(codeLines, lineIdx0);

    // 인자 블록 추출: m.start는 'Transform.scale(' 전체 매치의 시작이므로
    // 그 매치 문자열 안의 '(' 위치를 찾아 괄호 균형을 맞춘다.
    final openParenIndex = m.end - 1; // 매치 마지막 문자가 '('
    final closeParenIndex = findMatchingParen(stripped, openParenIndex);
    final argBlock = closeParenIndex > openParenIndex
        ? stripped.substring(openParenIndex, closeParenIndex + 1)
        : '';

    final hasTextDescendant =
        RegExp(r'\bText\s*\(').hasMatch(argBlock) ||
        RegExp(r'\bText\.rich\s*\(').hasMatch(argBlock);
    final hasExternalChildInjection =
        RegExp(r'child:\s*child\b').hasMatch(argBlock) ||
        RegExp(r'child:\s*widget\.child\b').hasMatch(argBlock);

    ScaleClass cls;
    String reason;
    if (animHit) {
      cls = ScaleClass.animation;
      reason = '상위 5줄 내 애니메이션 마커 발견';
    } else if (hasTextDescendant) {
      cls = ScaleClass.layoutScaleCandidate;
      reason = '인자 블록 내부에 Text( 리터럴 발견';
    } else if (hasExternalChildInjection) {
      cls = ScaleClass.layoutScaleCandidate;
      reason = '외부에서 주입된 임의 서브트리(child: child)를 그대로 감쌈';
    } else {
      cls = ScaleClass.visualDecoration;
      reason = 'Text 자손 없음, 외부 임의 서브트리 주입 없음 — 장식성 확대/축소로 판단';
    }

    hits.add(
      TransformScaleHit(
        filePath: file.path,
        lineNumber: lineIdx0 + 1,
        classification: cls,
        reason: reason,
      ),
    );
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
  final animation = hits
      .where((h) => h.classification == ScaleClass.animation)
      .toList();
  final visual = hits
      .where((h) => h.classification == ScaleClass.visualDecoration)
      .toList();
  final layoutCandidate = hits
      .where((h) => h.classification == ScaleClass.layoutScaleCandidate)
      .toList();

  stdout.writeln('=== Transform.scale 3분류 결과 (재작업판) ===');
  stdout.writeln('전체 발견(주석 제외, 실제 코드만): ${hits.length}건');
  stdout.writeln('A. 애니메이션(정상): ${animation.length}건');
  stdout.writeln('B. 비주얼 연출(허용): ${visual.length}건');
  stdout.writeln('C. 레이아웃 스케일 후보(위반 → 수정 대상): ${layoutCandidate.length}건');
  stdout.writeln('');
  stdout.writeln('--- C. 레이아웃 스케일 후보 목록 ---');
  for (final h in layoutCandidate) {
    stdout.writeln('${h.filePath}:${h.lineNumber}  (${h.reason})');
  }
  stdout.writeln('');
  stdout.writeln('--- B. 비주얼 연출(허용) 목록 ---');
  for (final h in visual) {
    stdout.writeln('${h.filePath}:${h.lineNumber}  (${h.reason})');
  }

  if (csvOut != null) {
    final buffer = StringBuffer();
    buffer.writeln('file,line,classification,reason');
    for (final h in hits) {
      final cls = switch (h.classification) {
        ScaleClass.animation => 'A_animation',
        ScaleClass.visualDecoration => 'B_visual_decoration',
        ScaleClass.layoutScaleCandidate => 'C_layout_scale_candidate',
      };
      buffer.writeln(
        '${_csvEscape(h.filePath)},${h.lineNumber},$cls,${_csvEscape(h.reason)}',
      );
    }
    File(csvOut).writeAsStringSync(buffer.toString());
    stdout.writeln('');
    stdout.writeln('CSV 저장: $csvOut');
  }
}
