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
import '../../premium_saju/application/premium_saju_state.dart';
import '../../result_access/domain/pending_result_access_return.dart';
import '../../../core/router/web_share_entry.dart';
import '../../../core/router/invite_reward_entry.dart';
import '../domain/pending_invite_reward.dart';
import '../application/auth_provider.dart';

/// [스플래시 디자인 전면 교체 v3 — "서울대 무당 도완녀에게 인생의 길을
/// 묻다!", 2026-12] `design_handoff_gwiinjido_splash_v3` 핸드오프
/// (README.md + reference/Splash-v3.html + assets/symbol-path.svg·
/// ornament.svg·star.svg)를 그대로 이식한다.
///
/// [v2 → v3 교체 사유] v2는 인물 사진(`dowannyeo.png`)을 풀블리드로
/// 띄우는 구조였는데, 기기에 따라 사진이 깨지거나 과도하게 커서 문구를
/// 가리는 문제가 보고됐다. v3는 사진을 전혀 쓰지 않고 벡터 심볼
/// (길+사람+별)만 쓰는 단순한 구조라 이 문제가 구조적으로 사라진다.
///
/// | 구간 | 시각 | 장면 |
/// |---|---|---|
/// | 0.00–2.20s | 등장 1 | 문구 2줄(금빛 강조 '도완녀'·'길'·'!') → 장식 구분선 → 심볼 |
/// | 2.20–3.60s | 등장 2 | 타이틀 '귀인지도' → '인' 위 작은 별 |
/// | 3.60–4.50s | 유지 | 완성 상태 유지(별 반짝임 루프만 계속) |
/// | 4.50–5.50s | 퇴장 | 콘텐츠 페이드아웃(0.9s) + 전환 오버레이(0.6s, 0.4s 겹침) → 메인 이동 |
///
/// [기존 구조 재사용 원칙 유지] 부트스트랩 로직(`_bootstrap` — 세션 복원,
/// 인트로 설정 로드, pending result-access 복원, 웹 공유 진입점 분기,
/// introSeen 분기)은 과거 여러 차례 버그 수정을 거쳐 안정화된 코드이므로
/// 전혀 손대지 않는다(v2에서 그대로 복사). "앱 초기화가 일찍 끝나도
/// 4.50s까지는 반드시 재생하고, 더 오래 걸리면 완성 상태에서 대기하다가
/// 완료되면 퇴장을 시작한다"는 요구사항도 동일한 2-컨트롤러(등장/퇴장)
/// 구조로 구현한다.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

/// 핸드오프 §모션 타임라인(총 ≈5.5s)의 각 요소 시작 시각/길이(초).
class _SplashTiming {
  _SplashTiming._();

  static const double line1Start = 0.20;
  static const double line1Duration = 1.2; // cubic(.22,1,.36,1)
  static const double line2Start = 0.60;
  static const double line2Duration = 1.2;

  // 금빛 glow 펄스('도완녀'·'길'): 0%→0, 45%→30px/.95(피크), 100%→18px/.55(유지).
  static const double glowDowanStart = 0.70;
  static const double glowGilStart = 1.10;
  static const double glowDuration = 1.6; // ease-out

  static const double dividerStart = 1.20;
  static const double dividerDuration = 1.0; // ease-out, scaleX 0→1

  static const double symbolStart = 1.10;
  static const double symbolDuration = 1.5; // cubic(.22,1,.36,1)

  static const double titleStart = 2.20;
  static const double titleDuration = 1.3; // cubic(.22,1,.36,1)
  static const double starPopStart = 2.80;
  static const double starPopDuration = 0.8; // ease-out

  /// 등장 전체 고정 길이 — "앱 초기화가 일찍 끝나도 이 지점까지는 반드시
  /// 재생"하는 기준점. 마지막 등장 이벤트(별 팝, 3.60s 종료)보다 넉넉히
  /// 늦은 4.50s로 잡아 "완성 상태를 잠시 유지"하는 여백을 둔다.
  static const double introBoundary = 4.50;

  /// 퇴장(= 'exiting' phase) 전체 길이. 콘텐츠 페이드(0~0.9/1.0)와 전환
  /// 오버레이(0.4~1.0/1.0, 즉 0.6s)가 겹쳐서 진행되므로 컨트롤러는 이
  /// 상대 타임라인 하나로 두 모션을 동시에 구동한다.
  static const double exitTotal = 1.0;
  static const double exitContentFade = 0.9;
  static const double exitOverlayDelay = 0.4;
  static const double exitOverlayDuration = 0.6;

