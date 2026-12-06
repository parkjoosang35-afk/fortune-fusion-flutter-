import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/router/main_bottom_nav_bar.dart';
import '../../auth/application/auth_provider.dart';
import '../data/saju_visual_adapter.dart';
import '../state/saju_renewal_provider.dart';
import '../theme/saju_dark_tokens.dart';
import '../utils/saju_motion_prefs.dart';
import '../widgets/saju_base_widgets.dart';
import '../widgets/saju_story_widgets.dart';
import '../widgets/saju_visual_widgets.dart';
import 'error_screen.dart';
import 'story_preview_screen.dart';

/// [귀인지도 정통사주 리뉴얼 — 다크 디자인 핸드오프] 화면④ 분석 완료.
/// `design_files/saju/screens-a.jsx`의 `ScreenComplete`를 1:1로 재현한다.
///
/// [절대 금지] 내부 TopicID(예: MONEY_002)를 절대 노출하지 않는다 —
/// 이 화면은 디자인 핸드오프 원안대로 topic.title조차 아직 보여주지
/// 않는다("이야기는 아직 봉인되어 있다"는 서사). 실제 제목/요약은 다음
/// 화면(⑤ 이야기 미리보기)에서만 노출된다.
///
/// [실제 데이터 사용] 배경에 깔리는 흐릿한 원국(PillarGrid)·팔괘(Bagua)는
/// 가짜 데모 사주가 아니라 화면②에서 저장된 실제 사용자 생년월일로
/// [SajuVisualAdapter]가 계산한 값이다(02/03/04 공용 — 기존 설계 유지).
class AnalysisCompleteScreen extends StatefulWidget {
  const AnalysisCompleteScreen({super.key});

  @override
  State<AnalysisCompleteScreen> createState() => _AnalysisCompleteScreenState();
}

