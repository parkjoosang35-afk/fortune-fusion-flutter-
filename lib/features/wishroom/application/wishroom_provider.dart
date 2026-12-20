// 귀인지도 소원방 v2.6 · 전역 Provider
// wallet_provider.dart 패턴(ChangeNotifier + Repository 주입 + load() + clearOnLogout())을
// 그대로 따른다. 화면들은 이 Provider 하나만 참조하며, WrRepository(=wr_api.dart)를
// 통해 서버와 통신한다. 정적 카탈로그(아이템/캐릭터 그림·텍스트)는 WrCatalog.I를 직접
// 참조하고, 이 Provider는 "서버 상태"(내 방·보유 여부·레벨·알림 등)만 보관한다.
import 'package:flutter/foundation.dart';
import '../data/models.dart';
import '../data/wr_api.dart';
import '../data/wr_catalog.dart';
import '../data/wr_local_cache.dart';
import '../features/wallpaper/wallpaper_service.dart';
import '../features/wallpaper/wish_action_sync.dart';

class WishRoomProvider extends ChangeNotifier {
  final WrRepository repo;
  WishRoomProvider(this.repo);

  // ── 내 소원방 ──
  WishRoom? room;
  Me? me;
  IntroMode introMode = IntroMode.none;
  bool isLoading = false;
  bool loaded = false;
  ApiError? lastError;

  // ── 카탈로그(서버 보유여부 포함) ──
  List<WrItem> items = [];
  List<WrCharacter> characters = [];
  bool catalogLoaded = false;
  int _catalogGeneration = 0;

  // ── 알림 ──
  List<WrNotification> notifications = [];

  // ── 탐색 ──
  List<WishRoom> exploreFeed = [];
  bool exploreLoading = false;

  // ── 보관함 ──
  List<WishRoom> archiveRooms = [];
  List<Map<String, dynamic>> ledger = [];

  // ── 성취후기 ──
  List<WrReview> myReviews = [];
  List<WrReview> reviewFeed = [];

  // ── 타인 소원방(탐색 상세) 캐시 ──
  WishRoom? viewedRoom;
  List<WrComment> viewedComments = [];

  // ── [S3 신규] 찾아온 수호자(받은 마음) 목록 ──
  List<VisitorIn> visitors = [];
  bool visitorsLoading = false;

  // ── 안내서 한 바퀴 둘러보기 ──
  // app2/guide2.jsx › GuideBook의 "✦ 소원방 한 바퀴 둘러보기"는 app.room && 조건만으로
  // 꾸미기/보관함 등 어디서 눌러도 항상 보이고, onClose(); app.go('home');
  // setTimeout(()=>app.startTour(),400) 으로 메인 탭 이동 후 투어를 시작한다.
  // Flutter는 IndexedStack 5탭 구조라 화면 위젯이 직접 탭을 바꿀 수 없으므로,
  // 이 플래그를 WishRoomShell이 구독해 탭 전환 + 투어 시작을 대신 수행한다.
  bool tourRequested = false;

  void requestTour() {
    tourRequested = true;
    notifyListeners();
  }

  void consumeTourRequest() {
    tourRequested = false;
  }

  // ── 바텀탭 전환 요청(지갑 시트 "소원방에서 쓰는 곳"·"전체 내역 보기" 등) ──
  // IndexedStack 구조라 화면이 직접 바텀탭을 바꿀 수 없으므로, tourRequested와 같은
  // 패턴으로 WishRoomShell이 이 플래그를 구독해 대신 전환한다. vaultSubTab이 같이
  // 오면 보관함(탭4)의 내부 TabBarView(기록관/복주머니/응원보상)도 함께 전환한다.
  int? requestedTabIndex;
  int? requestedVaultSubTab;

  void requestTab(int index, {int? vaultSubTab}) {
    requestedTabIndex = index;
    requestedVaultSubTab = vaultSubTab;
    notifyListeners();
  }

  void consumeTabRequest() {
    requestedTabIndex = null;
  }

  void consumeVaultSubTabRequest() {
    requestedVaultSubTab = null;
  }

  // ── [버그수정 — "21일 걸어보기 중 수호자 탭으로 가면 다음 버튼이 사라짐"]
  // Tour21Screen은 원래 MainRoomScreen(IndexedStack 0번 탭) 안의 오버레이였다.
  // 투어 스텝의 액션(doAction, 예: '@guardians')이 requestTab()으로 실제 다른
  // 탭으로 전환시키면 IndexedStack이 0번 탭(=Tour21 오버레이 포함)을 통째로
  // 숨겨버려, 사용자가 도착한 탭에는 투어의 "다음" 버튼이 더 이상 보이지 않는
  // 막다른 흐름이 됐다. Tour21의 활성 여부를 이 Provider(= WishRoomShell과
  // 수명을 같이함, 탭 전환에 영향받지 않음)로 끌어올려 WishRoomShell이 직접
  // Scaffold 최상위(IndexedStack과 바텀탭 둘 다 위)에 오버레이로 그리게 한다 —
  // 그러면 requestTab()으로 실제 탭이 바뀌어도 투어 카드 자체는 항상 화면
  // 맨 위에 그대로 남아 "다음" 버튼을 계속 쓸 수 있다.
  bool tour21Active = false;
  bool tour21Replay = false;

