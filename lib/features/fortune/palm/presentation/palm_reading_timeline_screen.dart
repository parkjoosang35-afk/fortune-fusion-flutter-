// [v7 통합 — Option B] PalmAnalyzingScreen → (이 화면) → PalmResultScreen.
// PalmProvider의 현재 성공 상태를 ReadingArtifact로 변환해 부위별 타이핑
// 리딩 화면(ReadingTimelineScreen)에 넘기는 얇은 연결 화면. PalmProvider/
// analyze()/결과화면 라우팅은 전혀 변경하지 않는다(기존 시스템 유지 원칙).
//
// [손금 왼손→오른손 순차 촬영 — 옵션 2, 2026-12] 원본 디자인 핸드오프
// (`new_design/관상 손금 인터랙티브.html`의 `PalmFlowV6`)는 "손별 풀이"
// 단계에서 왼손·오른손 각각의 "풀이 전체"를 따로 보여준 뒤에야 "양손
// 비교"(총결과) 화면으로 넘어간다. 이 화면은 그 3단계 구조를 그대로
// 재현한다:
//   1) 왼손 분석 직후(`isSecondHandPending`) → 왼손만의 개별 풀이
//      타임라인(fromPalm(leftResult)), 마지막 CTA "오른손 풀이 이어보기 ›"
//      → [PalmProvider.goToRightHand] 호출 후 촬영 화면으로.
//   2) 오른손 분석 직후(`hasPairResult`, 순차 모드) → 오른손만의 개별 풀이
//      타임라인(fromPalm(rightResult)), 마지막 CTA "◈ 손금 총결과 보기 ›"
//      → 결과 화면(`/ai-fortune/palm/result`)으로. 거기서는 이미
//      `hasPairResult`가 true이므로 기존 로직(C안 커밋분)이 그대로
//      `fromPalmPair()`로 "양손 비교" 총결과를 보여준다(그 로직은 전혀
//      바꾸지 않음).
//   3) 순차 모드가 아니거나(단일 손 경로) 히스토리 재열람이면 기존과
//      완전히 동일하게 `fromPalm(result)` 한 건만 보여준다 — 회귀 없음.
//
// [가짜 데이터 금지 원칙 재확인] 목업의 `MiniPalm` SVG 손금선 비교
// 다이어그램은 목업 전용 샘플 이미지 좌표를 쓰므로 실제 사용자 사진에는
// 적용할 수 없다(이 앱은 분석 직후 사진 바이트를 즉시 파기한다 —
// palm_provider.dart의 `_selectedImageBytes = null`). 따라서 이 화면은
// 사진/다이어그램 대신 "엔진이 실제로 써 준 텍스트"만으로 손별 풀이를
// 구성한다 — 기존 ReadingTimelineScreen의 실루엣 폴백 정책과 동일하다.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../shared/domain/reading_artifact_builder.dart';
import '../../shared/presentation/reading_timeline_screen.dart';
import '../../guinji/widgets/guinji_screen_bg.dart';
import '../application/palm_provider.dart';

class PalmReadingTimelineScreen extends StatelessWidget {
  const PalmReadingTimelineScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PalmProvider>();
    final state = provider.state;
    final result = state.data;
    if (result == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          Navigator.of(context).pushReplacementNamed('/ai-fortune/palm/result');
        }
      });
      return const Scaffold(
        body: Stack(
          children: [
            Positioned.fill(child: GuinjiScreenBg()),
            Center(child: CircularProgressIndicator()),
          ],
        ),
      );
    }

    // [옵션 2 — 3단계 분기] 왼손만 끝났으면 왼손 개별 풀이, 왼손+오른손
    // 모두 끝났으면(순차 모드) 오른손 개별 풀이, 그 외(단일 손/히스토리
    // 재열람)에는 기존과 동일한 단일 아티팩트를 쓴다.
    if (provider.isSecondHandPending) {
      final artifact = ReadingArtifactBuilder.fromPalm(provider.leftResult!);
      return ReadingTimelineScreen(
        key: const ValueKey('palm-reading-left'),
        artifact: artifact,
        headerLabel: '손금 풀이 · 왼손',
        finishLabel: '오른손 풀이 이어보기 ›',
        onFinished: () {
          provider.goToRightHand();
          Navigator.of(
            context,
          ).pushReplacementNamed('/ai-fortune/palm/capture');
        },
      );
    }

    if (provider.sequenceActive && provider.hasPairResult) {
      final artifact = ReadingArtifactBuilder.fromPalm(provider.rightResult!);
      return ReadingTimelineScreen(
        key: const ValueKey('palm-reading-right'),
        artifact: artifact,
        headerLabel: '손금 풀이 · 오른손',
        finishLabel: '◈ 손금 총결과 보기 ›',
        onFinished: () => Navigator.of(
          context,
        ).pushReplacementNamed('/ai-fortune/palm/result', arguments: result.id),
      );
    }

    final artifact = ReadingArtifactBuilder.fromPalm(result);
    return ReadingTimelineScreen(
      key: const ValueKey('palm-reading-single'),
      artifact: artifact,
      onFinished: () => Navigator.of(
        context,
      ).pushReplacementNamed('/ai-fortune/palm/result', arguments: result.id),
    );
  }
}
