// 귀인지도 소원방 v5 S2 · 내부 6탭(5탭+홈버튼) 셸.
// [v5 S2 — CHECKLIST.md "하단바 6칸: 神 · 내 소원 · 수호자 · 함께 빌기 · 상점 · 보관함
// (알림 → 상단 🔔)"] 기존 5탭(내소원방·소원방·알림·꾸미기·보관함)+별도 귀인지도
// 홈버튼 구조를, 프로토타입 app3/shell.jsx의 TABS 배열 그대로(神 홈버튼 + home·
// guardians·together·shop·vault 5탭)로 재구성한다. 알림 탭은 하단바에서 빠지고
// (화면 자체는 유지, 상단 벨 진입은 main_room_screen.dart TopBar 작업에서 별도
// 연결 예정), 꾸미기 탭은 하단바에서 빠지고 "⋯ 소원방 돌보기" 메뉴의 시트로
// 들어간다(매핑표 46번 "사기=상점 1곳 · 놓기=꾸미기 시트") — 상점 탭 자리에는
// app3/shopscreen.jsx 기준 정식 ShopScreen을 연결한다(결제는 PayScreen 경유 단일화).
//
// 매핑표 00-C UNLOCK SPEC · app3/shell.jsx TABS/goTab() 1:1:
//   TABS = [['home',🕯,'내 소원',null], ['guardians',👤,'수호자','guardian'],
//           ['together',☾,'함께 빌기','together'], ['shop',🛍,'상점','decor'],
//           ['vault',◈,'보관함',null]]
// lock key가 있는 탭은 room.isFeatureUnlocked(key)(=서버 unlocked[] 포함 여부)가
// false면 🔒 + 흐림(opacity .4)으로 표시하고, 탭을 눌러도 화면 이동을 막는다
// (매핑표 "하단바 탭: 🔒 + 흐림 · 누르면 안내 시트 … (화면 이동 안 함)").
// 안내 시트(C12, "🔒 N일째에 열려요 · N일 뒤" + 진행 막대 + [기다릴게요])의 정식
// GuideSheet3 포팅과 열림 카드(UnlockCard3)는 Todo #4에서 이어서 구현한다 —
// 여기서는 그 완성 전까지 화면 이동을 안전하게 막기 위한 최소 안내 시트만 둔다.
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/theme/wr_theme.dart';
import 'application/wishroom_provider.dart';
import 'data/wr_catalog.dart';
import 'core/wr_canvas.dart';
import 'core/wr_nav_pill.dart';
import 'features/room/main_room_screen.dart';
import 'features/explore/explore_screen.dart';
import 'features/characters/character_shop_screen.dart';
import 'features/shop/shop_screen.dart';
import 'features/vault/vault_screen.dart';
import 'features/guide/guide_prefs.dart';
import 'features/guide/guide3_data.dart';
import 'features/guide/guide3_sheet.dart';
import 'features/room/tour21_screen.dart';

class WishRoomShell extends StatefulWidget {
  const WishRoomShell({super.key, this.initialIndex = 0});
  final int initialIndex;

  @override
  State<WishRoomShell> createState() => _WishRoomShellState();
}

class _WishRoomShellState extends State<WishRoomShell> {
  late int _index;

  // [v5 S2] app3/shell.jsx TABS 배열 1:1 — home(잠금없음)·guardians('guardian')·
  // together('together')·shop('decor', 정식 ShopScreen 연결)·vault(잠금없음).
  // 알림/꾸미기는 하단바에서 제거.
  static const _tabs = [
    MainRoomScreen(),
    // [버그수정 — 하단 내비게이션 바 2중 렌더링] 이 화면이 셸의 IndexedStack
    // 탭으로 내장될 때는 embedded:true를 줘서 화면 자신의
    // bottomNavigationBar를 생략한다(바로 아래 바깥 Scaffold의 하단바와
    // 겹쳐 두 줄로 보이는 문제 수정 — character_shop_screen.dart 주석 참고).
    CharacterShopScreen(embedded: true),
    ExploreScreen(),
    // [버그수정 — "소원방 하단바 겹쳐있네"] CharacterShopScreen과 동일하게
    // embedded:true를 줘서 이 화면 자신의 bottomNavigationBar를 생략한다
    // (바로 아래 바깥 Scaffold의 하단바와 겹쳐 두 줄로 보이는 문제 수정 —
    // shop_screen.dart 주석 참고).
    ShopScreen(embedded: true),
    VaultScreen(),
  ];

