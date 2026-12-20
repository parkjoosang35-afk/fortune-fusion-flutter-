// SCR-07 타인의 소원방 `/explore/:id` — docs/SCREENS.md §SCR-07 · app2/screens-b2.jsx › OtherRoom() 1:1 이식
// 방 장면(RoomScene, entering 카메라인) + TopBar(제목/⋯) + 상단 칩(❤·💬·福 + ◉방만보기)
// + 응원 메시지 한 줄 티커(4.5s 순환) + 하단 도크(한 줄 소원 + 둥근 ❤응원버튼66px + 복주머니/메시지 알약)
// + 소원 탭 → 전문 펼침 카드 + 시트 3종(메시지/복주머니/더보기 신고·차단)
import 'dart:async';
import 'package:flutter/material.dart' hide Visibility;
import 'package:provider/provider.dart';
import '../../application/wishroom_provider.dart';
import '../../data/models.dart';
import '../../data/wr_catalog.dart';
import '../../core/theme/wr_theme.dart';
import '../../core/wr_canvas.dart';
import '../../core/fx/wr_fx.dart';
import '../room/room_scene.dart';
import '../room/room_visual.dart';
import '../../core/wr_nav_pill.dart';
import '../../core/wr_toast.dart';
import '../../../../core/widgets/sized_asset_image.dart';

class OtherRoomScreen extends StatefulWidget {
  const OtherRoomScreen({super.key, required this.roomId});
  final String roomId;
  @override
  State<OtherRoomScreen> createState() => _OtherRoomScreenState();
}

