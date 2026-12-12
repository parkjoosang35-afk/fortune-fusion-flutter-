import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/shrine_order.dart';
import '../theme/shrine_v3_theme.dart';
import '../widgets/shrine_asset_path.dart';
import '../widgets/unique_talisman_overlay.dart';
import 'shrine_v3_result_screen.dart';
import '../../../../theme/app_background.dart';
import '../../../../core/widgets/sized_asset_image.dart';

/// 신당(THE SHRINE) v3 — 07 부탁 연출.
///
/// [배경 인물 사진 완전 제거 — 2026-12-11 버그 수정] 사용자 리포트:
/// "야 아ㅏ직도 그대로잔아 바귄게 없네" — 직전 수정에서도 화면 하단
/// 65~70%를 선생님 실사 사진이 뒤덮고 있었다(스크린샷 확인). 원인은
/// v5.css에 `.rt .dw{...}` 셀렉터가 "정의"는 되어 있지만, 실제
/// prototype/app.jsx `Ask()` 컴포넌트의 JSX(`<div className="rt">
/// <div className="shade"/>{...tw...}{...recv...}{...cap...}</div>`)
/// 안에는 `className="dw"`를 가진 엘리먼트가 **단 하나도 렌더링되지
/// 않는다** — 즉 그 CSS 룰은 구버전에서 쓰다 만 죽은 코드이고, 실제
/// 화면에는 배경 인물 사진이 전혀 없다. 01_부탁하기_이후_화면_개발지시서
/// §2 "사람 사진을 부적 뒤에 깔지 않음"이 가리키는 게 바로 이것이다.
/// 배경은 오직 방사형 남색 그라데이션 2겹만 남긴다
/// (`radial-gradient(60% 45% at 50% 40%, rgba(217,181,106,.18),
/// transparent 70%), radial-gradient(120% 80% at 50% 0%, #1c2c5e,
/// #070c20 70%)`) — 선생님 사진은 하단 대사 칸(`.cap .spk .av`,
/// 64×64 원형)에만 작게 등장한다.
///   - 부적 종이는 "먹물이 위→아래로 번지며 글씨가 채워지는" 마스크
///     애니메이션(쓰기 단계) → 아래에서부터 타 들어가는 경계선(태우기
///     단계) + 잉걸불 파티클로 표현한다(모두 벡터/CustomPainter,
///     영상·래스터 삽화 불사용).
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
  // v5.css `.nm{animation:fdIn .8s ease 4.4s forwards}` — 이름표 페이드인.
  bool _nameVisible = false;
  // 태우기 단계의 잉걸불/재 파티클 루프.
  late final AnimationController _emberController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat();

  // 01_부탁하기 지시서(2026-12-11 최신) §1: 화면의 모든 「○○님」은
  // 로그인한 회원 이름이어야 한다(고정값 「서연님」 금지). 이 목록을
  // build()에서 widget.order.ownerName으로 보간한다(List<String>
  // Function(String) 형태로 바꿔 고정 문자열을 없앤다).
  static List<String> _say(String name) => [
    '$name님의 소망, 잘 들었습니다.',
    '한 획 한 획, 소망을 옮겨 적습니다.',
    '다 썼습니다. 부적을 눌러 하늘에 올려 보내십시오.',
    '불길이 소망을 하늘로 데려갑니다.',
    // app.jsx 원문: '... ' + ME.name + '님 몫으로 한 장 더 써 두었습니다.'
    '태운 것은 끝이 아닙니다. $name님 몫으로 한 장 더 써 두었습니다.',
    '받으십시오. 세상에 한 장뿐인 부적입니다.',
  ];
  static const _lab = ['듣기', '쓰기', '태우기', '받기'];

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
    _inkController.stop();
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
            // [배경 인물 사진 제거] 여기 있던 도완녀 선생님 실사 사진(화면
            // 하단 65~70% 차지)은 app.jsx `Ask()`의 실제 JSX에 대응하는
            // 엘리먼트가 없는 — v5.css에만 죽어 있던 `.rt .dw` 셀렉터를
            // 잘못 구현한 것이었다. 완전히 삭제했다. 선생님 사진은 아래
            // `.cap .spk .av`(64×64 원형)에만 등장한다.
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
            // 쓰기/다씀/태우기(p 1~3) 구간 — 부적 종이(먹물 번짐 + 타들어감).
            if (_p >= 1 && _p <= 3)
              Positioned(
                // v5.css 최종 override: `.rt .tw{top:56px;width:124px;
                // height:auto}` — 이전 top:12%(비율)는 디자인 스펙과
                // 다른 고정 px 값(56)으로 교체한다.
                top: 56,
                left: 0,
                right: 0,
                child: Center(
                  child: _TalismanPaper(
                    talisman: t,
                    inkController: _inkController,
                    // [버그수정] 이전 코드가 `_p >= 2 ? 1 : 0`로 되어 있어
                    // p==2(탭 대기) 단계에서 burn=1(완전 소각)이 적용되어
                    // 부적이 화면에서 통째로 사라지는 결함이 있었다. burn은
                    // 오직 p==3(태우기) 진행 중에만 올라가야 하고, 그 외
                    // 단계(쓰기 완료 직후·탭 대기)에서는 0(안 탐)이어야
                    // 완성된 부적이 그대로 보인다.
                    burn: _p == 3 ? _burn : 0,
                    isBurning: _p == 3,
                    emberController: _emberController,
                    nameVisible: _nameVisible,
                    ownerName: widget.order.ownerName,
                  ),
                ),
              ),
            if (_p == 2)
              Positioned(
                top: 56 + 180,
                left: 0,
                right: 0,
                child: Center(
                  child: Text(
                    '부적을 눌러 태우기',
                    style: ShrineV3TextStyles.ui.copyWith(
                      color: ShrineV3Colors.ink,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            // README §9-5 — 화면에 한자 단독 표기(이전 `.seal3` 배지)는
            // 두지 않는다. 받은 부적(p>=4)은 화면 상단 12%에 고정 노출.
            if (_p >= 4)
              Positioned(
                // v5.css 최종 override: `.rt .recv{top:56px;width:124px}`
                // (S4 전용 — S5 결과 화면의 150px과는 다른 스펙이다).
                top: 56,
                left: 0,
                right: 0,
                child: Center(
                  child: UniqueTalismanOverlay(
                    order: widget.order,
                    width: 124,
                    useThumb: true,
                  ),
                ),
              ),
            // [버그 수정 — 2026-12-11, 사용자 확인: "영상으로 보내준 게
            // 버그"] 캡션(아바타+대사+단계바) 블록을 `Align(bottomCenter)`로
            // 화면의 실제 바닥에 고정하면, 프로토타입 목업(390×844) 밖의
            // 실제 기기/브라우저 화면(세로로 더 긴 경우)에서는 부적과
            // 캡션 사이에 불필요하게 큰 암흑 공백이 생긴다(사용자가 영상
            // 녹화로 보여준 바로 그 증상). v5.css `.rt .tw{top:56px}` 바로
            // 다음에 `.rt .cap`이 오는 문서 순서를 그대로 따라 — 화면
            // 바닥이 아니라 부적/받은 부적 바로 아래 고정 위치에 캡션을
            // 배치한다. 부적 높이는 `_TalismanPaper`와 동일한 124×2.3.
            Positioned(
              top: 56 + 124 * 2.3 + 24,
              left: 0,
              right: 0,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.75),
                    ],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // README S4: "선생님 사진 64×64(radius 16, 금색
                    // 테두리) + 「도완녀 선생님」 이름표" — 사진은 이
                    // 대사 칸에만 두고, 부적 뒤(위 Stack)에는 큰 배경
                    // 삽화로 깔지 않는다.
                    Row(
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: ShrineV3Colors.gold,
                              width: 1.5,
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14.5),
                            child: SizedAssetImage(
                              path: shrineSceneImage('dowannyeo'),
                              fit: BoxFit.cover,
                              alignment: Alignment.topCenter,
                              errorBuilder: (_, __, ___) =>
                                  Container(color: ShrineV3Colors.paperDark),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          '도완녀 선생님',
                          style: ShrineV3TextStyles.ui.copyWith(
                            color: ShrineV3Colors.gold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _say(widget.order.ownerName)[_p],
                      style: ShrineV3TextStyles.body.copyWith(
                        color: ShrineV3Colors.ink,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: List.generate(_lab.length, (i) {
                        final on = _step >= i;
                        return Expanded(
                          child: Column(
                            children: [
                              Container(
                                height: 3,
                                color: on
                                    ? ShrineV3Colors.gold
                                    : Colors.white24,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _lab[i],
                                style: TextStyle(
                                  fontSize: 10,
                                  color: on
                                      ? ShrineV3Colors.gold
                                      : Colors.white54,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ),
                    if (_p == 5) ...[
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton(
                          onPressed: _goResult,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: ShrineV3Colors.seal,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Text('부적 받기 ›'),
                        ),
                      ),
                    ] else
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _skip,
                          child: const Text(
                            '건너뛰기',
                            style: TextStyle(color: Colors.white70),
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

/// 부적 종이 한 장 — 백지(gold) 위에 먹물(부적 그림)이 위→아래로
/// 번지며 드러나고(쓰기), 그 다음 아래에서부터 타 들어가며(태우기)
/// 사라지는 애니메이션. v5.css `.rt .tw/.paper/.ink/.blank/.fx` 재현.
class _TalismanPaper extends StatelessWidget {
  const _TalismanPaper({
    required this.talisman,
    required this.inkController,
    required this.burn,
    required this.isBurning,
    required this.emberController,
    required this.nameVisible,
    required this.ownerName,
  });

  final dynamic talisman;
  final AnimationController inkController;
  final double burn;
  final bool isBurning;
  final AnimationController emberController;
  final bool nameVisible;
  final String ownerName;

  @override
  Widget build(BuildContext context) {
    // v5.css 최종 override: `.rt .tw{top:56px;width:124px;height:auto}` +
    // `.rt .paper img{width:100%;height:auto;object-fit:contain}` — 부적
    // 그림 전체가 잘리지 않고 보여야 한다(이전 150×340/cover는 위아래가
    // 잘리는 결함이었다). 원본 비율 2.3(가로:세로)을 그대로 적용해 높이를
    // 계산한다.
    const w = 124.0, h = 124.0 * 2.3;
    final imgPath = shrineAssetPath(
      (talisman.thumbPath != null &&
              (talisman.thumbPath as String).isNotEmpty)
          ? talisman.thumbPath as String
          : talisman.imagePath as String,
    );

    return SizedBox(
      width: w,
      height: h,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // 백지(먹물이 아직 닿지 않은 부분) + 그 위에 먹물로 드러나는
          // 부적 그림을 위→아래 마스크로 겹쳐 그린다. 태우기 단계에서는
          // 아래쪽부터(burn 진행도만큼) 잘려 사라진다.
          ClipRect(
            clipper: _BottomBurnClipper(burn),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // 백지(gold) 배경.
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFFF3D98A), Color(0xFFE6BF5A)],
                    ),
                  ),
                ),
                // 먹물로 드러나는 부적 그림(위→아래 reveal).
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
                    width: w,
                    height: h,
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
              ],
            ),
          ),
          // v5.css `.rt .nm` — 이름 세로쓰기 라벨, 쓰기 단계 중반 이후 페이드인.
          Positioned(
            right: 10,
            top: h * 0.4,
            child: AnimatedOpacity(
              opacity: nameVisible ? 1 : 0,
              duration: const Duration(milliseconds: 800),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 2,
                  vertical: 6,
                ),
                color: const Color(0x99F3D98A),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final ch in ownerName.characters)
                      Text(
                        ch,
                        style: const TextStyle(
                          color: Color(0xFF8F120B),
                          fontFamily: 'Pretendard',
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                          height: 1.3,
                          letterSpacing: 1.2,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          // 테두리 그림자(종이 입체감).
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.5),
                      blurRadius: 20,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // 태우기 단계 — 타는 경계선의 불빛 + 잉걸불/재 파티클.
          //
          // [버그수정] `_BottomBurnClipper`는 종이의 위쪽(top-좌표 기준
          // 0~h*(1-burn))을 남기고 아래쪽을 잘라내므로, 타들어가는
          // 경계선(잘려나가는 선)은 top-좌표 `h*(1-burn)` 위치다. 이 이펙트
          // 박스는 높이 120에 경계선 그림(`_BurnEdgePainter`의 edgeY=10)이
          // 박스 맨 위에서 10px 아래 있으므로, 그 그림이 실제 경계선과
          // 겹치려면 `Positioned(bottom:)` 값이
          // `h - h*(1-burn) - (120 - 10) = h*burn - 110`이어야 한다.
          // 이전 코드(`h*(1-burn)`, 이후 `h*burn`)는 모두 이 보정을 빠뜨려
          // 경계선이 종이 바깥(맨 위 또는 엉뚱한 위치)에 그려지던 결함이
          // 있었다.
          if (isBurning)
            Positioned(
              left: -10,
              right: -10,
              bottom: h * burn - (120 - 10),
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: emberController,
                  builder: (context, _) => CustomPaint(
                    size: const Size(w + 20, 120),
                    painter: _BurnEdgePainter(emberController.value),
                  ),
                ),
              ),
            ),
        ],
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

/// 아래에서부터 burn 비율만큼 잘라낸다(타서 사라짐).
class _BottomBurnClipper extends CustomClipper<Rect> {
  _BottomBurnClipper(this.burn);
  final double burn;

  @override
  Rect getClip(Size size) {
    final visibleH = size.height * (1 - burn.clamp(0.0, 1.0));
    return Rect.fromLTWH(0, 0, size.width, visibleH);
  }

  @override
  bool shouldReclip(covariant _BottomBurnClipper oldClipper) =>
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
      Rect.fromCenter(
        center: Offset(midX, edgeY + 10),
        width: 130,
        height: 90,
      ),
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
