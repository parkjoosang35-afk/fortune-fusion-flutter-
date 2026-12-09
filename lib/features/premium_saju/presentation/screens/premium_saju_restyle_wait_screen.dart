import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../application/premium_saju_state.dart';
import '../premium_saju_flow.dart';
import '../premium_saju_theme.dart';
import '../widgets/premium_saju_screen_scaffold.dart';
import '../widgets/premium_saju_widgets.dart';
import '../widgets/sigil_painter.dart';
import 'premium_saju_summary_screen.dart';

/// README §5 "13d 다시 엮는 중" (뒤로가기 없음).
///
/// 06h/13c(색상 선택)와 구별되는 **전용 화면**이다 — 07 생성 진행(5단계
/// 감성 문구)과 달리, 13d는 "해석은 다시 하지 않고 PDF 편집만 다시
/// 합니다(약 20초)"라는 단일 메시지만 보여 준다. 두 화면을 하나로
/// 합치지 않는 이유는 README가 명시적으로 문구와 처리 범위(해석 재생성
/// 없음)를 다르게 규정했기 때문이다.
///
/// [서버 연동 메모] Step 3에서는 PDF 재편집 완료 폴링(또는 약 20초 후
/// 단건 완료 응답)으로 아래 `_run()`의 타이머를 교체한다. 리포트 ID는
/// 그대로 유지된다(README "리포트 ID는 같습니다").
class PremiumSajuRestyleWaitScreen extends StatefulWidget {
  const PremiumSajuRestyleWaitScreen({super.key});

  @override
  State<PremiumSajuRestyleWaitScreen> createState() =>
      _PremiumSajuRestyleWaitScreenState();
}

class _PremiumSajuRestyleWaitScreenState
    extends State<PremiumSajuRestyleWaitScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // Step 3 연동 전 임시 대기 시간. 실 서버 연동 시 PDF 재편집 완료
    // 응답(폴링/콜백)으로 대체한다 — 가짜 진행률 표시는 하지 않고 단일
    // 완료 전환만 수행한다(README "약 20초" 범위 내 임시값).
    _timer = Timer(const Duration(seconds: 3), _onDone);
  }

  void _onDone() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const PremiumSajuSummaryScreen()),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    context.watch<PremiumSajuState>();
    return PremiumSajuScreenScaffold(
      screenId: PremiumSajuScreenId.restyleWait,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SpinningSigil(size: 180, opacity: 0.45),
              const SizedBox(height: 24),
              Builder(
                builder: (context) {
                  final colors = PremiumSajuTheme.of(context);
                  return Column(
                    children: [
                      SajuScreenTitle('새로운 색으로\n다시 엮고 있어요', fontSize: 21),
                      const SizedBox(height: 10),
                      SajuBodyText(
                        '해석은 그대로예요. 전체 풀이를\n다시 편집하는 중이에요.',
                        textAlign: TextAlign.center,
                        color: colors.ivory2,
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
