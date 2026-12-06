import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../mypage/presentation/theme/mypage_v3_icons.dart';
import '../../mypage/presentation/theme/mypage_v3_theme.dart';
import '../../mypage/presentation/theme/mypage_v3_widgets.dart';
import '../../wallet/application/wallet_provider.dart';
import '../application/attendance_provider.dart';
import '../domain/attendance_calendar_model.dart';

/// [마이페이지 v3 리뉴얼 — S09 출석체크]
///
/// `design_handoff_mypage_v3.zip` README §4 S09 스펙(큰 타이틀 2줄 + 월 이동
/// + 7칸 달력(출석=금색 원+check, 오늘=점선 원, 일요일=danger 색) + 연속
/// 출석 보너스 5단계 트랙 + CTA 도장 효과)에 따른 신규 화면이다. 직전
/// "미니멀(한지 크림)" 버전(`attendance_minimal_screen.dart`)을 대체하며,
/// 기존 파일은 프로젝트 관례에 따라 삭제하지 않고 유지한다. `/reward/
/// attendance` 라우트만 이 화면을 가리키도록 교체한다.
///
/// 데이터 소스(변경 없음, 기존 Provider/Repository 재사용):
/// - [AttendanceProvider]: 달력 로드([loadCalendar]), 체크인([checkIn]).
///   서버가 지갑 적립까지 트랜잭션으로 처리하므로, 체크인 성공 시
///   [WalletProvider.load]로 잔액만 재조회한다(WalletProvider.earn() 재호출
///   금지 — 중복 적립 방지, 기존 화면과 동일한 원칙).
/// - [AttendanceCalendarModel.milestones]: 관리자가 등록한 연속출석 보상표를
///   그대로 사용한다(README 5단계 값은 "임시" — 서버 값을 신뢰).
class AttendanceScreenV3 extends StatefulWidget {
  const AttendanceScreenV3({super.key});

  @override
  State<AttendanceScreenV3> createState() => _AttendanceScreenV3State();
}