  void startTour21({bool replay = false}) {
    tour21Active = true;
    tour21Replay = replay;
    notifyListeners();
  }

  void endTour21() {
    tour21Active = false;
    tour21Replay = false;
    notifyListeners();
  }

  int get unreadCount => me?.unread ?? 0;

  /// docs/WALLPAPER.md §4.3 "동기화" — room(소원/장비/테마/레벨/상태)이 서버 응답으로
  /// 바뀔 때마다(로드·정성·꾸미기·테마·레이아웃·생성 등) 호출해 네이티브 라이브
  /// 배경화면(WishRoomWallpaperService.kt)이 다음 프레임부터 최신 상태를 그리게 한다.
  /// 웹 프리뷰/iOS에서는 WallpaperService 내부에서 조용히 no-op 처리된다.
  void _syncNativeWallpaper() {
    final r = room;
    if (r == null || !catalogLoaded) return;
    WallpaperService.syncManifest(r, items);
  }

  /// [§4.1/§6 WishAction 드레인] 조작판 위젯에서 발생한 "홈에서 한 행동"을
  /// 서버로 전송한다. 앱이 "다음 실행"에 반드시 읽어야 하므로, room이 처음
  /// 로드된 직후(= 로그인 사용자의 방 id를 확정한 시점)에 호출한다 — §6
  /// "홈에서만 치성하고 앱을 한 번도 열지 않으면 기록이 사라진다"는 결과를
  /// 막기 위한 진입점이다.
  void drainPendingWishActions() {
    final r = room;
    if (r == null) return;
    WishActionSync.drainAndSync(repo: repo, fallbackRoomId: r.id);
  }

  /// [Stage2 결함수정 패턴 재사용] 로그아웃 시 이전 계정의 소원방/알림/탐색
  /// 데이터가 메모리에 남아있지 않도록 전부 초기화한다.
  void clearOnLogout() {
    room = null;
    me = null;
    introMode = IntroMode.none;
    isLoading = false;
    loaded = false;
    lastError = null;
    _cacheHydrated = false;
    // [비용 최소화 §3] 로그아웃 시 이전 계정의 "마지막 정상 방 데이터" 캐시를
    // 반드시 비운다 — 다음 계정이 로그인했을 때 콜드 스타트 1차 렌더에서
    // 타인의 방이 잠깐이라도 노출되는 것을 막는다(샘플/타인 데이터 노출 금지
    // 원칙과 동일 취지). best-effort이며 완료를 기다리지 않는다.
    WrLocalCache.clear();
    items = [];
    characters = [];
    catalogLoaded = false;
    _catalogGeneration++;
    catalogLoading = false;
    catalogError = null;
    notifications = [];
    exploreFeed = [];
    archiveRooms = [];
    ledger = [];
    // [전수검수 2026-10-12 — MAJOR] 다른 캐시는 전부 초기화하면서
    // _outfitCache만 누락돼 있었다 — 로그아웃 후 다른 계정 로그인 시 이전
    // 계정의 꾸미기 owned 플래그가 메모리에 잔존해 미구매 아이템이
    // "보유"로 보일 수 있다.
    _outfitCache = [];
    _outfitRequest++;
    myReviews = [];
    reviewFeed = [];
    viewedRoom = null;
    viewedComments = [];
    wallpaperStatus = const WallpaperStatus.empty();
    notifyListeners();
  }

  // ═══════════════════════════ 내 소원방 ═══════════════════════════

  /// [비용 최소화 §3] 콜드 스타트 시 캐시된 마지막 정상 방 데이터를 먼저
  /// 화면에 띄웠는지 여부 — true가 되면 이후 호출에서는 다시 시도하지 않는다
  /// (한 세션에 1회만 "즉시 표시"하면 충분하고, 그 뒤는 서버 응답이 진실).
  bool _cacheHydrated = false;

