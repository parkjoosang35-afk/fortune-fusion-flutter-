import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../mypage/presentation/theme/mypage_v3_icons.dart';
import '../../mypage/presentation/theme/mypage_v3_theme.dart';
import '../../mypage/presentation/theme/mypage_v3_widgets.dart';
import '../../premium_saju/presentation/screens/premium_saju_library_screen.dart';
import '../../wishroom/features/explore/other_room_screen.dart';
import '../notification_provider.dart';

/// [마이페이지 v3 리뉴얼 — S11 알림]
///
/// `design_handoff_mypage_v3.zip` README §4 S11 스펙(상단바 오른쪽 "모두
/// 읽음", 행: 42px 원 아이콘(calendar/candle/saju/pouch), 제목 15px/800,
/// 본문 13px, 오른쪽 위 시간, 안읽음 9px 빨간 점, 읽음은 투명도 .55)에
/// 따른 신규 화면이다. 직전 "미니멀(한지 크림)" 버전
/// (`notifications_minimal_screen.dart`)을 대체하며, 기존 파일은 프로젝트
/// 관례에 따라 삭제하지 않고 유지한다. `/my/notifications` 라우트만 이
/// 화면을 가리키도록 교체한다(S01/S03/S09/S12/S13과 동일한 "신규 파일 +
/// 라우트만 교체" 패턴).
///
/// 데이터 소스/로직은 미니멀 버전과 완전히 동일하게 재사용한다(스킨만
/// 교체):
/// - [NotificationProvider]: items/isLoading/lastError, load()/
///   markAllRead()/markRead(). [전수검수 2026-10-12 F4]가 확립한 "진입 시
///   load() 완료 후 markAllRead() 호출" 순서를 그대로 유지한다.
/// - 탭 시 deepLink("wish:w_123") 파싱 후 소원 상세 이동 로직
///   (`_handleTap`)도 미니멀 버전과 동일.
class NotificationsScreenV3 extends StatefulWidget {
  const NotificationsScreenV3({super.key});

  @override
  State<NotificationsScreenV3> createState() => _NotificationsScreenV3State();
}

class _NotificationsScreenV3State extends State<NotificationsScreenV3> {
  final ScrollController _scrollController = ScrollController();
  bool _stuck = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<NotificationProvider>();
      provider.load().then((_) => provider.markAllRead());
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

  Future<void> _refresh() async {
    final provider = context.read<NotificationProvider>();
    await provider.load();
    await provider.markAllRead();
  }