  /// [접근성 §동작 줄이기] 블러·이동·회전·glow 펄스를 생략하고 최종
  /// 상태를 즉시 표시한 뒤, 최소 체감 노출 시간만 대기한다.
  static const int reduceMotionHoldMs = 1200;
  static const int reduceMotionExitMs = 400;
}

class _SplashEase {
  _SplashEase._();

  static const Cubic riseIn = Cubic(.22, 1, .36, 1);
  static const Cubic contentOut = Cubic(.4, 0, .2, 1);
}

/// 핸드오프 §Design Tokens 그대로.
class _SplashColors {
  _SplashColors._();

  static const Color bg = Color(0xFF14214A);
  static const Color ink = Color(0xFFF4EFFF);
  static const Color gold = Color(0xFFF5CF6A);
  static const Color goldGlow = Color(0x80F5CF6A); // rgba(245,207,106,.5)
  static const Color goldLine = Color(0xA6F5CF6A); // rgba(245,207,106,.65)
  static const Color textShadow = Color(0x80050A1E); // rgba(5,10,30,.5)
}

double _progress(double elapsed, double start, double duration) {
  if (duration <= 0) return elapsed >= start ? 1.0 : 0.0;
  return ((elapsed - start) / duration).clamp(0.0, 1.0);
}

