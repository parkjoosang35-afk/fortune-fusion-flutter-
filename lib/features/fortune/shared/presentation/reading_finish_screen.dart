// [F18 "풀이 마친 후 안내" — README §3-F18, 신규 화면]
// `reading_finish_flow.dart`의 [finishReading]이 "[풀이 마치기]" 탭 직후
// 도달하는 화면. 사진은 이미 분석 직후(`*_provider.analyze()` 완료 시점)
// 메모리에서 파기된 상태이므로(기존 원칙 #1 — "사진은 서버·디스크에
// 저장하지 않음"), 여기서는 "흩어짐" 연출만 재현하고 실제로 지울 사진
// 데이터는 없다(§6-⑥ "사진 메모리 세션"은 이번 범위에 포함된 별도 추가
// 개발 항목 — README §0 "추가 개발"란 — 이 화면은 그 세션이 도입되기
// 전에도 UI/문구 요구사항을 먼저 만족시킨다).
//
// 기존 `keepReadingForLater` 토스트("풀이를 보관했어요. 나중에 소원방에서
// 동봉할 수 있어요.")는 더 이상 쓰지 않는다(README 명시) — 이 화면 자체가
// 그 피드백을 대체한다.
library;

import 'package:flutter/material.dart';
import '../../guinji/theme/guinji_colors.dart';
import '../../guinji/theme/guinji_typography.dart';
import '../../guinji/widgets/guinji_button.dart';
import '../../guinji/widgets/guinji_screen_bg.dart';
import '../domain/reading_artifact.dart';

class ReadingFinishScreen extends StatefulWidget {
  const ReadingFinishScreen({
    super.key,
    required this.kind,
    required this.saved,
    required this.otherLabel,
    required this.otherRoute,
  });

  final ReadingKind kind;

  /// [선택] "풀이 결과를 글로만 남겨둘게요" 값이 true여서 실제로
  /// `ReadingArtifactStore.save()`가 실행됐는지 여부.
  final bool saved;

  /// "손금도 보기" / "관상도 보기" 버튼 라벨·라우트.
  final String otherLabel;
  final String otherRoute;

  @override
  State<ReadingFinishScreen> createState() => _ReadingFinishScreenState();
}

class _ReadingFinishScreenState extends State<ReadingFinishScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    // README §11: "사진 흩어짐 1.6s → ◇ 0.8s → 제목 0.7s → 카드 350ms 간격
    // → 버튼". 전체를 하나의 컨트롤러 진행률로 단순화해 재현한다.
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isFace = widget.kind == ReadingKind.face;
    final introRoute = isFace
        ? '/ai-fortune/face/intro'
        : '/ai-fortune/palm/intro';
    // [README §2 뒤로가기 표 "F18 안내 | ← | 입구"] 이 화면은 F17 총결과를
    // pushReplacement로 대체하며 도달하므로(분석 중 화면들이 스택에 남지
    // 않도록 하는 기존 Option B 패턴), 시스템 뒤로가기를 가로채 입구로
    // 보낸다 — 기본 pop에 맡기면 분석 로딩 화면으로 돌아가 버린다.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        Navigator.of(
          context,
        ).pushNamedAndRemoveUntil(introRoute, (r) => r.isFirst);
      },
      child: Scaffold(
        body: Stack(
          children: [
            const Positioned.fill(child: GuinjiScreenBg()),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  children: [
                    SizedBox(
                      height: 44,
                      child: Row(
                        children: [
                          InkWell(
                            onTap: () => Navigator.of(
                              context,
                            ).pushNamedAndRemoveUntil('/home', (r) => false),
                            borderRadius: BorderRadius.circular(18),
                            child: Container(
                              width: 36,
                              height: 36,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: GuinjiColors.card,
                                border: Border.all(color: GuinjiColors.line),
                              ),
                              child: Icon(
                                Icons.arrow_back_rounded,
                                size: 18,
                                color: GuinjiColors.fg,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Center(
                              child: Text(
                                isFace ? 'FACE' : 'PALM',
                                style: GuinjiType.monoSm,
                              ),
                            ),
                          ),
                          const SizedBox(width: 36),
                        ],
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            const SizedBox(height: 18),
                            AnimatedBuilder(
                              animation: _ctrl,
                              builder: (context, child) {
                                return _ScatterDiamond(progress: _ctrl.value);
                              },
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'READING · CLOSED',
                              style: GuinjiType.monoSm.copyWith(
                                color: GuinjiColors.accent,
                                fontSize: 10,
                              ),
                            ),
                            const SizedBox(height: 22),
                            Text(
                              '오늘의 풀이를\n고이 접어둘게요',
                              textAlign: TextAlign.center,
                              style: GuinjiType.displayLg,
                            ),
                            const SizedBox(height: 24),
                            _InfoCard(
                              icon: Icons.no_photography_outlined,
                              text: '찍은 ${isFace ? '얼굴' : '손바닥'} 사진은 저장되지 않아요',
                            ),
                            const SizedBox(height: 10),
                            _InfoCard(
                              icon: Icons.lock_outline_rounded,
                              text: widget.saved
                                  ? '풀이는 나만 볼 수 있어요 · 보관함에 글로 남겨뒀어요'
                                  : '풀이는 나만 볼 수 있어요 · 이번엔 따로 남기지 않았어요',
                            ),
                            const SizedBox(height: 10),
                            _InfoCard(
                              icon: Icons.auto_awesome_outlined,
                              text: isFace
                                  ? '관상은 마음을 비추는 거울이에요'
                                  : '손금은 쥐는 대로 자라나요',
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (widget.saved) ...[
                      GuinjiGhostButton(
                        label: '보관함에서 보기',
                        icon: Icons.inventory_2_outlined,
                        onPressed: () => Navigator.of(
                          context,
                        ).pushNamed('/ai-fortune/reading-archive'),
                      ),
                      const SizedBox(height: 10),
                    ],
                    GuinjiPrimaryButton(
                      label: widget.otherLabel,
                      onPressed: () =>
                          Navigator.of(context).pushNamedAndRemoveUntil(
                            widget.otherRoute,
                            (r) => r.isFirst,
                          ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScatterDiamond extends StatelessWidget {
  const _ScatterDiamond({required this.progress});
  final double progress;

  @override
  Widget build(BuildContext context) {
    final fade = progress.clamp(0.0, 1.0);
    return SizedBox(
      width: 140,
      height: 140,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // 흩어지는 입자 — 메모리 사진이 "빛 알갱이로 흩어짐"을 단순
          // 재현(실제 사진 바이트는 이미 분석 직후 파기되어 존재하지
          // 않는다 — 상단 파일 주석 참조).
          for (int i = 0; i < 10; i++)
            Positioned(
              left: 70 + (i.isEven ? 1 : -1) * (10 + i * 7) * fade,
              top: 70 + (i % 3 - 1) * (10 + i * 6) * fade,
              child: Opacity(
                opacity: (1 - fade).clamp(0.0, 1.0),
                child: Container(
                  width: 4,
                  height: 4,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: GuinjiColors.glow,
                    boxShadow: [
                      BoxShadow(
                        color: GuinjiColors.glow.withValues(alpha: 0.6),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: GuinjiColors.line,
                width: 1,
                style: BorderStyle.solid,
              ),
            ),
          ),
          Opacity(
            opacity: fade,
            child: Icon(
              Icons.diamond_outlined,
              size: 36,
              color: GuinjiColors.sigil,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: GuinjiColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: GuinjiColors.line),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: GuinjiColors.crystal),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: GuinjiType.bodySmall)),
        ],
      ),
    );
  }
}
