import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../intro/application/intro_state_provider.dart';
import '../../intro/application/intro_config_provider.dart';
import '../../home/domain/jeontong_local_to_server_migration.dart';
import '../../result_access/domain/pending_result_access_return.dart';
import '../../../core/router/web_share_entry.dart';
import '../application/auth_provider.dart';
import '../../../theme/app_background.dart';

/// [스플래시 디자인 전면 교체 — "서울대 무당 도완녀의 귀인지도", 2026-12]
/// `design_handoff_dowannyeo_splash` 핸드오프(README.md +
/// reference/Splash.html + assets/dowannyeo.png·symbol-path.svg·star.svg)를
/// 그대로 이식한다. 이전 버전(`gwiinjido_symbol.svg` + 코드로 그린 워드마크,
/// 4.4+1.3s 등장/퇴장 구조)을 완전히 대체한다.
///
/// [메시지] "인생의 길 위에서, 하늘의 별(귀인의 인연)이 도완녀의 손을 통해
/// 당신에게 온다." — 1막의 길잡이 별이 사라지지 않고 2막에서 도완녀님의
/// 손바닥으로 내려앉는 것이 핵심 연출이다.
///
/// | 막 | 구간 | 장면 |
/// |---|---|---|
/// | 1막·길 | 0.00–1.90s | 길+사람 5명이 아래→위로 그려지고 길잡이 별 점등 |
/// | 2막·귀인 | 1.95–2.75s | 길이 완전히 사라진 뒤 도완녀 실사가 떠오르고, 길잡이 별이 손바닥으로 내려옴 |
/// | 3막·말씀 | 2.75–4.70s | 핵심 문구 2줄 → "서울대 무당 도완녀의" → "귀인지도" → '인' 위 작은 별 |
/// | 전환 | 4.70–5.30s | 화면 전체 `#0b1532`로 페이드 → 메인 이동 |
///
/// [기존 구조 재사용 원칙 유지] 부트스트랩 로직(`_bootstrap` — 세션 복원,
/// 인트로 설정 로드, pending result-access 복원, 웹 공유 진입점 분기,
/// introSeen 분기)은 과거 여러 차례 버그 수정을 거쳐 안정화된 코드이므로
/// 전혀 손대지 않는다(이전 버전에서 그대로 복사). "앱 초기화가 일찍
/// 끝나도 5.3s 전체를 재생하고, 더 오래 걸리면 4.70s 전환을 보류하고
/// 완성 화면(손바닥 별 숨쉬기 유지)에서 대기 → 완료 시 전환" 요구사항도
/// 이전과 동일한 2-컨트롤러(등장/퇴장) 구조로 구현한다 — 등장 구간 길이만
/// 4.4s→4.7s로, 퇴장 구간은 "그룹 페이드아웃+전환 오버레이"(1.3s)에서
/// "전환 오버레이 단독"(0.6s)으로 단순화됐다(새 핸드오프 모션 타임라인에
/// 콘텐츠 자체의 별도 축소·페이드아웃 단계가 없고, 오버레이가 그 위를
/// 그대로 덮기 때문).
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

/// 핸드오프 §모션 타임라인(총 5.3s)의 각 요소 시작 시각/길이(초)를 표의
/// 값 그대로 상수화했다.
class _SplashTiming {
  _SplashTiming._();

  // 1막 · 길 (0.00–1.90s)
  static const double pathDrawStart = 0.10;
  static const double pathDrawDuration = 1.3; // cubic(.4,0,.2,1)
  static const double skyStarInStart = 0.45;
  static const double skyStarInDuration = 0.9; // ease-out
  static const double pathFadeOutStart = 1.40;
  static const double pathFadeOutDuration = 0.5; // ease-in → 1.9s에 완전히 사라짐

  // 2막 · 귀인 (1.95–2.75s)
  static const double actTwoStart = 1.95;
  static const double haloDuration = 1.1; // ease-out
  static const double portraitDuration = 1.1; // cubic(.22,1,.36,1)
  static const double starMoveDuration = 0.8; // 하늘 → 손바닥

  // 3막 · 말씀 (2.75–4.70s)
  static const double breatheStart = 2.75;
  static const double breathePeriod = 1.6; // ease-in-out infinite
  static const double line1Start = 2.75;
  static const double line1Duration = 1.0; // cubic(.22,1,.36,1)
  static const double line2Start = 3.05;
  static const double line2Duration = 1.0;
  static const double ownerStart = 3.35;
  static const double ownerDuration = 0.9; // ease-out
  static const double titleStart = 3.55;
  static const double titleDuration = 1.0; // cubic(.22,1,.36,1)
  static const double starPopStart = 3.95;
  static const double starPopDuration = 0.8; // ease-out

  /// 등장(1~3막) 전체 고정 길이 — "앱 초기화가 일찍 끝나도 5.3s 전체를
  /// 재생" 요구에 따라 항상 이 지점까지 재생한 뒤에만 전환을 고려한다.
  static const double introBoundary = 4.70;

  /// 전환 오버레이(퇴장) 길이. 핸드오프는 콘텐츠 자체의 별도 축소/
  /// 페이드아웃 없이 오버레이가 그 위를 그대로 덮으므로, 퇴장 컨트롤러는
  /// 오버레이 opacity 0→1 단독(0.6s)이다.
  static const double outroTotal = 0.6;

