// test/support/critical_cases.dart
//
// Phase 1 — 결정 2(1b-lite). 예산 부족으로 24화면×15케이스 전수 측정
// (docs/phase0_baseline.md 당초 계획)을 24화면×15케이스에서
// **12화면×4케이스**로 축소한다. kMatrix(test/support/matrix.dart) 15종
// 중 "가장 변별력 있는" 4종만 추출했다 — 최소 폭, 폴드 와이드 펼침,
// 짧은 높이+키보드, 글자 200% 확대.
//
// 이 4종을 고른 기준(사용자 지시 원문):
//   - 320x568: 최소 iPhone SE — 폭 부족
//   - 900x1200: 폴드8 와이드 펼침 4:3 — WrCanvasScaler 류의 "폭 기준
//     스케일"이 세로로 과도하게 늘어나는지 보는 케이스
//   - 390x420+keyboard: 짧은 높이 + 키보드 — 입력 폼이 있는 화면에서
//     주로 발생하는 유형
//   - 390x844@2.0: 글자 200% 확대 — textScaler 무시 레이아웃 고정의
//     전형적 증상(버튼/카드 잘림)을 가장 잘 드러냄
//
// kMatrix의 원소를 그대로 재사용한다(새 MatrixCase를 만들지 않음 — 값이
// 어긋나면 1b-lite와 1a의 kMatrix가 서로 다른 기준이 되어버린다).
import 'matrix.dart';

final kCritical = <MatrixCase>[
  kMatrix.firstWhere((c) => c.name == '320x568'),
  kMatrix.firstWhere((c) => c.name == '900x1200'),
  kMatrix.firstWhere((c) => c.name == '390x420+keyboard'),
  kMatrix.firstWhere((c) => c.name == '390x844@2.0'),
];
