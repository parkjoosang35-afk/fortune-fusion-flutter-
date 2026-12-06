import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../theme/lucky_box_tokens.dart';
import '../../../attendance/application/attendance_provider.dart';
import '../../../attendance/presentation/attendance_calendar_screen.dart';
import '../../../fortune_ad/application/fortune_ad_provider.dart';
import '../../../fortune_ad/domain/fortune_ad_model.dart';
import '../../../fortune_ad/presentation/fortune_ad_watch_dialog.dart';
import '../../../wallet/application/wallet_provider.dart';
import '../../../wallet/domain/point_history_model.dart';
import 'gotgan_mark.dart';
import 'mini_pouch_icon.dart';

/// [복주머니 탭 V2] dev-spec.md §0 항목5 "곳간: 별도 화면 → 바텀시트(보유
/// 개수 / 광고 보고 +3개(5회) / 출석체크 / 적립·사용 내역)" + §6 표 전체를
/// LuckyPouchScreens.jsx `<GotganSheet>`에서 그대로 이식한 바텀시트.
///
/// [백엔드 매핑 — 신규 API 미생성] dev-spec.md §4는 `POST /pouch/gotgan/ad`
/// 전용 엔드포인트를 가정하지만, 이 프로젝트 백엔드에는 아직 그 API가 없다.
/// 대신 이미 구축된 [FortuneAdProvider]/[FortuneAdWatchDialog](잔액 화면
/// "광고 보고 충전" 카드가 쓰는 것과 동일한 관리자 광고 시스템)를 그대로
/// 재사용한다 — 관리자가 "곳간" 용도로 보상 3개/일일 5회 광고를 등록해두면
/// 자동으로 노출되고, 등록된 광고가 없으면(primaryAd == null) 이 행 자체를
/// "광고가 아직 없어요"로 비활성 표시한다(백엔드 신규 엔드포인트 없이 기존
/// 인프라만으로 §1 절대원칙5 "보상은 서버가 결정"을 그대로 지킨다).
///
/// 출석체크 행은 기존 [AttendanceCalendarScreen]으로 연결하고, 적립/사용
/// 내역은 [WalletProvider.history](이미 로드되어 있음)를 그대로 재사용해
/// 최근 4건만 펼쳐 보여준다 — 둘 다 신규 백엔드 호출을 만들지 않는다.
Future<void> showGotganSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => const GotganSheet(),
  );
}

class GotganSheet extends StatefulWidget {
  const GotganSheet({super.key});

  @override
  State<GotganSheet> createState() => _GotganSheetState();
}

class _GotganSheetState extends State<GotganSheet> {
  bool _historyExpanded = false;