  /// [접근성 §동작 줄이기] 이동·블러·회전·곡선이동을 전부 생략하고 모든
  /// 요소를 즉시 최종 상태로 표시한 뒤, 브랜드 노출을 위한 최소 유지
  /// 시간만 대기하고 동일한 오버레이로 전환한다.
  static const int reduceMotionHoldMs = 1400;
  static const int reduceMotionOutroMs = 600;
}

/// 핸드오프 §모션 타임라인 이징(CSS cubic-bezier 값 그대로).
class _SplashEase {
  _SplashEase._();

  static const Cubic pathDraw = Cubic(.4, 0, .2, 1);
  static const Cubic riseIn = Cubic(.22, 1, .36, 1);
  static const Cubic starMoveX = Cubic(.45, 0, .55, 1);
  static const Cubic starMoveY = Cubic(.55, 0, .75, 1);
}

/// 핸드오프 §Design Tokens 그대로.
class _DwColors {
  _DwColors._();

  static const Color bgTop = Color(0xFF1D2C58);
  static const Color bgMid = Color(0xFF14214A);
  static const Color bgBottom = Color(0xFF0B1532);
  static const Color glowCool = Color(0x248CAAEB); // rgba(140,170,235,.14)
  static const Color gold = Color(0xFFF5CF6A);
  static const Color ink = Color(0xFFF4EFFF);
  static const Color inkMuted = Color(0xB3E8E2FA); // rgba(232,226,250,.7)
}

double _progress(double elapsed, double start, double duration) {
  if (duration <= 0) return elapsed >= start ? 1.0 : 0.0;
  return ((elapsed - start) / duration).clamp(0.0, 1.0);
}

/// 핸드오프 §별 필드: 흰 원 46개, seed=11 LCG(JS 원본과 동일 수열),
/// x 0–100%·y 0–70%(화면 위쪽에만), 지름 0.8–2.4pt, delay 0–3s.
class _DwStar {
  const _DwStar({
    required this.xPct,
    required this.yPct,
    required this.diameter,
    required this.delay,
  });

  final double xPct;
  final double yPct;
  final double diameter;
  final double delay;
}

List<_DwStar> _generateStarField() {
  int seed = 11;
  double next() {
    seed = (seed * 16807) % 2147483647;
    return seed / 2147483647;
  }

  return List.generate(46, (_) {
    final x = next() * 100;
    final y = next() * 70;
    final d = 0.8 + next() * 1.6;
    final delay = next() * 3;
    return _DwStar(xPct: x, yPct: y, diameter: d, delay: delay);
  });
}