  /// SCR-01/03 공용 — 내 방 + 내 정보 + 인트로 모드를 한 번에 로드.
  ///
  /// [비용 최소화 §3 "홈 화면을 켤 때마다 서버를 조회하지 마세요. 마지막
  /// 정상 방 데이터를 즉시 표시하고, 동기화는 방 변경·치성 완료·필요한 앱
  /// 진입 등 정해진 시점에만 수행하세요."] 이 메서드 자체는 여전히 1회
  /// 네트워크 요청을 보낸다(main_room_screen.dart가 `room == null`일 때만
  /// 호출하도록 이미 가드하고 있어 화면 재진입마다 반복 호출되지 않음 —
  /// 즉 "정해진 시점"의 동기화다). 다만 room이 아직 비어있는 "첫 호출"
  /// 구간에서는 네트워크 응답을 기다리는 동안 빈 화면 대신, 로컬에 저장된
  /// 마지막 정상 데이터를 즉시 room/me에 채워 화면을 먼저 그리게 한다.
  Future<void> loadMyRoom() async {
    final generation = _catalogGeneration;
    bool isCurrent() => generation == _catalogGeneration;
    isLoading = true;
    lastError = null;
    // 아직 메모리에 room이 없고(이번 프로세스에서 처음) 캐시도 아직 안
    // 썼다면, 네트워크 왕복을 기다리지 않고 캐시를 먼저 적용한다.
    if (room == null && !_cacheHydrated) {
      _cacheHydrated = true;
      final cachedJson = await WrLocalCache.loadMyRoomJson();
      if (!isCurrent()) return;
      if (cachedJson != null) {
        try {
          final cached = MyRoomResponse.fromJson(cachedJson);
          room = cached.room;
          me = cached.me;
          introMode = cached.introMode;
          _syncNativeWallpaper();
          notifyListeners(); // 캐시만으로 1차 렌더 — 아래에서 실제 서버 응답으로 덮어씀.
        } catch (_) {
          // 캐시 포맷이 모델 변경 등으로 깨졌으면 조용히 무시하고 네트워크만 믿는다.
        }
      }
    }
    notifyListeners();
    try {
      final res = await repo.myRoom();
      if (!isCurrent()) return;
      room = res.room;
      me = res.me;
      introMode = res.introMode;
      _syncNativeWallpaper();
      // [§6 "홈에서만 치성하고 앱을 한 번도 열지 않으면 기록이 사라진다"는
      // 결과는 실패로 본다"] 내 방을 확정한 "다음 실행" 시점에 조작판
      // 위젯이 쌓아 둔 WishAction을 반드시 드레인한다.
      drainPendingWishActions();
    } on ApiError catch (e) {
      if (isCurrent()) lastError = e;
    } finally {
      if (isCurrent()) {
        isLoading = false;
        loaded = true;
        notifyListeners();
      }
    }
  }

  /// SCR-02 — 소원 작성. 성공 시 room을 갱신하고 true 반환, 실패 시 false.
  /// [S1 재구축 — 소원 작성 간소화] 필수 값은 text/wishColor뿐이다. char(수호자)를
  /// 생략하면 서버가 보유 대표 캐릭터(기본 F00)를 쓰고, sealUntil(봉인일)을
  /// 생략하면 null로 저장된다(나중에 ⋯ 「타임캡슐로 남기기」에서 설정 가능).
  Future<bool> createRoom({
    required String text,
    String? char,
    String? sealUntil,
    Visibility visibility = Visibility.PRIVATE,
    WrTheme theme = WrTheme.free,
    required String wishColor,
    String paper = 'hanji',
    bool force = false,
  }) async {
    lastError = null;
    try {
      room = await repo.createRoom(
        text: text,
        char: char,
        sealUntil: sealUntil,
        visibility: visibility,
        theme: theme,
        wishColor: wishColor,
        paper: paper,
        force: force,
      );
      _syncNativeWallpaper();
      notifyListeners();
      return true;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return false;
    }
  }

  /// SCR-03 입장 연출(§3 introMode) — enter 응답의 before/room 두 상태를 반환한다.
  Future<({WishRoom before, WishRoom room})?> enterRoom(String id) async {
    lastError = null;
    try {
      final r = await repo.enter(id);
      room = r.room;
      _syncNativeWallpaper();
      notifyListeners();
      return r;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return null;
    }
  }

  /// §6.2 촛불 다시 밝히기
  Future<bool> rekindle(String id) async {
    lastError = null;
    try {
      room = await repo.rekindle(id);
      _syncNativeWallpaper();
      notifyListeners();
      return true;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return false;
    }
  }

  /// [v5 S2] 매핑표 00-C "열림 카드" 확인(ack) — 하루 1장만 보여주는 pendingUnlock
  /// 카드를 사용자가 "열어보기"로 닫을 때 호출한다. room.unlocked/pendingUnlock/
  /// lastUnlockAckDay가 서버 응답으로 갱신되고, decor를 처음 ack하면 me.pouch도
  /// 🧧50 welcome 보너스만큼 함께 갱신되어 돌아온다(server: applyUnlockAckOrThrow).
  Future<bool> unlockAck(String id, String key) async {
    lastError = null;
    try {
      final (room: r, me: m) = await repo.unlockAck(id, key);
      room = r;
      me = m;
      _syncNativeWallpaper();
      notifyListeners();
      return true;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return false;
    }
  }

  /// §6.1 정성들이기는 DevotionController가 repo.devote()를 직접 호출하며,
  /// 완료 콜백(onDone)에서 이 메서드를 호출해 Provider 상태(room/me)에 반영한다.
  void applyDevotionResult(DevotionResult r) {
    room = r.room;
    me = r.me;
    _syncNativeWallpaper();
    notifyListeners();
  }

  Future<Map<String, dynamic>?> support(String id) async {
    lastError = null;
    try {
      final (r, reward, m) = await repo.support(id);
      // [전수검수 2026-10-12 — CRITICAL] 응원 대상이 타인의 방이면 내 방
      // 상태를 절대 덮어쓰지 않는다. 기존엔 무조건 `room = r`라서 탐색 탭에서
      // 응원 한 번으로 IndexedStack에 살아있는 내 소원방(탭 0)이 타인의 방으로
      // 치환됐고, 이후 치성(POST /devote)이 타인의 room id로 나가는 데이터
      // 오염으로 이어졌다. gift()의 `if (room?.id == id)` 가드와 동일하게 맞춘다.
      if (room?.id == id) room = r;
      // [버그수정 — "함께 빌기" 복주머니 지급] 서버가 매 응원마다 POUCH.cheer(+1,
      // 1일 cheerMax=5회 상한)를 지급하도록 고쳐졌으므로, me도 항상 최신으로
      // 갱신해 지갑 pill·지갑 시트 등에 즉시 반영되게 한다(gift()와 동일 패턴).
      me = m;
      notifyListeners();
      return reward;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return null;
    }
  }