class _OtherRoomScreenState extends State<OtherRoomScreen> {
  bool _peek = false; // ◉ 방만 보기
  bool _wishOpen = false; // 소원 전문 펼침
  int _tick = 0; // 응원 메시지 티커
  Timer? _tickTimer;
  final List<_FxEntry> _fx = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => context.read<WishRoomProvider>().loadViewedRoom(widget.roomId),
    );
    _tickTimer = Timer.periodic(const Duration(milliseconds: 4500), (_) {
      if (mounted) setState(() => _tick++);
    });
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    super.dispose();
  }

  void _addFx(Widget w, {int life = 2800}) {
    final key = UniqueKey();
    setState(() => _fx.add(_FxEntry(key, w)));
    Timer(Duration(milliseconds: life), () {
      if (mounted) setState(() => _fx.removeWhere((e) => e.key == key));
    });
  }

  // [전수검수 2026-10-12 — 중복 POST 방지] 응원/메시지/선물 버튼의
  // in-flight 가드. supportedToday 갱신이 서버 왕복보다 늦는 창에서
  // 더블탭하면 요청이 이중으로 나갈 수 있다(서버가 유니크 제약·멱등으로
  // 보호하는 부분도 있지만, 불필요한 요청과 토스트 중복을 막는다).
  bool _actionBusy = false;

  Future<void> _cheer() async {
    if (_actionBusy) return;
    _actionBusy = true;
    try {
      final p = context.read<WishRoomProvider>();
      final reward = await p.support(widget.roomId);
      if (!mounted) return;
      if (p.lastError != null) {
        WrToast.show(context, p.lastError!.message);
        return;
      }
      await p.loadViewedRoom(widget.roomId);
      if (!mounted) return;
      _addFx(
        Stack(
          children: [
            const WrHearts(x: 330, y: 500, n: 14),
            const WrBurst(
              x: 204,
              y: 260,
              n: 14,
              color: Color(0xFFFF9AB8),
              spread: 110,
            ),
          ],
        ),
      );
      if (reward != null) {
        WrToast.show(context, '응원 ${reward['at']}회 · ${reward['reward']}');
      }
    } finally {
      _actionBusy = false;
    }
  }

  Future<void> _sendMessage(String text) async {
    if (_actionBusy) return;
    _actionBusy = true;
    try {
      final p = context.read<WishRoomProvider>();
      final ok = await p.postComment(widget.roomId, text);
      if (!mounted) return;
      if (ok) {
        _addFx(
          const WrBurst(
            x: 204,
            y: 230,
            n: 14,
            glyph: '🌸',
            spread: 130,
            color: Color(0xFFF7A9C4),
          ),
        );
        WrToast.show(context, '응원 메시지가 전해졌어요');
      } else if (p.lastError != null) {
        WrToast.show(context, p.lastError!.message);
      }
    } finally {
      _actionBusy = false;
    }
  }

  Future<void> _gift(int amount) async {
    if (_actionBusy) return;
    _actionBusy = true;
    try {
      final p = context.read<WishRoomProvider>();
      final ok = await p.gift(widget.roomId, amount);
      if (!mounted) return;
      if (ok) {
        await p.loadViewedRoom(widget.roomId);
        if (!mounted) return;
        _addFx(
          const WrBurst(
            x: 204,
            y: 260,
            n: 22,
            glyph: '🧧',
            spread: 150,
            dur: 1600,
          ),
          life: 2600,
        );
        WrToast.show(context, '복주머니 $amount개가 닿았어요');
      } else if (p.lastError != null) {
        WrToast.show(context, p.lastError!.message);
      }
    } finally {
      _actionBusy = false;
    }
  }

  Future<void> _report({String? commentId}) async {
    final p = context.read<WishRoomProvider>();
    final ok = await p.report(
      roomId: commentId == null ? widget.roomId : null,
      commentId: commentId,
    );
    if (!mounted) return;
    WrToast.show(context, ok ? '신고가 접수되어 숨겨졌어요 · 24시간 안에 살펴볼게요' : '신고에 실패했어요');
    if (ok && commentId == null) Navigator.of(context).maybePop();
  }

  Future<void> _block(String ownerId) async {
    final p = context.read<WishRoomProvider>();
    final ok = await p.block(ownerId);
    if (!mounted) return;
    WrToast.show(context, ok ? '이 분과는 서로 보이지 않아요' : '차단에 실패했어요');
    if (ok) Navigator.of(context).maybePop();
  }

  void _openSheet(Widget Function(BuildContext) builder) {
    // [버그수정 — 실기기 재현 "방문 여쭤보기/복주머니 보내기 버튼이 안드로이드
    // 하단 제스처 바에 가려 잘림"] 이 화면의 4개 시트(응원 한마디·복주머니
    // 보내기·방문 여쭤보기·⋯ 더보기)는 각자 Container(decoration: WrDeco.sheet)를
    // 바로 반환할 뿐 SafeArea로 감싸지 않았다 — 같은 모듈의 guardian_detail_sheet.dart
    // (line 326, `return SafeArea(child: ...)`)와 달리 하단 안전영역(제스처 네비게이션
    // 바 높이)을 계산에 넣지 않아, 시트 맨 아래 CTA 버튼이 그 영역 뒤로 깔렸다.
    // 4곳을 각각 고치는 대신 공용 오프너(_openSheet) 한 곳에서 모든 호출자의
    // builder 결과를 SafeArea(top:false)로 감싸 한 번에, 빠짐없이 고친다.
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(top: false, child: builder(ctx)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: wrThemeData(),
      child: Scaffold(
        // [배경 가장자리 색 일치 — bottomDock 수정과 함께] 배경 레이어에 SafeArea를
        // 추가해 레터박스(캔버스 밖 여백)가 생길 수 있는데, 그 여백은 이 색으로
        // 채워진다. 순수 검정(#000000)은 방 아트 가장자리(실측 평균 #220d0f,
        // 짙은 적갈/보랏빛)와 눈에 띄게 달라 이음새가 보인다. 다른 모든
        // wishroom 화면이 쓰는 WrC.bg2(#12060e, 방 아트와 근접)로 통일한다.
        // [버그수정 — 사용자 지시 "화면이 꽉 안 차고 빈 공간이 보임"] 위 주석이
        // 이미 WrC.bg2를 쓰라고 명시하는데도 2026-12-06 "전체 배경색 통일"
        // 커밋(86afb17f)이 실제 코드만 AppBackground.base(전역 네이비)로
        // 바꿔놓아 주석-코드 불일치가 생겼었다 — main_room_screen.dart
        // _WelcomeScreen과 동일한 근본 원인·동일한 수정으로 원복한다.
        backgroundColor: WrC.bg2,
        body: Consumer<WishRoomProvider>(
          builder: (context, p, __) {
            final room = p.viewedRoom;
            if (room == null || room.id != widget.roomId) {
              return const Center(
                child: CircularProgressIndicator(color: Color(0xFFF5CF6A)),
              );
            }
            final comments = p.viewedComments;
            final cat = WrCatalog.I;
            final wc = cat.wishColors
                .where((c) => c['id'] == room.wishColor)
                .toList();
            final W = wc.isNotEmpty ? wc.first : null;
            final pp = cat.papers.where((x) => x['id'] == room.paper).toList();
            final paper = pp.isNotEmpty ? pp.first : cat.papers.first;

            return GestureDetector(
              onTap: _peek ? () => setState(() => _peek = false) : null,
              child: Stack(
                children: [
                  // [레터박스 띠 전용 배경 — 사용자 지시 v2, main_room_screen과 동일 패턴]
                  // 방문하는 남의 방 테마(free/god/buddha/shaman)를 그대로 쓰므로 여기도
                  // 레터박스가 생기면 테마별 아트와 Scaffold 배경색(bg2) 사이 이음새가
                  // 보인다. [v1 폐기] 캔버스 "뒤"에 통째로 깔던 방식은 390×844(레터박스가
                  // 전혀 없어야 하는 기준 비율)에서도 golden diff가 재현돼 폐기했다
                  // (room_visual.dart 상단 주석 참고) — RoomBackdrop이 내부적으로
                  // ClipPath(evenOdd)로 캔버스 rect를 도려내고 그 바깥(띠)에만 그리므로,
                  // 아래 WrCanvasScaler(contentHeight 없음=기본 844, mode 없음=기본 fit)와
                  // **반드시 같은 제약·같은 contentHeight/mode**를 공유해야 한다 — 그래서
                  // SafeArea 안쪽, WrCanvasScaler 바로 앞으로 옮겼다.
                  Positioned.fill(
                    child: SafeArea(
                      child: Stack(
                        children: [
                          RoomBackdrop(imageAsset: RoomVisual.imageFor(room)),
                          WrCanvasScaler(
                            child: RoomScene(
                              room: room,
                              items: p.items,
                              entering: true,
                              charGlow: _fx.isNotEmpty,
                              fx: _fx.map((e) => e.widget).toList(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (!_peek)
                    SafeArea(
                      child: WrCanvasScaler(
                        child: Stack(
                          children: [
                            // TopBar — app2/screens-b2.jsx › OtherRoom() TopBar(title=...) nav 기본값
                            // true로 NavPill(뒤로가기+귀인지도 홈)이 온다. [버그수정 — 전수감사] 기존엔
                            // 단순 뒤로가기 아이콘만 있고 "귀인지도 홈" 버튼이 없었다.
                            Positioned(
                              top: 52,
                              left: 14,
                              child: WrNavPill(
                                onBack: () => Navigator.of(context).maybePop(),
                                onExitHome: () => wrExitHome(context),
                              ),
                            ),
                            // app2/fx2.jsx › TopBar() 제목은 left:104,right:104(화면폭 기준 중앙정렬)
                            // 고정값이다. [버그수정 — 전수감사] 기존엔 left:80,right:60이라 NavPill
                            // 폭에 끌려가 중앙에서 벗어나 있었다.
                            Positioned(
                              top: 58,
                              left: 104,
                              right: 104,
                              child: Column(
                                children: [
                                  Text(
                                    '${room.owner}님의 소원방',
                                    style: WrF.display(16),
                                    textAlign: TextAlign.center,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    'Lv.${room.level} ${room.levelName}',
                                    style: WrF.body(10.5, color: WrC.muted),
                                  ),
                                ],
                              ),
                            ),
                            Positioned(
                              top: 52,
                              right: 14,
                              child: GestureDetector(
                                onTap: () => _openMoreSheet(room),
                                child: Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: WrC.glass,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.more_horiz,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                            // 상단 칩: 응원·메시지·복 + 방만 보기
                            // [버그수정 — 반응형 화면 규격 통일 작업 중 실제 테스트로 발견]
                            // 기존엔 통계 뱃지(❤·💬·福)를 고정 크기로 두고 Spacer()가 남는
                            // 공간을 모두 흡수해 "방만 보기" 버튼을 오른쪽 끝에 붙였는데,
                            // 시스템 글자 확대 2.0배 조합에서 뱃지 자체 폭이 좁은 화면
                            // 가용폭(362px)의 83%(299.8px)까지 불어나 Row 전체가 오른쪽으로
                            // 121px 넘쳤다(RenderFlex overflowed). Spacer를 지우는 대신
                            // 뱃지를 Expanded(=Spacer가 차지하던 "남는 공간" 영역 그대로)
                            // 로 감싸고 그 안에서 Align(좌측 정렬)+FittedBox(scaleDown)로
                            // 배치하면, 평소(뱃지가 영역보다 작을 때)엔 기존과 완전히
                            // 동일한 위치로 렌더되고, 넘칠 때만 비율대로 축소돼 더 이상
                            // 넘치지 않는다("방만 보기" 버튼은 항상 오른쪽 끝 고정).
                            Positioned(
                              left: 14,
                              right: 14,
                              top: 104,
                              child: Row(
                                children: [
                                  if (room.visibility == Visibility.LINK)
                                    Container(
                                      margin: const EdgeInsets.only(right: 6),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: WrC.glass,
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                      child: Text(
                                        '🔗 초대받은 방',
                                        style: WrF.body(
                                          11,
                                          w: FontWeight.w700,
                                          color: const Color(0xFFFFE08A),
                                        ),
                                      ),
                                    ),
                                  Expanded(
                                    child: Align(
                                      alignment: Alignment.centerLeft,
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 11,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: WrC.glass,
                                            borderRadius: BorderRadius.circular(
                                              999,
                                            ),
                                            border: Border.all(color: WrC.line),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                '❤ ${room.supportCount}',
                                                style: WrF.body(
                                                  11.5,
                                                  w: FontWeight.w700,
                                                  color: WrC.blossom2,
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                              Text(
                                                '💬 ${comments.length}',
                                                style: WrF.body(
                                                  11.5,
                                                  w: FontWeight.w700,
                                                  color: WrC.fg,
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                              Text(
                                                '福 ${room.pouchReceived}',
                                                style: WrF.body(
                                                  11.5,
                                                  w: FontWeight.w700,
                                                  color: WrC.glow,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: () => setState(() => _peek = true),
                                    child: Container(
                                      padding: const EdgeInsets.fromLTRB(
                                        11,
                                        5,
                                        7,
                                        5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: WrC.glass,
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                        border: Border.all(color: WrC.line),
                                      ),
                                      child: Text(
                                        '◉ 방만 보기',
                                        style: WrF.body(
                                          11.5,
                                          w: FontWeight.w700,
                                          color: WrC.fg,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // 응원 메시지 한 줄 티커
                            if (comments.isNotEmpty)
                              Positioned(
                                right: 14,
                                top: 140,
                                width: 210,
                                child: GestureDetector(
                                  onTap: () =>
                                      _openMessageSheet(room, comments),
                                  child: Container(
                                    key: ValueKey(
                                      '${comments[_tick % comments.length].id}_$_tick',
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0x991E0C18),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(color: WrC.line),
                                    ),
                                    child: RichText(
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      text: TextSpan(
                                        children: [
                                          TextSpan(
                                            text:
                                                '${comments[_tick % comments.length].author} ',
                                            style: WrF.body(
                                              10.5,
                                              w: FontWeight.w700,
                                              color: WrC.blossom2,
                                            ),
                                          ),
                                          TextSpan(
                                            text:
                                                '· ${comments[_tick % comments.length].text}',
                                            style: WrF.body(
                                              11.5,
                                              color: WrC.fg,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            // 하단 도크
                            // [버그수정 — 반응형 화면 규격 통일 작업 중 실제 테스트로 발견]
                            // 복주머니/응원 메시지 두 알약 버튼 Row가 고정 크기 Row(children:[...])
                            // 라 시스템 글자 확대 2.5배 조합에서 가로 366px 폭을 넘겨 오른쪽으로
                            // 넘쳤다(RenderFlex overflowed). SingleChildScrollView로 감싸
                            // 넘칠 때만 가로 스크롤이 가능하게 한다(두 버튼의 탭 영역·간격·
                            // 디자인은 그대로 유지, 평소 폭에는 영향 없음).
                            Positioned(
                              left: 12,
                              right: 12,
                              bottom: 30,
                              child: Column(
                                children: [
                                  SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: Row(
                                      children: [
                                        GestureDetector(
                                          onTap: () => _openGiftSheet(room),
                                          child: Container(
                                            padding: const EdgeInsets.fromLTRB(
                                              7,
                                              6,
                                              12,
                                              6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: WrC.glass,
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                              border: Border.all(
                                                color: const Color(0x80F5CF6A),
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                SizedAssetImage(
                                                  path:
                                                      'assets/wishroom/items/pouch.png',
                                                  width: 18,
                                                  height: 18,
                                                ),
                                                const SizedBox(width: 5),
                                                Text(
                                                  '복주머니',
                                                  style: WrF.body(
                                                    12,
                                                    w: FontWeight.w700,
                                                    color: WrC.fg,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        GestureDetector(
                                          onTap: () =>
                                              _openMessageSheet(room, comments),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: WrC.glass,
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                              border: Border.all(
                                                color: WrC.line,
                                              ),
                                            ),
                                            child: Text(
                                              '💬 응원 메시지',
                                              style: WrF.body(
                                                12,
                                                w: FontWeight.w700,
                                                color: WrC.fg,
                                              ),
                                            ),
                                          ),
                                        ),
                                        if (!room.isMine) ...[
                                          const SizedBox(width: 6),
                                          // [S3 신규] app3/visit.jsx Visit3 "☾ 수호자 보내기" — 다른 분의 방에
                                          // 내 수호자를 보내 대신 빌게 한다(무료, 하루 1곳, 같은 방 주 1번).
                                          GestureDetector(
                                            onTap: () => _openVisitSheet(room),
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 12,
                                                    vertical: 6,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: WrC.glass,
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                                border: Border.all(
                                                  color: const Color(
                                                    0x80F2628F,
                                                  ),
                                                ),
                                              ),
                                              child: Text(
                                                '☾ 수호자 보내기',
                                                style: WrF.body(
                                                  12,
                                                  w: FontWeight.w700,
                                                  color: WrC.fg,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      Expanded(
                                        child: GestureDetector(
                                          onTap: () =>
                                              setState(() => _wishOpen = true),
                                          child: Container(
                                            height: 58,
                                            padding: const EdgeInsets.fromLTRB(
                                              8,
                                              0,
                                              10,
                                              0,
                                            ),
                                            decoration: BoxDecoration(
                                              gradient: LinearGradient(
                                                begin: Alignment.topCenter,
                                                end: Alignment.bottomCenter,
                                                colors: [
                                                  _paperColor(
                                                    paper,
                                                    0,
                                                  ).withValues(alpha: .93),
                                                  _paperColor(
                                                    paper,
                                                    1,
                                                  ).withValues(alpha: .93),
                                                ],
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                              boxShadow: [
                                                BoxShadow(
                                                  color:
                                                      (W != null
                                                              ? _hex(
                                                                  W['color']
                                                                      as String,
                                                                )
                                                              : const Color(
                                                                  0xFFFFDCB4,
                                                                ))
                                                          .withValues(
                                                            alpha: .53,
                                                          ),
                                                  blurRadius: 16,
                                                ),
                                                const BoxShadow(
                                                  color: Colors.black38,
                                                  blurRadius: 16,
                                                  offset: Offset(0, 6),
                                                ),
                                              ],
                                            ),
                                            child: Row(
                                              children: [
                                                Container(
                                                  width: 30,
                                                  height: 30,
                                                  alignment: Alignment.center,
                                                  decoration: BoxDecoration(
                                                    color: W != null
                                                        ? _hex(
                                                            W['deep'] as String,
                                                          )
                                                        : const Color(
                                                            0xFFC94A3B,
                                                          ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          6,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    W != null
                                                        ? W['hanja'] as String
                                                        : '願',
                                                    style: const TextStyle(
                                                      fontFamily: 'NotoSerifKR',
                                                      fontWeight:
                                                          FontWeight.w900,
                                                      fontSize: 16,
                                                      color: Color(0xFFFFF9E8),
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 9),
                                                // [버그수정 — 반응형 화면 규격 통일 작업 중 실제 테스트로 발견]
                                                // 소원 도크는 높이 58px 고정 슬림 바라, 라벨+소원 한 줄
                                                // 2줄 텍스트가 시스템 글자 확대 2.0배 조합에서 9px씩
                                                // 세로로 넘쳤다(RenderFlex overflowed). main_room_screen.dart
                                                // 동일 도크의 기존 수정과 같은 패턴으로 FittedBox로 감싸
                                                // 공간이 부족할 때만 내용을 비율대로 축소한다(평소 크기엔
                                                // 영향 없음).
                                                Expanded(
                                                  child: FittedBox(
                                                    fit: BoxFit.scaleDown,
                                                    alignment:
                                                        Alignment.centerLeft,
                                                    child: Column(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        Text(
                                                          '${room.region} · ${room.daysLit}일째 밝히는 중${W != null ? ' · ${W['label']}' : ''}',
                                                          style: TextStyle(
                                                            fontFamily:
                                                                'Pretendard',
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            fontSize: 10,
                                                            color:
                                                                _paperInk(
                                                                  paper,
                                                                ).withValues(
                                                                  alpha: .6,
                                                                ),
                                                          ),
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                        ),
                                                        const SizedBox(
                                                          height: 2,
                                                        ),
                                                        Text(
                                                          room.text,
                                                          style: TextStyle(
                                                            fontFamily:
                                                                'Pretendard',
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            fontSize: 13.5,
                                                            color: _paperInk(
                                                              paper,
                                                            ),
                                                            height: 1.35,
                                                          ),
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                                Text(
                                                  '▲',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    color: _paperInk(
                                                      paper,
                                                    ).withValues(alpha: .5),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      GestureDetector(
                                        onTap: room.supportedToday
                                            ? null
                                            : _cheer,
                                        child: Container(
                                          width: 66,
                                          height: 66,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            gradient: SweepGradient(
                                              colors: room.supportedToday
                                                  ? const [
                                                      Color(0xFFFF8FB1),
                                                      Color(0xFFFF8FB1),
                                                    ]
                                                  : const [
                                                      Color(0x33FFFFFF),
                                                      Color(0x33FFFFFF),
                                                    ],
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: const Color(0xFFF2628F)
                                                    .withValues(
                                                      alpha: room.supportedToday
                                                          ? .4
                                                          : .6,
                                                    ),
                                                blurRadius: room.supportedToday
                                                    ? 14
                                                    : 22,
                                              ),
                                            ],
                                          ),
                                          padding: const EdgeInsets.all(4),
                                          child: Container(
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              gradient: LinearGradient(
                                                begin: Alignment.topCenter,
                                                end: Alignment.bottomCenter,
                                                colors: room.supportedToday
                                                    ? const [
                                                        Color(0xFF4A2238),
                                                        Color(0xFF2A1020),
                                                      ]
                                                    : const [
                                                        Color(0xFFFF9CBC),
                                                        Color(0xFFF2628F),
                                                      ],
                                              ),
                                            ),
                                            // [버그수정 — 반응형 화면 규격 통일 작업 중 실제 테스트로 발견]
                                            // 지름 66px(안쪽 패딩 4px 제외 시 58x58) 고정 원형 버튼인데
                                            // 내부 아이콘+라벨 2줄 Column이 시스템 글자 확대 2.0배 조합에서
                                            // 39px씩 세로로 넘쳤다(RenderFlex overflowed). main_room_screen.dart의
                                            // 동일한 정성/응원 버튼에 이미 적용된 FittedBox 패턴을 그대로
                                            // 적용해 공간이 부족할 때만 내용을 비율대로 축소한다(평소
                                            // 크기·아이콘·라벨·색상에는 영향 없음).
                                            child: FittedBox(
                                              fit: BoxFit.scaleDown,
                                              child: Column(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  Text(
                                                    '❤',
                                                    style: TextStyle(
                                                      fontSize: 20,
                                                      height: 1,
                                                      color: room.supportedToday
                                                          ? const Color(
                                                              0xFFFF8FB1,
                                                            )
                                                          : Colors.white,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 3),
                                                  Text(
                                                    room.supportedToday
                                                        ? '응원함'
                                                        : '응원하기',
                                                    style: WrF.body(
                                                      9.5,
                                                      w: FontWeight.w800,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (_peek)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 60,
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: WrC.glass,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '화면을 누르면 돌아와요',
                            style: WrF.body(
                              12,
                              w: FontWeight.w700,
                              color: WrC.fg,
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (_wishOpen) _wishOpenCard(room, W, paper),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Color _paperColor(Map<String, dynamic> paper, int i) =>
      _hex((paper['bg'] as List)[i] as String);
  Color _paperInk(Map<String, dynamic> paper) => _hex(paper['ink'] as String);

  Widget _wishOpenCard(
    WishRoom room,
    Map<String, dynamic>? W,
    Map<String, dynamic> paper,
  ) {
    return Stack(
      children: [
        GestureDetector(
          onTap: () => setState(() => _wishOpen = false),
          child: Container(color: Colors.black54),
        ),
        Positioned(
          left: 14,
          right: 14,
          bottom: 40,
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [_paperColor(paper, 0), _paperColor(paper, 1)],
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color:
                      (W != null
                              ? _hex(W['color'] as String)
                              : Colors.transparent)
                          .withValues(alpha: .33),
                  blurRadius: 30,
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: W != null
                            ? _hex(W['deep'] as String)
                            : const Color(0xFFC94A3B),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        W != null ? W['hanja'] as String : '願',
                        style: const TextStyle(
                          fontFamily: 'NotoSerifKR',
                          fontWeight: FontWeight.w900,
                          fontSize: 18,
                          color: Color(0xFFFFF9E8),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${room.owner}님 · ${room.region} · ${room.daysLit}일째',
                            style: TextStyle(
                              fontFamily: 'Pretendard',
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                              color: _paperInk(paper).withValues(alpha: .6),
                            ),
                          ),
                          Text(
                            W != null ? '${W['label']}의 소원' : '',
                            style: TextStyle(
                              fontFamily: 'Pretendard',
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                              color: W != null
                                  ? _hex(W['deep'] as String)
                                  : _paperInk(paper),
                            ),
                          ),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: () => setState(() => _wishOpen = false),
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: .08),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.close,
                          size: 16,
                          color: _paperInk(paper),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 150),
                  child: SingleChildScrollView(
                    child: Text(
                      room.text,
                      style: TextStyle(
                        fontFamily: 'Pretendard',
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                        height: 1.7,
                        color: _paperInk(paper),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 44,
                        child: ElevatedButton(
                          onPressed: () {
                            setState(() => _wishOpen = false);
                            _openMessageSheet(
                              room,
                              context.read<WishRoomProvider>().viewedComments,
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: WrC.darkBtn,
                          ),
                          child: const Text(
                            '💬 한 마디',
                            style: TextStyle(color: Colors.white, fontSize: 13),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SizedBox(
                        height: 44,
                        child: ElevatedButton(
                          onPressed: room.supportedToday
                              ? null
                              : () {
                                  setState(() => _wishOpen = false);
                                  _cheer();
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: WrC.blossom,
                            disabledBackgroundColor: WrC.blossom.withValues(
                              alpha: .3,
                            ),
                          ),
                          child: Text(
                            room.supportedToday ? '❤ 응원했어요' : '❤ 응원하기',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _openMessageSheet(WishRoom room, List<WrComment> comments) {
    final ctrl = TextEditingController();
    _openSheet(
      (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(sheetCtx).viewInsets.bottom,
          ),
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(sheetCtx).size.height * .8,
            ),
            decoration: WrDeco.sheet,
            padding: WrSize.sheetHeaderPad,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'SUPPORT MESSAGE',
                          style: WrF.mono(color: WrC.blossom2),
                        ),
                        const SizedBox(height: 6),
                        Text('응원 한 마디', style: WrF.display(20)),
                      ],
                    ),
                    Positioned(
                      right: 0,
                      top: 0,
                      child: IconButton(
                        onPressed: () => Navigator.of(sheetCtx).pop(),
                        icon: const Icon(Icons.close, color: WrC.fg, size: 18),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 20),
                      child: Column(
                        children: [
                          Container(
                            decoration: WrDeco.card,
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              children: [
                                TextField(
                                  controller: ctrl,
                                  maxLength: 60,
                                  maxLines: 3,
                                  style: WrF.body(15, color: WrC.fg),
                                  decoration: const InputDecoration(
                                    hintText: '따뜻한 한 마디를 적어주세요',
                                    hintStyle: TextStyle(color: WrC.muted),
                                    border: InputBorder.none,
                                    counterText: '',
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: Text(
                              '${ctrl.text.length}/60',
                              style: WrF.mono(),
                            ),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            height: WrSize.btnH,
                            child: ElevatedButton(
                              onPressed: () {
                                if (ctrl.text.trim().isEmpty) return;
                                Navigator.of(sheetCtx).pop();
                                _sendMessage(ctrl.text.trim());
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: WrC.blossom,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              child: const Text(
                                '전하기',
                                style: TextStyle(color: Colors.white),
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              '도착한 마음 ${comments.length}',
                              style: WrF.display(14),
                            ),
                          ),
                          for (final c in comments)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          c.author,
                                          style: WrF.body(
                                            11,
                                            w: FontWeight.w700,
                                            color: WrC.blossom2,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          c.text,
                                          style: WrF.body(13.5, color: WrC.fg),
                                        ),
                                      ],
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () => _report(commentId: c.id),
                                    child: Text(
                                      '신고',
                                      style: WrF.body(11, color: WrC.muted),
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
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openGiftSheet(WishRoom room) {
    final me = context.read<WishRoomProvider>().me;
    int amt = 10;
    // [버그수정 — 반응형 화면 규격 통일 작업 중 실제 테스트로 발견]
    // 이 시트는 isScrollControlled:true로 열리지만 내부 Container가
    // ConstrainedBox/SingleChildScrollView 없이 Column(mainAxisSize:min)만
    // 써서, 좁은 화면 + 가입 7일 이내 안내문구(2줄)까지 더해지는 조합에서
    // 시트가 화면 전체 높이(568px)까지 커져도 내용이 다 안 들어가 세로로
    // 19px(@2.0)~94px(@2.5) 넘쳤다(RenderFlex overflowed). 다른 시트들과
    // 동일한 패턴으로 ConstrainedBox(85%)+SingleChildScrollView로 감싸
    // 공간이 부족할 때만 스크롤되게 한다(디자인·문구·버튼은 그대로 유지).
    _openSheet(
      (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) => ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetCtx).size.height * .85,
          ),
          child: SingleChildScrollView(
            child: Container(
              decoration: WrDeco.sheet,
              padding: WrSize.sheetHeaderPad,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'SEND POUCH',
                            style: WrF.mono(color: WrC.blossom2),
                          ),
                          const SizedBox(height: 6),
                          Text('복주머니 보내기', style: WrF.display(20)),
                        ],
                      ),
                      Positioned(
                        right: 0,
                        top: 0,
                        child: IconButton(
                          onPressed: () => Navigator.of(sheetCtx).pop(),
                          icon: const Icon(
                            Icons.close,
                            color: WrC.fg,
                            size: 18,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedAssetImage(
                    path: 'assets/wishroom/items/pouch.png',
                    width: 110,
                  ),
                  const SizedBox(height: 14),
                  // [반응형 화면 규격 통일 — 잘림 현상 수정] 금액 칩 4개를 고정 Row로 배치하면
                  // 좁은 화면(320px) + 글자 확대(1.3배) 조합에서 칩 폭의 합이 화면 폭을 넘어
                  // 오른쪽으로 38px 오버플로가 발생했다(RenderFlex overflowed). main_room_screen.dart/
                  // wallpaper_screen.dart에서 이미 쓰고 있는 공통 패턴대로 Wrap으로 바꿔 공간이
                  // 부족하면 다음 줄로 자연스럽게 넘어가게 한다(칩 모양·간격·동작은 그대로 유지).
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final v in [5, 10, 30, 50])
                        GestureDetector(
                          onTap: () => setSheetState(() => amt = v),
                          child: Container(
                            padding: WrSize.chipPad,
                            decoration: amt == v ? WrDeco.chipOn : WrDeco.chip,
                            child: Text(
                              '$v개',
                              style: WrF.body(
                                12,
                                w: FontWeight.w700,
                                color: amt == v ? Colors.white : WrC.fg,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '지금 ${me?.pouch ?? 0}개 가지고 있어요'
                    '${(me?.accountAgeDays ?? 999) < 7 ? '\n가입 7일 전까지는 하루 100개까지 · 오늘 ${me?.giftToday ?? 0}개 보냄' : ''}',
                    style: WrF.body(12.5, color: WrC.muted, height: 1.7),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: WrSize.btnH,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.of(sheetCtx).pop();
                        _gift(amt);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: WrC.glow,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Text(
                        '복주머니 $amt개 보내기',
                        style: const TextStyle(
                          color: Color(0xFF4A2A10),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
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

  // [S3 신규] app3/visit.jsx Visit3 send 모드 1:1 포팅 — 내 수호자 중 지금 바쁘지
  // 않은(내 방을 지키거나 다른 곳에 파견 중이지 않은) 하나를 골라 보낸다.
  Future<void> _sendVisit(WishRoom room, String guardian, bool anon) async {
    if (_actionBusy) return;
    _actionBusy = true;
    try {
      final p = context.read<WishRoomProvider>();
      final result = await p.dispatchGuardian(
        room.id,
        guardian: guardian,
        anon: anon,
      );
      if (!mounted) return;
      if (result != null) {
        final name = WrCatalog.I.charName(guardian);
        WrToast.show(
          context,
          result.ask
              ? '${room.owner}님께 방문을 여쭤봤어요 · 맞이하면 기도를 시작해요'
              : '$name이(가) 기도하러 갔어요 · 내일 돌아와요',
        );
      } else if (p.lastError != null) {
        WrToast.show(context, p.lastError!.message);
      }
    } finally {
      _actionBusy = false;
    }
  }

  void _openVisitSheet(WishRoom room) {
    final p = context.read<WishRoomProvider>();
    final me = p.me;
    if (me == null) return;
    // busy(c): 내 방(entrustNow)을 지키고 있거나 이미 다른 곳에 파견 중인 수호자.
    bool isBusy(String c) =>
        p.room?.entrustNow?.guardian == c ||
        p.room?.guardianAway?.guardian == c;
    final owned = me.ownedChars;
    final firstFree = owned.where((c) => !isBusy(c)).firstOrNull;
    String? selected = firstFree ?? (owned.isNotEmpty ? owned.first : null);
    bool anon = false;
    const policyText = {
      'off': '이 방은 조용히 빌고 싶어 해요',
      'ask': '받는 분께 여쭤봐요',
      'open': '바로 찾아가요',
    };
    _openSheet(
      (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) => ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetCtx).size.height * .85,
          ),
          child: SingleChildScrollView(
            child: Container(
              decoration: WrDeco.sheet,
              padding: WrSize.sheetHeaderPad,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'VISIT · ${policyText[room.visitPolicy] ?? '받는 분께 여쭤봐요'}',
                            style: WrF.mono(color: WrC.blossom2),
                          ),
                          const SizedBox(height: 6),
                          Text('누구를 보낼까요', style: WrF.display(20)),
                        ],
                      ),
                      Positioned(
                        right: 0,
                        top: 0,
                        child: IconButton(
                          onPressed: () => Navigator.of(sheetCtx).pop(),
                          icon: const Icon(
                            Icons.close,
                            color: WrC.fg,
                            size: 18,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '"${room.text}"',
                    style: WrF.body(12.5, color: WrC.muted, height: 1.5),
                  ),
                  const SizedBox(height: 12),
                  if (owned.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Text(
                        '아직 수호자가 없어요',
                        style: WrF.body(13, color: WrC.muted),
                      ),
                    )
                  else
                    GridView.count(
                      crossAxisCount: 3,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 7,
                      mainAxisSpacing: 7,
                      childAspectRatio: .78,
                      children: [
                        for (final c in owned)
                          Builder(
                            builder: (_) {
                              final busy = isBusy(c);
                              final name = WrCatalog.I.charName(c);
                              final on = selected == c && !busy;
                              return GestureDetector(
                                onTap: busy
                                    ? null
                                    : () => setSheetState(() => selected = c),
                                child: Opacity(
                                  opacity: busy ? .45 : 1,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 6,
                                      horizontal: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(16),
                                      color: on
                                          ? const Color(0x29F2628F)
                                          : WrC.card,
                                      border: Border.all(
                                        color: on
                                            ? WrC.blossom2
                                            : WrC.cardBorder,
                                      ),
                                    ),
                                    child: Column(
                                      children: [
                                        Expanded(
                                          child: SizedAssetImage(
                                            path: WrCatalog.I.charImage(
                                              c,
                                              room.theme,
                                            ),
                                            fit: BoxFit.contain,
                                            alignment: Alignment.bottomCenter,
                                            errorBuilder: (_, __, ___) =>
                                                const SizedBox.shrink(),
                                          ),
                                        ),
                                        Text(
                                          name,
                                          style: WrF.body(
                                            12.5,
                                            w: FontWeight.w700,
                                          ),
                                          textAlign: TextAlign.center,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        Text(
                                          busy ? '기도 중' : '보낼 수 있어요',
                                          style: WrF.body(
                                            10,
                                            color: busy
                                                ? WrC.muted
                                                : WrC.blossom2,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                      ],
                    ),
                  const SizedBox(height: 10),
                  GestureDetector(
                    onTap: () => setSheetState(() => anon = !anon),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: WrDeco.card,
                      child: Row(
                        children: [
                          Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: anon ? WrC.blossom2 : WrC.line,
                                width: 2,
                              ),
                              color: anon ? WrC.blossom2 : Colors.transparent,
                            ),
                            child: anon
                                ? const Icon(
                                    Icons.check,
                                    size: 14,
                                    color: Colors.white,
                                  )
                                : null,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '이름 없이 보내기',
                                  style: WrF.body(13, w: FontWeight.w700),
                                ),
                                Text(
                                  '지역 · 나이대도 숨겨요 · 답례는 받지 않아요',
                                  style: WrF.body(11, color: WrC.muted),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '무료 · 하루 한 곳 · 같은 방은 주 1번 · 24시간 · 받는 분은 언제든 돌려보낼 수 있어요',
                    style: WrF.body(11, color: WrC.muted, height: 1.6),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: WrSize.btnH,
                    child: ElevatedButton(
                      onPressed:
                          (owned.isEmpty ||
                              owned.every(isBusy) ||
                              selected == null)
                          ? null
                          : () {
                              Navigator.of(sheetCtx).pop();
                              _sendVisit(room, selected!, anon);
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: WrC.blossom,
                        disabledBackgroundColor: WrC.blossom.withValues(
                          alpha: .3,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Text(
                        owned.every(isBusy)
                            ? '모든 수호자가 기도 중이에요'
                            : (room.visitPolicy == 'ask'
                                  ? '☾ 방문 여쭤보기'
                                  : '☾ 보내기'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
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

  void _openMoreSheet(WishRoom room) {
    _openSheet(
      (sheetCtx) => Container(
        decoration: WrDeco.sheet,
        padding: WrSize.sheetHeaderPad,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // [버그수정 — 사용자 피드백 "글씨 좌표가 틀려"] 제목 Column에 우측 패딩이 없어
            // Positioned 닫기 버튼(top:0,right:0)과 "이 소원방" 타이틀 텍스트가 겹쳤다.
            // 타이틀 쪽에 닫기 버튼 너비만큼 우측 여백을 주고, 버튼은 Row 중앙 정렬로 맞춘다.
            Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 36),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('SAFETY', style: WrF.mono(color: WrC.blossom2)),
                      const SizedBox(height: 6),
                      Text('이 소원방', style: WrF.display(20)),
                    ],
                  ),
                ),
                Positioned(
                  right: 0,
                  top: 0,
                  child: SizedBox(
                    width: 32,
                    height: 32,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      onPressed: () => Navigator.of(sheetCtx).pop(),
                      icon: const Icon(Icons.close, color: WrC.fg, size: 18),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: WrSize.btnH,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(sheetCtx).pop();
                  _report();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: WrC.darkBtn,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text(
                  '소원방 신고하기',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: WrSize.btnH,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(sheetCtx).pop();
                  _block(room.ownerId);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: WrC.darkBtn,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text(
                  '이 분 차단하기',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '신고된 소원방은 즉시 숨겨지고, 24시간 안에 살펴봅니다.',
              style: WrF.body(12, color: WrC.muted, height: 1.6),
            ),
          ],
        ),
      ),
    );
  }
}

class _FxEntry {
  final Key key;
  final Widget widget;
  _FxEntry(this.key, this.widget);
}

Color _hex(String h) =>
    Color(int.parse('FF${h.replaceFirst('#', '')}', radix: 16));