/// 핸드오프 §날아가는 별 공통 4각 sparkle 패스(`assets/star.svg`와 동일
/// 좌표, 단위 크기·중심 원점 기준). 원본: `M0,-1 C0.1,-0.18 0.18,-0.1 1,0
/// C0.18,0.1 0.1,0.18 0,1 C-0.1,0.18 -0.18,0.1 -1,0
/// C-0.18,-0.1 -0.1,-0.18 0,-1Z`
Path _sparkleUnitPath() {
  return Path()
    ..moveTo(0, -1)
    ..cubicTo(0.1, -0.18, 0.18, -0.1, 1, 0)
    ..cubicTo(0.18, 0.1, 0.1, 0.18, 0, 1)
    ..cubicTo(-0.1, 0.18, -0.18, 0.1, -1, 0)
    ..cubicTo(-0.18, -0.1, -0.1, -0.18, 0, -1)
    ..close();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  /// 등장 구간(0~4.70s) 전용 컨트롤러. 4.70s 지점에서 자동 정지한 채
  /// "완성된 문구+타이틀+숨쉬는 손바닥 별" 상태를 부트스트랩이 끝날
  /// 때까지 유지한다.
  late final AnimationController _introController;

  /// 전환 오버레이(0.6s) 전용 컨트롤러. 부트스트랩 완료 직후에만 재생한다.
  late final AnimationController _outroController;

  /// 배경 별 필드 반짝임 + 손바닥 별 숨쉬기를 구동하는 무한 루프
  /// 컨트롤러. 등장/퇴장과 무관하게 화면이 떠 있는 내내 계속 돈다
  /// (등장 컨트롤러는 4.70s에서 멈춰버려 숨쉬기 루프를 구동할 수 없다).
  late final AnimationController _loopController;

  final List<_DwStar> _stars = _generateStarField();

  /// OS 모션 줄이기 설정 여부. didChangeDependencies에서 확정한다.
  bool _reduceMotion = false;
  bool _reduceMotionResolved = false;

  /// [폰트 tofu 박스 버그 방지] "귀인지도"(Song Myung)·문구/소제목(Gowun
  /// Batang)은 웹에서 네트워크로 비동기 로드되는 구글폰트다. 등장 시점에
  /// 아직 다운로드가 끝나지 않으면 fallback 글리프("□" tofu 박스)가
  /// 노출될 수 있어, 로딩 완료 신호를 추적해 로딩 전에는 텍스트 레이어를
  /// 아예 그리지 않는다(레이아웃 공간만 확보).
  final ValueNotifier<bool> _fontReady = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    _introController = AnimationController(
      vsync: this,
      duration: Duration(
        milliseconds: (_SplashTiming.introBoundary * 1000).round(),
      ),
    );
    _outroController = AnimationController(
      vsync: this,
      duration: Duration(
        milliseconds: (_SplashTiming.outroTotal * 1000).round(),
      ),
    );
    // [핸드오프 §별 필드 3s 루프 + §손바닥 별 숨쉬기 1.6s 루프] 두 루프의
    // 최소공배수(24s)를 컨트롤러 1주기로 삼아 하나의 컨트롤러로 두
    // 애니메이션을 동시에 구동한다(각각 `t % (3/24)`, `t % (1.6/24)`로
    // 위상을 분리해서 읽는다).
    _loopController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 24000),
    )..repeat();

    GoogleFonts.songMyung();
    GoogleFonts.gowunBatang();
    GoogleFonts.pendingFonts().then((_) {
      if (mounted) _fontReady.value = true;
    });

    // 사진 에셋을 미리 디코드해, 2막 등장(1.95s) 시점에 디코딩 지연으로
    // 인한 팝인이 생기지 않게 한다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      precacheImage(
        const AssetImage('assets/images/splash_v2/dowannyeo.png'),
        context,
      );
      _startSequence();
    });

    // [버그 수정 유지] initState 안에서 _bootstrap()을 곧바로 호출하면,
    // 그 안의 AuthProvider.restoreSession()이 첫 await 이전에 동기적으로
    // notifyListeners()를 호출해 "setState() or markNeedsBuild() called
    // during build" assertion을 유발한다. addPostFrameCallback으로 첫
    // 프레임이 끝난 뒤에 실행한다(기존 수정 그대로 보존).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _bootstrap();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.of(context).disableAnimations;
    if (!_reduceMotionResolved || reduce != _reduceMotion) {
      _reduceMotionResolved = true;
      _reduceMotion = reduce;
    }
  }

  void _startSequence() {
    if (_reduceMotion) {
      // 핸드오프 §접근성: translate/blur/rotate/곡선이동을 생략하고
      // 최종 상태를 즉시 표시한다.
      _introController.value = 1.0;
      return;
    }
    _introController.forward();
  }

  @override
  void dispose() {
    _introController.dispose();
    _outroController.dispose();
    _loopController.dispose();
    _fontReady.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    final authProvider = context.read<AuthProvider>();
    final introState = context.read<IntroStateProvider>();
    final introConfig = context.read<IntroConfigProvider>();

    // [인트로 전면 개편] 인트로 문구/보상수량 설정도 스플래시 단계에서 함께
    // 미리 로드해둔다 — IntroPagerScreen 진입 시 깜빡임 없이 바로 관리자
    // 설정(또는 fallback)이 반영된 카피를 보여주기 위함.
    await Future.wait([
      authProvider.restoreSession(),
      introState.load(),
      introConfig.load(),
    ]);

    if (!mounted) return;

    // [핸드오프 §로딩과의 관계 "5.3s 전체 재생"] 부트스트랩이 등장
    // 애니메이션(4.70s)보다 먼저 끝났다면, 등장 애니메이션이 완성 상태에
    // 도달할 때까지 기다린다. reduceMotion이면 §접근성 "최소 체감 노출
    // 시간"만 대기한다.
    if (_reduceMotion) {
      await Future.delayed(
        const Duration(milliseconds: _SplashTiming.reduceMotionHoldMs),
      );
    } else if (_introController.status != AnimationStatus.completed) {
      await _introController.forward().orCancel.catchError((_) {});
    }

    if (!mounted) return;

    // [귀인지도 2단계 - 로컬 → 서버 1회성 마이그레이션] 세션 복원(=로그인
    // 상태 확정) 직후, 로그인 사용자에 한해 로컬 JeontongProfileStore 값을
    // 서버 UserProfile로 1회 옮긴다. 조건은 함수 내부에서 전부 판단하므로
    // (비로그인/이미 서버 데이터 있음/로컬 데이터 없음이면 아무 것도 하지
    // 않음) 매 부팅마다 안전하게 호출할 수 있다(멱등). 실패해도 스플래시
    // 화면 전환(아래 라우팅)을 막지 않는다 — fire-and-forget이 아니라 await로
    // 순서를 보장하되, 결과와 무관하게 계속 진행한다.
    if (authProvider.isLoggedIn) {
      final migration = await migrateLocalJeontongProfileToServer(authProvider);
      if (kDebugMode) {
        debugPrint('[귀인지도 2단계 마이그레이션] $migration');
      }
    }

    if (!mounted) return;

    // [핸드오프 §모션 타임라인 전환] 모든 부트스트랩이 끝난 "이 시점"에야
    // 비로소 전환 오버레이(0.6s)를 재생하고, 끝날 때까지 await한 뒤
    // 네비게이션한다.
    if (_reduceMotion) {
      await _outroController
          .animateTo(
            1.0,
            duration: const Duration(
              milliseconds: _SplashTiming.reduceMotionOutroMs,
            ),
            curve: Curves.easeOut,
          )
          .orCancel
          .catchError((_) {});
    } else {
      await _outroController.forward().orCancel.catchError((_) {});
    }

    if (!mounted) return;

    // [결과보기 통합 권한 시스템 v1.0, §7 쿠팡 이동 후 상태 복원] 쿠팡
    // 이동 중 OS가 Flutter 프로세스를 kill해 재부팅된 경우, 여기서 저장된
    // pending 상태를 소비(1회성)해 원래 입력화면으로 직접 복원한다.
    // introSeen 분기보다 먼저 확인해야, 온보딩을 이미 마친 사용자가 쿠팡
    // 도중 프로세스가 죽어도 /intro가 아니라 정확히 원래 화면으로 돌아간다.
    final pendingReturn = await PendingResultAccessReturnStore.consume();
    if (!mounted) return;
    if (pendingReturn != null) {
      Navigator.of(context).pushReplacementNamed(
        pendingReturn.returnRoute,
        arguments: {
          'restoredInput': pendingReturn.userInput,
          if (pendingReturn.contentType == 'compatibility')
            'resumeResultAccess': true,
        },
      );
      return;
    }

    // [웹 공유 "가짜 페이지" 근본 재설계 — 대표 긴급 지시, 2027-02]
    // pendingReturn(쿠팡 이동 복귀)보다 뒤, introSeen 분기보다 먼저
    // 확인한다 — 공유 링크로 들어온 방문자는 온보딩 여부와 무관하게
    // 항상 그 결과 화면으로 바로 가야 하기 때문이다(admin_web이 더
    // 이상 자체 렌더링 페이지를 갖지 않으므로, 이 분기가 없으면 공유
    // 링크 방문자가 볼 수 있는 화면이 전혀 없어진다 —
    // web_share_entry.dart 문서 주석 참고).
    final webShareRoute = webShareEntryRouteFromUrl();
    if (webShareRoute != null) {
      Navigator.of(context).pushReplacementNamed(webShareRoute);
      return;
    }

    if (!introState.introSeen) {
      Navigator.of(context).pushReplacementNamed('/intro');
    } else {
      // [로그인 강제 제거] 로그인 여부와 무관하게 홈으로. 비회원도 하위 화면에서
      // 자연스럽게 탐색 가능(각 화면이 auth.isLoggedIn을 개별 체크).
      Navigator.of(context).pushReplacementNamed('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    // [핸드오프 §기준 캔버스] 390×822pt(iPhone 14/15/16 논리 해상도) 기준
    // 좌표를 실제 화면 너비 비율로 균일 스케일한다. 텍스트/1막 심볼은
    // safe area top 기준, 인물 사진은 화면 하단 기준(풀블리드)으로 앵커한다
    // (핸드오프 §다른 기기 권장사항).
    final size = MediaQuery.of(context).size;
    final safeTop = MediaQuery.of(context).padding.top;
    final scale = size.width / 390.0;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppBackground.base,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // 1) 배경: 선형 그라데이션(위→아래) + 상단 쿨톤 radial 광.
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [_DwColors.bgTop, _DwColors.bgMid, _DwColors.bgBottom],
                  stops: [0.0, 0.48, 1.0],
                ),
              ),
            ),
            Positioned.fill(child: CustomPaint(painter: _DwTopGlowPainter())),
            // 2) 별 필드(46개, 화면 위쪽 70%에만, 3s 주기 반짝임).
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _loopController,
                builder: (context, _) {
                  final starPhase = (_loopController.value * 24000 / 3000) % 1.0;
                  return CustomPaint(
                    painter: _DwStarFieldPainter(stars: _stars, t: starPhase),
                  );
                },
              ),
            ),
            // 3) 후광 + 4) 인물 사진 + 5) 1막 심볼 + 6) 날아가는 별 + 7) 텍스트.
            AnimatedBuilder(
              animation: _introController,
              builder: (context, _) {
                final elapsed = _introController.value * _SplashTiming.introBoundary;
                return _DwSceneContent(
                  elapsed: elapsed,
                  reduceMotion: _reduceMotion,
                  scale: scale,
                  screenSize: size,
                  safeTop: safeTop,
                  loopController: _loopController,
                  fontReady: _fontReady,
                );
              },
            ),
            // 8) 전환 오버레이(다음 화면과 동일 색 #0b1532로 덮어 색 끊김 없이 전환).
            AnimatedBuilder(
              animation: _outroController,
              builder: (context, _) {
                if (_outroController.value <= 0) return const SizedBox.shrink();
                return IgnorePointer(
                  child: Opacity(
                    opacity: _outroController.value.clamp(0.0, 1.0),
                    child: const ColoredBox(color: _DwColors.bgBottom),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// 핸드오프 §배경 레이어2(상단 쿨톤 radial 광): ellipse 90%×45%,
/// 중심(50%,18%), `rgba(140,170,235,.14)` → transparent 70%.
class _DwTopGlowPainter extends CustomPainter {
  const _DwTopGlowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.18);
    final rx = size.width * 0.45;
    final ry = size.height * 0.225;
    if (rx <= 0 || ry <= 0) return;
    final matrix = Matrix4.identity()
      ..translateByDouble(center.dx, center.dy, 0, 1)
      ..scaleByDouble(rx, ry, 1, 1)
      ..translateByDouble(-center.dx, -center.dy, 0, 1);
    final shader = ui.Gradient.radial(
      center,
      1.0,
      [_DwColors.glowCool, _DwColors.glowCool.withAlpha(0)],
      const [0.0, 0.7],
      TileMode.clamp,
      matrix.storage,
    );
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..shader = shader,
    );
  }

  @override
  bool shouldRepaint(covariant _DwTopGlowPainter oldDelegate) => false;
}

/// 핸드오프 §별 필드: 46개 흰 점, seed=11 LCG 고정 배치, 3s 주기
/// opacity 0.15↔0.75 ease-in-out 반짝임(별마다 0–3s 랜덤 위상차).
class _DwStarFieldPainter extends CustomPainter {
  const _DwStarFieldPainter({required this.stars, required this.t});

  final List<_DwStar> stars;

  /// 0..1 (3초 주기 중 현재 위치).
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white;
    for (final star in stars) {
      final phase = (t + star.delay / 3.0) % 1.0;
      // CSS `0%,100%→.15 / 50%→.75` ease-in-out과 동등한 코사인 보간.
      final opacity = 0.45 - 0.3 * math.cos(2 * math.pi * phase);
      paint.color = Colors.white.withValues(alpha: opacity.clamp(0.0, 1.0));
      final center = Offset(
        star.xPct / 100 * size.width,
        star.yPct / 100 * size.height,
      );
      canvas.drawCircle(center, star.diameter / 2, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DwStarFieldPainter oldDelegate) =>
      oldDelegate.t != t;
}

/// 중앙 장면 전체(후광·인물·1막 심볼·날아가는 별·텍스트)를 한 번에 그린다.
/// 모든 좌표는 핸드오프 §기준 캔버스(390×822pt)를 [scale]로 균일 스케일한
/// 값이다.
class _DwSceneContent extends StatelessWidget {
  const _DwSceneContent({
    required this.elapsed,
    required this.reduceMotion,
    required this.scale,
    required this.screenSize,
    required this.safeTop,
    required this.loopController,
    required this.fontReady,
  });

  final double elapsed;
  final bool reduceMotion;
  final double scale;
  final Size screenSize;
  final double safeTop;
  final AnimationController loopController;
  final ValueNotifier<bool> fontReady;

  @override
  Widget build(BuildContext context) {
    // [핸드오프 §1막 심볼] left 84, top 150(+safe area), 200×374.5pt.
    final symbolLeft = 84 * scale;
    final symbolTop = safeTop + 150 * scale;
    final symbolW = 200 * scale;
    final symbolH = 374.5 * scale;
    // viewBox(220×412) → 렌더 박스(200×374.5) 스케일 계수.
    final symbolK = symbolW / 220.0;

    // [핸드오프 §인물 사진] width 414pt, left -12, bottom -26(화면 풀블리드,
    // safe area 미적용 — 화면 가장자리까지 번지는 레이아웃이므로).
    final portraitW = 414 * scale;
    final portraitH = portraitW * 1024 / 845;
    final portraitLeft = -12 * scale;
    final portraitBottom = -26 * scale;
    final portraitTop = screenSize.height + portraitBottom - portraitH;

    // [핸드오프 §후광] left:50% margin-left:-190px, top:330px, 420×420pt.
    final haloLeft = screenSize.width / 2 - 190 * scale;
    final haloTop = 330 * scale;
    final haloSize = 420 * scale;

    // [핸드오프 §날아가는 별] 시작점(하늘) = 1막 심볼 꼭대기 위치,
    // 도착점(손바닥) = 사진 845×1024 기준 (318,452) 비율 환산.
    final sky = Offset(
      symbolLeft + (150 - 40) * symbolK,
      symbolTop + 36.7 * symbolK,
    );
    final palm = Offset(
      portraitLeft + 318 / 845 * portraitW,
      portraitTop + 452 / 1024 * portraitH,
    );

    // [핸드오프 §텍스트 블록] top 118(+safe area), 가로 전체 중앙정렬.
    final textTop = safeTop + 118 * scale;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // 3) 후광.
        Positioned(
          left: haloLeft,
          top: haloTop,
          width: haloSize,
          height: haloSize,
          child: _DwHalo(elapsed: elapsed, reduceMotion: reduceMotion),
        ),
        // 4) 인물 사진 + 하단 페이드.
        Positioned(
          left: portraitLeft,
          top: portraitTop,
          width: portraitW,
          height: portraitH,
          child: _DwPortrait(elapsed: elapsed, reduceMotion: reduceMotion),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 150 * scale,
          child: const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Color(0xD90B1532)], // 85% 불투명
              ),
            ),
          ),
        ),
        // 5) 1막 심볼(길+사람).
        Positioned(
          left: symbolLeft,
          top: symbolTop,
          width: symbolW,
          height: symbolH,
          child: _DwActOneSymbol(elapsed: elapsed, reduceMotion: reduceMotion),
        ),
        // 6) 날아가는 별(하늘 → 손바닥).
        _DwFlyingStar(
          elapsed: elapsed,
          reduceMotion: reduceMotion,
          sky: sky,
          palm: palm,
          loopController: loopController,
        ),
        // 7) 텍스트(문구 · 타이틀).
        Positioned(
          left: 0,
          right: 0,
          top: textTop,
          child: _DwCopyBlock(
            elapsed: elapsed,
            reduceMotion: reduceMotion,
            fontReady: fontReady,
          ),
        ),
      ],
    );
  }
}

