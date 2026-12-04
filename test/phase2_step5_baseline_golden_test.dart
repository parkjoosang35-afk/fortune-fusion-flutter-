// test/phase2_step5_baseline_golden_test.dart
//
// [귀인지도-Phase2-런북.md STEP 5 — 수정 전 기준선 확보]
// 사용자 지시(이번 턴): "서비스 코드(lib/) 변경 전 기준 이미지 12장
// 캡처부터 시작한다. WrCanvasScaler 수정은 그 뒤로 미룬다."
//
// 390×844 / devicePixelRatio 3.0 / textScale 1.0 고정, 기존 overflow·스모크
// 테스트(docs/phase2_step5_baseline_status.md에 출처 명시)의 fixture를
// 1바이트도 바꾸지 않고 재사용한다 — 이 파일은 "새 모킹을 만들지 않는다"
// 원칙을 지키며 골든 캡처만 추가한다.
//
// 갱신: flutter test --update-goldens test/phase2_step5_baseline_golden_test.dart
// 재현성 확인(필수): flutter test test/phase2_step5_baseline_golden_test.dart
//   (갱신 옵션 없이 재실행 — 동일 결과가 나와야 "기준선 확보"로 인정한다)
//
// [금지] 이 테스트 파일은 lib/ 코드를 1줄도 바꾸지 않는다. 캡처만 한다.
//
// [STEP 5 착수 전 추가 — rect 기준선] complete_screen/link_invite_screen은
// wr_fx.dart의 비시드 math.Random() 파티클(WrBurst/WrPetalRain)이 화면
// 전역에 떠 있어 픽셀 golden 비교가 "화면 비결정"으로 판정되었다
// (docs/phase2_step5_baseline_result.md §5-1). 이 둘은 픽셀 대신 주요
// 요소의 *좌표(rect)*로 레이아웃만 검증한다. 반드시 STEP 5(WrCanvasScaler)
// 변경 **전**에 이 테스트로 기준 JSON을 생성해 커밋해야 한다 — 변경 후에
// 찍으면 비교 대상이 사라져 리팩터링이 레이아웃을 깨도 통과해 버린다.
// 기존 finder(find.text/find.byType)만 쓰고 프로덕션에 새 Key는 추가하지
// 않는다(Key 추가도 lib/ 변경이라 범위 밖).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart' hide Visibility;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_app/core/auth/auth_token_store.dart';
import 'package:flutter_app/core/theme/text_scale_provider.dart';
import 'package:flutter_app/features/auth/application/auth_provider.dart';
import 'package:flutter_app/features/auth/data/auth_repository.dart';
import 'package:flutter_app/features/guinji/application/guinji_provider.dart';
import 'package:flutter_app/features/guinji/data/guinji_repository.dart';
import 'package:flutter_app/features/guinji/domain/guinji_person.dart';
import 'package:flutter_app/features/guinji/presentation/guinji_map_result_screen.dart';
import 'package:flutter_app/features/guinji/widgets/guinji_intro_cinematic.dart';
import 'package:flutter_app/features/shrine_v3/presentation/screens/shrine_v3_gate_screen.dart';
import 'package:flutter_app/features/wishroom/application/wishroom_provider.dart';
import 'package:flutter_app/features/wishroom/data/models.dart';
import 'package:flutter_app/features/wishroom/data/wr_api.dart';
import 'package:flutter_app/features/wishroom/data/wr_catalog.dart';
import 'package:flutter_app/features/wishroom/features/complete/complete_screen.dart';
import 'package:flutter_app/features/wishroom/features/decor/decor_screen.dart';
import 'package:flutter_app/features/wishroom/features/compose/wish_light_screen.dart';
import 'package:flutter_app/features/wishroom/features/intro/wish_room_intro_screen.dart';
import 'package:flutter_app/features/wishroom/features/link/link_invite_screen.dart';
import 'package:flutter_app/features/wishroom/features/room/main_room_screen.dart';
import 'package:flutter_app/features/wishroom/features/room/room_scene.dart'
    show RoomThumb;
import 'package:flutter_app/features/wishroom/features/vault/vault_screen.dart';
import 'package:flutter_app/features/wishroom/features/wallpaper/wallpaper_screen.dart';
import 'package:flutter_app/features/saju_renewal/screens/story_detail_screen.dart';

import 'support/golden_config.dart';
import 'support/story_detail_harness.dart';

// ─────────────────────────────────────────────────────────────────────────
// 공통: 390×844 / dpr 3.0 / textScale 1.0 고정 + 폰트 로드.
// ─────────────────────────────────────────────────────────────────────────
Future<void> _setBaselineViewport(WidgetTester tester) async {
  tester.view.physicalSize =
      Size(kBaselineWidth, kBaselineHeight) * kBaselineDevicePixelRatio;
  tester.view.devicePixelRatio = kBaselineDevicePixelRatio;
  addTearDown(tester.view.reset);
}

