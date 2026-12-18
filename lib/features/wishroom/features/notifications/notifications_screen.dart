// SCR-08 알림 `/noti` (탭3) — docs/SCREENS.md §SCR-08 · app2/screens-c2.jsx › Noti() 1:1 이식
// 필터 칩(함께빌기·메시지·복주머니·수호자·열림·시스템) + 알림 행(44px 아이콘 타일 + 안읽음 dot
// + ago() 상대시간) + "모두 읽음" + 빈 상태("아직 조용한 밤이에요"). 탭하면 읽음 처리 후 메인
// 탭으로 이동한다.
// [QA 14건 — #12] 원래 칩(전체/응원/복주머니/댓글/시스템)을 {함께빌기,메시지,복주머니,수호자,
// 열림,시스템}으로 교체 — 단, 라벨만 바꾸면 응원/댓글/수호자/열림 칩이 서버에 발송 로직이
// 없어 영원히 비는 걸 전수 grep으로 확인했다. supports/comments/gifts/dispatch/unlock-ack
// 라우트에 실제 createNotification() 호출을 추가(서버 측 작업)한 뒤에만 이 칩 교체가
// 의미 있다 — "발명 금지" 원칙에 따라 라벨 교체와 실제 발송 엔진 추가를 함께 한다.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../application/wishroom_provider.dart';
import '../../data/models.dart';
import '../../core/theme/wr_theme.dart';
import '../../core/wr_nav_pill.dart';
import '../../../../theme/app_background.dart';
import '../../../../core/widgets/sized_asset_image.dart';

enum _NotiFilter { together, message, pouch, guardian, unlock, system }

// NOTI_IMG — 유형별 44px 아이콘 타일에 쓰는 아이템 PNG. SUPPORT/COMMENT/POUCH는 원본
// screens-c2.jsx:5 매핑 유지. [QA 14건 — #12 신규] GUARDIAN/UNLOCK은 각각 수호자 캐릭터
// 느낌의 종(bell)과 기능이 열리는 느낌의 등불(lantern)로 매핑 — 기존 아이템 카탈로그
// 안에서만 고른다(새 에셋 발명 없음).
const Map<NotiType, String> _notiImg = {
  NotiType.SUPPORT: 'lotus', NotiType.POUCH: 'pouch', NotiType.COMMENT: 'petal',
  NotiType.STATUS: 'c_basic', NotiType.GROWTH: 'spark', NotiType.COMPLETE: 'chest',
  NotiType.UNSEAL: 'c_basic', NotiType.REVIEW: 'petal',
  NotiType.GUARDIAN: 'bell', NotiType.UNLOCK: 'lantern',
};

class WrNotificationsScreen extends StatefulWidget {
  const WrNotificationsScreen({super.key});
  @override
  State<WrNotificationsScreen> createState() => _WrNotificationsScreenState();
}

class _WrNotificationsScreenState extends State<WrNotificationsScreen> {
  _NotiFilter _filter = _NotiFilter.together;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<WishRoomProvider>().loadNotifications());
  }

  // [QA 14건 — #12] 기존엔 '전체'가 기본/첫 칩이었으나 신규 스펙엔 '전체'가 없다 —
  // together(함께빌기)를 첫 칩이자 기본 선택값으로 둔다. 각 칩은 정확히 1개의 NotiType에
  // 대응(기존 '시스템'만 여러 타입을 묶는 예외 유지).
  bool _matches(NotiType t, _NotiFilter f) {
    switch (f) {
      case _NotiFilter.together: return t == NotiType.SUPPORT;
      case _NotiFilter.message: return t == NotiType.COMMENT;
      case _NotiFilter.pouch: return t == NotiType.POUCH;
      case _NotiFilter.guardian: return t == NotiType.GUARDIAN;
      case _NotiFilter.unlock: return t == NotiType.UNLOCK;
      case _NotiFilter.system: return t == NotiType.STATUS || t == NotiType.GROWTH || t == NotiType.COMPLETE || t == NotiType.UNSEAL || t == NotiType.REVIEW;
    }
  }

  // ago(t, n) — 원본 screens-c2.jsx:4 1:1. 지금 · N분 전 · N시간 전 · N일 전.
  String _ago(DateTime at) {
    final m = DateTime.now().difference(at).inMinutes;
    if (m < 1) return '지금';
    if (m < 60) return '$m분 전';
    final h = m ~/ 60;
    return h < 24 ? '$h시간 전' : '${h ~/ 24}일 전';
  }

  // app2/screens-c2.jsx › Noti() open(n) 1:1 — 읽음 처리 후 항상 메인 탭(app.go('home'))으로
  // 이동한다. [버그수정 — 전수감사] 기존엔 roomId가 있으면 OtherRoomScreen으로 push했으나
  // 원본은 그런 분기가 전혀 없다.
  Future<void> _open(WrNotification n) async {
    final p = context.read<WishRoomProvider>();
    if (!n.read) await p.readNotifications(id: n.id);
    if (!mounted) return;
    p.requestTab(0);
  }

  @override
  Widget build(BuildContext context) {
    return Theme(data: wrThemeData(), child: Scaffold(
      backgroundColor: AppBackground.base,
      body: Consumer<WishRoomProvider>(builder: (context, p, __) {
        final list = p.notifications.where((n) => _matches(n.type, _filter)).toList()
          ..sort((a, b) => b.at.compareTo(a.at));
        final hasUnread = list.any((n) => !n.read);
        return SafeArea(bottom: false, child: Column(children: [
          // TopBar — 원본은 상단 고정(absolute top:52) + 중앙 타이틀 + 우측 "모두 읽음" 칩.
          // app2/screens-c2.jsx › Noti() TopBar(title="알림함") nav 기본값 true로
          // NavPill이 좌측에 온다. [버그수정 — 전수감사] 기존엔 전혀 없었다.
          Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 0), child: Row(children: [
            WrNavPill(onBack: () => wrBackOrAskExit(context), onExitHome: () => wrExitHome(context)),
            Expanded(child: Center(child: Text('알림함', style: WrF.display(18)))),
            const SizedBox(width: 60), // NavPill과 시각적 균형
          ])),
          Padding(padding: const EdgeInsets.fromLTRB(14, 10, 14, 0), child: Row(children: [
            Expanded(child: SizedBox(
              height: 34,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                _chip('함께빌기', _NotiFilter.together),
                _chip('메시지', _NotiFilter.message),
                _chip('복주머니', _NotiFilter.pouch),
                _chip('수호자', _NotiFilter.guardian),
                _chip('열림', _NotiFilter.unlock),
                _chip('시스템', _NotiFilter.system),
              ]),
            )),
            if (hasUnread) Padding(padding: const EdgeInsets.only(left: 8), child: GestureDetector(
              onTap: () => p.readNotifications(),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                decoration: WrDeco.chip,
                child: Text('모두 읽음', style: WrF.body(12, color: WrC.fg)),
              ),
            )),
          ])),
          const SizedBox(height: 14),
          Expanded(child: list.isEmpty
              ? const _EmptyState()
              : RefreshIndicator(
                  onRefresh: () => p.loadNotifications(),
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 120),
                    itemCount: list.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) => _NotiRow(n: list[i], ago: _ago(list[i].at), onTap: () => _open(list[i])),
                  ),
                )),
        ]));
      }),
    ));
  }

  Widget _chip(String label, _NotiFilter f) {
    final sel = _filter == f;
    return Padding(padding: const EdgeInsets.only(right: 6), child: GestureDetector(
      onTap: () => setState(() => _filter = f),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: sel ? WrDeco.chipOn : WrDeco.chip,
        child: Text(label, style: WrF.body(12, w: FontWeight.w700, color: sel ? Colors.white : WrC.fg)),
      ),
    ));
  }
}