/// 핸드오프 §후광: opacity 0→1, 1.95s 시작 1.1s ease-out.
class _DwHalo extends StatelessWidget {
  const _DwHalo({required this.elapsed, required this.reduceMotion});

  final double elapsed;
  final bool reduceMotion;

  static const _halo = DecoratedBox(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(
        colors: [
          Color(0x38F5CF6A), // rgba(245,207,106,.22)
          Color(0x14F5CF6A), // rgba(245,207,106,.08)
          Colors.transparent,
        ],
        stops: [0.0, 0.38, 0.66],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (reduceMotion) return _halo;
    final p = _progress(
      elapsed,
      _SplashTiming.actTwoStart,
      _SplashTiming.haloDuration,
    );
    return Opacity(opacity: Curves.easeOut.transform(p), child: _halo);
  }
}

/// 핸드오프 §인물 사진: 마스크(위 62%→98% 투명) + rise(opacity 0→1,
/// translateY +24→0), 1.95s 시작 1.1s cubic(.22,1,.36,1).
class _DwPortrait extends StatelessWidget {
  const _DwPortrait({required this.elapsed, required this.reduceMotion});

  final double elapsed;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final image = ShaderMask(
      shaderCallback: (rect) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.black, Colors.black, Colors.transparent],
        stops: [0.0, 0.62, 0.98],
      ).createShader(rect),
      blendMode: BlendMode.dstIn,
      child: Image.asset(
        'assets/images/splash_v2/dowannyeo.png',
        fit: BoxFit.fitWidth,
        alignment: Alignment.topCenter,
      ),
    );

    if (reduceMotion) return image;

    final p = _progress(
      elapsed,
      _SplashTiming.actTwoStart,
      _SplashTiming.portraitDuration,
    );
    final eased = _SplashEase.riseIn.transform(p);
    final translateY = 24 * (1 - eased);
    return Opacity(
      opacity: eased.clamp(0.0, 1.0),
      child: Transform.translate(offset: Offset(0, translateY), child: image),
    );
  }
}