  Future<void> _watchGotganAd(FortuneAdModel ad) async {
    final result = await FortuneAdWatchDialog.show(context, ad: ad);
    if (!mounted) return;
    switch (result.outcome) {
      case FortuneAdWatchOutcome.granted:
        await context.read<WalletProvider>().load();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('곳간에 복주머니가 담겼어요 (+${result.grantedAmount}개)')),
          );
        }
        break;
      case FortuneAdWatchOutcome.cancelled:
        break;
      case FortuneAdWatchOutcome.failed:
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(result.errorMessage ?? '보상 지급에 실패했어요.')),
          );
        }
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final balance = context.watch<WalletProvider>().balance;
    final history = context.watch<WalletProvider>().history;
    final adProvider = context.watch<FortuneAdProvider>();
    final gotganAd = adProvider.primaryAd;
    final attendance = context.watch<AttendanceProvider>();

    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: LuckyBoxTokens.contentMaxWidth,
        ),
        child: SafeArea(
          top: false,
          child: Container(
            width: double.infinity,
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.88,
            ),
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
            decoration: BoxDecoration(
              gradient: LuckyBoxTokens.sheetGradient,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(LuckyBoxTokens.rSheet),
              ),
              border: Border.all(color: LuckyBoxTokens.lineHint),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.4),
                  blurRadius: 40,
                  offset: const Offset(0, -10),
                ),
              ],
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 18),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      const GotganMark(size: 44),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '庫 · 복을 담아두는 곳',
                              style: TextStyle(
                                fontFamily: LuckyBoxTokens.fontUi,
                                fontWeight: FontWeight.w600,
                                fontSize: 10.5,
                                letterSpacing: 0.2,
                                color: LuckyBoxTokens.gold,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              '곳간',
                              style: TextStyle(
                                fontFamily: LuckyBoxTokens.fontDisplay,
                                fontWeight: FontWeight.w900,
                                fontSize: 22,
                                letterSpacing: -0.4,
                                color: LuckyBoxTokens.fgPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _CloseButton(onTap: () => Navigator.of(context).pop()),
                    ],
                  ),
                  const SizedBox(height: 18),
                  // 보유 복주머니
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      color: LuckyBoxTokens.cardTint,
                      border: Border.all(color: LuckyBoxTokens.line),
                      borderRadius: BorderRadius.circular(LuckyBoxTokens.rCard),
                      gradient: RadialGradient(
                        center: Alignment.topLeft,
                        radius: 1.2,
                        colors: [
                          LuckyBoxTokens.gold.withValues(alpha: 0.16),
                          Colors.transparent,
                        ],
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '보유 복주머니',
                          style: TextStyle(
                            fontFamily: LuckyBoxTokens.fontUi,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: LuckyBoxTokens.fgSecondary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              '$balance',
                              style: const TextStyle(
                                fontFamily: LuckyBoxTokens.fontDisplay,
                                fontWeight: FontWeight.w900,
                                fontSize: 30,
                                color: LuckyBoxTokens.fgPrimary,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Text(
                              '개',
                              style: TextStyle(
                                fontFamily: LuckyBoxTokens.fontBody,
                                fontSize: 14,
                                color: LuckyBoxTokens.fgSecondary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  // 광고 보고 담기
                  _GotganRow(
                    leading: Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: LuckyBoxTokens.accentRust.withValues(
                          alpha: 0.15,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const MiniPouchIcon(size: 26),
                    ),
                    title: '광고 보고 담기',
                    subtitle: gotganAd == null
                        ? '아직 등록된 광고가 없어요'
                        : '오늘 ${gotganAd.todayWatchedCount}/${gotganAd.perUserDailyLimit}회',
                    trailing: _GoldPillButton(
                      label: gotganAd != null && gotganAd.watchable
                          ? '광고 보고 +${gotganAd.rewardAmount}개'
                          : '내일 다시',
                      enabled: gotganAd != null && gotganAd.watchable,
                      onTap: gotganAd != null && gotganAd.watchable
                          ? () => _watchGotganAd(gotganAd)
                          : null,
                    ),
                  ),
                  const SizedBox(height: 10),
                  // 출석체크
                  _GotganRow(
                    onTap: () {
                      Navigator.of(context).pop();
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const AttendanceCalendarScreen(),
                        ),
                      );
                    },
                    leading: Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: LuckyBoxTokens.gold.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        '☾',
                        style: TextStyle(
                          color: LuckyBoxTokens.gold,
                          fontSize: 17,
                        ),
                      ),
                    ),
                    title: '출석체크',
                    subtitle: attendance.checkedToday
                        ? '오늘 출석 완료 · 연속 ${attendance.streak}일'
                        : '아직 출석 전이에요 · 연속 ${attendance.streak}일',
                    trailing: const Icon(
                      Icons.chevron_right_rounded,
                      color: LuckyBoxTokens.fgMuted,
                    ),
                  ),
                  const SizedBox(height: 10),
                  // 적립/사용 내역 (펼침)
                  Container(
                    decoration: BoxDecoration(
                      color: LuckyBoxTokens.cardTint,
                      border: Border.all(color: LuckyBoxTokens.line),
                      borderRadius: BorderRadius.circular(LuckyBoxTokens.rCard),
                    ),
                    child: Column(
                      children: [
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(
                              LuckyBoxTokens.rCard,
                            ),
                            onTap: () => setState(
                              () => _historyExpanded = !_historyExpanded,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 14,
                              ),
                              child: Row(
                                children: [
                                  const Text(
                                    '◈',
                                    style: TextStyle(
                                      color: LuckyBoxTokens.gold,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  const Expanded(
                                    child: Text(
                                      '적립/사용 내역',
                                      style: TextStyle(
                                        fontFamily: LuckyBoxTokens.fontBody,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                        color: LuckyBoxTokens.fgPrimary,
                                      ),
                                    ),
                                  ),
                                  AnimatedRotation(
                                    turns: _historyExpanded ? 0.5 : 0,
                                    duration: LuckyBoxTokens.headerFade,
                                    child: const Text(
                                      '▾',
                                      style: TextStyle(
                                        color: LuckyBoxTokens.fgMuted,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (_historyExpanded)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                            child: Column(
                              children: _historyRows(history),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _historyRows(List<PointHistoryModel> history) {
    if (history.isEmpty) {
      return [
        Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: LuckyBoxTokens.line)),
          ),
          child: const Row(
            children: [
              Expanded(
                child: Text(
                  '아직 담긴 내역이 없어요',
                  style: TextStyle(
                    fontFamily: LuckyBoxTokens.fontUi,
                    fontSize: 13,
                    color: LuckyBoxTokens.fgSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ];
    }
    final recent = history.take(4).toList();
    return recent
        .map(
          (h) => Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: LuckyBoxTokens.line)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    h.reason,
                    style: const TextStyle(
                      fontFamily: LuckyBoxTokens.fontUi,
                      fontSize: 13,
                      color: LuckyBoxTokens.fgSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  h.type == PointHistoryType.earn
                      ? '+${h.amount}'
                      : '-${h.amount}',
                  style: TextStyle(
                    fontFamily: LuckyBoxTokens.fontUi,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: h.type == PointHistoryType.earn
                        ? LuckyBoxTokens.gold
                        : LuckyBoxTokens.fgMuted,
                  ),
                ),
              ],
            ),
          ),
        )
        .toList();
  }
}

class _GotganRow extends StatelessWidget {
  final Widget leading;
  final String title;
  final String subtitle;
  final Widget trailing;
  final VoidCallback? onTap;

  const _GotganRow({
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: LuckyBoxTokens.cardTint,
      borderRadius: BorderRadius.circular(LuckyBoxTokens.rCard),
      child: InkWell(
        borderRadius: BorderRadius.circular(LuckyBoxTokens.rCard),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            border: Border.all(color: LuckyBoxTokens.line),
            borderRadius: BorderRadius.circular(LuckyBoxTokens.rCard),
          ),
          child: Row(
            children: [
              leading,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontFamily: LuckyBoxTokens.fontBody,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: LuckyBoxTokens.fgPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontFamily: LuckyBoxTokens.fontUi,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: LuckyBoxTokens.fgSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              trailing,
            ],
          ),
        ),
      ),
    );
  }
}

class _GoldPillButton extends StatelessWidget {
  final String label;
  final bool enabled;
  final VoidCallback? onTap;

  const _GoldPillButton({
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(LuckyBoxTokens.rPill),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            gradient: enabled
                ? const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      LuckyBoxTokens.goldLight,
                      LuckyBoxTokens.gold,
                    ],
                  )
                : null,
            color: enabled ? null : LuckyBoxTokens.ctaDisabledBg,
            borderRadius: BorderRadius.circular(LuckyBoxTokens.rPill),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: LuckyBoxTokens.fontUi,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: enabled
                  ? LuckyBoxTokens.fgOnGlow
                  : LuckyBoxTokens.fgMuted,
            ),
          ),
        ),
      ),
    );
  }
}

class _CloseButton extends StatelessWidget {
  final VoidCallback onTap;
  const _CloseButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      identifier: 'gotgan_sheet_close',
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: LuckyBoxTokens.cardTint,
            border: Border.all(color: LuckyBoxTokens.line),
          ),
          alignment: Alignment.center,
          child: const Text(
            '✕',
            style: TextStyle(
              color: LuckyBoxTokens.fgPrimary,
              fontSize: 14,
            ),
          ),
        ),
      ),
    );
  }
}