/// 핸드오프 §1) 배경 별 필드: 흰 원 40개, seed=11 LCG(JS 원본과 동일
/// 수열), x 0–100%·y 0–92%, 지름 0.8–2.3pt, delay 0–4s.
class _SplashStar {
  const _SplashStar({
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

List<_SplashStar> _generateStarField() {
  int seed = 11;
  double next() {
    seed = (seed * 16807) % 2147483647;
    return seed / 2147483647;
  }

  return List.generate(40, (_) {
    final x = next() * 100;
    final y = next() * 92;
    final d = 0.8 + next() * 1.5;
    final delay = next() * 4;
    return _SplashStar(xPct: x, yPct: y, diameter: d, delay: delay);
  });
}

/// 핸드오프 §'도완녀'/'길' glow 펄스 키프레임: 0%→(blur0,alpha0),
/// 45%→(blur30,alpha.95) ease-out, 45~100%→(blur18,alpha.55) ease-out.
(double blur, double alpha) _glowPulse(double localProgress) {
  if (localProgress <= 0) return (0, 0);
  if (localProgress < 0.45) {
    final p = Curves.easeOut.transform((localProgress / 0.45).clamp(0.0, 1.0));
    return (30 * p, 0.95 * p);
  }
  final p = Curves.easeOut.transform(
    ((localProgress - 0.45) / 0.55).clamp(0.0, 1.0),
  );
  return (ui.lerpDouble(30, 18, p)!, ui.lerpDouble(0.95, 0.55, p)!);
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  /// 등장 구간(0~4.50s) 전용 컨트롤러. 4.50s 지점에서 자동 정지한 채
  /// "완성된 문구+구분선+심볼+타이틀+별" 상태를 부트스트랩이 끝날 때까지
  /// 유지한다.
  late final AnimationController _introController;

  /// 퇴장 구간(콘텐츠 페이드 + 전환 오버레이, 상대 1.0 = 1.0s) 전용
  /// 컨트롤러. 부트스트랩 완료 직후에만 재생한다.
  late final AnimationController _outroController;

  /// 배경 별 필드 반짝임(4s 주기)을 구동하는 무한 루프 컨트롤러.
  /// 등장/퇴장과 무관하게 화면이 떠 있는 내내 계속 돈다(등장 컨트롤러는
  /// 4.50s에서 멈춰버려 반짝임 루프를 구동할 수 없다).
  late final AnimationController _loopController;

  final List<_SplashStar> _stars = _generateStarField();

  /// OS 모션 줄이기 설정 여부. didChangeDependencies에서 확정한다.
  bool _reduceMotion = false;
  bool _reduceMotionResolved = false;

  /// [폰트 tofu 박스 버그 방지] "귀인지도"·문구(Song Myung)는 웹에서
  /// 네트워크로 비동기 로드되는 구글폰트다. 등장 시점에 아직 다운로드가
  /// 끝나지 않으면 fallback 글리프("□" tofu 박스)가 노출될 수 있어,
  /// 로딩 완료 신호를 추적해 로딩 전에는 텍스트 레이어를 아예 그리지
  /// 않는다(레이아웃 공간만 확보).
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
        milliseconds: (_SplashTiming.exitTotal * 1000).round(),
      ),
    );
    // [핸드오프 §별 필드 4s 루프] 하나의 컨트롤러로 반복 재생한다.
    _loopController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4000),
    )..repeat();

    GoogleFonts.songMyung();
    GoogleFonts.pendingFonts().then((_) {
      if (mounted) _fontReady.value = true;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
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
    // [1000 복주머니 초대 보상] `Uri.base`는 이 웹앱이 최초 로드된 바로 그
    // 순간의 주소를 담고 있을 뿐, 이후 내부 네비게이션(Navigator)이 몇 번
    // 일어나도 바뀌지 않는다 — 그러므로 이 부트스트랩 함수의 다른 모든
    // await보다 먼저, 가장 이른 시점에 1회만 읽어 저장해 둔다(늦게 읽을
    // 이유도, 늦게 읽어서 생기는 이점도 없고, 오직 유실 위험만 줄어든다).
    // 실제 소비(서버 전송)는 한참 뒤 회원가입/소셜 신규가입이 성공하는
    // 시점(auth_provider.dart)에 일어난다 — 여기서는 저장만 한다.
    final inviteClaimToken = inviteRewardClaimTokenFromUrl();
    if (inviteClaimToken != null) {
      PendingInviteRewardStore.save(inviteClaimToken);
    }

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

    // [Task D2 — 앱 재시작 대응] 정통종합사주 생성 중/완료 직후 앱이
    // 종료됐다가 재시작된 경우, 로컬에 저장해 둔 jobId/reportResult를
    // 복원한다. 로그인 여부와 무관하게 항상 시도한다(비로그인 상태에서도
    // 저장소 자체는 비어 있을 뿐 조회가 안전하다) — 실패해도 스플래시
    // 화면 전환을 막지 않는 부가 기능이므로 await만 하고 별도 분기하지
    // 않는다(13 보관함 화면이 복원된 jobStatus를 보고 재폴링 여부를
    // 스스로 판단한다).
    await context.read<PremiumSajuState>().restorePersistedJob();
    if (!mounted) return;

    // [핸드오프 §로딩과의 관계 "4.50s까지는 반드시 재생"] 부트스트랩이
    // 등장 애니메이션(4.50s)보다 먼저 끝났다면, 등장 애니메이션이 완성
    // 상태에 도달할 때까지 기다린다. reduceMotion이면 §접근성 "최소 체감
    // 노출 시간"만 대기한다.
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
    // 비로소 퇴장(콘텐츠 페이드 + 전환 오버레이)을 재생하고, 끝날 때까지
    // await한 뒤 네비게이션한다.
    if (_reduceMotion) {
      await _outroController
          .animateTo(
            1.0,
            duration: const Duration(
              milliseconds: _SplashTiming.reduceMotionExitMs,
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
    // [핸드오프 §기준 캔버스] 368×822pt 기준 좌표를 실제 화면 너비
    // 비율로 균일 스케일한다. 모든 요소는 상단 safe area 기준으로 같은
    // 간격을 유지하고, 가로는 중앙 정렬한다(핸드오프 §다른 기기 권장사항).
    //
    // [버그 수정 — 하단 "귀인지도" 타이틀 잘림, 실기기 리포트 2026-12]
    // 기존에는 가로 비율(`size.width / 368.0`)만으로 스케일을 정해, 세로가
    // 짧거나(화면비가 368×822보다 납작하거나) 하단에 소프트 내비게이션
    // 바가 화면 높이를 잠식하는 기종(사용자 리포트 기기 포함)에서는 문구
    // 2줄 + 구분선 + 심볼(393pt) + 브랜드 타이틀을 합한 전체 콘텐츠 높이가
    // 실제 보이는 영역보다 커져 맨 아래 "귀인지도" 타이틀이 화면 밖으로
    // 밀려났다. 기준 캔버스의 세로 비율(`(가용 높이) / 822.0`)도 함께
    // 계산해 더 작은 쪽을 택하면, 세로가 좁은 기기에서는 전체 구성이
    // 비율을 유지한 채 함께 작아져 항상 화면 안에 들어온다(가로가 더
    // 좁은 일반적인 기기에서는 종전과 동일하게 가로 비율이 그대로
    // 쓰인다 — 회귀 없음).
    final size = MediaQuery.of(context).size;
    final safeTop = MediaQuery.of(context).padding.top;
    final safeBottom = MediaQuery.of(context).padding.bottom;
    final widthScale = size.width / 368.0;
    final availableHeight = size.height - safeTop - safeBottom;
    final heightScale = availableHeight / 822.0;
    final scale = math.min(widthScale, heightScale);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _SplashColors.bg,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // 1) 배경: 단색(그라데이션 없음).
            const ColoredBox(color: _SplashColors.bg),
            // 별 필드(장식, 40개, 4s 주기 반짝임).
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _loopController,
                builder: (context, _) {
                  return CustomPaint(
                    painter: _SplashStarFieldPainter(
                      stars: _stars,
                      t: _loopController.value,
                    ),
                  );
                },
              ),
            ),
            // 2~5) 문구 · 구분선 · 심볼 · 타이틀.
            Positioned(
              left: 0,
              right: 0,
              top: safeTop + 112 * scale,
              child: AnimatedBuilder(
                animation: _introController,
                builder: (context, _) {
                  final elapsed =
                      _introController.value * _SplashTiming.introBoundary;
                  return _SplashContent(
                    elapsed: elapsed,
                    reduceMotion: _reduceMotion,
                    scale: scale,
                    fontReady: _fontReady,
                  );
                },
              ),
            ),
            // 6) 콘텐츠 퇴장(페이드+스케일) + 전환 오버레이.
            AnimatedBuilder(
              animation: _outroController,
              builder: (context, _) {
                if (_outroController.value <= 0) return const SizedBox.shrink();
                final fadeP =
                    (_outroController.value / _SplashTiming.exitContentFade)
                        .clamp(0.0, 1.0);
                final fadeEased = _SplashEase.contentOut.transform(fadeP);
                final overlayP =
                    ((_outroController.value - _SplashTiming.exitOverlayDelay) /
                            _SplashTiming.exitOverlayDuration)
                        .clamp(0.0, 1.0);
                return IgnorePointer(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // 등장 콘텐츠 전체를 덮어 페이드+스케일(1→1.02) 처리.
                      Opacity(
                        opacity: (1 - fadeEased).clamp(0.0, 1.0),
                        child: Transform.scale(
                          scale: 1 + 0.02 * fadeEased,
                          child: const ColoredBox(color: _SplashColors.bg),
                        ),
                      ),
                      if (overlayP > 0)
                        Opacity(
                          opacity: overlayP,
                          child: const ColoredBox(color: _SplashColors.bg),
                        ),
                    ],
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

/// 핸드오프 §1) 배경 별 필드: 40개 흰 점, seed=11 LCG 고정 배치, 4s 주기
/// opacity 0.15↔0.75 ease-in-out 반짝임(별마다 0–4s 랜덤 위상차).
class _SplashStarFieldPainter extends CustomPainter {
  const _SplashStarFieldPainter({required this.stars, required this.t});

  final List<_SplashStar> stars;

  /// 0..1 (4초 주기 중 현재 위치).
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white;
    for (final star in stars) {
      final phase = (t + star.delay / 4.0) % 1.0;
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
  bool shouldRepaint(covariant _SplashStarFieldPainter oldDelegate) =>
      oldDelegate.t != t;
}

/// opacity+blur+translateY "ink" 등장 공통 래퍼(핸드오프 §모션 타임라인
/// "ink" 키프레임: opacity 0→1, blur 8px→0, translateY +6→0).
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
    final translateY = 6 * (1 - eased);
    final blur = (8 * (1 - eased)).clamp(0.0, double.infinity);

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

/// 중앙 콘텐츠 전체(문구·구분선·심볼·타이틀)를 한 번에 그린다. 모든
/// 좌표는 핸드오프 §레이아웃 표(368pt 기준 캔버스)를 [scale]로 균일
/// 스케일한 값이다. 요소 사이 간격은 Column + SizedBox로 그대로
/// 재현한다(상단여백은 호출부에서 이미 Positioned top으로 처리).
class _SplashContent extends StatelessWidget {
  const _SplashContent({
    required this.elapsed,
    required this.reduceMotion,
    required this.scale,
    required this.fontReady,
  });

  final double elapsed;
  final bool reduceMotion;
  final double scale;
  final ValueNotifier<bool> fontReady;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: fontReady,
      builder: (context, ready, _) {
        if (!ready) return const SizedBox.shrink();
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _Ink(
              elapsed: elapsed,
              reduceMotion: reduceMotion,
              start: _SplashTiming.line1Start,
              duration: _SplashTiming.line1Duration,
              curve: _SplashEase.riseIn,
              child: _HeadlineLine1(
                elapsed: elapsed,
                reduceMotion: reduceMotion,
              ),
            ),
            SizedBox(height: 0),
            _Ink(
              elapsed: elapsed,
              reduceMotion: reduceMotion,
              start: _SplashTiming.line2Start,
              duration: _SplashTiming.line2Duration,
              curve: _SplashEase.riseIn,
              child: _HeadlineLine2(
                elapsed: elapsed,
                reduceMotion: reduceMotion,
              ),
            ),
            SizedBox(height: 16 * scale),
            _Divider(
              elapsed: elapsed,
              reduceMotion: reduceMotion,
              scale: scale,
            ),
            SizedBox(height: 36 * scale),
            _Ink(
              elapsed: elapsed,
              reduceMotion: reduceMotion,
              start: _SplashTiming.symbolStart,
              duration: _SplashTiming.symbolDuration,
              curve: _SplashEase.riseIn,
              child: SvgPicture.asset(
                'assets/images/splash_v3/symbol_path.svg',
                width: 210 * scale,
                height: 393 * scale,
                fit: BoxFit.contain,
              ),
            ),
            SizedBox(height: 12 * scale),
            _Ink(
              elapsed: elapsed,
              reduceMotion: reduceMotion,
              start: _SplashTiming.titleStart,
              duration: _SplashTiming.titleDuration,
              curve: _SplashEase.riseIn,
              child: _BrandTitle(
                elapsed: elapsed,
                reduceMotion: reduceMotion,
                scale: scale,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// 핸드오프 §2) 위쪽 문구 1행: "서울대 무당 **도완녀**에게". '도완녀'는
/// 금빛 + glow 펄스, 나머지는 흰 계열 + 기본 그림자.
class _HeadlineLine1 extends StatelessWidget {
  const _HeadlineLine1({required this.elapsed, required this.reduceMotion});

  final double elapsed;
  final bool reduceMotion;

  static const double _fontSize = 29;
  static const double _letterSpacing = _fontSize * 0.03;

  @override
  Widget build(BuildContext context) {
    final base = _headlineStyle();
    final (blur, alpha) = reduceMotion
        ? (18.0, 0.55)
        : _glowPulse(
            _progress(
              elapsed,
              _SplashTiming.glowDowanStart,
              _SplashTiming.glowDuration,
            ),
          );
    final goldStyle = base.copyWith(
      color: _SplashColors.gold,
      shadows: alpha > 0
          ? [
              Shadow(
                color: _SplashColors.goldGlow.withValues(alpha: alpha),
                blurRadius: blur,
              ),
            ]
          : const [],
    );
    return Padding(
      padding: const EdgeInsets.only(left: _letterSpacing),
      child: Text.rich(
        TextSpan(
          style: base,
          children: [
            const TextSpan(text: '서울대 무당 '),
            TextSpan(text: '도완녀', style: goldStyle),
            const TextSpan(text: '에게'),
          ],
        ),
        maxLines: 1,
        softWrap: false,
        textAlign: TextAlign.center,
      ),
    );
  }

  static TextStyle _headlineStyle() => GoogleFonts.songMyung(
    fontSize: _fontSize,
    fontWeight: FontWeight.w400,
    height: 1.42,
    letterSpacing: _letterSpacing,
    color: _SplashColors.ink,
    shadows: const [
      Shadow(
        color: _SplashColors.textShadow,
        blurRadius: 10,
        offset: Offset(0, 2),
      ),
    ],
  );
}

/// 핸드오프 §2) 위쪽 문구 2행: "인생의 **길**을 묻다**!**". '길'은 금빛 +
/// glow 펄스, '!'는 금빛(glow 없음), 나머지는 흰 계열.
class _HeadlineLine2 extends StatelessWidget {
  const _HeadlineLine2({required this.elapsed, required this.reduceMotion});

  final double elapsed;
  final bool reduceMotion;

  static const double _fontSize = 29;
  static const double _letterSpacing = _fontSize * 0.03;

  @override
  Widget build(BuildContext context) {
    final base = _HeadlineLine1._headlineStyle();
    final (blur, alpha) = reduceMotion
        ? (18.0, 0.55)
        : _glowPulse(
            _progress(
              elapsed,
              _SplashTiming.glowGilStart,
              _SplashTiming.glowDuration,
            ),
          );
    final goldGlowStyle = base.copyWith(
      color: _SplashColors.gold,
      shadows: alpha > 0
          ? [
              Shadow(
                color: _SplashColors.goldGlow.withValues(alpha: alpha),
                blurRadius: blur,
              ),
            ]
          : const [],
    );
    final goldPlainStyle = base.copyWith(color: _SplashColors.gold);
    return Padding(
      padding: const EdgeInsets.only(left: _letterSpacing),
      child: Text.rich(
        TextSpan(
          style: base,
          children: [
            const TextSpan(text: '인생의 '),
            TextSpan(text: '길', style: goldGlowStyle),
            const TextSpan(text: '을 묻다'),
            TextSpan(text: '!', style: goldPlainStyle),
          ],
        ),
        maxLines: 1,
        softWrap: false,
        textAlign: TextAlign.center,
      ),
    );
  }
}

/// 핸드오프 §3) 장식 구분선: [왼쪽 선 84pt]-8pt-[ornament 34×10]-8pt-
/// [오른쪽 선 84pt], 전체 218pt. 1.20s 시작 1.0s ease-out, 가운데에서
/// 양옆으로 펼쳐짐(scaleX 0→1) + opacity 0→1.
class _Divider extends StatelessWidget {
  const _Divider({
    required this.elapsed,
    required this.reduceMotion,
    required this.scale,
  });

  final double elapsed;
  final bool reduceMotion;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _line(scale, reversed: false),
        SizedBox(width: 8 * scale),
        SvgPicture.asset(
          'assets/images/splash_v3/ornament.svg',
          width: 34 * scale,
          height: 10 * scale,
        ),
        SizedBox(width: 8 * scale),
        _line(scale, reversed: true),
      ],
    );

    if (reduceMotion) return row;

    final p = _progress(
      elapsed,
      _SplashTiming.dividerStart,
      _SplashTiming.dividerDuration,
    );
    final eased = Curves.easeOut.transform(p);
    return Opacity(
      opacity: eased.clamp(0.0, 1.0),
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.diagonal3Values(eased.clamp(0.001, 1.0), 1, 1),
        child: row,
      ),
    );
  }

  Widget _line(double scale, {required bool reversed}) {
    final colors = [Colors.transparent, _SplashColors.goldLine];
    return Container(
      width: 84 * scale,
      height: 1,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: reversed ? colors.reversed.toList() : colors,
        ),
      ),
    );
  }
}

/// 핸드오프 §5) 타이틀 '귀인지도': Song Myung 400 38pt, letter-spacing
/// 0.3em, '인' 글자 위 작은 금별(`assets/star.svg`, 지름 0.17em, left
/// 1.78em·top -0.24em). 별만 별도로 2.80s 시작 0.8s(opacity 0→1·scale
/// .3→1·rotate -25°→0, ease-out).
class _BrandTitle extends StatelessWidget {
  const _BrandTitle({
    required this.elapsed,
    required this.reduceMotion,
    required this.scale,
  });

  final double elapsed;
  final bool reduceMotion;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final fontSize = 38 * scale;
    final letterSpacing = fontSize * 0.3;
    final starSize = fontSize * 0.17;

    final style = GoogleFonts.songMyung(
      fontSize: fontSize,
      fontWeight: FontWeight.w400,
      letterSpacing: letterSpacing,
      color: _SplashColors.ink,
      height: 1.0,
      shadows: const [
        Shadow(
          color: Color(0x3AF5CF6A),
          blurRadius: 22,
        ), // rgba(245,207,106,.22)
      ],
    );

    final starSvg = SvgPicture.asset(
      'assets/images/splash_v3/star.svg',
      width: starSize,
      height: starSize,
    );

    final star = reduceMotion
        ? starSvg
        : _AnimatedBrandStar(elapsed: elapsed, child: starSvg);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Padding(
          // letter-spacing 보정용 padding-left(핸드오프 note 그대로:
          // "letter-spacing만큼 padding-left를 주어 시각적 중앙을 맞춘다").
          padding: EdgeInsets.only(left: letterSpacing),
          child: Text('귀인지도', style: style),
        ),
        Positioned(
          left: 1.78 * fontSize,
          top: -0.24 * fontSize,
          width: starSize,
          height: starSize,
          child: star,
        ),
      ],
    );
  }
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
    final scaleVal = 0.3 + 0.7 * eased;
    final rotate = (-25 * (1 - eased)) * math.pi / 180;
    return Opacity(
      opacity: eased.clamp(0.0, 1.0),
      child: Transform.rotate(
        angle: rotate,
        child: Transform.scale(scale: scaleVal, child: child),
      ),
    );
  }
}
