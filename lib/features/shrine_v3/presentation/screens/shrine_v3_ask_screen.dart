import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/shrine_order.dart';
import '../theme/shrine_v3_theme.dart';
import '../widgets/shrine_asset_path.dart';
import 'shrine_v3_result_screen.dart';
import '../../../../theme/app_background.dart';
import '../../../../core/widgets/sized_asset_image.dart';

/// 신당(THE SHRINE) v3 — 07 부탁 연출.
///
/// [2026-12-13 전면 재구성 — `02_부탁연출_디자인.html` 규격표 그대로 구현]
/// 사용자가 전달한 핸드오프 문서 `02_부탁연출_디자인.html`의 4장짜리 "정답
/// 화면"과 그 아래 비교표·규격표를 그대로 따른다. 이전 구현이 가진 4가지
/// 결함과 그 교정:
///   1) 부적 양옆 금색 띠 — 빈 한지(blank)가 부적 그림보다 넓은 상자에
///      그려져 생긴 문제. `.tal{aspect-ratio:407/1360}` 상자 **하나**에
///      blank 배경과 부적 이미지를 **정확히 같은 크기**로 Stack.expand
///      하여 겹친다(이제 두 레이어가 항상 동일한 박스를 공유).
///   2) 이름이 부적 위에 겹침 — 부적 이미지 위에 올라가던 세로쓰기 이름
///      라벨을 완전히 제거하고, **부적 아래** "신청 {이름}" 알약
///      배지(`.name`)로 분리했다. 부적 박스 안에는 이미지와 백지만 있다.
///   3) 화면 아래 절반이 빔 — 대사 칸(`.cap`)을 `Positioned(bottom:0,
///      height:214)`로 화면 맨 아래 고정하고, 부적 영역(`.stage`)은
///      `top:52 ~ bottom:214` 사이 **남은 공간 전체**를 차지하며 부적은
///      그 안에서 최대 높이 400까지 크게 표시된다.
///   4) 건너뛰기가 오른쪽 끝에 뜸 — 진행 막대 바로 아래, 가운데 정렬된
///      작은 밑줄 글씨로 옮겼다. 마지막 단계(완료)에서는 "[부적 받기 ›]"
///      버튼으로 바뀐다(`.ft`/`.btn`).
/// 신청자 이름과 대사의 "○○님"은 전부 `widget.order.ownerName`(로그인한
/// 실제 회원 이름)으로 보간하며, 하드코딩된 이름은 전혀 쓰지 않는다.
class ShrineV3AskScreen extends StatefulWidget {
  const ShrineV3AskScreen({super.key, required this.order});
  final ShrineOrder order;

  @override
  State<ShrineV3AskScreen> createState() => _ShrineV3AskScreenState();
}