/// 핸드오프 §1막 심볼: `assets/symbol-path.svg`를 그대로 렌더링한다
/// (원·경로·라디얼 그라데이션만 사용돼 flutter_svg로 안전하게 지원됨).
/// 0.10s 시작 1.3s "아래→위로 그려짐"(Align+heightFactor 리빌 +
/// opacity .3→1, cubic(.4,0,.2,1)), 1.40s부터 0.5s에 걸쳐 opacity 1→0 +
/// translateY 0→-10 + blur 0→3(ease-in) — 1.9s에 완전히 사라진다.
class _DwActOneSymbol extends StatelessWidget {
  const _DwActOneSymbol({required this.elapsed, required this.reduceMotion});

  final double elapsed;
  final bool reduceMotion;

  static Widget _buildSvg() => SvgPicture.asset(
    'assets/images/splash_v2/symbol_path.svg',
    fit: BoxFit.fill,
  );

  @override
  Widget build(BuildContext context) {
    if (reduceMotion) return _buildSvg();

    // 1.9s 이후(완전히 사라진 뒤)에는 아예 그리지 않는다 — 2막 콘텐츠와
    // 동시에 보이는 "겹침 금지 규칙" 위반을 레이아웃 차원에서도 방지.
    if (elapsed >= _SplashTiming.pathFadeOutStart +
        _SplashTiming.pathFadeOutDuration) {
      return const SizedBox.shrink();
    }

    final drawP = _progress(
      elapsed,
      _SplashTiming.pathDrawStart,
      _SplashTiming.pathDrawDuration,
    );
    final drawEased = _SplashEase.pathDraw.transform(drawP);
    final drawOpacity = 0.3 + 0.7 * drawEased;

    Widget child = Align(
      alignment: Alignment.bottomCenter,
      heightFactor: drawEased.clamp(0.001, 1.0),
      child: _buildSvg(),
    );
    child = Opacity(opacity: drawOpacity.clamp(0.0, 1.0), child: child);

    final outP = _progress(
      elapsed,
      _SplashTiming.pathFadeOutStart,
      _SplashTiming.pathFadeOutDuration,
    );
    if (outP > 0) {
      final outEased = Curves.easeIn.transform(outP);
      final blur = 3 * outEased;
      child = Opacity(opacity: (1 - outEased).clamp(0.0, 1.0), child: child);
      child = Transform.translate(
        offset: Offset(0, -10 * outEased),
        child: child,
      );
      if (blur > 0.01) {
        child = ImageFiltered(
          imageFilter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: child,
        );
      }
    }
    return child;
  }
}