/// 알림 행 — 원본 screens-c2.jsx:23-28 1:1. 44px 아이콘 타일(radial 핑크 글로우) + 안읽음 핑크 dot +
/// 13px 세리프 문구 + 10.5px 상대시간. 안읽음은 배경 rgba(242,98,143,.1) + 테두리 rgba(255,143,177,.35).
class _NotiRow extends StatelessWidget {
  const _NotiRow({required this.n, required this.ago, required this.onTap});
  final WrNotification n; final String ago; final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final img = _notiImg[n.type] ?? 'c_basic';
    return GestureDetector(onTap: onTap, child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: n.read ? WrC.card : const Color(0x1AF2628F),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: n.read ? WrC.cardBorder : const Color(0x59FF8FB1)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        if (!n.read) Padding(padding: const EdgeInsets.only(right: 8), child: Container(width: 6, height: 6,
          decoration: const BoxDecoration(shape: BoxShape.circle, color: WrC.blossom, boxShadow: [BoxShadow(color: WrC.blossom, blurRadius: 8)]))),
        Container(width: 44, height: 44, alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle,
            gradient: const RadialGradient(colors: [Color(0x40FFA0BE), Color(0x33000000)]),
            border: Border.all(color: WrC.line)),
          child: SizedAssetImage(path: 'assets/wishroom/items/$img.png', width: 36, height: 36,
            errorBuilder: (_, __, ___) => const Text('✦', style: TextStyle(fontSize: 18, color: WrC.glow)))),
        const SizedBox(width: 12),
        Expanded(child: Text(n.text, style: WrF.body(13, color: n.read ? WrC.muted : WrC.fg, height: 1.45), maxLines: 3, overflow: TextOverflow.ellipsis)),
        const SizedBox(width: 8),
        Text(ago, style: TextStyle(fontFamily: 'Pretendard', fontSize: 10.5, color: WrC.muted)),
      ]),
    ));
  }
}

/// 빈 상태 — 원본 "moon" 이미지 80px opacity .6 + 세리프 안내문구.
class _EmptyState extends StatelessWidget {
  const _EmptyState();
  @override
  Widget build(BuildContext context) => Center(child: Padding(padding: const EdgeInsets.only(bottom: 100), child: Column(mainAxisSize: MainAxisSize.min, children: [
        Opacity(opacity: .6, child: SizedAssetImage(path: 'assets/wishroom/items/moon.png', width: 80,
          errorBuilder: (_, __, ___) => Text('☾', style: TextStyle(fontSize: 56, color: WrC.muted)))),
        const SizedBox(height: 12),
        Text('아직 조용한 밤이에요', textAlign: TextAlign.center, style: WrF.body(14, color: WrC.muted, height: 1.7)),
        Text('소식이 오면 이곳에 머뭅니다', textAlign: TextAlign.center, style: WrF.body(14, color: WrC.muted, height: 1.7)),
      ])));
}
