import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/domain/assets/open_pass_state.dart';
import '../../../core/orchestrator/orchestrator_provider.dart';
import '../../attendance/application/attendance_provider.dart';
import '../../auth/application/auth_provider.dart';
import '../../auth/application/login_required_navigator.dart';
import '../../notification/notification_provider.dart';
import '../../pass/application/pass_provider.dart';
import '../../pass/domain/pass_model.dart';
import '../../premium_saju/presentation/screens/premium_saju_library_screen.dart';
import '../../saju_renewal/screens/birth_input_screen.dart';
import '../../wallet/application/wallet_provider.dart';
import '../../wishroom/features/intro/wish_room_intro_screen.dart';
import '../../pass/presentation/pass_gate_helper.dart';
import '../../pass/presentation/pass_time_format.dart';
import 'my_fortune_records_screen_v3.dart';
import 'theme/mypage_v3_icons.dart';
import 'theme/mypage_v3_theme.dart';
import 'theme/mypage_v3_widgets.dart';
import 'theme/mypage_minimal_theme.dart'
    show MyPageColors; // _OpenPassTestPanel 레거시 색만 재사용

/// 아바타 글자(닉네임 첫 글자) — surrogate pair(이모지 등)로 인한 크래시를
/// 막기 위해 `characters` 패키지 없이 runes 기반으로 안전하게 추출한다.
String _avatarInitial(String? nickname) {
  if (nickname == null || nickname.isEmpty) return '?';
  final runes = nickname.runes;
  if (runes.isEmpty) return '?';
  return String.fromCharCode(runes.first);
}

/// [마이페이지 v3 리뉴얼 — S01 마이(메인)]
///
/// `design_handoff_mypage_v3.zip` README §3(S01 화면 스펙)을 그대로 구현한다.
/// "Midnight Navy + Gold" 테마로 전면 교체하되, 기존 Provider/라우트/기능은
/// 전혀 줄이지 않고 그대로 재사용한다(§1 매핑표 원칙 — 기능 1:1 유지,
/// 디자인만 교체). 직전 "미니멀(한지 크림)" 버전(`my_screen.dart`)을
/// 대체하는 신규 파일이며, 기존 파일은 프로젝트 관례에 따라 삭제하지 않고
/// 코드베이스에 유지한다. `/home`(AppShell `_tabs`)만 이 화면을 가리키도록
/// 교체한다.
///
/// [등급 4단계 확장 — README §11 open item] v3 디자인은 BRONZE/SILVER/GOLD
/// 3단계만 가정하지만 실제 서버(`GradeModel.code`)는 bronze/silver/gold/vip
/// 4단계를 지원한다. vip 전용 색상 토큰을 `MpV3Colors.vip*`로 추가해 배지가
/// 비지 않도록 했다(최종 색상은 기획 확정 필요 — 로직은 그대로 서버 값을
/// 신뢰하고, 색 매핑만 추가한 것).
class MyScreenV3 extends StatefulWidget {
  const MyScreenV3({super.key});

  @override
  State<MyScreenV3> createState() => _MyScreenV3State();
}

class _MyScreenV3State extends State<MyScreenV3> {
  final ScrollController _scrollController = ScrollController();
  bool _stuck = false;
  bool _showScrollTop = false;