/// 핸드오프 §날아가는 별: `assets/star.svg`(4각 별, #f5cf6a) 공용 패스.
/// 0.45s에 하늘 위치에서 opacity 0→1·scale .3→1(ease-out)로 점등,
/// 1.4~1.9s 동안 1막 심볼과 함께 하늘에 정지해 있다가, 1.95s부터 0.8s에
/// 걸쳐 하늘→손바닥으로 곡선 이동(X/Y 이징 분리, 시작 scale 1.25→1),
/// 2.75s 도착 후 숨쉬기(scale 1↔0.86, 1.6s 무한 반복)로 전환한다.
class _DwFlyingStar extends StatelessWidget {
  const _DwFlyingStar({
    required this.elapsed,
    required this.reduceMotion,
    required this.sky,
    required this.palm,
    required this.loopController,
  });

  final double elapsed;
  final bool reduceMotion;
  final Offset sky;
  final Offset palm;
  final AnimationController loopController;

  static const _coreSize = 30.0;
  static const _glowSize = 98.0; // 반경 49pt → 지름

  Widget _core() {
    return SizedBox(
      width: _coreSize,
      height: _coreSize,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          // 뒤 radial glow(반경≈49pt).
          Container(
            width: _glowSize,
            height: _glowSize,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  Color(0x99F5CF6A), // .6
                  Color(0x1FF5CF6A), // .12 at 45%
                  Colors.transparent,
                ],
                stops: [0.0, 0.45, 0.7],
              ),
            ),
          ),
          CustomPaint(
            size: const Size(_coreSize, _coreSize),
            painter: _SparklePainter(color: _DwColors.gold, glow: true),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (reduceMotion) {
      // 핸드오프 §접근성: "별은 손바닥 위치에 바로 표시".
      return Positioned(
        left: palm.dx - _coreSize / 2,
        top: palm.dy - _coreSize / 2,
        child: _core(),
      );
    }

    // 0.45s 전: 아직 보이지 않음.
    if (elapsed < _SplashTiming.skyStarInStart) {
      return const SizedBox.shrink();
    }

    // 점등(하늘 위치, opacity+scale).
    final inP = _progress(
      elapsed,
      _SplashTiming.skyStarInStart,
      _SplashTiming.skyStarInDuration,
    );
    final inEased = Curves.easeOut.transform(inP);

    // 하늘→손바닥 곡선 이동(1.95~2.75s). X/Y 이징을 다르게 적용해
    // 직선이 아닌 포물선처럼 떨어지는 느낌을 재현한다.
    final moveXp = _progress(
      elapsed,
      _SplashTiming.actTwoStart,
      _SplashTiming.starMoveDuration,
    );
    final moveYp = moveXp; // 동일 구간, 이징만 다르게 적용.
    final exX = 1 - _SplashEase.starMoveX.transform(moveXp); // 1→0
    final exY = 1 - _SplashEase.starMoveY.transform(moveYp); // 1→0
    final dx = (sky.dx - palm.dx) * exX;
    final dy = (sky.dy - palm.dy) * exY;
    final moveScale = 1 + 0.25 * exY; // 시작 1.25 → 1

    // 숨쉬기(2.75s~, 1.6s 무한 루프) — moveYp가 1.0에 도달(이동 완료)한
    // 뒤에만 적용되도록 자연히 겹친다(이동 끝=scale 1, 숨쉬기 중심도 1).
    double breatheScale = 1.0;
    if (elapsed >= _SplashTiming.breatheStart) {
      final phase =
          (loopController.value * 24000 / (_SplashTiming.breathePeriod * 1000)) %
              1.0;
      // scale 1↔0.86 ease-in-out ≈ 코사인 보간(중심 0.93, 진폭 0.07).
      breatheScale = 0.93 - 0.07 * math.cos(2 * math.pi * phase);
    }

    final finalScale = elapsed >= _SplashTiming.breatheStart
        ? breatheScale
        : moveScale;

    return Positioned(
      left: palm.dx - _coreSize / 2,
      top: palm.dy - _coreSize / 2,
      child: Opacity(
        opacity: inEased.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(dx, dy),
          child: Transform.scale(scale: finalScale, child: _core()),
        ),
      ),
    );
  }
}