Future<void> _loadFonts(WidgetTester tester) async {
  await tester.runAsync(() async {
    await loadAppFontsForGolden();
  });
}

// ─────────────────────────────────────────────────────────────────────────
// rect 기준선 — complete_screen/link_invite_screen 전용(§ 상단 주석 참고).
// 기준 JSON이 없으면 이번 실행 결과로 "생성"하고(최초 1회, 커밋 대상),
// 이미 있으면 ±1px 허용오차로 "비교"한다. STEP 5 변경 전 1회 실행해
// 커밋해두면, 그 이후부터는 항상 비교 모드로 동작해 회귀를 잡아낸다.
const String kRectBaselineDir = 'test/goldens/baseline/rects';

void _dumpOrCompareRects(String screenName, Map<String, Rect> rects) {
  final file = File('$kRectBaselineDir/$screenName.json');
  final encoded = <String, dynamic>{
    for (final e in rects.entries)
      e.key: {
        'left': e.value.left,
        'top': e.value.top,
        'width': e.value.width,
        'height': e.value.height,
      },
  };
  if (!file.existsSync()) {
    file.createSync(recursive: true);
    file.writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert(encoded),
    );
    // ignore: avoid_print
    print(
      '[rect baseline] $screenName: 기준 JSON이 없어 새로 생성했다. '
      '이 파일을 커밋해야 STEP 5 이후 비교가 의미를 가진다 → ${file.path}',
    );
    return;
  }
  final saved = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  for (final key in rects.keys) {
    expect(
      saved.containsKey(key),
      isTrue,
      reason: '$screenName 기준 JSON에 "$key" 항목이 없다(기준선 재생성 필요)',
    );
    final s = saved[key] as Map<String, dynamic>;
    final r = rects[key]!;
    const tol = 1.0; // ±1px 허용오차(사용자 지시 원문 기준)
    expect(
      (r.left - (s['left'] as num)).abs() <= tol,
      isTrue,
      reason: '$screenName.$key left 어긋남: ${r.left} vs ${s['left']}',
    );
    expect(
      (r.top - (s['top'] as num)).abs() <= tol,
      isTrue,
      reason: '$screenName.$key top 어긋남: ${r.top} vs ${s['top']}',
    );
    expect(
      (r.width - (s['width'] as num)).abs() <= tol,
      isTrue,
      reason: '$screenName.$key width 어긋남: ${r.width} vs ${s['width']}',
    );
    expect(
      (r.height - (s['height'] as num)).abs() <= tol,
      isTrue,
      reason: '$screenName.$key height 어긋남: ${r.height} vs ${s['height']}',
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// 1) main_room_screen — test/main_room_screen_overflow_test.dart의
//    _FakeWrRepository/_roomJson/_buildMe 재사용(로직 변경 없음).
// ─────────────────────────────────────────────────────────────────────────
class _MainRoomFakeRepo implements WrRepository {
  @override
  Future<WallpaperStatus> wallpaperStatus() async =>
      const WallpaperStatus.empty();
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}

Map<String, dynamic> _mainRoomJson() => {
  'id': 'wr_1', 'ownerId': 'u', 'text': '건강하고 행복하게 오래오래오래오래 살고 싶어요 정말정말', 'char': 'F00',
  'theme': 'free', 'outfitNow': 'free',
  'devotionCount': 3, 'supportCount': 1, 'pouchReceived': 10,
  'level': 2, 'points': 40.0, 'levelName': '피어나는 소망입니다만', 'curLevelPts': 0, 'nextLevelPts': 100,
  'brightness': 1.0, 'isMine': true, 'decayBadge': false, 'absentDays': 0,
  'devotionsToday': 2, 'devotionsRemaining': 8, 'dailyLimit': 10,
  'cooldownSec': 30, 'daysLit': 5,
  'effects': {'src': [
    {'id': 'i1', 'type': 'devo', 'v': 5},
  ]},
};

Me _mainRoomMe() => Me.fromJson({
  'id': 'u', 'nick': '검증', 'repChar': 'F00', 'pouch': 1000,
  'ownedChars': ['F00', 'M00'],
});

// ─────────────────────────────────────────────────────────────────────────
// 2) complete_screen — test/complete_screen_overflow_test.dart의
//    _FakeWrRepository/_roomJson 재사용.
// ─────────────────────────────────────────────────────────────────────────
class _CompleteFakeRepo implements WrRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}

Map<String, dynamic> _completeRoomJson({required String status}) => {
  'id': 'wr_1', 'ownerId': 'u',
  'text': '건강하고 행복하게 오래오래오래오래오래 살고 싶어요 정말정말정말 아주 길게 써봅니다',
  'char': 'F00', 'theme': 'free', 'outfitNow': 'free', 'visibility': 'PUBLIC',
  'status': status,
  'devotionCount': 1234, 'supportCount': 987, 'pouchReceived': 100000,
  'level': 12, 'points': 40.0, 'levelName': '아주 길고 긴 레벨 이름을 가진 소망입니다만',
  'curLevelPts': 0, 'nextLevelPts': 100,
  'brightness': 1.0, 'isMine': true,
  'devotionsToday': 2, 'devotionsRemaining': 8, 'dailyLimit': 10, 'cooldownSec': 30, 'daysLit': 999,
  'wishColor': 'red', 'paper': 'hanji',
};

// ─────────────────────────────────────────────────────────────────────────
// 3) decor_screen / vault_screen — test/phase1_high_recheck_320x568_test.dart의
//    _FakeWrRepository/_roomJson/_buildMe/_buildProvider 재사용.
// ─────────────────────────────────────────────────────────────────────────
class _HighRecheckFakeRepo implements WrRepository {
  @override
  Future<List<WishRoom>> archive() async => [];
  @override
  Future<List<Map<String, dynamic>>> ledger() async => [];
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}

Map<String, dynamic> _highRecheckRoomJson() => {
  'id': 'wr_1', 'ownerId': 'u', 'text': '건강하고 행복하게 오래오래오래 살고 싶어요', 'char': 'F00',
  'theme': 'free', 'outfitNow': 'free',
  'devotionCount': 3, 'supportCount': 1, 'pouchReceived': 10,
  'level': 2, 'points': 40.0, 'levelName': '피어나는 소망입니다만', 'curLevelPts': 0, 'nextLevelPts': 100,
  'brightness': 1.0, 'isMine': true, 'decayBadge': false, 'absentDays': 0,
  'devotionsToday': 2, 'devotionsRemaining': 8, 'dailyLimit': 10,
  'cooldownSec': 30, 'daysLit': 5,
};

Me _highRecheckMe() => Me.fromJson({
  'id': 'u', 'nick': '검증', 'repChar': 'F00', 'pouch': 1000,
  'ownedChars': ['F00', 'M00'],
});

WishRoomProvider _highRecheckProvider() => WishRoomProvider(_HighRecheckFakeRepo())
  ..room = WishRoom.fromJson(_highRecheckRoomJson())
  ..me = _highRecheckMe()
  ..catalogLoaded = true
  ..characters = WrCatalog.I.characters
  ..items = WrCatalog.I.items;

// ─────────────────────────────────────────────────────────────────────────
// 4) wallpaper_screen — test/wallpaper_screen_overflow_test.dart의
//    _FakeWrRepository/_roomJson/_user 재사용.
// ─────────────────────────────────────────────────────────────────────────
class _WallpaperFakeRepo implements WrRepository {
  @override
  Future<WallpaperStatus> wallpaperStatus() async =>
      const WallpaperStatus.empty();
  @override
  Future<List<WishRoom>> archive() async => [
    WishRoom.fromJson(_wallpaperRoomJson(
      id: 'arch1',
      text: '이루어진 긴 소원 문구가 들어갑니다 정말 길게',
      levelName: '빛나는 완성',
      status: 'ARCHIVED',
    )),
  ];
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}

Map<String, dynamic> _wallpaperRoomJson({
  String id = 'wr_1',
  String text = '건강하고 행복하게 오래오래 살고 싶어요',
  String levelName = '피어나는 소망입니다만 아주 길게 써봅니다',
  String status = 'ACTIVE',
}) => {
  'id': id, 'ownerId': 'u', 'text': text, 'char': 'F00',
  'theme': 'free', 'outfitNow': 'free', 'status': status,
  'devotionCount': 3, 'supportCount': 1, 'pouchReceived': 10,
  'level': 12, 'points': 40.0, 'levelName': levelName, 'curLevelPts': 0, 'nextLevelPts': 100,
  'brightness': 1.0, 'isMine': true,
  'devotionsToday': 2, 'devotionsRemaining': 8, 'dailyLimit': 10, 'cooldownSec': 30, 'daysLit': 5,
  'completedAt': status == 'ARCHIVED' ? 1704067200000 : null,
};

Me _wallpaperUser() => Me.fromJson({
  'id': 'u', 'nick': '검증', 'repChar': 'F00', 'pouch': 1000,
  'ownedChars': ['F00', 'M00'],
});

// ─────────────────────────────────────────────────────────────────────────
// 5) wish_light_screen — test/phase1_high_recheck_320x568_test.dart 패턴
//    그대로(해당 화면은 Provider 불필요, WrCatalog.load()만 필요).
// ─────────────────────────────────────────────────────────────────────────

// ─────────────────────────────────────────────────────────────────────────
// 6) link_invite_screen — test/link_invite_screen_overflow_test.dart의
//    _FakeWrRepositoryOk/_roomJson 재사용.
// ─────────────────────────────────────────────────────────────────────────
class _LinkInviteFakeRepoOk implements WrRepository {
  @override
  Future<WishRoom> roomByToken(String token) async =>
      WishRoom.fromJson(_linkInviteRoomJson());
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}

Map<String, dynamic> _linkInviteRoomJson() => {
  'id': 'wr_1', 'ownerId': 'u', 'owner': '아주긴닉네임을가진사용자닉네임',
  'text': '건강하고 행복하게 오래오래오래오래오래 살고 싶어요 정말정말정말 아주 길게 길게 길게 써봅니다 끝도없이',
  'char': 'F00', 'theme': 'free', 'outfitNow': 'free', 'visibility': 'PUBLIC',
  'devotionCount': 3, 'supportCount': 1, 'pouchReceived': 10,
  'level': 12, 'points': 40.0, 'levelName': '피어나는 소망', 'curLevelPts': 0, 'nextLevelPts': 100,
  'brightness': 1.0, 'isMine': false,
  'devotionsToday': 2, 'devotionsRemaining': 8, 'dailyLimit': 10, 'cooldownSec': 30, 'daysLit': 999,
  'wishColor': 'red', 'paper': 'hanji',
};

// ─────────────────────────────────────────────────────────────────────────
// 7) wish_room_intro_screen — [기준 상태 결정, 이번 턴 사용자 지시 반영]
//
// 사용자 지시 원문: "인트로 연출이 끝나고 주요 버튼을 누를 수 있는 첫
// 안정 상태 — 연출 중간 프레임이 아니라 타이틀과 버튼이 함께 보이는
// 시점."
//
// [조사 결과] WishRoomIntroScreen의 상태 머신을 전수 확인한 결과,
// "타이틀 + 버튼 2개가 함께 보이는" 조합은 room!=null 경로의
// _FullIntroBody/_ShortIntroBody(st 0→3) 어디에도 존재하지 않는다 —
// 그 경로는 전부 연출용이며 st==3(_RevealStage)도 캡션만 있고 버튼이
// 없다. "타이틀 + 버튼"이 함께 존재하는 유일한 화면은 room==null일 때
// 분기되는 `_WelcomeScreen`이다(타이틀 "귀인지도 소원방" + 버튼
// "✿ 첫 소원 담기"/"다른 소원방 둘러보기" — wish_room_intro_screen.dart
// 762-901행).
//
// [채택 근거] `_WelcomeScreen`을 이 화면의 기준 상태로 채택한다 — 이
// 화면은 "인트로 로직을 거쳐(_boot() 완료 후) 도달하는, 사용자가 실제로
// 주요 버튼을 누를 수 있는 첫 안정 상태"라는 사용자 지시 조건을 코드
// 상에서 만족하는 유일한 지점이다. room!=null 쪽 연출(_st==3)은 버튼이
// 아예 없어 "주요 버튼을 누를 수 있는" 조건을 만족하지 못하므로 후보가
// 아니라고 판단했다. 진행 시간: WrCatalog.load()+loadMyRoom() 완료 후
// 즉시(연출 타이머 없음, room==null이면 _boot()이 바로 return해 추가
// 대기가 필요 없다) — 이 테스트는 room==null을 강제하기 위해
// _FakeWrRepository.myRoom()이 `room: null`을 반환하도록 구성한다.
// ─────────────────────────────────────────────────────────────────────────
class _WelcomeFakeRepo implements WrRepository {
  @override
  Future<List<WrCharacter>> characters() async => [];
  @override
  Future<List<WrItem>> items() async => [];
  @override
  Future<MyRoomResponse> myRoom() async => MyRoomResponse.fromJson({
    'room': null, // [기준 상태 핵심] room==null → _WelcomeScreen 분기.
    'me': {
      'id': 'u1', 'nick': '테스트', 'repChar': 'F00', 'pouch': 0,
      'accountAgeDays': 0, 'giftToday': 0, 'unread': 0,
      'ownedChars': <String>[], 'ownedItems': <String>[], 'ownedOutfits': <String>[],
      'settings': {'skipIntro': true}, 'earnToday': {'ad': 0},
    },
    'introMode': 'none',
  });
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}

// ─────────────────────────────────────────────────────────────────────────
// 8) shrine_v3_gate_screen — AuthProvider만 필요(WrCanvasScaler 미사용).
// ─────────────────────────────────────────────────────────────────────────

// ─────────────────────────────────────────────────────────────────────────
// 9) guinji_intro_cinematic — Provider 불필요, onStart 콜백만.
//    [타이밍] CTA 노출까지 7300ms+ pump 필요(test/guinji_intro_cinematic_
//    retap_test.dart 패턴 재사용). 일회성 Timer 정리를 위해 추가 pump.
// ─────────────────────────────────────────────────────────────────────────

// ─────────────────────────────────────────────────────────────────────────
// 10) guinji_map_result_screen — [기준 상태 확정, 사용자 지시]
// "재현 가능한 샘플 데이터가 들어간 지도 결과 상태(빈 화면 제외). 지도·
// 범례·주요 버튼이 보이는 초기 상태." → test/guinji_map_screens_smoke_
// test.dart의 _samplePeople(수아/민서 2명)을 그대로 재사용한다.
// _TypeGuideCard 글자 배율 2.0 넘침은 이번 기준 이미지 범위 밖(기존
// 진단 테스트로 별도 추적) — 이 테스트는 textScale 1.0 고정이라 애초에
// 그 overflow 조건에 해당하지 않는다.
//
// [무한 애니메이션 주의] GuinjiAnimatedRelationGraph가 _timeController
// (3600s repeat)를 가지므로 pumpAndSettle() 사용 불가 — 고정 pump만 쓴다.
// ─────────────────────────────────────────────────────────────────────────
const _guinjiSamplePeople = [
  GuinjiPerson(
    id: 'p1',
    name: '수아',
    birth: '2003·05·14',
    ohaeng: 'hwa',
    relation: 'CHEON_GWII',
    score: 92,
    note: '천을귀인 · 인성',
  ),
  GuinjiPerson(
    id: 'p2',
    name: '민서',
    birth: '2002·11·03',
    ohaeng: 'mok',
    relation: 'JORYEOK',
    score: 81,
    note: '비견',
  ),
];

Widget _guinjiWrap(Widget child) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => AuthProvider(AuthRepository())),
      ChangeNotifierProvider(create: (_) => GuinjiProvider(GuinjiRepository())),
      ChangeNotifierProvider<TextScaleProvider>(create: (_) => TextScaleProvider()),
    ],
    child: MaterialApp(home: child),
  );
}

