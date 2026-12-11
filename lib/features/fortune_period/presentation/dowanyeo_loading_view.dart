/// [오늘의 운세 — 도완녀체 로딩(인트로) 화면]
///
/// 디자인 핸드오프 `design_handoff_today_fortune/README.md` §5-1을 1:1로
/// 포팅한다. 운세를 불러오는 동안 기대감을 만들고 도완녀 선생님을
/// 소개하는 용도 — 최소 5.6초 연출(실제 대기 시간 로직은
/// `fortune_period_screen.dart`의 `_load()`가 담당하고, 이 위젯은 순수하게
/// 시각 연출만 맡는다).
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/dowanyeo_today_theme.dart';

const List<String> _kLoadingPhrases = [
  '밤하늘의 별자리를 살피는 중',
  '오늘의 일진을 짚는 중',
  '당신 곁의 귀인을 찾는 중',
  '운세를 정성껏 적는 중',
];

const String _kHeroAsset = 'assets/images/dowanyeo_today/dowanyeo_hero.png';

class DowanyeoLoadingView extends StatefulWidget {
  const DowanyeoLoadingView({super.key, this.onBack});

  final VoidCallback? onBack;

  @override
  State<DowanyeoLoadingView> createState() => _DowanyeoLoadingViewState();
}

class _DowanyeoLoadingViewState extends State<DowanyeoLoadingView>
    with TickerProviderStateMixin {
  late final AnimationController _zoomCtrl;
  late final AnimationController _progressCtrl;
  int _phraseIndex = 0;
  Timer? _phraseTimer;

  @override
  void initState() {
    super.initState();
    _zoomCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    )..forward();
    _progressCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5600),
    )..forward();
    _phraseTimer = Timer.periodic(const Duration(milliseconds: 1350), (t) {
      if (!mounted) return;
      if (_phraseIndex >= _kLoadingPhrases.length - 1) {
        t.cancel();
        return;
      }
      setState(() => _phraseIndex++);
    });
  }

  @override
  void dispose() {
    _zoomCtrl.dispose();
    _progressCtrl.dispose();
    _phraseTimer?.cancel();
    super.dispose();
  }

  String get _dateLabel {
    const weekday = ['월', '화', '수', '목', '금', '토', '일'];
    final now = DateTime.now();
    final w = weekday[now.weekday - 1];
    final mm = now.month.toString().padLeft(2, '0');
    final dd = now.day.toString().padLeft(2, '0');
    return '${now.year} · $mm · $dd · $w요일';
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;
    final bottomPad = MediaQuery.of(context).padding.bottom;

    // [버그 수정 — 사진과 글씨 겹침, 실기기 리포트 2026-12]
    // 기존에는 배경 사진·문구 위치 비율 계산에 `MediaQuery.of(context).size`
    // (기기 전체 화면 높이)를 썼다. 그런데 이 위젯은 하단바(MainBottomNavBar)가
    // 달린 Scaffold의 body 안에서 그려지고, Scaffold는 기본적으로
    // bottomNavigationBar 높이만큼 body에 줄어든 공간만 내준다 — 즉 이
    // 위젯이 실제로 그려지는 캔버스 높이는 전체 화면 높이보다 하단바
    // 높이(약 90~110px)만큼 더 작다. 전체 화면 높이 기준으로 계산한
    // 비율(상단 문구 오프셋·배경 사진 크기·별/반딧불 위치)이 실제보다
    // 더 큰 캔버스를 가정하게 되어, 사진은 줄어든 실제 공간에 맞춰
    // 다시 잘리는데 문구는 어긋난 기준으로 배치되면서 서로 겹치거나
    // 밀리는 현상이 발생했다. `LayoutBuilder`로 이 위젯이 실제로 받는
    // 제약(constraints)의 크기를 직접 써서, 어떤 상위 레이아웃(하단바
    // 유무, 세이프에어리어 등)에서도 항상 "실제 그려지는 캔버스" 기준으로
    // 일관되게 배치되도록 한다.
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        final titleFontSize = (size.width * 0.115).clamp(40.0, 54.0);
        final topBlockOffset = (size.height * 0.11).clamp(72.0, 120.0);
        return _buildStack(
          size,
          topPad,
          bottomPad,
          titleFontSize,
          topBlockOffset,
        );
      },
    );
  }

  Widget _buildStack(
    Size size,
    double topPad,
    double bottomPad,
    double titleFontSize,
    double topBlockOffset,
  ) {
    return Container(
      color: const Color(0xFF0D172E),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 1. 배경 사진 + 14초 줌아웃.
          AnimatedBuilder(
            animation: _zoomCtrl,
            builder: (context, child) {
              final scale =
                  1.06 - 0.06 * Curves.easeOut.transform(_zoomCtrl.value);
              return Transform.scale(scale: scale, child: child);
            },
            child: Image.asset(
              _kHeroAsset,
              fit: BoxFit.cover,
              alignment: const Alignment(0, 0.04), // center 52%
              width: double.infinity,
              height: double.infinity,
            ),
          ),
          // 2. 위쪽 가림막.
          Align(
            alignment: Alignment.topCenter,
            child: Container(
              height: size.height * 0.40,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFF050A1C),
                    Color(0xFF060C22),
                    Color(0xD9070E26),
                    Color(0x59081029),
                    Colors.transparent,
                  ],
                  stops: [0.0, 0.62, 0.74, 0.88, 1.0],
                ),
              ),
            ),
          ),
          // 3. 아래쪽 가림막.
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              height: size.height * 0.42,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                    Color(0xFF050A1C),
                    Color(0xFF050B1E),
                    Color(0xD9060C20),
                    Color(0x59060C20),
                    Colors.transparent,
                  ],
                  stops: [0.0, 0.58, 0.72, 0.88, 1.0],
                ),
              ),
            ),
          ),
          // 4. 별 가루.
          ..._buildStars(size),
          // 5. 반딧불.
          ..._buildFireflies(size),
          // 6. 뒤로가기 버튼.
          Positioned(
            top: topPad + 14,
            left: 20,
            child: _BackButton(onTap: widget.onBack),
          ),
          // 7. 위쪽 문구.
          Positioned(
            top: topBlockOffset,
            left: 0,
            right: 0,
            child: Column(
              children: [
                const Text('귀인지도 · 오늘', style: DowanyeoType.loadingEyebrow),
                const SizedBox(height: 8),
                ShaderMask(
                  shaderCallback: (bounds) => const LinearGradient(
                    colors: [
                      Color(0xFFFBECCB),
                      Color(0xFFE8C983),
                      Color(0xFFB8924C),
                    ],
                    stops: [0.0, 0.55, 1.0],
                  ).createShader(bounds),
                  child: Text(
                    '오늘의 운세',
                    style: DowanyeoType.loadingTitle.copyWith(
                      fontSize: titleFontSize,
                      color: Colors.white,
                      shadows: const [
                        Shadow(color: Color(0x59E8C983), blurRadius: 18),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                const _GoldDivider(),
                const SizedBox(height: 10),
                Text(_dateLabel, style: DowanyeoType.dateLabel),
              ],
            ),
          ),
          // 8. 아래쪽 문구.
          Positioned(
            left: 0,
            right: 0,
            bottom: 64 + bottomPad + 32,
            child: Column(
              children: [
                RichText(
                  textAlign: TextAlign.center,
                  text: const TextSpan(
                    children: [
                      TextSpan(
                        text: '도완녀 선생님이\n',
                        style: DowanyeoType.loadingBody,
                      ),
                      TextSpan(
                        text: '오늘의 기운',
                        style: DowanyeoType.loadingBodyEmphasis,
                      ),
                      TextSpan(
                        text: '을 읽고 있어요',
                        style: DowanyeoType.loadingBody,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                // [버그 수정 — 문구 전환 시 글자 겹침, 실기기 리포트]
                // AnimatedSwitcher의 기본 layoutBuilder는 사라지는 이전
                // 문구와 나타나는 새 문구를 같은 Stack에 겹쳐 그린다. 전환
                // 지속시간(500ms)이 문구 교체 주기(1350ms)의 약 37%를
                // 차지해, 두 한글 문구가 알파 블렌딩되며 겹쳐 보이는("밤하
                // 오늘위 일진을 짚는 중 중") 현상이 실기기에서 포착됐다.
                // layoutBuilder를 오버라이드해 이전 문구를 레이아웃에서
                // 즉시 제외하고(겹침 원천 차단) 새 문구만 페이드인시킨다.
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  layoutBuilder: (currentChild, previousChildren) {
                    return currentChild ?? const SizedBox.shrink();
                  },
                  transitionBuilder: (child, animation) =>
                      FadeTransition(opacity: animation, child: child),
                  child: Text(
                    _kLoadingPhrases[_phraseIndex],
                    key: ValueKey(_phraseIndex),
                    style: DowanyeoType.loadingProgress,
                  ),
                ),
                const SizedBox(height: 12),
                _ProgressBar(controller: _progressCtrl),
                const SizedBox(height: 22),
                const Text(
                  '서울대 음대 출신 무당 도완녀 · 민속학 문학박사',
                  style: DowanyeoType.bio,
                ),
                const SizedBox(height: 16),
                const _FreeBadge(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildStars(Size size) {
    // 8개, 상단부 임의 위치(결정적 시드로 고정 — 매 리빌드 위치 유지).
    const positions = [
      [0.08, 0.06],
      [0.22, 0.14],
      [0.35, 0.04],
      [0.52, 0.11],
      [0.67, 0.03],
      [0.78, 0.15],
      [0.88, 0.08],
      [0.95, 0.18],
    ];
    return positions.map((p) {
      return Positioned(
        left: size.width * p[0],
        top: size.height * p[1],
        child: Container(
          width: 1.2,
          height: 1.2,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
        ),
      );
    }).toList();
  }

  List<Widget> _buildFireflies(Size size) {
    const seeds = [
      [0.1, 0.30, 6.2],
      [0.25, 0.45, 5.4],
      [0.4, 0.25, 7.1],
      [0.15, 0.55, 6.8],
      [0.6, 0.35, 5.9],
      [0.75, 0.50, 7.4],
      [0.85, 0.28, 6.0],
      [0.5, 0.60, 5.6],
      [0.32, 0.65, 7.8],
      [0.9, 0.58, 6.5],
    ];
    return List.generate(seeds.length, (i) {
      final s = seeds[i];
      return Positioned(
        left: size.width * s[0],
        top: size.height * s[1],
        child: DowanyeoFirefly(durationSeconds: s[2], phase: i / seeds.length),
      );
    });
  }
}

/// 금빛 반딧불 점 — 로딩/결과 화면(대표 사진) 공용 장식.
class DowanyeoFirefly extends StatefulWidget {
  const DowanyeoFirefly({
    super.key,
    required this.durationSeconds,
    required this.phase,
    this.size = 7,
  });
  final double durationSeconds;
  final double phase;
  final double size;

  @override
  State<DowanyeoFirefly> createState() => _DowanyeoFireflyState();
}

class _DowanyeoFireflyState extends State<DowanyeoFirefly>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: (widget.durationSeconds * 1000).round()),
    )..repeat();
    _ctrl.value = widget.phase;
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) {
        final t = _ctrl.value;
        final wave = math.sin(t * 2 * math.pi);
        final opacity = (0.2 + 0.8 * ((wave + 1) / 2)).clamp(0.0, 1.0);
        final dy = -18 * ((wave + 1) / 2);
        return Transform.translate(
          offset: Offset(0, dy),
          child: Opacity(
            opacity: opacity,
            child: Container(
              width: widget.size,
              height: widget.size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: DowanyeoColors.glow,
                boxShadow: [
                  BoxShadow(
                    color: DowanyeoColors.glow.withValues(alpha: 0.7),
                    blurRadius: 6,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton({this.onTap});
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0x8C0D172E),
          shape: BoxShape.circle,
          border: Border.all(color: DowanyeoColors.line),
        ),
        child: const Text(
          '←',
          style: TextStyle(color: Colors.white, fontSize: 16),
        ),
      ),
    );
  }
}

class _GoldDivider extends StatelessWidget {
  const _GoldDivider();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 210,
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 1,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.transparent, DowanyeoColors.glow],
                ),
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              '❖',
              style: TextStyle(color: DowanyeoColors.glow, fontSize: 12),
            ),
          ),
          Expanded(
            child: Container(
              height: 1,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [DowanyeoColors.glow, Colors.transparent],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.controller});
  final AnimationController controller;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 220,
      height: 2,
      decoration: BoxDecoration(
        color: const Color(0x24E8D7B4),
        borderRadius: BorderRadius.circular(2),
      ),
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          return Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: controller.value.clamp(0.0, 1.0),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(2),
                  gradient: const LinearGradient(
                    colors: [Color(0xFFB8924C), DowanyeoColors.glow],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: DowanyeoColors.glow.withValues(alpha: 0.6),
                      blurRadius: 6,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _FreeBadge extends StatelessWidget {
  const _FreeBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0x0FE8C983),
        borderRadius: BorderRadius.circular(DowanyeoRadius.pill),
        border: Border.all(color: const Color(0x59E8C983)),
      ),
      child: const Text('무료 운세', style: DowanyeoType.freeBadge),
    );
  }
}