  // (이모지, 라벨, lock key, 탭 id) — lock key가 null이면 항상 열림.
  // 탭 id는 app3/shell.jsx TABS[0](=['home','guardians','together','shop','vault'])
  // 그대로 — GuidePrefs.markTabVisited()에 쓰여 N 배지(fresh) 판정에 사용.
  static const _labels = [
    ('🕯', '내 소원', null, 'home'),
    ('👤', '수호자', 'guardian', 'guardians'),
    ('☾', '함께 빌기', 'together', 'together'),
    ('🛍', '상점', 'decor', 'shop'),
    ('◈', '보관함', null, 'vault'),
  ];

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, _tabs.length - 1);
    // [v5 S2] N 배지 판정(GuidePrefs.visitedTab)이 shared_preferences 로드 완료
    // 전에는 항상 false로 나와 잠시 배지가 깜박일 수 있다 — 로드 완료 시 setState로
    // 한 번 더 그린다(main_room_screen.dart _firstVisitReady와 동일 패턴).
    GuidePrefs.I.load().then((_) { if (mounted) setState(() {}); });
  }

  @override
  Widget build(BuildContext context) {
    // app2/guide2.jsx › GuideBook "✦ 소원방 한 바퀴 둘러보기"는 app.room && 조건만으로
    // 어느 화면(꾸미기/보관함 등)에서 열었어도 항상 보이고, 누르면 app.go('home') 후
    // startTour(). IndexedStack 구조라 탭 전환은 이 Shell만 할 수 있으므로, Provider의
    // tourRequested 플래그를 감지해 0번 탭(내 소원방)으로 전환한다. 실제 투어 시작은
    // MainRoomScreen이 같은 플래그를 소비하며 수행한다.
    final tourRequested = context.select<WishRoomProvider, bool>(
      (p) => p.tourRequested,
    );
    if (tourRequested && _index != 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _index = 0);
      });
    }
    // wallet_sheet.dart "소원방에서 쓰는 곳" 카드(꾸미기/선물하기) · "전체 내역 보기"가
    // requestTab()으로 남긴 바텀탭 전환 요청을 소비한다(tourRequested와 동일 패턴).
    final requestedTab = context.select<WishRoomProvider, int?>(
      (p) => p.requestedTabIndex,
    );
    // [전수검수 2026-10-12 — MINOR] 매 빌드마다 찍히던 디버그 로그 제거.
    if (requestedTab != null && requestedTab != _index) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        debugPrint('WR_PHASE shell.applyTab -> $requestedTab');
        setState(() => _index = requestedTab);
        context.read<WishRoomProvider>().consumeTabRequest();
      });
    } else if (requestedTab != null && requestedTab == _index) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.read<WishRoomProvider>().consumeTabRequest();
      });
    }
    // [F섹션 접근성 — "나머지 빨리 진행해" 중 신규 구현] CHECKLIST.md "버튼 최소
    // 44pt · 텍스트 스케일 1.3배까지 레이아웃 유지". 이 모듈은 390×844 절대좌표
    // Stack+Positioned 레이아웃(픽셀 매칭 3원칙)이라 시스템 텍스트 스케일이
    // 과도하게 커지면(안드로이드는 최대 2.0까지 허용) 고정폭 카드 안의 텍스트가
    // 잘리거나 겹칠 수 있다. Apple/Google이 권장하는 "Dynamic Type 상한" 패턴과
    // 동일하게, 소원방 모듈 전체(바텀탭 5개 화면)에서만 textScaler를 최대
    // 1.3배로 clamp한다 — 요구사항 문구 그대로 "1.3배까지는 레이아웃을 유지"하고
    // 그 이상은 시각적으로 더 키우지 않아 레이아웃 붕괴를 막는다. 앱의 다른
    // 모듈(사주 등)에는 영향 없음(MediaQuery는 이 서브트리에만 적용).
    final mq = MediaQuery.of(context);
    final clampedScale = math.min(
      mq.textScaler.scale(1.0),
      1.3,
    ); // 축소(<1.0)는 그대로 허용, 확대만 1.3배 상한
    return MediaQuery(
      data: mq.copyWith(textScaler: TextScaler.linear(clampedScale)),
      child: Theme(
        data: wrThemeData(),
        child: Scaffold(
          backgroundColor: WrC.bg2,
          body: SafeArea(
            top: false,
            // [버그수정 — "21일 걸어보기 중 수호자 탭으로 가면 다음 버튼이 사라짐"]
            // Tour21Screen 오버레이를 Shell의 SafeArea 안쪽에서 Stack으로 감싸
            // IndexedStack(탭 내용)보다 위에 그린다. 이렇게 하면 투어 스텝이
            // requestTab()으로 실제 탭을 바꿔도(= IndexedStack이 다른 탭으로
            // 전환돼도) 이 오버레이 자체는 Shell 레벨에 머물러 있으므로 계속
            // 보인다 — 더 이상 MainRoomScreen(탭 0번) 안에 갇혀 있지 않다.
            // onEnd 콜백은 원래 main_room_screen.dart에 있던 로직(목표 자동
            // 설정 + 완료 토스트)을 그대로 옮겨왔다(상세 사유는 git diff 주석/
            // wishroom_provider.dart startTour21 주석 참고).
            child: Stack(
              children: [
            // [v2.1 §14.3 "탭 숨김·재개"/"소원방이 화면 밖으로 나가면"] IndexedStack은
            // 비활성 탭도 트리에 계속 살려두므로, 브라우저 탭 전환(RoomScene의
            // didChangeAppLifecycleState)만으로는 "내 소원방"이 아닌 다른 탭(탐색·
            // 꾸미기 등)으로 전환됐을 때 RoomScene의 반복 애니메이션이 보이지 않는
            // 곳에서도 계속 틱(tick)하는 누락이 있었다. Flutter 표준 TickerMode로
            // 비활성 탭의 모든 AnimationController(TickerProviderStateMixin 기반,
            // RoomScene 포함)를 muted 처리한다 — stop()과 달리 값·위상이 보존되므로
            // 돌아왔을 때 순간이동 없이 그 자리에서 이어서 재생된다(§14.3 "긴 비활성
            // 시간 뒤 파티클 순간이동 방지"). 앱(Android/iOS) 빌드에도 동일하게
            // 적용되며 부작용 없이 배경 탭의 불필요한 렌더 비용만 줄어든다.
                IndexedStack(
                  index: _index,
                  children: [
                    for (var i = 0; i < _tabs.length; i++)
                      TickerMode(enabled: i == _index, child: _tabs[i]),
                  ],
                ),
                if (context.watch<WishRoomProvider>().tour21Active)
                  Positioned.fill(
                    key: const ValueKey('tour21'),
                    child: WrCanvasScaler(
                      contentHeight: 820,
                      child: Tour21Screen(
                        replay: context.read<WishRoomProvider>().tour21Replay,
                        onEnd: (remind) {
                          final provider = context.read<WishRoomProvider>();
                          provider.endTour21();
                          // [버그수정 — 실기기 재현 "진짜 첫 기도 올리러 가기" 클릭 시
                          // 상점 화면이 나옴] 14일째 스텝(doAction: '@shop')이
                          // requestTab(3)으로 셸의 _index를 상점 탭(3)으로 바꿔
                          // 놓고, 투어는 그 위에 오버레이로만 떠 있다가 21일째/완료
                          // 연출까지 그대로 진행된다. 끝까지 아무도 _index를 되돌리지
                          // 않으므로, 오버레이가 꺼지는 순간(endTour21 → tour21Active
                          // false) IndexedStack이 그대로 드러내는 건 투어 중 마지막으로
                          // 이동했던 탭(상점)이었다 — 투어 종료 시 반드시 0번(내 소원방
                          // 홈) 탭으로 되돌린다.
                          if (_index != 0) setState(() => _index = 0);
                          final r = provider.room;
                          if (r != null && r.goal == null) {
                            unawaited(
                              provider
                                  .editWish(r.id, mode: 'goal', goalDays: 21)
                                  .catchError((_) => false),
                            );
                          }
                          showTour21EndToast(context);
                        },
                      ),
                    ),
                  ),
              ],
            ),
          ),
          extendBody: true,
          bottomNavigationBar: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, WrC.bg2],
                stops: const [0, .45],
              ),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 14, 8, 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    // [QA 14건 — #13] "神 귀인지도" 홈 탭을 맨 오른쪽 → 맨 왼쪽으로
                    // 이동(wr_bottom_nav.dart의 wrBottomNavBar()와 동일 수정 —
                    // 파일 상단 주석대로 "1바이트도 다르지 않게" 유지하기 위해
                    // 여기도 같은 자리로 옮긴다). 동작(wrExitHome)은 그대로.
                    SizedBox(
                      width: WrSize.navItemW,
                      height: 48,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => wrExitHome(context),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // [v5 S2] 매핑표 "神 귀인지도" — app3/shell.jsx
                              // nav-home 버튼("神" 글리프)과 동일하게 교체.
                              Text(
                                '神',
                                style: TextStyle(
                                  fontSize: 17,
                                  color: WrC.muted,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '귀인지도',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: WrC.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    for (var i = 0; i < _tabs.length; i++)
                      // [v5 S2] 매핑표 00-C "하단바 탭: 🔒 + 흐림 · 누르면 안내 시트
                      // … (화면 이동 안 함)" — lock key가 있고 room.isFeatureUnlocked()가
                      // false면 탭을 눌러도 _index를 바꾸지 않고 최소 안내 시트만 띄운다.
                      // (정식 GuideSheet3/진행 막대 포팅은 Todo #4에서 이어감)
                      Consumer<WishRoomProvider>(
                        builder: (context, p, __) {
                          final key = _labels[i].$3;
                          final tabId = _labels[i].$4;
                          final unlocked =
                              key == null ||
                              (p.room != null && p.room!.isFeatureUnlocked(key));
                          final locked = !unlocked;
                          // [v5 S2] 매핑표 "새로 열린 표시 — 열린 탭에 N 배지 → 그 탭을
                          // 처음 들어가면 사라짐" — app3/shell.jsx
                          // `fresh = k && v.open(k) && !(v.visited||[]).includes(id)` 1:1.
                          // home/vault처럼 lock key가 없는 탭은 원본에서도 fresh 대상이
                          // 아니다(k가 null이면 항상 false).
                          final fresh = key != null &&
                              unlocked &&
                              !GuidePrefs.I.visitedTab(tabId);
                          return SizedBox(
                            width: WrSize.navItemW,
                            height: 48,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                if (locked) {
                                  _showLockHintSheet(context, key);
                                  return;
                                }
                                setState(() => _index = i);
                                GuidePrefs.I.markTabVisited(tabId);
                              },
                              child: Center(
                                child: AnimatedScale(
                                  scale: i == _index ? 1.1 : 1,
                                  duration: const Duration(milliseconds: 500),
                                  curve: const Cubic(.34, 1.56, .64, 1),
                                  child: Opacity(
                                    opacity: locked ? .4 : 1,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Stack(
                                          clipBehavior: Clip.none,
                                          children: [
                                            Text(
                                              locked ? '🔒' : _labels[i].$1,
                                              style: TextStyle(
                                                fontSize: 17,
                                                color: i == _index
                                                    ? WrC.glow
                                                    : WrC.muted,
                                              ),
                                            ),
                                            if (fresh)
                                              Positioned(
                                                right: -6,
                                                top: -3,
                                                child: Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                                  decoration: BoxDecoration(color: WrC.blossom, borderRadius: BorderRadius.circular(8)),
                                                  child: const Text('N', style: TextStyle(fontSize: 9, color: Colors.white)),
                                                ),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          _labels[i].$2,
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: i == _index
                                                ? WrC.fg
                                                : WrC.muted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// [대표님 판정 — "잠김 안내는 한 가지 모양으로"] 하단 탭 · ⋯ 메뉴 · 상점
  /// 세 곳 모두 `showGuide3LockSheet()` 하나만 쓰도록 통일 — 이 셸의 옛
  /// 전용 ad-hoc 시트(🔒 이모지 + 문구 + 버튼만, 그림·진행막대 없음)는
  /// 삭제했다. 상점 탭은 기존과 동일하게 'decor'→'shop' 리매핑을 유지.
  void _showLockHintSheet(BuildContext context, String? key) {
    if (key == null) return;
    final room = context.read<WishRoomProvider>().room;
    final unlockKey = key == 'decor' ? 'shop' : key;
    final guideKey = key == 'guardian'
        ? 'guardians'
        : (key == 'decor' ? 'shop' : key);
    final unlockDay = (WrCatalog.I.raw['UNLOCK'] as Map)[unlockKey] as int? ?? 0;
    final dayN = room?.dayN ?? 1;
    final left = math.max(1, unlockDay - dayN);
    final item = kGuide3[guideKey];
    if (item == null) return;
    showGuide3LockSheet(
      context,
      item: item,
      lock: Guide3Lock(day: unlockDay, left: left, dayN: dayN),
    );
  }
}