// ─────────────────────────────────────────────────────────────────────────
// 11) story_detail_screen — test/support/story_detail_harness.dart의
//    pumpToStoryDetail()+storyDetailInterpretFullResponse()(일반 기준,
//    1b-lite 전용 long-body가 아님) 재사용. AuthTokenStore 로그인 상태
//    세팅 필요(story_detail_screen_c07_test.dart와 동일 전제조건).
// ─────────────────────────────────────────────────────────────────────────

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // ── 1) main_room_screen — "정성 버튼(평상시)" 상태 ──
  testWidgets('baseline: main_room_screen', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await _setBaselineViewport(tester);
    await _loadFonts(tester);
    await tester.runAsync(() async => WrCatalog.load());

    final provider = WishRoomProvider(_MainRoomFakeRepo())
      ..room = WishRoom.fromJson(_mainRoomJson())
      ..me = _mainRoomMe()
      ..catalogLoaded = true
      ..characters = WrCatalog.I.characters
      ..items = WrCatalog.I.items;

    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(
          size: const Size(kBaselineWidth, kBaselineHeight),
          textScaler: TextScaler.linear(kBaselineTextScale),
        ),
        child: ChangeNotifierProvider<WishRoomProvider>.value(
          value: provider,
          child: const MaterialApp(home: MainRoomScreen()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);

    await expectLater(
      find.byType(MainRoomScreen),
      matchesGoldenFile('goldens/baseline/main_room_screen/390x844.png'),
    );
  });

  // ── 2) complete_screen — 완료 연출 완료 상태(_st=6, already:true) ──
  testWidgets('baseline: complete_screen', (tester) async {
    await _setBaselineViewport(tester);
    await _loadFonts(tester);
    await tester.runAsync(() async => WrCatalog.load());

    final provider = WishRoomProvider(_CompleteFakeRepo())
      ..room = WishRoom.fromJson(_completeRoomJson(status: 'COMPLETED'))
      ..catalogLoaded = true
      ..characters = WrCatalog.I.characters
      ..items = WrCatalog.I.items;

    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(
          size: const Size(kBaselineWidth, kBaselineHeight),
          textScaler: TextScaler.linear(kBaselineTextScale),
        ),
        child: ChangeNotifierProvider<WishRoomProvider>.value(
          value: provider,
          child: const MaterialApp(
            home: CompleteScreen(roomId: 'wr_1', already: true),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    expect(tester.takeException(), isNull);

    // [화면 비결정 확정 — docs/phase2_step5_baseline_result.md §5-1]
    // wr_fx.dart의 비시드 WrBurst/WrPetalRain이 항상 떠 있어, 단독 3회
    // 반복 실행 전부가 95.71~95.76% 픽셀 diff로 실패했다(매번 다른 diff).
    // Flutter의 golden 비교 실패는 테스트 Zone 차원에서 비동기적으로
    // 처리되어 try/catch로 흡수되지 않는다(실측 확인). 따라서 이 화면은
    // "픽셀 대신 구조(rect)로 검증"한다는 원칙대로 matchesGoldenFile을
    // 판정에서 완전히 제외하고, 아래 rect 비교만을 유일한 기준으로 쓴다.
    // (test/goldens/baseline/complete_screen/390x844.png는 육안 참고용
    // 기록으로만 남겨두고, 더 이상 테스트 중 비교하지 않는다.)

    // [rect 기준선 — 픽셀 대신 구조로 검증] 파티클과 무관한 주요 액션 버튼
    // 3개 + 저장/공유 텍스트버튼 2개의 좌표만 기록해 레이아웃 회귀를 잡는다.
    // 전부 fromJson 기준 outcome==null(FULFILLED 취급)·sealUntil==null·
    // reviewed==false 분기라 "되돌리기"/"💌 후기"/"成 소원방 봉인하기"가
    // 모두 노출된다(complete_screen.dart:679,732-762).
    _dumpOrCompareRects('complete_screen', {
      'undoButton': tester.getRect(find.text('되돌리기')),
      'reviewButton': tester.getRect(find.text('💌 후기')),
      'sealButton': tester.getRect(find.text('成 소원방 봉인하기')),
      'saveButton': tester.getRect(find.text('이미지로 저장')),
      'shareButton': tester.getRect(find.text('기념 이미지 공유하기')),
    });
  });

  // ── 3) decor_screen ──
  testWidgets('baseline: decor_screen', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await _setBaselineViewport(tester);
    await _loadFonts(tester);
    await tester.runAsync(() async => WrCatalog.load());

    final provider = _highRecheckProvider();
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(kBaselineWidth, kBaselineHeight)),
        child: ChangeNotifierProvider<WishRoomProvider>.value(
          value: provider,
          child: const MaterialApp(home: DecorScreen()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);

    await expectLater(
      find.byType(DecorScreen),
      matchesGoldenFile('goldens/baseline/decor_screen/390x844.png'),
    );
  });

  // ── 4) vault_screen ──
  testWidgets('baseline: vault_screen', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await _setBaselineViewport(tester);
    await _loadFonts(tester);
    await tester.runAsync(() async => WrCatalog.load());

    final provider = _highRecheckProvider();
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(kBaselineWidth, kBaselineHeight)),
        child: ChangeNotifierProvider<WishRoomProvider>.value(
          value: provider,
          child: const MaterialApp(home: VaultScreen()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);

    await expectLater(
      find.byType(VaultScreen),
      matchesGoldenFile('goldens/baseline/vault_screen/390x844.png'),
    );
  });

  // ── 5) wallpaper_screen ──
  testWidgets('baseline: wallpaper_screen', (tester) async {
    await _setBaselineViewport(tester);
    await _loadFonts(tester);
    await tester.runAsync(() async => WrCatalog.load());

    final provider = WishRoomProvider(_WallpaperFakeRepo())
      ..room = WishRoom.fromJson(_wallpaperRoomJson())
      ..me = _wallpaperUser()
      ..catalogLoaded = true
      ..characters = WrCatalog.I.characters
      ..items = WrCatalog.I.items;

    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(
          size: const Size(kBaselineWidth, kBaselineHeight),
          textScaler: TextScaler.linear(kBaselineTextScale),
        ),
        child: ChangeNotifierProvider<WishRoomProvider>.value(
          value: provider,
          child: const MaterialApp(home: WallpaperScreen()),
        ),
      ),
    );
    await tester.pump();
    // [정밀진단 — 단독실행 재현성 결함 수정] 전체 스위트 실행에서만 우연히
    // 통과하던 이유: Image.asset의 비동기 디코딩이 테스트 전역 imageCache에
    // 걸쳐 재사용되기 때문(앞선 테스트가 같은 에셋을 이미 캐시해 둠). 단독
    // 실행 시 pump를 아무리 늘려도(10×300ms) 해결되지 않았던 것이 그 증거.
    // → 기존 outfit_actual_preview_test.dart/outfits20_test.dart 패턴대로
    // precacheImage()로 룸 배경 이미지를 명시적으로 선로드해 테스트 실행
    // 순서와 무관하게 결정적으로 만든다.
    await tester.runAsync(() async {
      final context = tester.element(find.byType(WallpaperScreen));
      for (final t in WrTheme.values) {
        await precacheImage(AssetImage(WrCatalog.I.roomImage(t)), context);
      }
    });
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);

    await expectLater(
      find.byType(WallpaperScreen),
      matchesGoldenFile('goldens/baseline/wallpaper_screen/390x844.png'),
    );
  });

  // ── 6) wish_light_screen — ph3(암전+문구+CTA) 안정 상태 ──
  testWidgets('baseline: wish_light_screen', (tester) async {
    await _setBaselineViewport(tester);
    await _loadFonts(tester);
    await tester.runAsync(() async => WrCatalog.load());

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(kBaselineWidth, kBaselineHeight)),
        child: MaterialApp(
          home: WishLightScreen(
            text: '건강하고 행복하게 오래오래 살고 싶어요',
            wishColor: 'red',
            onGo: () {},
          ),
        ),
      ),
    );
    // [정밀진단 — 단독실행 재현성 결함 수정] wallpaper_screen과 동일 원인:
    // 'assets/wishroom/room-empty.jpg' 배경의 비동기 디코딩이 테스트 전역
    // imageCache에 의존해, 전체 스위트에서만 우연히 통과했다.
    // precacheImage()로 명시적으로 선로드해 결정적으로 만든다.
    await tester.runAsync(() async {
      final context = tester.element(find.byType(WishLightScreen));
      await precacheImage(
        const AssetImage('assets/wishroom/room-empty.jpg'),
        context,
      );
    });
    await tester.pump();
    // ph0→ph1→ph2→ph3(1.3s/1.9s/3.3s) 전환을 전부 지나 ph3 안정 상태로.
    await tester.pump(const Duration(milliseconds: 3500));
    expect(tester.takeException(), isNull);

    await expectLater(
      find.byType(WishLightScreen),
      matchesGoldenFile('goldens/baseline/wish_light_screen/390x844.png'),
    );

    // [테스트 위생] WrBurst/WrPetalRain 내부 FX 타이머 정리.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  // ── 7) link_invite_screen — 정상 초대장(카드+버튼) 상태 ──
  testWidgets('baseline: link_invite_screen', (tester) async {
    await _setBaselineViewport(tester);
    await _loadFonts(tester);
    await tester.runAsync(() async => WrCatalog.load());

    final provider = WishRoomProvider(_LinkInviteFakeRepoOk())
      ..catalogLoaded = true
      ..characters = WrCatalog.I.characters
      ..items = WrCatalog.I.items;

    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(
          size: const Size(kBaselineWidth, kBaselineHeight),
          textScaler: TextScaler.linear(kBaselineTextScale),
        ),
        child: ChangeNotifierProvider<WishRoomProvider>.value(
          value: provider,
          child: const MaterialApp(home: LinkInviteScreen(token: 't')),
        ),
      ),
    );
    await tester.pump();
    // [정밀진단 — 단독실행 재현성 결함 수정] RoomThumb → RoomScene의 room 배경
    // 이미지(theme='free') 비동기 디코딩이 테스트 전역 imageCache에 의존해
    // 전체 스위트에서만 우연히 통과했다. precacheImage()로 선로드.
    await tester.runAsync(() async {
      final context = tester.element(find.byType(LinkInviteScreen));
      await precacheImage(
        AssetImage(WrCatalog.I.roomImage(WrTheme.free)),
        context,
      );
    });
    await tester.pump(const Duration(milliseconds: 1200));
    expect(tester.takeException(), isNull);

    // [화면 비결정 확정 — docs/phase2_step5_baseline_result.md §5-1]
    // 화면 전역에 떠 있는 WrPetalRain(n:10)이 5회 중 2회 픽셀 diff를
    // 유발했다(precacheImage 수정 후에도 재현). Flutter의 golden 비교
    // 실패는 테스트 Zone 차원에서 비동기적으로 처리되어 try/catch로
    // 흡수되지 않는다(실측 확인). 따라서 이 화면도 "픽셀 대신 구조(rect)로
    // 검증"한다는 원칙대로 matchesGoldenFile을 판정에서 완전히 제외하고,
    // 아래 rect 비교만을 유일한 기준으로 쓴다(390x844.png는 육안 참고용
    // 기록으로만 남겨두고, 더 이상 테스트 중 비교하지 않는다).

    // [rect 기준선 — 픽셀 대신 구조로 검증] 파티클과 무관한 초대장 타이틀·
    // 카드(RoomThumb 포함)·입장 버튼의 좌표만 기록한다.
    _dumpOrCompareRects('link_invite_screen', {
      'inviteTitle': tester.getRect(
        find.textContaining('소원방에 초대했어요'),
      ),
      'roomThumb': tester.getRect(find.byType(RoomThumb)),
      'enterButton': tester.getRect(find.text('🕯 소원방에 들어가기')),
    });
  });

  // ── 8) wish_room_intro_screen — _WelcomeScreen(타이틀+버튼 2개) ──
  // [기준 상태 결정 근거는 파일 상단 "7)" 주석 참고]
  testWidgets('baseline: wish_room_intro_screen (_WelcomeScreen 분기)', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await _setBaselineViewport(tester);
    await _loadFonts(tester);
    await tester.runAsync(() async => WrCatalog.load());

    final provider = WishRoomProvider(_WelcomeFakeRepo());

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(kBaselineWidth, kBaselineHeight)),
        child: ChangeNotifierProvider<WishRoomProvider>.value(
          value: provider,
          child: const MaterialApp(home: WishRoomIntroScreen()),
        ),
      ),
    );
    await tester.pump();
    // _boot()(addPostFrameCallback)이 Future.wait([loadMyRoom, WrCatalog.load])
    // 완료 후 room==null로 즉시 _WelcomeScreen 분기 — 연출 타이머가 없으므로
    // 짧게 몇 차례만 pump해 비동기 완료를 보장한다.
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
    // [안정 상태 검증] 타이틀과 버튼 2개가 모두 화면에 존재해야 "기준
    // 상태"로 인정한다(사용자 지시: "타이틀과 버튼이 함께 보이는 시점").
    expect(find.text('귀인지도 소원방'), findsOneWidget);
    expect(find.text('✿ 첫 소원 담기'), findsOneWidget);
    expect(find.text('다른 소원방 둘러보기'), findsOneWidget);

    await expectLater(
      find.byType(WishRoomIntroScreen),
      matchesGoldenFile(
        'goldens/baseline/wish_room_intro_screen/390x844.png',
      ),
    );

    // [테스트 위생] _precacheThemeRooms(1500ms)와 _RiseInState.initState
    // (600ms)의 pending Timer를 모두 흘려보낸 뒤 위젯 트리를 비워 dispose한다.
    // 이 패턴이 없으면 "A Timer is still pending" 어서션으로 실패한다.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1600));
  });

  // ── 9) shrine_v3_gate_screen ──
  testWidgets('baseline: shrine_v3_gate_screen', (tester) async {
    await _setBaselineViewport(tester);
    await _loadFonts(tester);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(kBaselineWidth, kBaselineHeight)),
        child: ChangeNotifierProvider(
          create: (_) => AuthProvider(AuthRepository()),
          child: const MaterialApp(home: ShrineV3GateScreen()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);

    await expectLater(
      find.byType(ShrineV3GateScreen),
      matchesGoldenFile(
        'goldens/baseline/shrine_v3_gate_screen/390x844.png',
      ),
    );
  });

  // ── 10) guinji_intro_cinematic — CTA 노출 안정 상태 ──
  testWidgets('baseline: guinji_intro_cinematic', (tester) async {
    await _setBaselineViewport(tester);
    await _loadFonts(tester);

    await tester.pumpWidget(
      MaterialApp(
        home: GuinjiIntroCinematic(onStart: () async {}),
      ),
    );
    // CTA 노출(_titleAt+500=7220ms 이후 opacity 1)까지 충분히 pump.
    await tester.pump(const Duration(milliseconds: 7300));
    // 일회성 Timer(_GoldDust/_DustDot, delay 0~2700ms) 정리 대기.
    await tester.pump(const Duration(milliseconds: 3000));
    expect(tester.takeException(), isNull);
    expect(find.text('내 지도 만들기'), findsOneWidget);

    await expectLater(
      find.byType(GuinjiIntroCinematic),
      matchesGoldenFile(
        'goldens/baseline/guinji_intro_cinematic/390x844.png',
      ),
    );

    // [테스트 위생] Timer.periodic(인원 카운터) 정리.
    await tester.pumpWidget(const SizedBox.shrink());
  });

  // ── 11) guinji_map_result_screen — 샘플 데이터(수아/민서) 초기 상태 ──
  testWidgets('baseline: guinji_map_result_screen', (tester) async {
    await _setBaselineViewport(tester);
    await _loadFonts(tester);

    await tester.pumpWidget(
      _guinjiWrap(
        const GuinjiMapResultScreen(
          ownerName: '지민',
          people: _guinjiSamplePeople,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    expect(find.text('수아'), findsOneWidget);
    expect(find.text('민서'), findsOneWidget);

    await expectLater(
      find.byType(GuinjiMapResultScreen),
      matchesGoldenFile(
        'goldens/baseline/guinji_map_result_screen/390x844.png',
      ),
    );
  });

  // ── 12) story_detail_screen — 일반 full 응답(5블록) 안정 상태 ──
  testWidgets('baseline: story_detail_screen', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await AuthTokenStore.save(token: 'test-token-baseline', userId: 1);
    await _setBaselineViewport(tester);
    await _loadFonts(tester);

    await http.runWithClient(() async {
      await pumpToStoryDetail(
        tester,
        storyDetailInterpretFullResponse,
        mediaQueryData: const MediaQueryData(
          size: Size(kBaselineWidth, kBaselineHeight),
          textScaler: TextScaler.linear(kBaselineTextScale),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
    }, () => storyDetailClientWith(storyDetailInterpretFullResponse));
    expect(tester.takeException(), isNull);

    await expectLater(
      find.byType(StoryDetailScreen),
      matchesGoldenFile(
        'goldens/baseline/story_detail_screen/390x844.png',
      ),
    );

    await AuthTokenStore.clear();
  });
}
