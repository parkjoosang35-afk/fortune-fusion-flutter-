import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../theme/lucky_box_tokens.dart';
import '../../application/pouch_box_audio_controller.dart';
import 'mini_pouch_icon.dart';

/// [복주머니 탭 V2] dev-spec.md §3-4/§8 Result 화면. 카운트업(0→n, 900ms,
/// easeOutCubic) + "복주머니가 곳간에 담겼어요" + [RewardConfig.rewardMessage]
/// 카피 + "다른 복주머니 고르기 · n회 남음"/"확인" CTA.
/// LuckyPouchScreens.jsx의 result 블록(`◇ FORTUNE · 01 ◇` 라벨 + 낙하하는
/// 복주머니 배경)을 그대로 이식했다.
class PouchResultView extends StatefulWidget {
  final int balance;
  final int rewardAmount;
  final bool isJackpot;
  final int dailyLeft;

  /// 오늘 몇 번째로 연 칸인지(1-based) — "◇ FORTUNE · 01 ◇" 라벨에 표시.
  final int openedOrdinal;
  final VoidCallback onDone;

  const PouchResultView({
    super.key,
    required this.balance,
    required this.rewardAmount,
    required this.isJackpot,
    required this.dailyLeft,
    required this.openedOrdinal,
    required this.onDone,
  });

  @override
  State<PouchResultView> createState() => _PouchResultViewState();
}

class _PouchResultViewState extends State<PouchResultView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<int> _count;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: LuckyBoxTokens.countUp,
    );
    _count = IntTween(begin: 0, end: widget.rewardAmount).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );
    _controller.forward();
    PouchBoxAudioController.instance.playCountUp();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final message = RewardConfig.rewardMessage(widget.rewardAmount);

    return Stack(
      children: [
        const Positioned.fill(child: _RainingPouches(count: 18)),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            child: Column(
              children: [
                const Spacer(),
                Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: 300,
                      height: 300,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            LuckyBoxTokens.goldLight.withValues(alpha: 0.30),
                            LuckyBoxTokens.gold.withValues(alpha: 0.10),
                            Colors.transparent,
                          ],
                          stops: const [0.0, 0.45, 0.7],
                        ),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '◇ 오늘 ${widget.openedOrdinal}번째 복주머니 ◇',
                          style: const TextStyle(
                            fontFamily: LuckyBoxTokens.fontBody,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                            letterSpacing: 0.2,
                            color: LuckyBoxTokens.goldLight,
                          ),
                        ),
                        const SizedBox(height: 10),
                        AnimatedBuilder(
                          animation: _count,
                          builder: (context, _) {
                            return Row(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                Text(
                                  '+',
                                  style: LuckyBoxTokens.hero.copyWith(
                                    fontSize: 30,
                                    color: LuckyBoxTokens.gold,
                                  ),
                                ),
                                ShaderMask(
                                  shaderCallback: (bounds) =>
                                      (widget.isJackpot
                                              ? LuckyBoxTokens
                                                    .jackpotCountUpGradient
                                              : LuckyBoxTokens.countUpGradient)
                                          .createShader(bounds),
                                  blendMode: BlendMode.srcIn,
                                  child: Text(
                                    '${_count.value}',
                                    style: LuckyBoxTokens.hero,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Text(
                                  '개',
                                  style: TextStyle(
                                    fontFamily: LuckyBoxTokens.fontBody,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 24,
                                    color: LuckyBoxTokens.fgPrimary,
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          '복주머니가 곳간에 담겼어요',
                          style: TextStyle(
                            fontFamily: LuckyBoxTokens.fontBody,
                            fontWeight: FontWeight.w700,
                            fontSize: 20,
                            color: LuckyBoxTokens.fgPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '"$message"',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: LuckyBoxTokens.fontBody,
                            fontSize: 14.5,
                            color: LuckyBoxTokens.fgSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const Spacer(),
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LuckyBoxTokens.lavenderGradient,
                      borderRadius: BorderRadius.circular(
                        LuckyBoxTokens.rPill,
                      ),
                      boxShadow: LuckyBoxTokens.ctaGlow(),
                    ),
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(
                        LuckyBoxTokens.rPill,
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(
                          LuckyBoxTokens.rPill,
                        ),
                        onTap: widget.onDone,
                        child: Center(
                          child: Text(
                            widget.dailyLeft > 0
                                ? '다른 복주머니 고르기 · ${widget.dailyLeft}회 남음'
                                : '확인',
                            style: const TextStyle(
                              fontFamily: LuckyBoxTokens.fontBody,
                              fontWeight: FontWeight.w700,
                              fontSize: 15.5,
                              color: LuckyBoxTokens.fgOnGlow,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// dev-spec.md §7 "결과 배경 낙하 5~9s 반복 linear 22개" —
/// LuckyPouchComponents.jsx `<RainingPouches>` 이식. 결과 화면 뒤에서
/// 복주머니 아이콘들이 천천히 떨어지는 배경 장식.
class _RainingPouches extends StatefulWidget {
  final int count;
  const _RainingPouches({this.count = 22});

  @override
  State<_RainingPouches> createState() => _RainingPouchesState();
}

class _RainingPouchesState extends State<_RainingPouches>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final List<_Drop> _drops;

  @override
  void initState() {
    super.initState();
    final rng = math.Random();
    _drops = List.generate(widget.count, (i) {
      return _Drop(
        left: rng.nextDouble(),
        size: 14 + rng.nextDouble() * 22,
        delay: rng.nextDouble() * 0.5,
        duration: 0.5 + rng.nextDouble() * 0.4,
        lit: rng.nextDouble() > 0.75,
      );
    });
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          return AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              return Stack(
                children: _drops.map((d) {
                  final localT = ((_controller.value - d.delay) % 1.0 + 1.0) %
                      1.0;
                  final y = -60 + localT * (h + 120);
                  final opacity = localT < 0.05 || localT > 0.95
                      ? 0.0
                      : 0.6;
                  return Positioned(
                    left: d.left * w,
                    top: y,
                    child: Opacity(
                      opacity: opacity,
                      child: MiniPouchIcon(size: d.size, lit: d.lit),
                    ),
                  );
                }).toList(),
              );
            },
          );
        },
      ),
    );
  }
}

class _Drop {
  final double left;
  final double size;
  final double delay;
  final double duration;
  final bool lit;
  const _Drop({
    required this.left,
    required this.size,
    required this.delay,
    required this.duration,
    required this.lit,
  });
}