  /// [알림 실제 발송 연동] 탭 시 서버가 내려준 deepLink("wish:w_123")를
  /// 파싱해 소원 상세 화면으로 이동한다(미니멀 버전과 동일 로직).
  ///
  /// [Task D2 — 정통종합사주 완료 알림] "saju:{jobId}"(admin_web
  /// `sajuReportDeepLink`)는 건별 상세 화면이 따로 없으므로, 13 나의 사주
  /// 보관함으로 보낸다 — [PremiumSajuState]가 이미 들고 있는 "현재 세션의
  /// 리포트 1건"을 그 화면이 그대로 보여준다(jobId 자체는 여기서 별도
  /// 조회에 쓰지 않는다. 다건 이력 조회는 아직 Step 3 영역).
  void _handleTap(BuildContext context, NotificationItem item) {
    context.read<NotificationProvider>().markRead(item.id);
    final deepLink = item.deepLink;
    if (deepLink == null || deepLink.isEmpty) return;
    final parts = deepLink.split(':');
    if (parts.length != 2) return;
    final type = parts[0];
    final targetId = parts[1];
    if (type == 'wish' && targetId.isNotEmpty) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => OtherRoomScreen(roomId: targetId)),
      );
    } else if (type == 'saju') {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const PremiumSajuLibraryScreen()),
      );
    }
  }

  /// README §4 S11 "행: 42px 원(calendar/candle/saju/pouch)" — deepLink
  /// 타입 접두어로부터 v3 아이콘 키를 유추한다. 서버 데이터에 별도
  /// 아이콘 필드가 없으므로, 앱에서 실제로 쓰이는 deepLink 타입(wish)과
  /// 그 외 알려진 카테고리 키워드만 매핑하고, 알 수 없는 경우 README가
  /// 기본값으로 제시하지 않은 중립 아이콘(bell)으로 대체한다.
  String _iconFor(NotificationItem item) {
    final type = item.deepLink?.split(':').first;
    switch (type) {
      case 'wish':
        return 'candle';
      case 'saju':
        return 'saju';
      case 'wallet':
      case 'pouch':
        return 'pouch';
      case 'attendance':
        return 'calendar';
    }
    return 'bell';
  }

  @override
  Widget build(BuildContext context) {
    final notification = context.watch<NotificationProvider>();
    final items = notification.items;
    final isLoading = notification.isLoading && items.isEmpty;

    return Scaffold(
      backgroundColor: MpV3Colors.bgBottom,
      body: MpV3Background(
        child: SafeArea(
          child: Column(
            children: [
              MpV3AppHeader(
                title: '알림',
                stuck: _stuck,
                onBack: () => Navigator.of(context).pop(),
                trailing: items.isEmpty
                    ? null
                    : Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () => context
                              .read<NotificationProvider>()
                              .markAllRead(),
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text(
                            '모두\n읽음',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: MpV3Fonts.ui,
                              fontWeight: FontWeight.w600,
                              fontSize: 11,
                              height: 1.2,
                              color: MpV3Colors.ink2,
                            ),
                          ),
                        ),
                      ),
              ),
              Expanded(
                child: RefreshIndicator(
                  color: MpV3Colors.gold,
                  backgroundColor: MpV3Colors.bgMid,
                  onRefresh: _refresh,
                  child: CustomScrollView(
                    controller: _scrollController,
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(
                          MpV3Spacing.subX,
                          6,
                          MpV3Spacing.subX,
                          40,
                        ),
                        sliver: SliverList(
                          delegate: SliverChildListDelegate([
                            if (isLoading)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 64),
                                child: Center(
                                  child: CircularProgressIndicator(
                                    color: MpV3Colors.gold,
                                  ),
                                ),
                              )
                            else if (notification.lastError != null &&
                                items.isEmpty)
                              _ErrorState(
                                message: notification.lastError!,
                                onRetry: _refresh,
                              )
                            else if (items.isEmpty)
                              const _EmptyNotifications()
                            else
                              Column(
                                children: [
                                  for (final item in items)
                                    _NotificationRow(
                                      icon: _iconFor(item),
                                      item: item,
                                      onTap: () => _handleTap(context, item),
                                    ),
                                ],
                              ),
                          ]),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// README §4 S11 행: 42px 원 아이콘(안읽음이면 우상단 9px 빨강 점) +
/// 제목 15px/800 + 본문 13px + 우상단 시간, 읽은 알림은 opacity .55.
class _NotificationRow extends StatelessWidget {
  const _NotificationRow({
    required this.icon,
    required this.item,
    required this.onTap,
  });

  final String icon;
  final NotificationItem item;
  final VoidCallback onTap;

  String _timeLabel() {
    final now = DateTime.now();
    final createdAt = item.createdAt;
    final diff = now.difference(createdAt);
    if (diff.inMinutes < 1) return '방금';
    if (diff.inHours < 1) return '${diff.inMinutes}분 전';
    if (diff.inHours < 24 && now.day == createdAt.day) {
      return '${diff.inHours}시간 전';
    }
    if (diff.inDays == 1 ||
        (now.day - createdAt.day == 1 && now.month == createdAt.month)) {
      return '어제';
    }
    return '${createdAt.month}월 ${createdAt.day}일';
  }

  @override
  Widget build(BuildContext context) {
    final opacity = item.isRead ? 0.55 : 1.0;

    return InkWell(
      onTap: onTap,
      child: Opacity(
        opacity: opacity,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: MpV3Colors.tileBg,
                        ),
                        alignment: Alignment.center,
                        child: MpV3Icon(
                          icon,
                          size: 20,
                          color: MpV3Colors.gold2,
                        ),
                      ),
                      if (!item.isRead)
                        Positioned(
                          right: -1,
                          top: -1,
                          child: Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: MpV3Colors.alert,
                              border: Border.all(
                                color: MpV3Colors.bgBottom,
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          style: const TextStyle(
                            fontFamily: MpV3Fonts.ui,
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: MpV3Colors.ink,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item.body,
                          style: const TextStyle(
                            fontFamily: MpV3Fonts.ui,
                            fontWeight: FontWeight.w500,
                            fontSize: 13,
                            height: 1.5,
                            color: MpV3Colors.ink2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _timeLabel(),
                    style: const TextStyle(
                      fontFamily: MpV3Fonts.ui,
                      fontWeight: FontWeight.w500,
                      fontSize: 11,
                      color: MpV3Colors.ink3,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Container(height: 1, color: MpV3Colors.hair2),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyNotifications extends StatelessWidget {
  const _EmptyNotifications();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 64),
      child: Column(
        children: [
          const MpV3Icon('bell', size: 40, color: MpV3Colors.ink3),
          const SizedBox(height: 16),
          const Text(
            '아직 도착한 알림이 없어요',
            style: MpV3TextStyles.cardTitle,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          const Text(
            '새 소식이 오면 이곳에 차곡차곡 쌓여요',
            style: MpV3TextStyles.caption,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 64),
      child: Column(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 40,
            color: MpV3Colors.danger,
          ),
          const SizedBox(height: 16),
          Text(
            message,
            style: MpV3TextStyles.body,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          TextButton(
            onPressed: onRetry,
            child: const Text(
              '다시 시도',
              style: TextStyle(
                fontFamily: MpV3Fonts.ui,
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: MpV3Colors.gold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