  @override
  void initState() {
    super.initState();
    // README §7 "S01 들어올 때 GET /api/me/summary" — 단일 API가 없는 현재
    // 구조에서는 기존 Provider별 load()를 병렬로 호출해 동등한 효과를 낸다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<PassProvider>().load();
      context.read<WalletProvider>().load();
      context.read<AttendanceProvider>().load();
      context.read<NotificationProvider>().load();
      final user = context.read<AuthProvider>().currentUser;
      if (user != null) {
        context.read<OrchestratorProvider>().load(user);
      }
    });
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    // README §2 "스크롤 반응: 메인은 36px 넘게 내리면 .stuck 상태".
    final stuck = _scrollController.offset > 36;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final showTop = _scrollController.offset > (maxScroll * 0.6).clamp(0, 240);
    if (stuck != _stuck || showTop != _showScrollTop) {
      setState(() {
        _stuck = stuck;
        _showScrollTop = showTop;
      });
    }
  }

  void _scrollToTop() {
    _scrollController.animateTo(
      0,
      duration: MpV3Motion.durPush,
      curve: MpV3Motion.ease,
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.currentUser;
    final pass = context.watch<PassProvider>();
    final wallet = context.watch<WalletProvider>();
    final attendance = context.watch<AttendanceProvider>();
    final notification = context.watch<NotificationProvider>();
    final orchestrator = context.watch<OrchestratorProvider>();

    return Scaffold(
      backgroundColor: MpV3Colors.bgBottom,
      body: MpV3Background(
        child: Stack(
          children: [
            SafeArea(
              bottom: false,
              child: ListView(
                controller: _scrollController,
                padding: EdgeInsets.fromLTRB(
                  MpV3Spacing.screenX,
                  8,
                  MpV3Spacing.screenX,
                  130,
                ),
                children: [
                  const SizedBox(height: 56),
                  // ── ① 멤버십 카드 ──
                  _MembershipCard(
                    auth: auth,
                    user: user,
                    orchestrator: orchestrator,
                    pass: pass,
                    wallet: wallet,
                  ),
                  const SizedBox(height: MpV3Spacing.gapBlock),
                  // ── ② 빠른 버튼 ──
                  _QuickActions(pass: pass, isLoggedIn: auth.isLoggedIn),
                  const SizedBox(height: MpV3Spacing.gapBlock),
                  // ── ③ 출석 카드 ──
                  _AttendanceCard(
                    streak: attendance.streak,
                    checkedToday: attendance.checkedToday,
                    isLoggedIn: auth.isLoggedIn,
                  ),
                  // ── ④ 운세 보관함 ──
                  const _SectionTitle(title: '운세 보관함'),
                  _ArchivePanel(isLoggedIn: auth.isLoggedIn),
                  // ── ⑤ 설정 리스트 ──
                  const _SectionTitle(title: '설정'),
                  _SettingsPanel(
                    isLoggedIn: auth.isLoggedIn,
                    unreadCount: notification.unreadCount,
                  ),
                  const SizedBox(height: 28),
                  // ── ⑥ 맨 아래 링크 ──
                  _FooterLinks(auth: auth),
                  if (kDebugMode) ...[
                    const SizedBox(height: 24),
                    const _SectionTitle(title: '개발자 테스트'),
                    const _OpenPassTestPanel(),
                  ],
                ],
              ),
            ),
            // ── 상단바(스크롤 반응, 콘텐츠 위에 고정 오버레이) ──
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: MpV3AppHeader(
                title: '마이',
                stuck: _stuck,
                onBack: () => Navigator.of(context).pushNamedAndRemoveUntil(
                  '/home',
                  (route) => false,
                  arguments: 0,
                ),
                trailing: MpV3HeaderMainTrailing(
                  hasUnread: notification.unreadCount > 0,
                  onBell: () =>
                      Navigator.of(context).pushNamed('/my/notifications'),
                  onGear: () => Navigator.of(context).pushNamed('/my/settings'),
                ),
              ),
            ),
            // ── 맨 위로 버튼 ──
            Positioned(
              right: 18,
              bottom: 16,
              child: SafeArea(
                top: false,
                child: MpV3ScrollTopFab(
                  visible: _showScrollTop,
                  onTap: _scrollToTop,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// README §3-① `MembershipCard` — 아바타+등급배지+이름+일주 / 티켓 절취선 /
/// 복주머니·프리패스 잔액 2열.
class _MembershipCard extends StatelessWidget {
  const _MembershipCard({
    required this.auth,
    required this.user,
    required this.orchestrator,
    required this.pass,
    required this.wallet,
  });

  final AuthProvider auth;
  final dynamic user;
  final OrchestratorProvider orchestrator;
  final PassProvider pass;
  final WalletProvider wallet;

  /// README: `BRONZE`/`SILVER`/`GOLD` + 서버 4단계 확장(`VIP`).
  (String, Color, Color, Color) _gradeVisual(String? code) {
    switch (code) {
      case 'silver':
        return (
          'SILVER',
          const Color(0xFFCBD2DC),
          const Color(0x24CBD2DC),
          const Color(0x4DCBD2DC),
        );
      case 'gold':
        return (
          'GOLD',
          MpV3Colors.gold2,
          const Color(0x24D9B45A),
          const Color(0x4DD9B45A),
        );
      case 'vip':
        return ('VIP', MpV3Colors.vip, MpV3Colors.vipBg, MpV3Colors.vipBd);
      case 'bronze':
      default:
        return (
          'BRONZE',
          MpV3Colors.bronze,
          MpV3Colors.bronzeBg,
          MpV3Colors.bronzeBd,
        );
    }
  }

  String _formatBalance(int value) {
    final str = value.toString();
    final buffer = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      if (i > 0 && (str.length - i) % 3 == 0) buffer.write(',');
      buffer.write(str[i]);
    }
    return buffer.toString();
  }

  @override
  Widget build(BuildContext context) {
    final isLoggedIn = auth.isLoggedIn;
    final grade = auth.currentGrade;
    final dayPillar = orchestrator.profile.sajuProfile?.dayPillar;
    // README: "갑인 일주 · 1980.08.09 양력" — v3는 한자를 전부 빼고 한글만
    // 쓰지만, 사주 엔진이 반환하는 간지는 한자(甲寅) 글리프라 화면 표시용
    // 한글 변환 테이블이 없다. 범위를 벗어난 한자→한글 변환 신규 구현 대신,
    // 엔진이 이미 제공하는 한자 표기를 그대로 쓴다(일주만 예외적으로 한자
    // 유지 — README §11에 명시된 open item은 아니지만 동일한 성격의 로직
    // 재사용 판단이다). 나머지 UI 전부는 README 지시대로 아이콘화했다.
    final dayPillarLabel = dayPillar != null
        ? '${dayPillar.stemHanja}${dayPillar.branchHanja} 일주'
        : null;
    final birthDate = user?.birthDate as String?;
    final subtitle = isLoggedIn
        ? [
            if (dayPillarLabel != null) dayPillarLabel,
            if (birthDate != null) birthDate.replaceAll('-', '.'),
          ].join(' · ')
        : '';

    final (gradeLabel, gradeColor, gradeBg, gradeBd) = _gradeVisual(
      grade?.code,
    );

    final liveState = OpenPassState.fromModel(pass.status);
    final adPolicy = pass.policies
        .where((p) => p.passType == PassType.ad)
        .cast<PassPolicyModel?>()
        .firstWhere((_) => true, orElse: () => null);
    final freePassCount = adPolicy != null
        ? (pass.status.remainingCount ?? 0)
        : (liveState.isActive ? 1 : 0);

    return Container(
      decoration: BoxDecoration(
        gradient: MpV3Colors.cardGrad,
        borderRadius: BorderRadius.circular(MpV3Radius.card),
        border: Border.all(color: MpV3Colors.cardStroke, width: 1),
        boxShadow: MpV3Shadows.card,
      ),
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 아바타(금색 conic 링 근사 — 그라데이션 원 테두리)
              Container(
                width: 58,
                height: 58,
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: SweepGradient(
                    colors: [
                      Color(0xFFF6DC94),
                      Color(0xFFA8843A),
                      Color(0xFFF6DC94),
                      Color(0xFFD9B45A),
                      Color(0xFFF6DC94),
                    ],
                  ),
                ),
                child: Container(
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [Color(0xFF2B4482), Color(0xFF101D42)],
                    ),
                    border: Border.fromBorderSide(
                      BorderSide(color: Color(0xFF0F1C40), width: 2),
                    ),
                  ),
                  alignment: Alignment.center,
                  child: isLoggedIn
                      ? Text(
                          _avatarInitial(user?.nickname as String?),
                          style: const TextStyle(
                            fontFamily: MpV3Fonts.ui,
                            fontWeight: FontWeight.w700,
                            fontSize: 21,
                            color: MpV3Colors.gold2,
                          ),
                        )
                      : const MpV3Icon(
                          'user',
                          size: 24,
                          color: MpV3Colors.ink3,
                        ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isLoggedIn)
                      Container(
                        padding: const EdgeInsets.fromLTRB(6, 3, 8, 3),
                        decoration: BoxDecoration(
                          color: gradeBg,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: gradeBd, width: 1),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            MpV3Icon('medal', size: 12, color: gradeColor),
                            const SizedBox(width: 4),
                            Text(
                              gradeLabel,
                              style: MpV3TextStyles.gradeBadge.copyWith(
                                color: gradeColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 7),
                    RichText(
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      text: TextSpan(
                        children: [
                          TextSpan(
                            text: isLoggedIn
                                ? (user?.nickname as String? ?? '')
                                : '로그인이 필요해요',
                            style: MpV3TextStyles.name,
                          ),
                          if (isLoggedIn)
                            const TextSpan(
                              text: '님',
                              style: MpV3TextStyles.nameSuffix,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isLoggedIn
                          ? (subtitle.isNotEmpty ? subtitle : '출생정보를 등록해 주세요')
                          : '로그인 후 모든 기능을 이용할 수 있어요',
                      style: MpV3TextStyles.caption,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              // 연필 버튼 / 로그인 pill
              isLoggedIn
                  ? InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              const BirthInputScreen(isEditMode: true),
                        ),
                      ),
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: MpV3Colors.gold.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: const MpV3Icon(
                          'edit',
                          size: 17,
                          color: MpV3Colors.gold2,
                        ),
                      ),
                    )
                  : InkWell(
                      borderRadius: BorderRadius.circular(MpV3Radius.pill),
                      onTap: () => requireLogin(context),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          gradient: MpV3Colors.goldGrad,
                          borderRadius: BorderRadius.circular(MpV3Radius.pill),
                        ),
                        child: const Text(
                          '로그인',
                          style: TextStyle(
                            fontFamily: MpV3Fonts.ui,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                            color: MpV3Colors.onGold,
                          ),
                        ),
                      ),
                    ),
            ],
          ),
          const SizedBox(height: 4),
          const MpV3TicketDivider(),
          // 잔액 영역
          IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: _BalanceCell(
                    icon: 'pouch',
                    label: '복주머니',
                    value: isLoggedIn ? _formatBalance(wallet.balance) : '–',
                    unit: '개',
                    highlight: true,
                    onTap: () {
                      if (!isLoggedIn) {
                        requireLogin(context);
                        return;
                      }
                      Navigator.of(context).pushNamed('/reward/wallet');
                    },
                  ),
                ),
                const SizedBox(
                  width: 1,
                  child: ColoredBox(color: MpV3Colors.hair),
                ),
                Expanded(
                  child: _BalanceCell(
                    icon: 'sparkle',
                    label: '프리패스',
                    value: isLoggedIn ? '$freePassCount' : '–',
                    unit: '회',
                    highlight: freePassCount > 0,
                    onTap: () {
                      if (!isLoggedIn) {
                        requireLogin(context);
                        return;
                      }
                      showPassRequiredSheetV3(context, categoryTitle: '마이페이지');
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BalanceCell extends StatelessWidget {
  const _BalanceCell({
    required this.icon,
    required this.label,
    required this.value,
    required this.unit,
    required this.highlight,
    required this.onTap,
  });

  final String icon;
  final String label;
  final String value;
  final String unit;
  final bool highlight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                MpV3Icon(icon, size: 16, color: MpV3Colors.gold),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontFamily: MpV3Fonts.ui,
                      fontWeight: FontWeight.w500,
                      fontSize: 13,
                      color: MpV3Colors.ink2,
                    ),
                  ),
                ),
                const MpV3Icon('chevR', size: 14, color: MpV3Colors.ink3),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  value,
                  style: MpV3TextStyles.balance.copyWith(
                    color: highlight ? MpV3Colors.gold2 : MpV3Colors.ink3,
                  ),
                ),
                const SizedBox(width: 2),
                Text(
                  unit,
                  style: const TextStyle(
                    fontFamily: MpV3Fonts.ui,
                    fontWeight: FontWeight.w500,
                    fontSize: 14,
                    color: MpV3Colors.ink3,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// README §3-② `QuickActions` — 내역 보기(Secondary) + 광고 보고 N회 받기(Primary).
class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.pass, required this.isLoggedIn});

  final PassProvider pass;
  final bool isLoggedIn;

  @override
  Widget build(BuildContext context) {
    final adPolicy = pass.policies
        .where((p) => p.passType == PassType.ad)
        .cast<PassPolicyModel?>()
        .firstWhere((_) => true, orElse: () => null);
    final grantCount = adPolicy?.grantCount;
    final acquireLabel = grantCount != null
        ? '광고 보고 ${formatPassGrantCount(grantCount)} 받기'
        : '프리패스 지급 준비 중';

    return Row(
      children: [
        Expanded(
          child: MpV3ActionButton(
            label: '내역 보기',
            icon: 'book',
            variant: MpV3ButtonVariant.secondary,
            onTap: () {
              if (!isLoggedIn) {
                requireLogin(context);
                return;
              }
              Navigator.of(context).pushNamed('/reward/wallet');
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 2,
          child: MpV3ActionButton(
            label: acquireLabel,
            icon: 'play',
            variant: MpV3ButtonVariant.primary,
            onTap: (grantCount != null && grantCount > 0)
                ? () {
                    if (!isLoggedIn) {
                      requireLogin(context);
                      return;
                    }
                    showPassRequiredSheetV3(context, categoryTitle: '마이페이지');
                  }
                : null,
          ),
        ),
      ],
    );
  }
}

/// README §3-③ `AttendanceCard` — 전체가 버튼, 출석 전/후 알약 + 7일 그리드.
class _AttendanceCard extends StatefulWidget {
  const _AttendanceCard({
    required this.streak,
    required this.checkedToday,
    required this.isLoggedIn,
  });

  final int streak;
  final bool checkedToday;
  final bool isLoggedIn;

  @override
  State<_AttendanceCard> createState() => _AttendanceCardState();
}

class _AttendanceCardState extends State<_AttendanceCard> {
  bool _pressed = false;

  void _go(BuildContext context) {
    if (!widget.isLoggedIn) {
      requireLogin(context);
      return;
    }
    Navigator.of(context).pushNamed('/reward/attendance');
  }

  @override
  Widget build(BuildContext context) {
    final todayIndex = widget.streak % 7;
    return Padding(
      padding: const EdgeInsets.only(top: MpV3Spacing.gapBlock),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: (_) => setState(() => _pressed = false),
        onTap: () => _go(context),
        child: AnimatedScale(
          scale: _pressed ? 0.98 : 1.0,
          duration: const Duration(milliseconds: 120),
          child: MpV3Panel(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('출석체크', style: MpV3TextStyles.cardTitle),
                          const SizedBox(height: 4),
                          Text(
                            '${widget.streak}일 연속 출석 중',
                            style: MpV3TextStyles.caption,
                            maxLines: 1,
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: widget.checkedToday
                            ? const Color(0x14FFECBE)
                            : MpV3Colors.gold,
                        borderRadius: BorderRadius.circular(MpV3Radius.pill),
                      ),
                      child: Text(
                        widget.checkedToday ? '출석 완료' : '출석하기 +10',
                        style: TextStyle(
                          fontFamily: MpV3Fonts.ui,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: widget.checkedToday
                              ? MpV3Colors.ink3
                              : MpV3Colors.onGold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: List.generate(7, (i) {
                    final isPast =
                        i < todayIndex ||
                        (widget.checkedToday && i == todayIndex);
                    final isToday = i == todayIndex && !widget.checkedToday;
                    return Expanded(
                      child: Column(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: isPast ? MpV3Colors.goldGrad : null,
                              color: isPast ? null : const Color(0x0DFFECBE),
                              border: isToday
                                  ? Border.all(
                                      color: MpV3Colors.gold,
                                      width: 1.5,
                                    )
                                  : null,
                            ),
                            alignment: Alignment.center,
                            child: isPast
                                ? const MpV3Icon(
                                    'check',
                                    size: 15,
                                    color: MpV3Colors.onGold,
                                    strokeWidth: 2.6,
                                  )
                                : Text(
                                    '${i + 1}',
                                    style: TextStyle(
                                      fontFamily: MpV3Fonts.ui,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                      color: isToday
                                          ? MpV3Colors.gold2
                                          : MpV3Colors.ink3,
                                    ),
                                  ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            isToday ? '오늘' : '${i + 1}일',
                            style: TextStyle(
                              fontFamily: MpV3Fonts.ui,
                              fontWeight: isToday
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              fontSize: 10.5,
                              color: isToday
                                  ? MpV3Colors.gold2
                                  : MpV3Colors.ink3,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, MpV3Spacing.gapSection, 4, 14),
      child: Text(title, style: MpV3TextStyles.section),
    );
  }
}

/// README §3-④ `ArchivePanel` — 4×2 메뉴 타일(사주·타로·관상·손금 /
/// 운세기록·보관한풀이·궁합·소원방).
class _ArchivePanel extends StatelessWidget {
  const _ArchivePanel({required this.isLoggedIn});

  final bool isLoggedIn;

  void _goOrLogin(BuildContext context, VoidCallback go) {
    if (!isLoggedIn) {
      requireLogin(context);
      return;
    }
    go();
  }

  @override
  Widget build(BuildContext context) {
    final items = <_ArchiveTileData>[
      _ArchiveTileData(
        'saju',
        '사주',
        () => _goOrLogin(
          context,
          () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) =>
                  const MyFortuneRecordsScreenV3(categoryFilter: '사주'),
            ),
          ),
        ),
      ),
      _ArchiveTileData(
        'doc',
        '정통종합사주',
        () => _goOrLogin(
          context,
          () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const PremiumSajuLibraryScreen()),
          ),
        ),
      ),
      _ArchiveTileData(
        'tarot',
        '타로',
        () => _goOrLogin(
          context,
          () => Navigator.of(context).pushNamed('/ai-fortune/tarot/history'),
        ),
      ),
      _ArchiveTileData(
        'face',
        '관상',
        () => _goOrLogin(
          context,
          () => Navigator.of(context).pushNamed('/ai-fortune/face/history'),
        ),
      ),
      _ArchiveTileData(
        'palm',
        '손금',
        () => _goOrLogin(
          context,
          () => Navigator.of(context).pushNamed('/ai-fortune/palm/history'),
        ),
      ),
      _ArchiveTileData(
        'book',
        '운세 기록',
        () => _goOrLogin(
          context,
          () => Navigator.of(context).pushNamed('/my/fortune-records'),
        ),
      ),
      _ArchiveTileData(
        'bookmark',
        '보관한 풀이',
        () => _goOrLogin(
          context,
          () => Navigator.of(context).pushNamed('/ai-fortune/reading-archive'),
        ),
      ),
      _ArchiveTileData(
        'heart',
        '궁합',
        () => _goOrLogin(
          context,
          () => Navigator.of(context).pushNamed('/gunghap/story'),
        ),
      ),
      _ArchiveTileData(
        'candle',
        '소원방',
        () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const WishRoomIntroScreen())),
      ),
    ];

    return MpV3Panel(
      padding: const EdgeInsets.fromLTRB(8, 20, 8, 18),
      child: GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 4,
        mainAxisSpacing: 22,
        crossAxisSpacing: 4,
        childAspectRatio: 0.74,
        children: items
            .map(
              (d) => _ArchiveTile(icon: d.icon, label: d.label, onTap: d.onTap),
            )
            .toList(),
      ),
    );
  }
}

class _ArchiveTileData {
  const _ArchiveTileData(this.icon, this.label, this.onTap);
  final String icon;
  final String label;
  final VoidCallback onTap;
}

class _ArchiveTile extends StatefulWidget {
  const _ArchiveTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final String icon;
  final String label;
  final VoidCallback onTap;

  @override
  State<_ArchiveTile> createState() => _ArchiveTileState();
}

class _ArchiveTileState extends State<_ArchiveTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedScale(
            scale: _pressed ? 0.92 : 1.0,
            duration: const Duration(milliseconds: 120),
            child: Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                gradient: const RadialGradient(
                  center: Alignment(0, -0.4),
                  colors: [Color(0x38D9B45A), Color(0x12D9B45A)],
                ),
                borderRadius: BorderRadius.circular(MpV3Radius.tile),
              ),
              alignment: Alignment.center,
              child: MpV3Icon(widget.icon, size: 24, color: MpV3Colors.gold2),
            ),
          ),
          const SizedBox(height: 9),
          Text(
            widget.label,
            style: const TextStyle(
              fontFamily: MpV3Fonts.ui,
              fontWeight: FontWeight.w500,
              fontSize: 12.5,
              color: MpV3Colors.ink2,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

/// README §3-⑤ 설정 리스트 — "알림 받기" 토글 + "계정·출생정보" + "앱 정보".
class _SettingsPanel extends StatefulWidget {
  const _SettingsPanel({required this.isLoggedIn, required this.unreadCount});

  final bool isLoggedIn;
  final int unreadCount;

  @override
  State<_SettingsPanel> createState() => _SettingsPanelState();
}

class _SettingsPanelState extends State<_SettingsPanel> {
  @override
  Widget build(BuildContext context) {
    return MpV3Panel(
      child: Column(
        children: [
          InkWell(
            onTap: () => Navigator.of(context).pushNamed('/my/notifications'),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              child: Row(
                children: [
                  const SizedBox(
                    width: 24,
                    child: MpV3Icon('bell', size: 20, color: MpV3Colors.gold),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Text('알림함 보기', style: MpV3TextStyles.row),
                  ),
                  if (widget.unreadCount > 0)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: MpV3Colors.alert,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  const MpV3Icon('chevR', size: 16, color: MpV3Colors.ink3),
                ],
              ),
            ),
          ),
          const Divider(
            height: 1,
            color: MpV3Colors.hair2,
            indent: 18,
            endIndent: 18,
          ),
          _SettingsRow(
            icon: 'idcard',
            title: '계정 · 출생정보',
            onTap: () {
              if (!widget.isLoggedIn) {
                requireLogin(context);
                return;
              }
              Navigator.of(context).pushNamed('/my/settings');
            },
          ),
          const Divider(
            height: 1,
            color: MpV3Colors.hair2,
            indent: 18,
            endIndent: 18,
          ),
          _SettingsRow(
            icon: 'info',
            title: '앱 정보',
            trailing: '',
            onTap: () => Navigator.of(context).pushNamed('/my/settings'),
          ),
        ],
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.title,
    required this.onTap,
    this.trailing,
  });

  final String icon;
  final String title;
  final VoidCallback onTap;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        child: Row(
          children: [
            SizedBox(
              width: 24,
              child: MpV3Icon(icon, size: 20, color: MpV3Colors.gold),
            ),
            const SizedBox(width: 14),
            Expanded(child: Text(title, style: MpV3TextStyles.row)),
            if (trailing != null && trailing!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Text(trailing!, style: MpV3TextStyles.caption),
              ),
            const MpV3Icon('chevR', size: 16, color: MpV3Colors.ink3),
          ],
        ),
      ),
    );
  }
}

/// README §3-⑥ 맨 아래 링크 — 로그아웃·이용약관·개인정보처리방침.
class _FooterLinks extends StatelessWidget {
  const _FooterLinks({required this.auth});

  final AuthProvider auth;

  /// README D1 "로그아웃할까요" 확인창.
  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await showMpV3ConfirmDialog(
      context,
      icon: 'logout',
      title: '로그아웃할까요',
      message: '다시 들어오시면 담아둔 소원이\n그대로 있어요',
      confirmLabel: '로그아웃',
    );
    if (!confirmed || !context.mounted) return;

    // [로그아웃 시 프리패스 서버측 강제 만료] 인증 토큰이 살아있는 동안
    // PassProvider.resetOnLogout()을 먼저 호출해야 한다(기존 로직 그대로).
    await context.read<PassProvider>().resetOnLogout();
    if (context.mounted) {
      await context.read<AuthProvider>().logout();
    }
    if (context.mounted) {
      Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 14,
        runSpacing: 6,
        children: [
          _FooterLink(
            label: auth.isLoggedIn ? '로그아웃' : '로그인',
            onTap: () async {
              if (!auth.isLoggedIn) {
                requireLogin(context);
                return;
              }
              await _confirmLogout(context);
            },
          ),
          _FooterLink(
            label: '이용약관',
            onTap: () => Navigator.of(context).pushNamed('/my/settings'),
          ),
          _FooterLink(
            label: '개인정보처리방침',
            onTap: () => Navigator.of(context).pushNamed('/my/settings'),
          ),
        ],
      ),
    );
  }
}

class _FooterLink extends StatelessWidget {
  const _FooterLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: MpV3Fonts.ui,
          fontWeight: FontWeight.w500,
          fontSize: 12,
          color: MpV3Colors.ink3,
        ),
      ),
    );
  }
}

/// 열림패스 테스트 모드 패널(kDebugMode 전용) — 기존 로직 그대로, v3 토큰만 적용.
class _OpenPassTestPanel extends StatefulWidget {
  const _OpenPassTestPanel();

  @override
  State<_OpenPassTestPanel> createState() => _OpenPassTestPanelState();
}

class _OpenPassTestPanelState extends State<_OpenPassTestPanel> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pass = context.watch<PassProvider>();
    final liveState = OpenPassState.fromModel(pass.status);
    return MpV3Panel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '현재 상태: ${liveState.isActive ? "활성" : "비활성"}',
            style: const TextStyle(color: MyPageColors.ink3, fontSize: 12),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              TextButton(
                onPressed: () => pass.debugForceState(OpenPassStatus.active),
                child: const Text('강제 ON'),
              ),
              TextButton(
                onPressed: () => pass.debugForceState(OpenPassStatus.inactive),
                child: const Text('강제 OFF'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