/// `assets/star.svg`의 4각 sparkle 패스를 직접 그린다(색만 다르게 재사용
/// 가능하도록 CustomPainter로 추출).
class _SparklePainter extends CustomPainter {
  const _SparklePainter({required this.color, this.glow = false});

  final Color color;
  final bool glow;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.width / 2, size.height / 2);
    final paint = Paint()..color = color;
    if (glow) {
      paint.maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.08);
    }
    canvas.drawPath(_sparkleUnitPath(), paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SparklePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// 핸드오프 §텍스트 블록: 문구 2행 → "서울대 무당 도완녀의" → "귀인지도"
/// (+'인' 위 작은 별), 각각 opacity+blur+translateY "ink" 등장.
class _DwCopyBlock extends StatelessWidget {
  const _DwCopyBlock({
    required this.elapsed,
    required this.reduceMotion,
    required this.fontReady,
  });

  final double elapsed;
  final bool reduceMotion;
  final ValueNotifier<bool> fontReady;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: fontReady,
      builder: (context, ready, _) {
        if (!ready) return const SizedBox.shrink();
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Ink(
              elapsed: elapsed,
              reduceMotion: reduceMotion,
              start: _SplashTiming.line1Start,
              duration: _SplashTiming.line1Duration,
              curve: _SplashEase.riseIn,
              child: Text(
                '운명은 타고나지만,',
                textAlign: TextAlign.center,
                style: _quoteStyle(),
              ),
            ),
            _Ink(
              elapsed: elapsed,
              reduceMotion: reduceMotion,
              start: _SplashTiming.line2Start,
              duration: _SplashTiming.line2Duration,
              curve: _SplashEase.riseIn,
              child: RichText(
                textAlign: TextAlign.center,
                text: TextSpan(
                  style: _quoteStyle(),
                  children: [
                    const TextSpan(text: '인생은 '),
                    TextSpan(
                      text: '인연',
                      style: _quoteStyle().copyWith(
                        fontWeight: FontWeight.w700,
                        color: _DwColors.gold,
                      ),
                    ),
                    const TextSpan(text: '으로 피어난다'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 36),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _Ink(
                  elapsed: elapsed,
                  reduceMotion: reduceMotion,
                  start: _SplashTiming.ownerStart,
                  duration: _SplashTiming.ownerDuration,
                  curve: Curves.easeOut,
                  child: Padding(
                    // letter-spacing 보정용 padding-left(핸드오프 §텍스트
                    // 블록 note: "letter-spacing만큼 padding-left를 주어
                    // 시각적 중앙을 맞춘다").
                    padding: const EdgeInsets.only(left: 15 * 0.32),
                    child: Text(
                      '서울대 무당 도완녀의',
                      maxLines: 1,
                      softWrap: false,
                      style: GoogleFonts.gowunBatang(
                        fontSize: 15,
                        fontWeight: FontWeight.w400,
                        letterSpacing: 15 * 0.32,
                        color: _DwColors.inkMuted,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _Ink(
                  elapsed: elapsed,
                  reduceMotion: reduceMotion,
                  start: _SplashTiming.titleStart,
                  duration: _SplashTiming.titleDuration,
                  curve: _SplashEase.riseIn,
                  child: _DwBrandTitle(
                    elapsed: elapsed,
                    reduceMotion: reduceMotion,
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  static TextStyle _quoteStyle() => GoogleFonts.gowunBatang(
    fontSize: 21,
    fontWeight: FontWeight.w400,
    height: 1.75,
    letterSpacing: 21 * 0.02,
    color: _DwColors.ink,
    shadows: const [Shadow(color: Color(0x598CAAEB), blurRadius: 18)],
  );
}

/// opacity+blur+translateY "ink" 등장 공통 래퍼(핸드오프 §모션 타임라인
/// "ink" 키프레임: opacity 0→1, blur 6px→0, translateY +4→0).
class _Ink extends StatelessWidget {
  const _Ink({
    required this.elapsed,
    required this.reduceMotion,
    required this.start,
    required this.duration,
    required this.curve,
    required this.child,
  });

  final double elapsed;
  final bool reduceMotion;
  final double start;
  final double duration;
  final Curve curve;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (reduceMotion) return child;
    final p = _progress(elapsed, start, duration);
    final eased = curve.transform(p);
    final opacity = eased.clamp(0.0, 1.0);
    final translateY = 4 * (1 - eased);
    final blur = (6 * (1 - eased)).clamp(0.0, double.infinity);

    Widget result = child;
    if (blur > 0.01) {
      result = ImageFiltered(
        imageFilter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: result,
      );
    }
    return Opacity(
      opacity: opacity,
      child: Transform.translate(offset: Offset(0, translateY), child: result),
    );
  }
}

/// 핸드오프 §타이틀: "귀인지도" Song Myung 400 44pt, letter-spacing
/// 0.32em(+같은 값 padding-left 보정), '인' 글자 위 작은 금별(지름
/// 0.16em, left 1.86em·top -0.2em, drop-shadow). 별만 별도로 3.95s
/// 시작 0.8s(opacity 0→1·scale .3→1·rotate -25°→0, ease-out).
class _DwBrandTitle extends StatelessWidget {
  const _DwBrandTitle({required this.elapsed, required this.reduceMotion});

  final double elapsed;
  final bool reduceMotion;

  static const double _fontSize = 44;
  static const double _letterSpacing = _fontSize * 0.32;
  static const double _starSize = _fontSize * 0.16;

  @override
  Widget build(BuildContext context) {
    final style = GoogleFonts.songMyung(
      fontSize: _fontSize,
      fontWeight: FontWeight.w400,
      letterSpacing: _letterSpacing,
      color: _DwColors.ink,
      height: 1.0,
      shadows: const [Shadow(color: Color(0x40F5CF6A), blurRadius: 24)],
    );

    final star = reduceMotion
        ? _brandStar()
        : _AnimatedBrandStar(elapsed: elapsed, child: _brandStar());

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Padding(
          // padding-left(letter-spacing 보정, 핸드오프 note 그대로).
          padding: const EdgeInsets.only(left: _letterSpacing),
          child: Text('귀인지도', style: style),
        ),
        Positioned(
          left: 1.86 * _fontSize,
          top: -0.2 * _fontSize,
          width: _starSize,
          height: _starSize,
          child: star,
        ),
      ],
    );
  }

  Widget _brandStar() => CustomPaint(
    size: Size(_starSize, _starSize),
    painter: _SparklePainter(color: _DwColors.gold, glow: true),
  );
}

class _AnimatedBrandStar extends StatelessWidget {
  const _AnimatedBrandStar({required this.elapsed, required this.child});

  final double elapsed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = _progress(
      elapsed,
      _SplashTiming.starPopStart,
      _SplashTiming.starPopDuration,
    );
    final eased = Curves.easeOut.transform(p);
    final scale = 0.3 + 0.7 * eased;
    final rotate = (-25 * (1 - eased)) * math.pi / 180;
    return Opacity(
      opacity: eased.clamp(0.0, 1.0),
      child: Transform.rotate(
        angle: rotate,
        child: Transform.scale(scale: scale, child: child),
      ),
    );
  }
}