class _ShrineV3AskScreenState extends State<ShrineV3AskScreen>
    with TickerProviderStateMixin {
  int _p = 0; // 0 듣기, 1 쓰기, 2 탭 대기, 3 태우기, 4 받기, 5 완료
  double _burn = 0;
  final List<Timer> _timers = [];
  Timer? _burnTimer;

  // v5.css `.ink{animation:ink 4.2s linear .3s forwards}` — 먹물이 위→아래로
  // 번지며 부적 그림이 드러나는 진행도(0=백지, 1=완전히 드러남).
  late final AnimationController _inkController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4200),
  );
  // "신청 {이름}" 알약 배지 — 쓰기 완료 후 페이드인, 태우기 단계에서는
  // 다시 숨겨짐(02_부탁연출_디자인.html ③ 화면: `<span class="name"
  // style="opacity:0">`).
  bool _nameVisible = false;
  // 태우기 단계의 잉걸불/재 파티클 루프.
  late final AnimationController _emberController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat();

  // 01_부탁하기 지시서 §1: 화면의 모든 「○○님」은 로그인한 회원 이름이어야
  // 한다(고정값 금지). widget.order.ownerName으로 보간한다.
  static List<String> _say(String name) => [
    '$name님의 소망, 잘 들었습니다.',
    '한 획 한 획, 소망을 옮겨 적습니다.',
    '다 썼습니다. 부적을 눌러 하늘에 올려 보내십시오.',
    '불길이 소망을 하늘로 데려갑니다.',
    '태운 것은 끝이 아닙니다. $name님 몫으로 한 장 더 써 두었습니다.',
    // 02_부탁연출_디자인.html ④ 규격: "받으십시오. {이름}님께 드리는
    // 세상에 한 장뿐인 부적입니다."
    '받으십시오. $name님께 드리는 세상에 한 장뿐인 부적입니다.',
  ];
  static const _lab = ['듣기', '쓰기', '태우기', '받기'];

  // 부적 원본 비율(407:1360) — 핸드오프 규격 `aspect-ratio:407/1360` 그대로.
  static const double _talAspect = 407 / 1360;
  static const double _talMaxHeight = 400;
  static const double _capHeight = 214;
  static const double _stageTop = 52;

  @override
  void initState() {
    super.initState();
    _timers.add(Timer(const Duration(milliseconds: 1400), () => _setPhase(1)));
  }

  int get _step => _p == 0 ? 0 : (_p <= 2 ? 1 : (_p == 3 ? 2 : 3));

  void _setPhase(int p) {
    if (!mounted) return;
    setState(() => _p = p);
    if (p == 1) {
      _nameVisible = false;
      _inkController
        ..reset()
        ..forward();
      _timers.add(
        Timer(const Duration(milliseconds: 4400), () {
          if (mounted) setState(() => _nameVisible = true);
        }),
      );
      _timers.add(
        Timer(const Duration(milliseconds: 5000), () => _setPhase(2)),
      );
    } else if (p == 3) {
      _burn = 0;
      _burnTimer = Timer.periodic(const Duration(milliseconds: 60), (t) {
        if (!mounted) {
          t.cancel();
          return;
        }
        setState(() => _burn = (_burn + 0.018).clamp(0, 1));
        if (_burn >= 1) {
          t.cancel();
          _timers.add(
            Timer(const Duration(milliseconds: 900), () => _setPhase(4)),
          );
        }
      });
    } else if (p == 4) {
      _timers.add(
        Timer(const Duration(milliseconds: 2600), () => _setPhase(5)),
      );
    }
  }

  void _onTap() {
    if (_p == 2) _setPhase(3);
  }

  void _skip() {
    for (final t in _timers) {
      t.cancel();
    }
    _burnTimer?.cancel();
    _inkController
      ..stop()
      ..value = 1;
    setState(() {
      _burn = 1;
      _nameVisible = true;
    });
    _setPhase(5);
  }

  void _goResult() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ShrineV3ResultScreen(order: widget.order),
      ),
    );
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _burnTimer?.cancel();
    _inkController.dispose();
    _emberController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.order.talisman;
    final ownerName = widget.order.ownerName;
    // ③ 태우기 단계에서는 이름 배지가 자리만 차지한 채 보이지 않는다.
    final nameOpacity = (_nameVisible && _p != 3) ? 1.0 : 0.0;
    final showHint = _p == 2;
    final showTapGlow = _p == 2;
    final showReceiveGlow = _p >= 4;

    return Scaffold(
      backgroundColor: AppBackground.base,
      body: GestureDetector(
        onTap: _onTap,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // v5.css `.rt` — 방사형 남색 그라데이션 배경(영상/삽화 없음).
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -1.0),
                  radius: 1.3,
                  colors: [Color(0xFF1C2C5E), Color(0xFF070C20)],
                  stops: [0.0, 0.7],
                ),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.2),
                  radius: 0.9,
                  colors: [
                    ShrineV3Colors.gold.withValues(alpha: 0.18),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
            // v5.css `.rt .shade` — 아래쪽을 짙게 덮는 그라데이션.
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0xD9070C20)],
                  stops: [0.3, 0.8],
                ),
              ),
            ),
            // ── 부적 영역(.stage) — 상태바 아래 52px ~ 대사 칸(214) 위 ──
            Positioned(
              top: _stageTop,
              left: 0,
              right: 0,
              bottom: _capHeight,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final stageW = constraints.maxWidth;
                  final stageH = constraints.maxHeight;
                  // 이름 배지(28) + 간격(12)은 항상 자리 차지(opacity만
                  // 변함). 탭 안내 힌트는 ②단계에서만 추가로 차지.
                  final reserved =
                      12.0 + 28.0 + (showHint ? (8.0 + 16.0) : 0.0);
                  var talH = (stageH - reserved).clamp(0.0, _talMaxHeight);
                  if (talH <= 0) {
                    talH = math.min(stageH, _talMaxHeight);
                  }
                  var talW = talH * _talAspect;
                  final maxW = stageW - 24;
                  if (talW > maxW) {
                    talW = maxW;
                    talH = talW / _talAspect;
                  }

                  return Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _TalismanBox(
                        width: talW,
                        height: talH,
                        talisman: t,
                        inkController: _inkController,
                        burn: _p == 3 ? _burn : 0,
                        isBurning: _p == 3,
                        emberController: _emberController,
                        showTapGlow: showTapGlow,
                        showReceiveGlow: showReceiveGlow,
                      ),
                      const SizedBox(height: 12),
                      // `.name` — "신청" + 회원 이름 알약 배지. 부적
                      // 이미지 위에는 절대 얹지 않고, 항상 부적 아래
                      // 별도 자리에 둔다(이전 겹침 버그 수정).
                      AnimatedOpacity(
                        opacity: nameOpacity,
                        duration: const Duration(milliseconds: 800),
                        child: _NamePill(name: ownerName),
                      ),
                      if (showHint) ...[
                        const SizedBox(height: 8),
                        Text(
                          '부적을 눌러 태워 올려 주세요',
                          style: ShrineV3TextStyles.ui.copyWith(
                            color: ShrineV3Colors.gold2,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
            // ── 대사 칸(.cap) — 화면 맨 아래 고정, 높이 214 ──
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: _capHeight,
              child: Container(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00070C20), Color(0xE6070C20)],
                    stops: [0.0, 0.22],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // `.spk .av{48×48, radius 14}` + 「도완녀 선생님」.
                    Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: ShrineV3Colors.gold,
                              width: 1,
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(13),
                            child: SizedAssetImage(
                              path: shrineSceneImage('dowannyeo'),
                              fit: BoxFit.cover,
                              alignment: const Alignment(0, -0.88),
                              errorBuilder: (_, __, ___) =>
                                  Container(color: ShrineV3Colors.paperDark),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          '도완녀 선생님',
                          style: ShrineV3TextStyles.ui.copyWith(
                            color: ShrineV3Colors.gold2,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 50),
                        child: Text(
                          _say(ownerName)[_p],
                          style: ShrineV3TextStyles.body.copyWith(
                            color: ShrineV3Colors.ink,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            height: 1.55,
                          ),
                        ),
                      ),
                    ),
                    const Spacer(),
                    // `.steps` — 진행 4칸.
                    Row(
                      children: List.generate(_lab.length, (i) {
                        final on = _step >= i;
                        return Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(
                              left: i == 0 ? 0 : 2.5,
                              right: i == _lab.length - 1 ? 0 : 2.5,
                            ),
                            child: Column(
                              children: [
                                Container(
                                  height: 4,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(2),
                                    color: on
                                        ? ShrineV3Colors.gold
                                        : ShrineV3Colors.ink.withValues(
                                            alpha: 0.15,
                                          ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _lab[i],
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: on
                                        ? ShrineV3Colors.gold2
                                        : ShrineV3Colors.ink.withValues(
                                            alpha: 0.48,
                                          ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 12),
                    // `.ft` — 완료 전: 가운데 작은 밑줄 "건너뛰기".
                    // 완료(⑤): 전체 너비 "[부적 받기 ›]" 버튼.
                    if (_p == 5)
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            gradient: const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0xFFF0D595), Color(0xFFB8903F)],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: ShrineV3Colors.gold.withValues(
                                  alpha: 0.28,
                                ),
                                blurRadius: 24,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: _goResult,
                              child: Center(
                                child: Text(
                                  '부적 받기 ›',
                                  style: ShrineV3TextStyles.body.copyWith(
                                    color: const Color(0xFF1A1408),
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      )
                    else
                      Center(
                        child: GestureDetector(
                          onTap: _skip,
                          child: Text(
                            '건너뛰기',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: ShrineV3Colors.ink.withValues(alpha: 0.48),
                              decoration: TextDecoration.underline,
                              decorationColor: ShrineV3Colors.ink.withValues(
                                alpha: 0.48,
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
        ),
      ),
    );
  }
}

/// `.name` — "신청"(흐림) + 회원 이름(금색) 알약 배지. 부적 이미지와는
/// 완전히 분리된 위젯이며, 부적 박스 밖(아래)에만 배치한다.
class _NamePill extends StatelessWidget {
  const _NamePill({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: ShrineV3Colors.gold.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: ShrineV3Colors.gold.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '신청',
            style: ShrineV3TextStyles.body.copyWith(
              color: ShrineV3Colors.ink.withValues(alpha: 0.48),
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            name,
            style: ShrineV3TextStyles.body.copyWith(
              color: ShrineV3Colors.gold2,
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

/// 부적 상자(`.tal`) — 빈 한지(blank)와 부적 그림을 **정확히 같은
/// width×height** 안에 Stack.expand로 겹친다(이전의 "금색 띠" 버그는
/// 한지 배경이 부적보다 넓은 별도 박스였기 때문이었다). 이미지 위에는
/// 이름/글자 등 어떤 오버레이도 얹지 않는다 — `.tal img{object-fit:
/// contain}` 그대로 재현.
class _TalismanBox extends StatelessWidget {
  const _TalismanBox({
    required this.width,
    required this.height,
    required this.talisman,
    required this.inkController,
    required this.burn,
    required this.isBurning,
    required this.emberController,
    required this.showTapGlow,
    required this.showReceiveGlow,
  });

  final double width;
  final double height;
  final dynamic talisman;
  final AnimationController inkController;
  final double burn;
  final bool isBurning;
  final AnimationController emberController;
  final bool showTapGlow;
  final bool showReceiveGlow;

  @override
  Widget build(BuildContext context) {
    final imgPath = shrineAssetPath(
      (talisman.thumbPath != null && (talisman.thumbPath as String).isNotEmpty)
          ? talisman.thumbPath as String
          : talisman.imagePath as String,
    );

    // `.tal{box-shadow:0 18px 40px rgba(0,0,0,.55),0 0 36px
    // rgba(217,181,106,.22)}` + ②탭대기(`.tal.tap`) 금색 테두리/글로우 +
    // ④받기(`.tal` 인라인 style) 더 강한 금빛 글로우.
    final shadows = <BoxShadow>[
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.55),
        blurRadius: 40,
        offset: const Offset(0, 18),
      ),
      BoxShadow(
        color: ShrineV3Colors.gold.withValues(alpha: 0.22),
        blurRadius: 36,
      ),
      if (showTapGlow)
        BoxShadow(
          color: ShrineV3Colors.gold2.withValues(alpha: 0.55),
          blurRadius: 40,
        ),
      if (showReceiveGlow)
        BoxShadow(
          color: const Color(0xFFFFE296).withValues(alpha: 0.6),
          blurRadius: 50,
        ),
    ];

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(3),
        boxShadow: shadows,
        border: showTapGlow
            ? Border.all(
                color: ShrineV3Colors.gold2.withValues(alpha: 0.7),
                width: 2,
              )
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // `.tal .blank` — 빈 한지(부적과 완전히 동일한 박스).
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFF3D98A), Color(0xFFE6BF5A)],
                ),
              ),
            ),
            // 먹물로 위→아래 드러나는 부적 그림. `.tal img{object-fit:
            // contain}` — 박스 비율이 이미지 원본 비율(407:1360)과
            // 동일하므로 레터박스 없이 꽉 찬다.
            AnimatedBuilder(
              animation: inkController,
              builder: (context, child) {
                return ClipRect(
                  clipper: _TopRevealClipper(inkController.value),
                  child: child,
                );
              },
              child: SizedAssetImage(
                path: imgPath,
                width: width,
                height: height,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => Container(
                  color: ShrineV3Colors.ink,
                  alignment: Alignment.center,
                  child: Text(
                    talisman.hanja as String,
                    style: ShrineV3TextStyles.title.copyWith(
                      fontSize: 40,
                      color: ShrineV3Colors.seal,
                    ),
                  ),
                ),
              ),
            ),
            // 태우기 단계 — 아래에서부터 타 들어가며 사라짐(마스크).
            if (burn > 0)
              Positioned.fill(
                child: ClipRect(
                  clipper: _BurnMaskClipper(burn),
                  child: const DecoratedBox(
                    decoration: BoxDecoration(color: Color(0xFF070C20)),
                  ),
                ),
              ),
            // 타는 경계선의 불빛 + 잉걸불/재 파티클.
            if (isBurning)
              Positioned(
                left: -10,
                right: -10,
                bottom: (height * (1 - burn) - 60).clamp(-60.0, height),
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: emberController,
                    builder: (context, _) => CustomPaint(
                      size: Size(width + 20, 120),
                      painter: _BurnEdgePainter(emberController.value),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 위에서 아래로 reveal(0=안 보임, 1=전체 보임).
class _TopRevealClipper extends CustomClipper<Rect> {
  _TopRevealClipper(this.progress);
  final double progress;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width, size.height * progress.clamp(0.0, 1.0));

  @override
  bool shouldReclip(covariant _TopRevealClipper oldClipper) =>
      oldClipper.progress != progress;
}

/// 태우기 마스크 — burn 진행도만큼 아래쪽부터 불투명 레이어로 덮는다
/// (덮인 부분은 아래 어두운 배경이 비쳐 "타서 사라짐"처럼 보인다).
class _BurnMaskClipper extends CustomClipper<Rect> {
  _BurnMaskClipper(this.burn);
  final double burn;

  @override
  Rect getClip(Size size) {
    final hiddenH = size.height * burn.clamp(0.0, 1.0);
    return Rect.fromLTWH(0, size.height - hiddenH, size.width, hiddenH);
  }

  @override
  bool shouldReclip(covariant _BurnMaskClipper oldClipper) =>
      oldClipper.burn != burn;
}

/// v5.css `.fx .edge`(불빛 경계선) + `.em`(잉걸불, 위로 떠오름) +
/// `.as`(재, 아래로 떨어지며 회전) 파티클을 CustomPainter로 재현.
class _BurnEdgePainter extends CustomPainter {
  _BurnEdgePainter(this.t);
  final double t; // 0..1 루프 진행도

  @override
  void paint(Canvas canvas, Size size) {
    final midX = size.width / 2;
    final edgeY = 10.0;

    // 타는 경계선의 주황빛 광선.
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFFFFF2C0),
          const Color(0xB3FF7A30),
          Colors.transparent,
        ],
        stops: const [0.0, 0.45, 0.72],
      ).createShader(Rect.fromCircle(center: Offset(midX, edgeY), radius: 46))
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2);
    canvas.drawCircle(Offset(midX, edgeY), 46, glowPaint);

    // 불꽃.
    final flamePaint = Paint()
      ..shader =
          RadialGradient(
            colors: [
              const Color(0xE6FFE6A0),
              const Color(0x99FF6E28),
              Colors.transparent,
            ],
            stops: const [0.0, 0.4, 0.7],
          ).createShader(
            Rect.fromCenter(
              center: Offset(midX, edgeY + 10),
              width: 130,
              height: 90,
            ),
          )
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    final flameScale = 1.0 + (math.sin(t * 2 * math.pi) * 0.12).abs();
    canvas.save();
    canvas.translate(midX, edgeY);
    canvas.scale(1, flameScale);
    canvas.translate(-midX, -edgeY);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(midX, edgeY + 10), width: 130, height: 90),
      flamePaint,
    );
    canvas.restore();

    // 잉걸불(위로 떠오름) 20개.
    final emberPaint = Paint()..color = const Color(0xFFFFD28A);
    for (var i = 0; i < 20; i++) {
      final phase = ((t + (i * 0.13) % 1.4) % 1.4) / 1.4;
      final left = (5 + (i * 41) % 90) / 100 * size.width;
      final dx = ((i % 7) - 3) * 9.0 * phase;
      final dy = -phase * 180;
      final opacity = (1 - phase).clamp(0.0, 1.0);
      final p = Paint()
        ..color = emberPaint.color.withValues(alpha: opacity)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2);
      canvas.drawCircle(Offset(left + dx, edgeY + dy), 2, p);
    }

    // 재(아래로 떨어지며 회전) 9개.
    final ashPaint = Paint()..color = const Color(0xFF2A1A12);
    for (var i = 0; i < 9; i++) {
      final phase = ((t + (i * 0.27) % 2.0) % 2.0) / 2.0;
      final left = (8 + (i * 37) % 84) / 100 * size.width;
      final dx = ((i % 5) - 2) * 14.0 * phase;
      final dy = phase * 100;
      final opacity = (1 - phase).clamp(0.0, 1.0);
      canvas.save();
      canvas.translate(left + dx, edgeY + dy);
      canvas.rotate(phase * 320 * math.pi / 180);
      canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: 7, height: 5),
        ashPaint..color = const Color(0xFF2A1A12).withValues(alpha: opacity),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _BurnEdgePainter oldDelegate) =>
      oldDelegate.t != t;
}