  Future<bool> gift(String id, int amount) async {
    lastError = null;
    try {
      final (r, m) = await repo.gift(id, amount);
      if (room?.id == id) room = r;
      me = m;
      notifyListeners();
      return true;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return false;
    }
  }

  Future<bool> complete(String id, {bool cancel = false, Outcome? outcome, String? note}) async {
    lastError = null;
    try {
      room = await repo.complete(id, cancel: cancel, outcome: outcome, note: note);
      notifyListeners();
      return true;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return false;
    }
  }

  Future<bool> seal(String id) async {
    lastError = null;
    try {
      room = await repo.seal(id);
      notifyListeners();
      return true;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return false;
    }
  }

  Future<bool> unseal(String id) async {
    lastError = null;
    try {
      room = await repo.unseal(id);
      notifyListeners();
      return true;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return false;
    }
  }

  Future<bool> outcome(String id, Outcome o, {String? text, String? sealUntil, String? note}) async {
    lastError = null;
    try {
      room = await repo.outcome(id, o, text: text, sealUntil: sealUntil, note: note);
      notifyListeners();
      return true;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateVisibility(String id, Visibility v) async {
    lastError = null;
    try {
      room = await repo.updateRoom(id, visibility: v);
      notifyListeners();
      return true;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return false;
    }
  }

  /// [F5 신규 — 46개 안내 팝업 전수 대조 공백 발견] 매핑표 "함께 빌어달라고 하기"
  /// note("수호자 방문을 받을지도 여기서 정해요")가 가리키는 설정 — off(받지 않기)/
  /// ask(물어보고)/open(누구든). 지금까지 room.visitPolicy는 서버 응답을 읽기만
  /// 했을 뿐 바꿀 방법이 없었다(_ShareSheet의 공개범위 전환과 동일한 PATCH
  /// /wish-rooms/{id}를 재사용).
  Future<bool> updateVisitPolicy(String id, String policy) async {
    lastError = null;
    try {
      room = await repo.updateRoom(id, visitPolicy: policy);
      notifyListeners();
      return true;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return false;
    }
  }

  // [S6 신규 — "소원 수정 제한"] mode='edit'/'rewish'/'goal'. 호출부(WishEditSheet)가
  // ApiError를 받아 err 메시지로 바로 보여줄 수 있도록 여기서 삼키지 않고 rethrow한다
  // (다른 메서드들의 "lastError에 담고 false 반환" 패턴과 다름 — 원본 WishEdit3도
  // catch(e){ setErr(e.message) } 식으로 시트 안에서 바로 에러를 보여준다).
  Future<bool> editWish(String id, {required String mode, String? text, int? goalDays, bool force = false}) async {
    lastError = null;
    try {
      room = await repo.editWish(id, mode: mode, text: text, goalDays: goalDays, force: force);
      notifyListeners();
      return true;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      rethrow;
    }
  }

  // ── 꾸미기(SCR-04) ──

  Future<bool> equip(String roomId, String itemId) async {
    lastError = null;
    try {
      room = await repo.equip(roomId, itemId);
      _syncNativeWallpaper();
      notifyListeners();
      return true;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return false;
    }
  }

  Future<bool> setLayout(String id, String itemId, {double? x, double? y, double? s, bool reset = false}) async {
    lastError = null;
    try {
      room = await repo.setLayout(id, itemId, x: x, y: y, s: s, reset: reset);
      _syncNativeWallpaper();
      notifyListeners();
      return true;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return false;
    }
  }

  Future<bool> setPaper(String id, String paper) async {
    lastError = null;
    try {
      room = await repo.setPaper(id, paper);
      _syncNativeWallpaper();
      notifyListeners();
      return true;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return false;
    }
  }

  Future<bool> setTheme(String id, WrTheme theme) async {
    lastError = null;
    try {
      room = await repo.setTheme(id, theme);
      _syncNativeWallpaper();
      notifyListeners();
      return true;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return false;
    }
  }

  Future<bool> setOutfit(String id, WrTheme? theme) async {
    lastError = null;
    try {
      room = await repo.setOutfit(id, theme);
      _syncNativeWallpaper();
      notifyListeners();
      return true;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return false;
    }
  }

  List<OutfitOffer> _outfitCache = [];
  int _outfitRequest = 0;
  List<OutfitOffer> get outfitOffers => _outfitCache;

  /// [v5 S2 — "2번 진행할 때 지킬 것" ②, 사용자 판정 2026-xx-xx 재지적]
  /// app3/wardrobe.jsx · app3/shopscreen.jsx의 신규 의상 구매 흐름 1:1 —
  /// 결제는 "구매"만 하고, 실제로 입히는 것은 영수증 화면의 "👗 지금 입혀
  /// 보기" 버튼을 눌렀을 때 별도로 일어난다(자동으로 입혀지지 않는다).
  /// wearNamedOutfit()은 구매+전환+착용을 한 번에 묶어 "이미 보유한 의상을
  /// 즉시 입기" 액션(옷장에서 보유 의상 탭)에 계속 쓰고, 신규 구매는 이
  /// 메서드로 결제만 완료한다.
  Future<bool> buyNamedOutfitOnly(String char, String outfitId, {String? idempotencyKey}) async {
    lastError = null;
    try {
      me = await repo.buyNamedOutfit(char, outfitId, idempotencyKey: idempotencyKey);
      notifyListeners();
      return true;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return false;
    }
  }

  Future<bool> wearNamedOutfit(String char, OutfitOffer offer) async {
    lastError = null;
    if (room == null) {
      lastError = ApiError(409, 'NO_ROOM', '먼저 소원방을 만들어 주세요');
      notifyListeners();
      return false;
    }
    if (!offer.compatible || offer.id == null) {
      lastError = ApiError(403, 'NO_CHAR', '하린·준 전용 의상이에요');
      notifyListeners();
      return false;
    }
    if (offer.theme != room!.theme) {
      lastError = ApiError(409, 'THEME_MISMATCH', '소원방 테마에 맞는 의상을 선택해 주세요');
      notifyListeners();
      return false;
    }
    var purchased = false;
    try {
      if (!offer.owned) {
        me = await repo.buyNamedOutfit(char, offer.id!);
        purchased = true;
        notifyListeners();
      }
      if (room!.char != char) {
        me = await repo.setCharacter(char);
        await loadMyRoom();
        if (room?.char != char) throw ApiError(409, 'CHAR_CHANGED', '수호자 변경을 확인하지 못했어요');
      }
      room = await repo.setNamedOutfit(room!.id, offer.id!);
      if (room!.outfitId != offer.id) throw ApiError(409, 'NOT_APPLIED', '의상 적용을 확인하지 못했어요');
      await loadOutfits(char);
      _syncNativeWallpaper();
      notifyListeners();
      return true;
    } on ApiError catch (e) {
      if (purchased) await loadOutfits(char);
      lastError = e;
      notifyListeners();
      return false;
    }
  }

  Future<void> loadOutfits(String char) async {
    final request = ++_outfitRequest;
    final generation = _catalogGeneration;
    bool isCurrent() => request == _outfitRequest && generation == _catalogGeneration;
    _outfitCache = [];
    notifyListeners();
    try {
      final serverOffers = await repo.outfits(char);
      await WrCatalog.load();
      if (!isCurrent()) return;
      _outfitCache = [
        ...serverOffers.where((o) => !o.isNew),
        for (final data in WrCatalog.I.newOutfits)
          serverOffers.where((o) => o.id == data['id']).firstOrNull ?? OutfitOffer.fromJson({
            ...data, 'hasArt': true,
            'compatible': char == (data['gender'] == 'F' ? 'F00' : 'M00'),
            'owned': me?.ownedOutfits.contains('$char:${data['id']}') ?? false,
          }),
      ];
      notifyListeners();
    } on ApiError catch (e) {
      if (!isCurrent()) return;
      lastError = e;
      notifyListeners();
    }
  }

  Future<bool> buyOutfit(String char, WrTheme theme, {String? idempotencyKey}) async {
    lastError = null;
    try {
      me = await repo.buyOutfit(char, theme, idempotencyKey: idempotencyKey);
      notifyListeners();
      return true;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return false;
    }
  }

  // ── 아이템/캐릭터 카탈로그(SCR-04/05) ──

  ApiError? catalogError;
  bool catalogLoading = false;
  Future<void> loadCatalog() async {
    if (catalogLoading) return;
    final generation = _catalogGeneration;
    bool isCurrent() => generation == _catalogGeneration;
    catalogLoading = true;
    catalogError = null;
    // 일부 기존 화면이 initState에서 호출하므로 첫 프레임 중 알림은 보내지 않는다.
    // 서로 독립된 목록: 아이템 실패가 성공한 캐릭터 목록까지 버리지 않게 한다.
    var itemsOk = false;
    var charactersOk = false;
    Future<void> fetchItems() async {
      try {
        final result = await repo.items();
        if (!isCurrent()) return;
        items = result;
        itemsOk = true;
      }
      on ApiError catch (e) { if (isCurrent()) catalogError ??= e; }
      catch (_) { if (isCurrent()) catalogError ??= ApiError(0, 'CATALOG_PARSE', '꾸미기 정보를 읽지 못했어요'); }
    }
    Future<void> fetchCharacters() async {
      try {
        final result = await repo.characters();
        if (!isCurrent()) return;
        characters = result;
        charactersOk = characters.isNotEmpty;
        if (!charactersOk) catalogError ??= ApiError(0, 'EMPTY_CHARACTERS', '캐릭터 목록이 비어 있어요');
      }
      on ApiError catch (e) { if (isCurrent()) catalogError ??= e; }
      catch (_) { if (isCurrent()) catalogError ??= ApiError(0, 'CATALOG_PARSE', '캐릭터 정보를 읽지 못했어요'); }
    }
    try {
      await Future.wait([fetchItems(), fetchCharacters()]);
      if (!isCurrent()) return;
      catalogLoaded = itemsOk && charactersOk;
      if (catalogError != null) lastError = catalogError;
      _syncNativeWallpaper();
    } finally {
      if (isCurrent()) {
        catalogLoading = false;
        notifyListeners();
      }
    }
  }

  Future<bool> buyItem(String id, {String? idempotencyKey}) async {
    lastError = null;
    try {
      me = await repo.buyItem(id, idempotencyKey: idempotencyKey);
      await loadCatalog();
      return true;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return false;
    }
  }

  Future<bool> buyCharacter(String id, {String? idempotencyKey}) async {
    lastError = null;
    try {
      me = await repo.buyCharacter(id, idempotencyKey: idempotencyKey);
      await loadCatalog();
      return true;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return false;
    }
  }

  Future<bool> setCharacter(String id) async {
    lastError = null;
    try {
      me = await repo.setCharacter(id);
      notifyListeners();
      return true;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return false;
    }
  }

  // ── 알림(SCR-08) ──

  Future<void> loadNotifications() async {
    try {
      notifications = await repo.notifications();
      notifyListeners();
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
    }
  }

  Future<void> readNotifications({String? id}) async {
    try {
      final unread = await repo.readNotifications(id: id);
      if (id == null) {
        notifications = notifications.map((n) => WrNotification.fromJson({
              'id': n.id, 'text': n.text, 'type': n.type.name, 'roomId': n.roomId,
              'at': n.at.millisecondsSinceEpoch, 'read': true,
            })).toList();
      } else {
        notifications = notifications.map((n) => n.id == id
            ? WrNotification.fromJson({
                'id': n.id, 'text': n.text, 'type': n.type.name, 'roomId': n.roomId,
                'at': n.at.millisecondsSinceEpoch, 'read': true,
              })
            : n).toList();
      }
      if (me != null) {
        me = Me.fromJson({
          'id': me!.id, 'nick': me!.nick, 'repChar': me!.repChar, 'pouch': me!.pouch,
          'accountAgeDays': me!.accountAgeDays, 'giftToday': me!.giftToday, 'unread': unread,
          'ownedChars': me!.ownedChars, 'ownedItems': me!.ownedItems, 'ownedOutfits': me!.ownedOutfits,
          'settings': {'skipIntro': me!.skipIntro}, 'earnToday': me!.earnToday, 'wallpaper': me!.wallpaper,
        });
      }
      notifyListeners();
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
    }
  }

  // ── 탐색(SCR-06/07) ──

  String? _exploreCursor;
  Future<void> loadExplore({bool refresh = true}) async {
    if (exploreLoading) return;
    exploreLoading = true;
    if (refresh) {
      _exploreCursor = null;
      exploreFeed = [];
    }
    notifyListeners();
    try {
      final page = await repo.explore(cursor: _exploreCursor);
      exploreFeed = refresh ? page : [...exploreFeed, ...page];
    } on ApiError catch (e) {
      lastError = e;
    } finally {
      exploreLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadViewedRoom(String id) async {
    try {
      viewedRoom = await repo.room(id);
      viewedComments = await repo.comments(id);
      notifyListeners();
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
    }
  }

  Future<bool> postComment(String roomId, String text) async {
    try {
      final c = await repo.postComment(roomId, text);
      viewedComments = [...viewedComments, c];
      // [전수검수 2026-10-12 — MAJOR] 댓글 POST는 성공했다. 이후의 방 재조회가
      // 실패했다고 "전송 실패"로 처리하면 사용자가 같은 메시지를 중복 전송하게
      // 된다(댓글은 이미 등록됨). 재조회 실패는 마지막 오류만 남기고 성공으로
      // 마무리한다 — 목록은 다음 로드 시 서버 값으로 동기화된다.
      try {
        if (viewedRoom?.id == roomId) viewedRoom = await repo.room(roomId);
      } on ApiError catch (e) {
        lastError = e;
      }
      notifyListeners();
      return true;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return false;
    }
  }

  Future<bool> report({String? roomId, String? commentId}) async {
    try {
      await repo.report(roomId: roomId, commentId: commentId);
      return true;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return false;
    }
  }

  Future<bool> block(String userId) async {
    try {
      await repo.block(userId);
      exploreFeed = exploreFeed.where((r) => r.ownerId != userId).toList();
      notifyListeners();
      return true;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return false;
    }
  }

  // ── 보관함(SCR-09) ──

  Future<void> loadArchive() async {
    try {
      archiveRooms = await repo.archive();
      notifyListeners();
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
    }
  }

  Future<void> loadLedger() async {
    try {
      ledger = await repo.ledger();
      notifyListeners();
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>?> claimSupportReward(String id, int at) async {
    try {
      final res = await repo.claimSupportReward(id, at);
      room = await repo.room(id);
      notifyListeners();
      return res;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return null;
    }
  }

  // ── 성취후기(V1-V6, SCR-09) ──

  Future<Map<String, dynamic>?> postReview(String roomId, {required String text, String? photo, bool public = true}) async {
    try {
      final res = await repo.postReview(roomId, text: text, photo: photo, public: public);
      await loadMyReviews();
      return res;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return null;
    }
  }

  Future<void> loadMyReviews() async {
    try {
      myReviews = await repo.reviews(mine: true);
      notifyListeners();
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
    }
  }

  Future<void> loadReviewFeed() async {
    try {
      reviewFeed = await repo.reviews(mine: false);
      notifyListeners();
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
    }
  }

  // app2/review2.jsx › ReviewWrite submit() edit 분기 `PATCH /reviews/{id}` 1:1.
  // [버그수정 — 전수감사] 기존엔 bool만 반환해 호출부가 수정된 리뷰 내용을 알 수 없었다
  // (화면에서 전혀 쓰이지 않던 죽은 코드였음) — WrReview?를 반환하도록 변경.
  Future<WrReview?> editReview(String id, {String? text, String? photo, bool? public}) async {
    try {
      final r = await repo.editReview(id, text: text, photo: photo, public: public);
      myReviews = myReviews.map((x) => x.id == id ? r : x).toList();
      reviewFeed = reviewFeed.map((x) => x.id == id ? r : x).toList();
      notifyListeners();
      return r;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return null;
    }
  }

  Future<bool> deleteReview(String id) async {
    try {
      await repo.deleteReview(id);
      myReviews = myReviews.where((x) => x.id != id).toList();
      notifyListeners();
      return true;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return false;
    }
  }

  Future<bool> congrats(String id) async {
    try {
      final r = await repo.congrats(id);
      reviewFeed = reviewFeed.map((x) => x.id == id ? r : x).toList();
      notifyListeners();
      return true;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return false;
    }
  }

  Future<bool> reportReview(String id, String reason) async {
    try {
      await repo.reportReview(id, reason);
      return true;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return false;
    }
  }

  // ── 공유(SCR-07) ──

  Future<({String token, String url})?> shareLink(String id, {bool reissue = false}) async {
    try {
      return await repo.shareLink(id, reissue: reissue);
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return null;
    }
  }

  // ── 설정 ──

  Future<bool> setSkipIntro(bool v) async {
    try {
      me = await repo.settings(skipIntro: v);
      notifyListeners();
      return true;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return false;
    }
  }

  Future<(int, Me)?> earn(String source) async {
    try {
      final (amount, m) = await repo.earn(source);
      me = m;
      notifyListeners();
      return (amount, m);
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return null;
    }
  }

  // ── 배경화면 (app2/wallpaper2.jsx S-01~07 · docs/WALLPAPER.md W1~W5) ──

  WallpaperStatus wallpaperStatus = const WallpaperStatus.empty();

  Future<WPManifest?> loadWallpaperManifest(String roomId) async {
    try {
      return await repo.wallpaperManifest(roomId);
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return null;
    }
  }

  Future<void> loadWallpaperStatus() async {
    try {
      wallpaperStatus = await repo.wallpaperStatus();
      notifyListeners();
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
    }
  }

  /// S-02 "홈 화면 + 잠금 화면에 설정" 등 — 서버에 설정 상태를 기록한다.
  /// 실제로 OS 배경화면을 바꾸는 동작은 화면(WallpaperScreen)이
  /// WallpaperService(android) 플랫폼 채널을 직접 호출해 수행하고, 이 메서드는
  /// 그 뒤에 "서버 기준 상태"만 PUT으로 동기화한다(§4 공통 흐름).
  Future<bool> setWallpaper(String roomId, {required String platform, required String target, required int version}) async {
    try {
      wallpaperStatus = await repo.setWallpaper(roomId, platform: platform, target: target, version: version);
      // [SERVER] me.wallpaper는 roomByToken 등 다른 응답에도 실려오므로 me도 최신화.
      me = await repo.me();
      notifyListeners();
      return true;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return false;
    }
  }

  /// [대표 신고 2026-11 — "배경화면을 지울 수 없다"] 서버 상태(W4 DELETE
  /// /me/wallpaper)만 지우고 실제 OS 라이브 배경화면은 그대로 남아있던 버그
  /// 수정 — 안드로이드 네이티브 clearNative()(WallpaperManager.clear())도
  /// 함께 호출해 기기에서 실제로 기본 배경화면으로 돌아가게 한다. 서버 호출이
  /// 실패해도 네이티브 쪽은 사용자가 "지우기"를 누른 즉시 반영해 체감
  /// 응답성을 지키고, 서버 동기화는 별도로 재시도될 수 있게 한다.
  Future<bool> clearWallpaper() async {
    await WallpaperService.clearNative();
    try {
      await repo.clearWallpaper();
      wallpaperStatus = const WallpaperStatus.empty();
      notifyListeners();
      return true;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return false;
    }
  }

  /// S-07 — 레벨업 연출 안에서 배경화면 사용자에게 1회만 안내 문구를 보여준 뒤 기록.
  Future<void> wallpaperLevelNotice(int level) async {
    try {
      await repo.wallpaperLevelNotice(level);
    } catch (_) {
      // fx2.jsx 원본도 .catch(()=>{})로 무시한다 — 연출을 막을 이유가 없다.
    }
  }

  // ───────────────────── [S3 신규] 수호자에게 맡기기(Entrust) ─────────────────────
  /// app3/entrust.jsx Entrust3 "맡기기" 버튼 · flow.js API.pay(kind:'entrust') 1:1.
  /// 성공 시 room/me를 둘 다 서버 응답으로 갱신한다(복주머니 차감 반영).
  Future<bool> entrustGuardian(String id, {required int days, bool startsToday = true, String? idempotencyKey}) async {
    lastError = null;
    try {
      final (room: r, me: m) = await repo.entrust(id, days: days, startsToday: startsToday, idempotencyKey: idempotencyKey);
      room = r;
      me = m;
      notifyListeners();
      return true;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return false;
    }
  }

  /// app3/entrust.jsx "그만두기" 버튼 · flow.js cancelEntrust() 1:1. 성공 시
  /// 환급액(복주머니)을 반환해 화면이 토스트로 안내할 수 있게 한다(실패 시 null).
  Future<int?> cancelEntrust(String id) async {
    lastError = null;
    try {
      final (room: r, me: m, refund: refund) = await repo.cancelEntrust(id);
      room = r;
      me = m;
      notifyListeners();
      return refund;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return null;
    }
  }

  /// app3/entrust.jsx EntrustBack "마음에 담기" 버튼 · flow.js ackEntrust(id) 1:1.
  /// 금전 효과 없음 — entrustDone 배너를 닫는 용도.
  Future<bool> ackEntrust(String id) async {
    lastError = null;
    try {
      final (room: r, me: m) = await repo.ackEntrust(id);
      room = r;
      me = m;
      notifyListeners();
      return true;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return false;
    }
  }

  // ──────────────── [S3 신규] 수호자 보내기 / 찾아온 수호자(Dispatch) ────────────────
  /// app3/visit.jsx Visit3 · flow.js API.visit() 1:1 — 다른 방(targetRoomId)에 내
  /// 수호자를 보낸다. 반환된 ask가 true면 "동의 대기(asked)"로 들어갔다는 뜻이다.
  /// 타인의 방 화면(viewedRoom)이 보내는 대상이면 room을 덮어쓰지 않는다(gift()와
  /// 동일한 가드 — 내 방 상태가 타인의 방으로 치환되는 사고를 막는다).
  Future<({bool ask, String dispatchId})?> dispatchGuardian(String targetRoomId, {required String guardian, bool anon = false, String? word, bool isReply = false}) async {
    lastError = null;
    try {
      final (room: r, me: m, ask: ask, dispatchId: dispatchId) = await repo.dispatchGuardian(targetRoomId, guardian: guardian, anon: anon, word: word, isReply: isReply);
      if (viewedRoom?.id == targetRoomId) viewedRoom = r;
      if (room?.id == targetRoomId) room = r;
      me = m;
      notifyListeners();
      return (ask: ask, dispatchId: dispatchId);
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return null;
    }
  }

  /// app3/entrust.jsx Received3 · flow.js API.visitsIn() 1:1 — 내 방에 찾아온
  /// 수호자(받은 마음) 목록을 불러온다.
  Future<void> loadVisitors() async {
    visitorsLoading = true;
    notifyListeners();
    try {
      visitors = await repo.visitors();
      lastError = null;
    } on ApiError catch (e) {
      lastError = e;
    } finally {
      visitorsLoading = false;
      notifyListeners();
    }
  }

  /// "고마워요" 버튼 · flow.js API.thanks(id) 1:1 — 받은 마음에 답하고(1회 한정)
  /// dispatchRecv 복주머니를 적립받는다. rewarded>0이면 화면이 FX/토스트로 안내.
  Future<int?> thanksVisitor(String dispatchId) async {
    lastError = null;
    try {
      final (me: m, rewarded: rewarded) = await repo.thanksVisitor(dispatchId);
      me = m;
      visitors = [for (final v in visitors) if (v.id == dispatchId) v.copyWith(thanked: true) else v];
      notifyListeners();
      return rewarded;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return null;
    }
  }

  /// "돌려보내기" 버튼 · flow.js API.sendBack(id) 1:1 — 목록에서 제거한다.
  Future<bool> recallVisitor(String dispatchId) async {
    lastError = null;
    try {
      me = await repo.recallVisitor(dispatchId);
      visitors = visitors.where((v) => v.id != dispatchId).toList();
      notifyListeners();
      return true;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return false;
    }
  }

  /// 내가 보낸 수호자의 결과 확인 · flow.js API.ackDispatch(id) 1:1. 금전 효과 없음.
  /// [G5 신규] ackEntrust()와 달리 서버 응답에 room/me를 함께 돌려주지 않으므로
  /// (route.ts가 {ok:true}만 반환), ack 성공 뒤 loadMyRoom()으로 me.dispatchDone을
  /// 직접 갱신해야 DispatchBackCard가 닫힌다 — 안 하면 다음 화면 전환까지 카드가
  /// 계속 떠 있는 버그가 생긴다.
  Future<bool> ackDispatch(String dispatchId) async {
    lastError = null;
    try {
      await repo.ackDispatch(dispatchId);
      await loadMyRoom();
      return true;
    } on ApiError catch (e) {
      lastError = e;
      notifyListeners();
      return false;
    }
  }
}