class _AnalysisCompleteScreenState extends State<AnalysisCompleteScreen> {
  bool _navigated = false;
  bool _opening = false; // JSX: opening — 봉인 카드 열림 애니메이션 트리거.
  SajuVisualProfile? _profile;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().currentUser;
    // [Task 10 항목3 — 반복 계산 제거] 기존 `_buildProfile()` 로컬
    // 재계산을 제거하고, 화면③에서 이미 계산해 Provider에 캐싱된 결과를
    // 그대로 재사용한다(동일 출생정보면 재계산 없음 — 계산 로직
    // 자체는 `SajuVisualAdapter`에 그대로 남아 전혀 바뀌지 않는다).
    //
    // [사주엔진 통일 — 3단계, Task 12] `visualProfileFor()`가 Python
    // saju_engine 경유로 바뀌며 비동기가 되었다 — 화면③에서 이미
    // 캐시된 경우 즉시 반환되므로 대부분 바로 채워지고, 그렇지 않은
    // 경우에만 결과 도착 후 setState로 반영한다.
    unawaited(
      context.read<SajuRenewalProvider>().visualProfileFor(user).then((p) {
        if (!mounted) return;
        setState(() => _profile = p);
      }),
    );
  }

  void _maybeNavigateOnError(SajuRenewalProvider provider) {
    if (_navigated || provider.status != SajuRenewalFlowStatus.error) return;
    _navigated = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(
        context,
      ).pushReplacement(MaterialPageRoute(builder: (_) => const ErrorScreen()));
    });
  }

  /// JSX: `open = () => { setOpening(true); setTimeout(() => go('05'), 650); }`.
  Future<void> _open() async {
    if (_opening) return; // [중복클릭 방어]
    setState(() => _opening = true);
    await Future.delayed(const Duration(milliseconds: 650));
    if (!mounted) return;
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const StoryPreviewScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SajuRenewalProvider>();
    _maybeNavigateOnError(provider);
    final topic = provider.currentTopic;

    final pillars = _profile?.pillars ?? const [null, null, null, null];
    final relations = _profile?.relations ?? const [];

    // 카드/배경/카피로 구성된 중앙 영역 — 원래 Expanded 안에서만 쓰이던
    // Stack을 별도 메서드로 뽑아, "충분한 세로 공간" 경로(Expanded)와
    // "세로가 극히 좁은" 경로(고정 높이 + 스크롤) 양쪽에서 재사용한다.
    // 빌드 로직 자체는 전혀 바뀌지 않았다(그대로 복사) — 배치 방식만
    // 분기한다.
    Widget buildMiddle(BoxConstraints constraints) {
      final screenHeight = MediaQuery.sizeOf(context).height;
      const refExpandedHeight = 658.0;
      const cardTopRatio = 52 / refExpandedHeight;
      const copyTopRatio = 372 / refExpandedHeight;
      final isSmall = screenHeight < 700 && constraints.hasBoundedHeight;
      final cardTop = isSmall ? constraints.maxHeight * cardTopRatio : 52.0;
      final copyTop = isSmall ? constraints.maxHeight * copyTopRatio : 372.0;

      return Stack(
        alignment: Alignment.topCenter,
        clipBehavior: Clip.none,
        children: [
          // 완성된 원국 — 배경 고정(흐릿하게).
          Positioned(
            top: 20,
            child: Opacity(
              opacity: 0.28,
              child: SajuPillarGrid(
                pillars: pillars,
                cell: 60,
                gap: 10,
                showRelations: true,
                relations: relations,
              ),
            ),
          ),
          Positioned(
            top: 42,
            child: Opacity(
              opacity: 0.18,
              child: SajuBagua(size: 340, speedSeconds: 200),
            ),
          ),
          // 봉인된 이야기 카드 — 열기 전까지 4초 주기로 떠다님.
          Positioned(
            top: cardTop,
            child: _FloatingSealedCard(
              opening: _opening,
              child: SajuSealedCard(width: 210, opening: _opening),
            ),
          ),
          // 카피(지시서 docs/06_카피덱.md — 한 글자도 바꾸지 않음).
          Positioned(
            top: copyTop,
            left: 28,
            right: 28,
            child: Column(
              children: [
                const Text(
                  '당신의 사주에서 —\n특별한 이야기를 찾았습니다.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: SajuType.serif,
                    fontWeight: FontWeight.w700,
                    fontSize: 23,
                    height: 1.45,
                    color: SajuGold.g100,
                    letterSpacing: -0.02 * 23,
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  '당신만을 위한 첫 번째 사주 이야기를 준비했습니다.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: SajuType.body,
                    fontSize: 14.5,
                    height: 1.6,
                    color: SajuText.muted,
                  ),
                ),
                if (topic == null) ...[
                  const SizedBox(height: 22),
                  const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: SajuGold.g300,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    }

    final topBar = SajuTopBar(
      left: SajuIconButton(
        // JSX: go('01') — "다시보기/분석완료" 흐름을 닫고
        // 화면① 메인으로 복귀한다(error_screen.dart의
        // "처음으로 돌아가기"와 동일한 패턴 재사용).
        icon: '✕',
        onTap: () => Navigator.of(context).popUntil((r) => r.isFirst),
      ),
      title: 'FOUND · 04',
    );
    final ctaButton = Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 46),
      child: SajuButton(
        label: '이야기 열어 보기',
        onTap: (_opening || topic == null) ? null : _open,
      ),
    );

    return Scaffold(
      body: SajuDarkBase(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, outerConstraints) {
              // [Phase 3 반응형 — 측정 확정] 키보드가 올라오는 등 세로
              // 공간이 극히 좁아지면(390x420+keyboard ≈ 96dp 가용 높이)
              // 상단바(44) + 하단 CTA(약 98)만으로도 Column 전체 높이를
              // 넘어 50px RenderFlex overflow가 발생했다
              // (story_preview_screen.dart kMatrix 15케이스 실측,
              // 2026-12 Phase3). N4(스크롤 우선) 원칙에 따라, 이런
              // 극단적 저높이에서만 Expanded 대신 고정 높이 + 스크롤로
              // 전환한다. 기준선(390x844 등 충분한 높이)에서는 기존과
              // 완전히 동일한 Expanded 레이아웃을 그대로 쓰므로 디자인/
              // 배치 변경이 없다(N1 기준선 픽셀 보존).
              final isTight =
                  outerConstraints.hasBoundedHeight &&
                  outerConstraints.maxHeight < 300;
              if (!isTight) {
                return Column(
                  children: [
                    topBar,
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) =>
                            buildMiddle(constraints),
                      ),
                    ),
                    ctaButton,
                  ],
                );
              }
              // 저높이 폴백: 중앙 영역에 디자인상 자연스러운 최소 높이를
              // 부여하고(카드+카피가 겹치지 않을 정도), 화면 전체를
              // 스크롤 가능하게 만든다 — 잘리는 대신 스크롤로 전체
              // 콘텐츠에 도달 가능(N4).
              const fallbackMiddleHeight = 420.0;
              return SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: outerConstraints.maxHeight,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      topBar,
                      SizedBox(
                        height: fallbackMiddleHeight,
                        child: LayoutBuilder(
                          builder: (context, constraints) =>
                              buildMiddle(constraints),
                        ),
                      ),
                      ctaButton,
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
      // [버그 수정 — "정통사주에도 하단바 다넣어"] push 화면이라 이름 있는
      // 라우트 전용 전역 래퍼(wrapWithGlobalBottomNav)를 거치지 않는다.
      // 다른 공용 화면과 동일한 MainBottomNavBar를 그대로 재사용한다
      // (디자인/기능 변경 없음, 탭 0=홈 고정).
      bottomNavigationBar: const MainBottomNavBar(currentIndex: 0),
    );
  }
}

/// JSX `animation: opening ? 'none' : 'sj-float 4s ease-in-out infinite'`.
/// 열림이 시작되면 둥둥 뜨는 효과를 멈추고 제자리로 고정한다.
class _FloatingSealedCard extends StatefulWidget {
  const _FloatingSealedCard({required this.opening, required this.child});

  final bool opening;
  final Widget child;

  @override
  State<_FloatingSealedCard> createState() => _FloatingSealedCardState();
}

class _FloatingSealedCardState extends State<_FloatingSealedCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _reduceMotionApplied = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat(reverse: true);
  }

  // [E-Reduce Motion — docs/04_모션.md §2 "A-04 봉인 카드 부유
  // translateY 0↔−8" / §5 "A-01~A-07 정지(정지 프레임 = 각 루프의 0%
  // 상태)"] 기존에는 disableAnimations를 전혀 조회하지 않았다.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = sajuReduceMotion(context);
    if (reduce && !_reduceMotionApplied) {
      _reduceMotionApplied = true;
      _controller.stop();
      _controller.value = 0;
    } else if (!reduce && _reduceMotionApplied) {
      _reduceMotionApplied = false;
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.opening) {
      // 열림 중엔 둥둥 뜨는 효과를 멈추고 제자리로.
      return widget.child;
    }
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final dy = -10 * Curves.easeInOut.transform(_controller.value);
        return Transform.translate(offset: Offset(0, dy), child: widget.child);
      },
    );
  }
}