class _AttendanceScreenV3State extends State<AttendanceScreenV3> {
  late int _displayYear;
  late int _displayMonth;
  bool _justStamped = false;
  final ScrollController _scrollController = ScrollController();
  bool _stuck = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _displayYear = now.year;
    _displayMonth = now.month;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AttendanceProvider>().loadCalendar(
        year: _displayYear,
        month: _displayMonth,
      );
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
    final stuck = _scrollController.offset > 8;
    if (stuck != _stuck) setState(() => _stuck = stuck);
  }

  bool get _isCurrentMonth {
    final now = DateTime.now();
    return now.year == _displayYear && now.month == _displayMonth;
  }

  void _changeMonth(int delta) {
    var y = _displayYear;
    var m = _displayMonth + delta;
    if (m < 1) {
      m = 12;
      y -= 1;
    } else if (m > 12) {
      m = 1;
      y += 1;
    }
    setState(() {
      _displayYear = y;
      _displayMonth = m;
    });
    context.read<AttendanceProvider>().loadCalendar(year: y, month: m);
  }

  Future<void> _handleCheckIn() async {
    final attendance = context.read<AttendanceProvider>();
    if (attendance.checkedToday) return;

    final earned = await attendance.checkIn();
    if (!mounted) return;
    if (earned > 0) {
      await context.read<WalletProvider>().load();
      if (!mounted) return;
      await attendance.loadCalendar(
        year: _displayYear,
        month: _displayMonth,
      );
      if (!mounted) return;
      setState(() => _justStamped = true);
      showMpV3Toast(context, '오늘 출석을 마쳤어요 · 복주머니 +$earned개');
    } else {
      showMpV3Toast(
        context,
        attendance.lastError ?? '잠시 연결이 고르지 않아요 · 다시 시도해 주세요',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final attendance = context.watch<AttendanceProvider>();
    final calendar = attendance.calendar;

    return Scaffold(
      backgroundColor: MpV3Colors.bgBottom,
      body: MpV3Background(
        child: Stack(
          children: [
            SafeArea(
              bottom: false,
              child: RefreshIndicator(
                color: MpV3Colors.gold,
                backgroundColor: MpV3Colors.bgMid,
                onRefresh: () => attendance.loadCalendar(
                  year: _displayYear,
                  month: _displayMonth,
                ),
                child: ListView(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(
                    MpV3Spacing.subX,
                    56,
                    MpV3Spacing.subX,
                    210,
                  ),
                  children: [
                    _HeroTitle(checkedToday: calendar?.checkedToday ?? false),
                    const SizedBox(height: 10),
                    const Text(
                      '하루에 한 번, 복주머니 10개가 담겨요',
                      style: MpV3TextStyles.body,
                    ),
                    const SizedBox(height: 24),
                    _MonthHeader(
                      year: _displayYear,
                      month: _displayMonth,
                      onPrev: () => _changeMonth(-1),
                      onNext: () => _changeMonth(1),
                    ),
                    const SizedBox(height: 12),
                    if (calendar == null)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: Center(
                          child: attendance.isCalendarLoading
                              ? const CircularProgressIndicator(
                                  color: MpV3Colors.gold,
                                )
                              : Text(
                                  attendance.calendarError ??
                                      '잠시 연결이 고르지 않아요 · 다시 시도해 주세요',
                                  style: MpV3TextStyles.caption,
                                  textAlign: TextAlign.center,
                                ),
                        ),
                      )
                    else ...[
                      MpV3Panel(
                        padding: const EdgeInsets.fromLTRB(12, 18, 12, 18),
                        child: _CalendarGrid(
                          year: _displayYear,
                          month: _displayMonth,
                          isCurrentMonth: _isCurrentMonth,
                          attendedDays: calendar.attendedDays,
                        ),
                      ),
                      if (calendar.milestones.isNotEmpty) ...[
                        const SizedBox(height: 28),
                        const Text('연속 보너스 트랙', style: MpV3TextStyles.cardTitle),
                        const SizedBox(height: 14),
                        _BonusTrack(
                          streak: calendar.streak,
                          milestones: calendar.milestones,
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: MpV3AppHeader(
                title: '출석체크',
                stuck: _stuck,
                onBack: () => Navigator.of(context).pop(),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _CheckInDock(
                checkedToday: calendar?.checkedToday ?? false,
                justStamped: _justStamped,
                onStampFinished: () => setState(() => _justStamped = false),
                onTap: _handleCheckIn,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// README §4-S09 타이틀 — 출석 전 "오늘의 출석을 / **체크해 주세요**"
/// (둘째 줄 gold-2), 출석 후 "오늘도 출석을 / **완료했어요**".
class _HeroTitle extends StatelessWidget {
  const _HeroTitle({required this.checkedToday});
  final bool checkedToday;

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        style: MpV3TextStyles.hero,
        children: [
          TextSpan(text: checkedToday ? '오늘도 출석을\n' : '오늘의 출석을\n'),
          TextSpan(
            text: checkedToday ? '완료했어요' : '체크해 주세요',
            style: const TextStyle(color: MpV3Colors.gold2),
          ),
        ],
      ),
    );
  }
}

/// README "월 이동(chevL/chevR, '2026년 12월')".
class _MonthHeader extends StatelessWidget {
  const _MonthHeader({
    required this.year,
    required this.month,
    required this.onPrev,
    required this.onNext,
  });

  final int year;
  final int month;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        InkWell(
          customBorder: const CircleBorder(),
          onTap: onPrev,
          child: const Padding(
            padding: EdgeInsets.all(8),
            child: MpV3Icon('chevL', size: 18, color: MpV3Colors.ink3),
          ),
        ),
        SizedBox(
          width: 140,
          child: Text(
            '$year년 $month월',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: MpV3Fonts.mono,
              fontWeight: FontWeight.w500,
              fontSize: 14,
              letterSpacing: 0.5,
              color: MpV3Colors.ink,
            ),
          ),
        ),
        InkWell(
          customBorder: const CircleBorder(),
          onTap: onNext,
          child: const Padding(
            padding: EdgeInsets.all(8),
            child: MpV3Icon('chevR', size: 18, color: MpV3Colors.ink3),
          ),
        ),
      ],
    );
  }
}

/// README "7칸 달력: 출석한 날은 34px 금색 원 + check, 오늘은 점선 원,
/// 일요일 글자색 danger".
class _CalendarGrid extends StatelessWidget {
  const _CalendarGrid({
    required this.year,
    required this.month,
    required this.isCurrentMonth,
    required this.attendedDays,
  });

  final int year;
  final int month;
  final bool isCurrentMonth;
  final Set<int> attendedDays;

  static const _weekdayLabels = ['일', '월', '화', '수', '목', '금', '토'];

  @override
  Widget build(BuildContext context) {
    final firstDay = DateTime(year, month, 1);
    final daysInMonth = DateTime(year, month + 1, 0).day;
    final leadingBlanks = firstDay.weekday % 7;
    final totalCells = leadingBlanks + daysInMonth;
    final rows = (totalCells / 7).ceil();
    final today = DateTime.now().day;

    return Column(
      children: [
        Row(
          children: [
            for (int i = 0; i < 7; i++)
              Expanded(
                child: Center(
                  child: Text(
                    _weekdayLabels[i],
                    style: TextStyle(
                      fontFamily: MpV3Fonts.ui,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      color: i == 0 ? MpV3Colors.danger : MpV3Colors.ink3,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        for (int r = 0; r < rows; r++)
          SizedBox(
            height: 44,
            child: Row(
              children: List.generate(7, (c) {
                final cellIndex = r * 7 + c;
                final day = cellIndex - leadingBlanks + 1;
                if (day < 1 || day > daysInMonth) {
                  return const Expanded(child: SizedBox.shrink());
                }
                final isToday = isCurrentMonth && today == day;
                final isSunday = c == 0;
                final isAttended = attendedDays.contains(day);
                return Expanded(
                  child: _DayCell(
                    day: day,
                    isToday: isToday,
                    isAttended: isAttended,
                    isSunday: isSunday,
                  ),
                );
              }),
            ),
          ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.isToday,
    required this.isAttended,
    required this.isSunday,
  });

  final int day;
  final bool isToday;
  final bool isAttended;
  final bool isSunday;

  @override
  Widget build(BuildContext context) {
    Widget cell;
    if (isAttended) {
      cell = Container(
        width: 34,
        height: 34,
        decoration: const BoxDecoration(
          gradient: MpV3Colors.goldGrad,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: const MpV3Icon('check', size: 16, color: MpV3Colors.onGold, strokeWidth: 2.4),
      );
    } else if (isToday) {
      cell = CustomPaint(
        painter: _DashedCirclePainter(color: MpV3Colors.gold),
        child: SizedBox(
          width: 34,
          height: 34,
          child: Center(
            child: Text(
              '$day',
              style: const TextStyle(
                fontFamily: MpV3Fonts.ui,
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: MpV3Colors.gold2,
              ),
            ),
          ),
        ),
      );
    } else {
      cell = Center(
        child: Text(
          '$day',
          style: TextStyle(
            fontFamily: MpV3Fonts.ui,
            fontWeight: FontWeight.w600,
            fontSize: 13,
            color: isSunday ? MpV3Colors.danger.withValues(alpha: 0.75) : MpV3Colors.ink2,
          ),
        ),
      );
    }
    return Center(child: cell);
  }
}

class _DashedCirclePainter extends CustomPainter {
  const _DashedCirclePainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final radius = size.width / 2;
    final center = Offset(size.width / 2, size.height / 2);
    final path = Path()
      ..addOval(Rect.fromCircle(center: center, radius: radius));
    const dashWidth = 3.5;
    const dashGap = 3.0;
    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final next = distance + dashWidth;
        canvas.drawPath(
          metric.extractPath(distance, next.clamp(0, metric.length)),
          paint,
        );
        distance = next + dashGap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedCirclePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// README "연속 출석 보너스 5단계 3/7/14/21/30일" — 노드 사이 선이 진행만큼
/// 금색으로 채워짐(800ms). 관리자가 등록한 [milestones]을 그대로 사용한다.
class _BonusTrack extends StatefulWidget {
  const _BonusTrack({required this.streak, required this.milestones});

  final int streak;
  final List<AttendanceMilestone> milestones;

  @override
  State<_BonusTrack> createState() => _BonusTrackState();
}

class _BonusTrackState extends State<_BonusTrack> {
  final _scrollController = ScrollController();
  static const double _nodeSize = 32;
  static const double _lineWidth = 28;
  static const double _itemExtent = _nodeSize + _lineWidth;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToCurrent());
  }

  void _scrollToCurrent() {
    if (!_scrollController.hasClients) return;
    final nextIndex = widget.milestones.indexWhere(
      (m) => m.streakDay > widget.streak,
    );
    final targetIndex = nextIndex == -1
        ? widget.milestones.length - 1
        : nextIndex;
    final targetOffset = (targetIndex * _itemExtent) - (_itemExtent * 1.5);
    _scrollController.jumpTo(
      targetOffset.clamp(0, _scrollController.position.maxScrollExtent),
    );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final milestones = widget.milestones;
    return MpV3Panel(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      child: SizedBox(
        height: 70,
        child: ListView.builder(
          controller: _scrollController,
          scrollDirection: Axis.horizontal,
          itemCount: milestones.length,
          itemBuilder: (context, index) {
            final m = milestones[index];
            final reached = widget.streak >= m.streakDay;
            final isLast = index == milestones.length - 1;
            final nextReached = !isLast && widget.streak >= milestones[index + 1].streakDay;
            return Row(
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 800),
                      width: _nodeSize,
                      height: _nodeSize,
                      decoration: BoxDecoration(
                        gradient: reached ? MpV3Colors.goldGrad : null,
                        color: reached ? null : const Color(0x0DFFECBE),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: reached
                          ? const MpV3Icon('check', size: 15, color: MpV3Colors.onGold, strokeWidth: 2.4)
                          : Text(
                              '${m.streakDay}',
                              style: const TextStyle(
                                fontFamily: MpV3Fonts.ui,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                                color: MpV3Colors.ink3,
                              ),
                            ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '+${m.rewardPoint}',
                      style: const TextStyle(
                        fontFamily: MpV3Fonts.ui,
                        fontWeight: FontWeight.w700,
                        fontSize: 10,
                        color: MpV3Colors.ink3,
                      ),
                    ),
                  ],
                ),
                if (!isLast)
                  SizedBox(
                    width: _lineWidth,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 18),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 800),
                        height: 2,
                        color: nextReached ? MpV3Colors.gold : MpV3Colors.hair,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// README "버튼 '출석하기 · +10' → 도장 효과(커졌다가 제자리, 600ms)" —
/// `MpV3Dock` 레이아웃을 그대로 쓰되, 체크인 성공 직후 1회 스탬프 애니메이션.
class _CheckInDock extends StatefulWidget {
  const _CheckInDock({
    required this.checkedToday,
    required this.justStamped,
    required this.onStampFinished,
    required this.onTap,
  });

  final bool checkedToday;
  final bool justStamped;
  final VoidCallback onStampFinished;
  final VoidCallback onTap;

  @override
  State<_CheckInDock> createState() => _CheckInDockState();
}

class _CheckInDockState extends State<_CheckInDock>
    with SingleTickerProviderStateMixin {
  late final AnimationController _stampController;

  @override
  void initState() {
    super.initState();
    _stampController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
  }

  @override
  void didUpdateWidget(covariant _CheckInDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.justStamped && !oldWidget.justStamped) {
      _stampController.forward(from: 0).whenComplete(widget.onStampFinished);
    }
  }

  @override
  void dispose() {
    _stampController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _stampController,
      builder: (context, child) {
        final t = Curves.easeOutBack.transform(_stampController.value);
        final scale = widget.justStamped ? (1.25 - 0.25 * t) : 1.0;
        return Transform.scale(scale: scale, child: child);
      },
      child: MpV3Dock(
        label: widget.checkedToday ? '출석 완료' : '출석하기 · +10',
        enabled: !widget.checkedToday,
        onTap: widget.checkedToday ? null : widget.onTap,
      ),
    );
  }
}
