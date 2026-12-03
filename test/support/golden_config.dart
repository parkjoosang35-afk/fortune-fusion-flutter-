// test/support/golden_config.dart
//
// Phase 1 (1a) — golden 기준선 캡처용 공통 설정.
// 귀인지도-반응형-개발지시서-v1.md §11.5: "폰트 결정성 확보: Pretendard
// FontLoader 등록 후 캡처(미등록 시 Ahem 폰트로 깨짐)".
//
// 이 프로젝트는 이미 `test/flutter_test_config.dart`에서 1% 허용오차
// `goldenFileComparator`를 전역 적용 중이다(샌드박스 간 서브픽셀
// 안티앨리어싱 차이 흡수 목적, 기존 4개 골든 테스트에서 실측 확인됨).
// 이 파일은 그 인프라를 재사용하며 **중복으로 비교기를 재설정하지 않는다**
// — 전역 설정을 덮어쓰면 기존 148개 테스트 중 골든 테스트의 동작이
// 바뀌어 "diff 0줄" 계약(§C-5)을 깨뜨릴 수 있다.
//
// 폰트 로딩은 기존 `test/decor_clip_regression_test.dart` 등에서 쓰는
// 패턴을 그대로 따른다: 시스템에 설치된 NanumSquareR.ttf 바이트를
// 프로젝트가 실제 사용하는 폰트 패밀리 이름(Pretendard 등)에 등록해
// Ahem 폴백을 피한다. 진짜 Pretendard 지적재산 파일을 테스트에서 다시
// 읽는 대신 시스템 폰트를 사용하는 이유는 기존 테스트와 동일 — 레이아웃
// 치수(라인 높이·글자 폭 근사)를 결정적으로 만드는 것이 목적이며, 완전히
// 동일한 서체 렌더링을 보장하려는 것이 아니다(그 책임은 1% 허용오차
// 비교기가 진다).
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show FontLoader;

/// golden 캡처 전 1회 호출. 이미 로드된 경우 재호출해도 안전하다
/// (FontLoader.load()는 매번 새 로더를 쓰므로 중복 호출 비용만 있고
/// 부작용은 없음).
Future<void> loadAppFontsForGolden() async {
  const candidatePaths = [
    '/usr/share/fonts/truetype/nanum/NanumSquareR.ttf',
    '/usr/share/fonts/truetype/nanum/NanumBarunGothic.ttf',
  ];
  final path = candidatePaths.firstWhere(
    (p) => File(p).existsSync(),
    orElse: () => '',
  );
  if (path.isEmpty) {
    // 폰트 파일을 못 찾아도 테스트 자체를 깨뜨리지 않는다 — Ahem 폴백으로
    // golden이 생성되면 캡처 단계에서 바로 드러나므로 여기서 throw하지
    // 않고 조용히 리턴한다(§C-1: 1a는 하네스만, 환경 의존 로직 최소화).
    return;
  }
  final bytes = File(path).readAsBytesSync();
  final data = ByteData.view(bytes.buffer);
  // 이 앱이 실제로 쓰는 폰트 패밀리 이름 전부에 동일 바이트를 등록한다.
  // (lib/core/theme 전역에서 쓰는 패밀리 목록 — pubspec.yaml fonts: 섹션과
  // 1:1 대응)
  const families = ['Pretendard', 'NotoSerifKR', 'GowunBatang', 'IBMPlexMono'];
  for (final family in families) {
    await (FontLoader(family)..addFont(Future.value(data))).load();
  }
}

/// golden 기준선 저장 위치. Phase1-지시서 §C-1 docs/phase0_baseline.md가
/// 참조하는 상대 경로와 일치시킨다.
const String kGoldenBaselineDir = 'test/goldens/baseline';

/// 기준선 캡처 시 고정하는 디바이스 조건(v1.0 §11.5: "Phase 0 기준선:
/// test/goldens/baseline/{screen}/390x844.png").
const double kBaselineWidth = 390;
const double kBaselineHeight = 844;
const double kBaselineDevicePixelRatio = 3.0;
const double kBaselineTextScale = 1.0;
