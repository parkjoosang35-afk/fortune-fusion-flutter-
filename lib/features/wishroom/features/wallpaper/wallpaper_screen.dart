// S-01~S-07 배경화면 — docs/WALLPAPER.md · app2/wallpaper2.jsx 1:1 이식.
// WallpaperScreen(S-02 메인) · WPFullPreview(S-03) · WPMaking(S-04 iOS 진행) ·
// WPIosDone(S-05 iOS 저장완료) · WPApplied(적용 시뮬레이션: 잠금↔홈) · WPEntryCard(S-01).
//
// [픽셀 일치 3원칙] 배경화면 미리보기(WPCanvas 대체)는 네이티브 Canvas 렌더러를
// 새로 만들지 않고, docs/WALLPAPER.md §3 "같은 좌표" 원칙대로 기존 RoomScene을
// WrCanvasScaler로 감싸 그대로 쓴다 — room+equip+level에서 미리보기/실제 배경화면이
// 같은 결과를 내는 것이 FR-W-11 보장의 핵심이다(room_scene.dart 주석 참고).
//
// [플랫폼 방침 — 사용자 확정] 이 앱은 안드로이드 전용으로 빌드/배포된다(ios/ 폴더에
// 커스텀 네이티브 코드가 없음 확인됨). Android는 WishRoomWallpaperService.kt +
// WallpaperPlugin.kt로 실제 OS 라이브 배경화면이 완전히 동작하는 프로덕션 코드다.
// iOS Live Photo는 PHAssetCreationRequest 저장에 필요한 Xcode 프로젝트/Swift 빌드
// 파이프라인 자체가 이 프로젝트에 없어 실제 구현이 불가능하므로, 디자인 핸드오프의
// 화면 흐름(S-04/S-05)만 1:1로 보존하고 마지막 저장 단계만 시뮬레이션으로 유지한다
// — 이 방침은 사용자에게 명시적으로 확인받았다(2026-10-02, "iOS는 시뮬레이션으로
// 간다"는 agent 제안에 "응"으로 확정 응답).
import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart' hide Visibility;
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../application/wishroom_provider.dart';
import '../../data/models.dart';
import '../../core/theme/wr_theme.dart';
import '../../core/wr_canvas.dart';
import '../room/room_scene.dart';
import 'wallpaper_service.dart';
import '../../core/wr_nav_pill.dart';
import '../../core/wr_toast.dart';
import '../../../../core/util/image_gallery_saver.dart';
import '../../../../core/util/save_filename.dart';
import '../../../../theme/app_background.dart';

/// 지금 활성 플랫폼. 이 프로젝트는 Android 전용 빌드이므로 상수로 둔다(§4 공통 —
/// ios/ 폴더에 실제 네이티브 빌드 파이프라인이 없어 Live Photo 경로는 화면
/// 흐름만 보존하고 비활성 처리). 추후 iOS 네이티브 빌드가 추가되면 Platform.isIOS로 교체.
const bool _kIosFlow = false;

/// [v2.1 §14.4] 웹에서 "앱에서 라이브 배경화면 설정"을 눌렀을 때 쓰는 두 상수.
/// Android build.gradle.kts의 applicationId·guinji_share_kakao.dart의
/// playPackage와 동일한 값이어야 한다(패키지명 불일치 금지 — 다른 파일에
/// 이미 있는 상수를 임포트해 교차 기능 결합을 만들지 않고, 이 화면 전용
/// 상수로 복제해 둔다. 값 변경 시 두 곳 모두 갱신 필요).
const String _kPlayPackage = 'com.fortunefusion.fortune';
String get _kPlayStoreUrl => 'https://play.google.com/store/apps/details?id=$_kPlayPackage';

/// 앱의 `guinjido://svc/wish-room` 커스텀 스킴(AndroidManifest.xml ·
/// guinji_deep_link_handler.dart에 이미 등록된 `svc` host, key='wish-room' →
/// '/wish-room' 라우트로 매핑됨)과 동일한 딥링크. 웹에서 이 링크를 열면
/// 앱이 설치돼 있을 때 같은 계정의 소원방 게이트로 바로 이동한다.
const String _kAppDeepLink = 'guinjido://svc/wish-room';

class WallpaperScreen extends StatefulWidget {
  const WallpaperScreen({super.key});
  @override
  State<WallpaperScreen> createState() => _WallpaperScreenState();
}

class _WallpaperScreenState extends State<WallpaperScreen> with WidgetsBindingObserver {
  String? _roomId;
  bool _full = false;
  MakingState? _mk;
  ({String kind, String? target, Uint8List? thumb})? _done;
  final _previewKey = GlobalKey();

  // [v2.0 §3 동선 4·5 — 선택기 호출 성공 ≠ 적용 성공] 시스템 선택기(Intent)를
  // 연 "직후"에는 사용자가 아직 '설정'을 누르지 않았을 수 있다. 여기서는
  // '설정됨'으로 바로 표시하지 않고, 앱이 다시 보이게 될 때(didChangeAppLifecycleState
  // resumed) 네이티브의 실제 활성 상태를 다시 확인한 뒤에만 완료로 반영한다.
  bool _awaitingConfirm = false;
  WishRoom? _pendingRoom;

  // [v2.1 §14.4 "앱 미설치·연결 실패"] 웹에서 커스텀 스킴 딥링크가 열리지
  // 않았을 때만 true가 되어 승인된 설치 안내 시트를 띄운다. 네이티브
  // Android 경로(_applyAndroid)에는 영향이 없다.
  bool _showInstallGuide = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final p = context.read<WishRoomProvider>();
    _roomId = p.room?.id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      p.loadWallpaperStatus();
      if (p.archiveRooms.isEmpty) p.loadArchive();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // §3 동선 5 — "앱 복귀 시 시스템의 현재 서비스 정보와 엔진의 활성 방 정보를
    // 다시 확인한다". 선택기를 띄운 뒤 resumed로 돌아왔을 때만 확인하고,
    // 다른 화면을 오가며 발생하는 resumed는 _awaitingConfirm이 false라 무시된다.
    if (state == AppLifecycleState.resumed && _awaitingConfirm) {
      _confirmAfterPicker();
    }
  }

  Future<void> _confirmAfterPicker() async {
    final room = _pendingRoom;
    if (!mounted || room == null) {
      _awaitingConfirm = false;
      return;
    }
    final p = context.read<WishRoomProvider>();
    final active = await WallpaperService.isLiveWallpaperActive();
    if (!mounted) return;
    setState(() => _awaitingConfirm = false);
    if (!active) {
      // 사용자가 선택기에서 취소했거나 다른 라이브 배경화면을 선택함 — §3 동선 4.
      // '설정됨'으로 표시하지 않고 조용히 안내만 남긴다.
      return;
    }
    final ok = await p.setWallpaper(room.id, platform: 'android', target: 'BOTH', version: 1);
    if (!mounted) return;
    if (ok) {
      WrToast.show(context, '내 소원방이 라이브 배경화면으로 설정됐어요');
      setState(() => _done = (kind: 'android', target: 'BOTH', thumb: null));
    } else if (p.lastError != null) {
      WrToast.show(context, p.lastError!.message);
    }
  }

  WishRoom? _roomFor(WishRoomProvider p) {
    final r = p.room;
    if (r != null && r.id == _roomId) return r;
    for (final a in p.archiveRooms) {
      if (a.id == _roomId) return a;
    }
    return null;
  }

  // [v2.0 §3 "홈 화면·잠금 화면 버튼 정책 수정"] 라이브 배경화면이 지원하는 적용
  // 범위(홈만/잠금만/둘 다)는 기기·제조사 선택기에 따라 달라지므로, 이 앱에서
  // 임의로 세 버튼을 만들어 보장하지 않는다. 단 하나의 '라이브 배경화면 설정'
  // 동선만 제공하고, 실제 적용 범위 선택은 시스템 선택기에 맡긴다.
  Future<void> _applyAndroid(WishRoomProvider p, WishRoom room) async {
    // §4 Android — ACTION_CHANGE_LIVE_WALLPAPER 시스템 미리보기로 이동.
    // [버그2 수정 — 검은 미리보기] 과거엔 "네이티브가 이미 syncManifest로 최신
    // 상태를 쥐고 있다"고 가정했으나, 실제로는 room 변경 이벤트가 없으면
    // syncManifest가 호출된 적이 없을 수 있다(특히 캐시된 세션/딥링크 진입).
    // WishRoomWallpaperService.WpEngine.render()는 manifest == null이면
    // #12060E 단색만 그리고 즉시 리턴하므로, Intent를 쏘기 "직전"에 반드시
    // 한 번 더 명시적으로 동기화해 SharedPreferences에 최신 JSON이 커밋된
    // 뒤에 시스템 미리보기 화면이 뜨도록 순서를 보장한다.
    await WallpaperService.syncManifest(room, p.items);
    final nativeOk = await WallpaperService.requestChangeLiveWallpaper();
    if (!mounted) return;
    if (!nativeOk) {
      // §8 "지원 오류" — 네이티브가 구분해 둔 WpErrorCode를 사용자 재시도 안내로
      // 변환한다. '지원하지 않는 요청 방식입니다' 같은 뭉뚱그린 문구는 더 쓰지 않는다.
      final code = WallpaperService.lastErrorCode;
      WrToast.show(context, code?.userMessage ?? '배경화면 설정 화면을 열 수 없어요. 다시 시도해주세요.');
      return;
    }
    // 선택기는 열렸지만 아직 사용자가 '설정'을 누르지 않은 상태(§3 동선 3·4).
    // 즉시 '설정 완료'로 바꾸지 않고, 시스템 화면에서 할 일을 안내만 한다.
    _pendingRoom = room;
    setState(() => _awaitingConfirm = true);
    WrToast.show(context, '시스템 화면에서 배경화면 설정을 눌러 주세요');
  }

  /// [v2.1 §14.4 "Android 배경화면 설정"] 웹에서는 네이티브 WallpaperService
  /// 채널이 존재하지 않으므로 `_applyAndroid`를 그대로 호출할 수 없다. 대신
  /// 앱의 커스텀 스킴 딥링크(`guinjido://svc/wish-room`)를 열어 "같은
  /// 방"으로 이동을 시도하고, 앱이 설치돼 있지 않거나 열기에 실패하면
  /// 승인된 설치 안내 시트로 폴백한다 — 웹에서 OS 배경화면을 직접 적용한
  /// 것처럼 표시하지 않는다(§14.4 마지막 문단).
  Future<void> _applyFromWeb(WishRoom room) async {
    bool opened = false;
    try {
      opened = await launchUrl(Uri.parse(_kAppDeepLink), mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
    if (!mounted) return;
    if (opened) {
      WrToast.show(context, '앱에서 같은 소원방을 열었는지 확인해 주세요');
      return;
    }
    // 커스텀 스킴을 열 수 없음 = 앱 미설치이거나 이 브라우저가 스킴 처리를
    // 지원하지 않음. 두 경우 모두 "연결 실패"로 간주해 설치 안내를 보여준다.
    setState(() => _showInstallGuide = true);
  }

  /// §8 "정지 이미지 저장" — 배경화면 설정과 분리된 보조 메뉴. 실제 OS
  /// 배경화면을 바꾸지 않고 현재 소원방의 정지 프레임만 갤러리(사진 앱,
  /// 웹은 브라우저 다운로드)에 저장한다.
  ///
  /// [REQ-09 — 귀인지도_저장기능_정상화_개발지시서_v1.0] 과거에는 이 화면만
  /// '이미지가 저장됐어요'/'정지 이미지 파일 다운로드를 요청했어요'라는
  /// 별도 문구를 썼으나, REQ-09가 전 화면 공통 성공 문구("갤러리에
  /// 저장했어요" / "파일 다운로드를 시작했어요")로 통일할 것을 명시
  /// 요구사항으로 규정하므로 이를 따른다.
  Future<void> _saveStillImage(WishRoom room) async {
    final bytes = await _captureStillFrame();
    if (!mounted) return;
    if (bytes == null) {
      WrToast.show(context, '이미지를 만들지 못했어요. 다시 시도해주세요.');
      return;
    }
    // [REQ-05] 원인별 안내로 교체.
    // [REQ-09] 파일명 규칙 통일: guinji_{서비스}_{결과ID}_{yyyyMMdd_HHmmss}.
    final result = await saveImageBytesToGalleryDetailed(
      bytes,
      name: buildSaveFileName('wish', room.id),
    );
    if (!mounted) return;
    WrToast.show(
      context,
      result.isSuccess
          ? gallerySaveSuccessMessage()
          : (result.failureMessage ?? '저장에 실패했어요. 잠시 후 다시 시도해주세요.'),
    );
  }

  Future<Uint8List?> _captureStillFrame() async {
    try {
      final boundary = _previewKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return null;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data?.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  /// [대표 신고 2026-11 — "배경화면을 소원방에서 삭제 가능하게 해야지"]
  /// 지금까지는 라이브 배경화면을 설정만 할 수 있고 해제하는 화면 내 동선이
  /// 전혀 없었다(네이티브 clearNative()/repo.clearWallpaper()는 이미
  /// 구현돼 있었지만 어떤 화면에서도 호출되지 않음). 설치 직후 실수로
  /// 설정했거나 다른 배경화면으로 바꾸고 싶을 때 앱 밖(시스템 설정)까지
  /// 나가지 않고 바로 해제할 수 있도록 확인 다이얼로그 + 해제 버튼을 추가한다.
  Future<void> _confirmClearWallpaper(WishRoomProvider p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: WrC.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('배경화면을 해제할까요?', style: WrF.display(16)),
        content: Text(
          '휴대폰 배경화면이 기본 모습으로 돌아가요.\n소원방은 그대로 남아있고, 언제든 다시 설정할 수 있어요.',
          style: WrF.body(13, color: WrC.muted, height: 1.6),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('취소', style: WrF.body(13.5, color: WrC.muted)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text('해제하기', style: WrF.body(13.5, w: FontWeight.w800, color: WrC.blossom)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final success = await p.clearWallpaper();
    if (!mounted) return;
    WrToast.show(
      context,
      success ? '배경화면을 해제했어요' : (p.lastError?.message ?? '해제에 실패했어요. 다시 시도해주세요.'),
    );
  }

  Future<void> _makeIOS(WishRoomProvider p, WishRoom room) async {
    // iOS Live Photo 파이프라인은 이 프로젝트에 네이티브 빌드 기반이 없어 실제
    // PHAssetCreationRequest 저장은 불가능하다 — S-04/S-05 화면 흐름(디자인 검수용)만
    // 1:1 재현하고, 마지막 저장 단계만 시뮬레이션으로 대체한다. 사용자 확정 방침:
    // Android는 완전한 프로덕션 코드, iOS는 네이티브 빌드 인프라 부재로 시뮬레이션.
    final state = MakingState();
    setState(() => _mk = state);
    await Future.delayed(const Duration(milliseconds: 500));
    for (var i = 1; i <= 8; i++) {
      if (state.cancelled) return;
      await Future.delayed(const Duration(milliseconds: 90));
      if (mounted) setState(() => state.p = i * 4);
    }
    if (state.cancelled) return;
    if (mounted) setState(() { state.stage = 1; state.p = 60; });
    await Future.delayed(const Duration(milliseconds: 600));
    if (state.cancelled) return;
    final thumb = await _captureStillFrame();
    if (mounted) setState(() { state.stage = 2; state.p = 94; state.thumb = thumb; });
    await Future.delayed(const Duration(milliseconds: 700));
    if (!mounted || state.cancelled) return;
    final ok = await p.setWallpaper(room.id, platform: 'ios', target: 'BOTH', version: 1);
    if (!mounted) return;
    setState(() => _mk = null);
    if (ok) {
      setState(() => _done = (kind: 'ios', target: null, thumb: thumb));
    } else if (p.lastError != null) {
      WrToast.show(context, p.lastError!.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: wrThemeData(),
      child: Scaffold(
        backgroundColor: AppBackground.base,
        body: Consumer<WishRoomProvider>(builder: (context, p, __) {
          final room = _roomFor(p);
          final st = p.wallpaperStatus;
          final isSet = st.isSet && st.roomId == _roomId;
          final fulfilled = room?.status == RoomStatus.ARCHIVED;

          return Stack(children: [
            SafeArea(
            child: Column(children: [
              // app2/wallpaper2.jsx › TopBar(title="소원방 배경화면") nav 기본값 true로
              // NavPill(뒤로가기+귀인지도 홈)이 좌측에 온다. [버그수정 — 전수감사] 기존엔
              // 단순 뒤로가기 아이콘만 있고 "귀인지도 홈" 버튼이 없었다.
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Row(children: [
                  WrNavPill(onBack: () => Navigator.of(context).maybePop(), onExitHome: () => wrExitHome(context)),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
                    // [v2.0 §8 "화면·문구·오류 수정" 진입 제목] '소원방 배경화면' → '내 소원방 배경화면'.
                    Text('내 소원방 배경화면', style: WrF.display(16)),
                    if (room != null) Text('${room.levelName} · v1', style: WrF.mono()),
                  ])),
                  const SizedBox(width: 48),
                ]),
              ),
              Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(18, 6, 18, 40), children: [
                // ── 미리보기 카드 9:19.5 + 설명 ──
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  GestureDetector(
                    onTap: room == null ? null : () => setState(() => _full = true),
                    child: Container(
                      width: 150,
                      height: 150 * 19.5 / 9,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        color: const Color(0xFF12060E),
                        border: Border.all(color: const Color(0xFF3A2C38), width: 6),
                        boxShadow: const [
                          BoxShadow(color: Color(0x99000000), blurRadius: 40, offset: Offset(0, 16)),
                          BoxShadow(color: Color(0x2EF2628F), blurRadius: 40),
                        ],
                      ),
                      child: Stack(fit: StackFit.expand, children: [
                        if (room != null)
                          RepaintBoundary(key: _previewKey, child: WrCanvasScaler(child: RoomScene(room: room, items: p.items, frozen: true, lowFx: true)))
                        else
                          const Center(child: Icon(Icons.auto_awesome, color: Colors.white24, size: 40)),
                        const Positioned(
                          left: 0, right: 0, bottom: 8,
                          child: Text('눌러서 크게 보기', textAlign: TextAlign.center,
                              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 10, color: Color(0xCCFFF6EC))),
                        ),
                      ]),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(child: Padding(padding: const EdgeInsets.only(top: 2), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_kIosFlow ? 'IOS · LIVE PHOTO' : 'ANDROID · LIVE WALLPAPER', style: WrF.mono(color: WrC.blossom2)),
                    const SizedBox(height: 6),
                    Text('내 소원방을 그대로,\n매일 보이는 곳에', style: WrF.display(18, height: 1.35)),
                    const SizedBox(height: 8),
                    Text('버튼도 광고도 없이, 소원방만 보여요. 촛불이 흔들리고 꽃잎이 내려요.',
                        style: WrF.body(12.5, color: WrC.muted, height: 1.65)),
                    const SizedBox(height: 10),
                    if (room != null)
                      Wrap(spacing: 5, runSpacing: 5, children: [
                        _chip('Lv.${room.level}'),
                        if (fulfilled) _chip('이루어짐'),
                      ]),
                  ]))),
                ]),
                const SizedBox(height: 16),

                // ── 설정 상태 카드 ──
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  decoration: WrDeco.card,
                  child: Row(children: [
                    Container(width: 9, height: 9, decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isSet ? const Color(0xFF7BE0A8) : Colors.white.withValues(alpha: .25),
                      boxShadow: isSet ? const [BoxShadow(color: Color(0xFF7BE0A8), blurRadius: 10)] : null,
                    )),
                    const SizedBox(width: 10),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      // [v2.0 §8 "완료 상태" 문구] 시스템 서비스·활성 스냅샷 확인 후에만
                      // 노출되는 st(=wallpaperStatus)를 기준으로 '라이브 배경화면으로
                      // 설정됐어요'라고 표시한다 — 선택기를 연 것만으로는 isSet이 true가
                      // 되지 않는다(서버 PUT은 네이티브 적용 확인 이후에만 호출됨).
                      Text(
                        isSet
                            ? (st.platform == 'ios' ? 'Live Photo 로 저장됨' : '내 소원방이 라이브 배경화면으로 설정됐어요')
                            : '아직 배경화면이 아니에요',
                        style: WrF.body(13, w: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isSet
                            ? (st.needsUpdate ? '소원방이 자랐어요 · v${st.version} → v${st.latestVersion}'
                                : st.autoSynced ? '소원방이 바뀌면 자동으로 따라 바뀌어요' : 'v${st.version} · 최신 모습이에요')
                            : '소원방이 자랄 때마다 배경화면도 함께 자라요',
                        style: WrF.body(10.5, color: WrC.muted),
                      ),
                    ])),
                    if (isSet && st.needsUpdate) Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: WrC.blossom, borderRadius: BorderRadius.circular(999)),
                      child: const Text('N', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
                    ),
                  ]),
                ),
                const SizedBox(height: 14),

                // ── 주 버튼 ──
                // [v2.0 §3 "홈 화면·잠금 화면 버튼 정책 수정"] 적용 위치는 OS·제조사
                // 선택기의 지원 범위에 따라 달라지므로, 이 앱이 임의로 '홈만/잠금만'을
                // 보장하는 버튼을 만들지 않는다. 단일 '라이브 배경화면 설정' 버튼 +
                // 안내 문구만 제공하고, 실제 적용 위치 선택은 시스템 선택기에 맡긴다.
                //
                // [v2.1 §14.4] 웹(kIsWeb)에서는 네이티브 채널이 없으므로 같은
                // 버튼이 "앱에서 라이브 배경화면 설정"으로 문구가 바뀌고
                // _applyFromWeb(딥링크 시도 → 실패 시 설치 안내)로 동작한다.
                // 웹에서 OS 배경화면을 직접 적용한 것처럼 보이는 문구("설정 중",
                // "설정됨")는 쓰지 않는다.
                if (!_kIosFlow) ...[
                  SizedBox(width: double.infinity, height: 54, child: ElevatedButton(
                    onPressed: room == null || _awaitingConfirm ? null
                        : (kIsWeb ? () => _applyFromWeb(room) : () => _applyAndroid(p, room)),
                    style: ElevatedButton.styleFrom(backgroundColor: WrC.blossom, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                    child: Text(
                      kIsWeb
                          ? '앱에서 라이브 배경화면 설정'
                          : (_awaitingConfirm ? '시스템 화면에서 설정해주세요…' : (isSet ? '다시 설정하기' : '움직이는 배경화면으로 설정')),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16),
                    ),
                  )),
                  const SizedBox(height: 8),
                  Text(
                    kIsWeb
                        ? '앱이 설치돼 있으면 같은 소원방으로 바로 이동해요'
                        : '다음 화면에서 적용 위치를 선택해 주세요. 선택지는 기기에 따라 달라요',
                    textAlign: TextAlign.center, style: WrF.body(11.5, color: WrC.muted, height: 1.5),
                  ),
                  const SizedBox(height: 10),
                  Center(child: GestureDetector(
                    onTap: room == null ? null : () => _saveStillImage(room),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                      decoration: WrDeco.chip,
                      // §8/§14.4 "정지 이미지 저장" — 배경화면 설정과 분리된 보조 메뉴.
                      child: Text('정지 이미지 저장', style: WrF.body(12, color: WrC.fg)),
                    ),
                  )),
                ] else ...[
                  SizedBox(width: double.infinity, height: 54, child: ElevatedButton(
                    onPressed: room == null ? null : () => _makeIOS(p, room),
                    style: ElevatedButton.styleFrom(backgroundColor: WrC.blossom, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                    child: Text(isSet && st.needsUpdate ? '새 모습으로 Live Photo 다시 만들기' : 'Live Photo 만들어 저장',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
                  )),
                  const SizedBox(height: 8),
                  Text('잠금 화면에서 깨울 때마다 소원방이 움직여요', textAlign: TextAlign.center, style: WrF.body(12, color: WrC.muted, height: 1.6)),
                ],
                if (isSet && st.platform == 'android')
                  Padding(padding: const EdgeInsets.only(top: 10), child: Center(child: GestureDetector(
                    onTap: () => setState(() => _done = (kind: 'android', target: st.target, thumb: null)),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                      decoration: WrDeco.chip,
                      child: Text('적용된 모습 다시 보기', style: WrF.body(12, color: WrC.fg)),
                    ),
                  ))),
                // [대표 신고 2026-11] 배경화면 해제 — 설정된 상태일 때만 노출.
                // 실수로 바로 해제되지 않도록 _confirmClearWallpaper가 확인
                // 다이얼로그를 먼저 띄운다. 붉은 계열 아웃라인으로 "주 버튼"과
                // 시각적으로 구분해, 실수로 누르기 쉬운 자리에 두지 않는다.
                if (isSet)
                  Padding(padding: const EdgeInsets.only(top: 10), child: Center(child: GestureDetector(
                    onTap: () => _confirmClearWallpaper(p),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: WrC.blossom.withValues(alpha: 0.55)),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.wallpaper_outlined, size: 14, color: WrC.blossom),
                        const SizedBox(width: 5),
                        Text('배경화면 해제', style: WrF.body(12.5, w: FontWeight.w700, color: WrC.blossom)),
                      ]),
                    ),
                  ))),

                // ── S-06 보존된 소원방 ──
                const SizedBox(height: 22),
                Text('보존된 소원방', style: WrF.display(14)),
                const SizedBox(height: 4),
                Text('이루어진 소원방도 배경화면으로 둘 수 있어요', style: WrF.body(12, color: WrC.muted)),
                const SizedBox(height: 10),
                if (p.room != null)
                  _WPRoomRow(room: p.room!, items: p.items, on: _roomId == p.room!.id, set: isSet && st.roomId == p.room!.id,
                      onTap: () => setState(() => _roomId = p.room!.id), label: '지금 밝히는 소원방'),
                ...p.archiveRooms.map((r) => Padding(padding: const EdgeInsets.only(top: 8), child: _WPRoomRow(
                    room: r, items: p.items, on: _roomId == r.id, set: isSet && st.roomId == r.id,
                    onTap: () => setState(() => _roomId = r.id), label: '이루어진 소원방'))),
                if (p.archiveRooms.isEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: WrC.line, style: BorderStyle.solid)),
                  alignment: Alignment.center,
                  child: Text('소원이 이루어지면 이곳에 머물러요', style: WrF.body(12, color: WrC.muted)),
                )),
              ])),
            ]),
            ),
            if (_full && room != null)
              WPFullPreview(room: room, items: p.items, onClose: () => setState(() => _full = false)),
            if (_mk != null)
              WPMaking(state: _mk!, onCancel: () { _mk!.cancelled = true; setState(() => _mk = null); }),
            if (_done != null && _done!.kind == 'ios' && room != null)
              WPIosDone(thumb: _done!.thumb, room: room, items: p.items, onClose: () => setState(() => _done = null)),
            if (_done != null && _done!.kind == 'android' && room != null)
              WPApplied(room: room, items: p.items, target: _done!.target, onClose: () => setState(() => _done = null)),
            // [v2.1 §14.4 "앱 미설치·연결 실패"] 웹에서 딥링크가 열리지 않았을
            // 때만 노출. 승인된 Play 스토어 주소만 사용하고, 임의 주소를
            // 만들지 않는다(guinji_share_kakao.dart의 playPackage와 동일 값).
            if (_showInstallGuide)
              WPWebInstallGuide(onClose: () => setState(() => _showInstallGuide = false)),
          ]);
        }),
      ),
    );
  }

  Widget _chip(String t) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4), decoration: WrDeco.chip,
      child: Text(t, style: WrF.body(10.5, color: WrC.fg)));

}

/// S-04 Live Photo 진행 상태 — WallpaperScreen과 WPMaking이 함께 참조하므로
/// (library_private_types_in_public_api 방지) 비공개 접두사 없이 노출한다.
class MakingState {
  int stage = 0;
  int p = 0;
  Uint8List? thumb;
  bool cancelled = false;
}

class _WPRoomRow extends StatelessWidget {
  const _WPRoomRow({required this.room, required this.items, required this.on, required this.set, required this.onTap, required this.label});
  final WishRoom room; final List<WrItem> items; final bool on, set; final VoidCallback onTap; final String label;
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16), color: WrC.card,
          border: Border.all(color: on ? WrC.blossom2 : WrC.cardBorder),
          boxShadow: on ? const [BoxShadow(color: Color(0x40F2628F), blurRadius: 18)] : null,
        ),
        child: Row(children: [
          Container(
            width: 46, height: 72, clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), color: WrC.bg1),
            // G-4 RoomThumb — [버그수정 — 전수감사] items:const[] 고정으로 장식이 전혀 반영되지 않던 버그.
            // [버그수정 — 전수감사] app2/wallpaper2.jsx › WPRoomRow(): `<RoomThumb ... focus={.45}
            // zoom={1}/>` — 세로가 긴 46×72 썸네일 전용 비율(focus:.22,zoom:1.5는 다른
            // 가로형 카드 값)과 불일치했다. ARCHIVED(완성)는 `{...r,...s,brightness:1}`도 반영.
            child: Stack(children: [
              Positioned.fill(child: RoomThumb(room: room, items: items, w: 46, h: 72, focus: .45, zoom: 1,
                brightnessOverride: room.status == RoomStatus.ARCHIVED ? 1 : null)),
              if (room.status == RoomStatus.ARCHIVED) const Positioned(right: 2, bottom: 2, child: _MiniSeal()),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$label · Lv.${room.level}', style: WrF.body(10.5, w: FontWeight.w700, color: room.status == RoomStatus.ARCHIVED ? WrC.glow : WrC.blossom2)),
            const SizedBox(height: 3),
            Text(room.text, maxLines: 1, overflow: TextOverflow.ellipsis, style: WrF.body(13, w: FontWeight.w700)),
            if (room.status == RoomStatus.ARCHIVED && room.completedAt != null)
              Text('${_fmt(room.completedAt!)} 이루어짐', style: WrF.body(10.5, color: WrC.muted)),
          ])),
          if (set) Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), border: Border.all(color: const Color(0xFF7BE0A8))),
            child: const Text('사용 중', style: TextStyle(fontSize: 10, color: Color(0xFFAEF0C8))),
          )
          else Padding(padding: const EdgeInsets.only(right: 6), child: Text(on ? '◉' : '○', style: TextStyle(color: on ? WrC.blossom2 : WrC.muted, fontSize: 16))),
        ]),
      ),
    );
  }

  String _fmt(DateTime t) => '${t.year}.${t.month.toString().padLeft(2, '0')}.${t.day.toString().padLeft(2, '0')}';
}

class _MiniSeal extends StatelessWidget {
  const _MiniSeal();
  @override
  Widget build(BuildContext context) => Container(
      width: 16, height: 16, alignment: Alignment.center,
      decoration: const BoxDecoration(color: WrC.accent, shape: BoxShape.circle),
      child: const Text('成', style: TextStyle(fontFamily: 'NotoSerifKR', fontWeight: FontWeight.w900, fontSize: 9, color: Color(0xFFFFF9E8))));
}

// ─────────────────── S-03 전체 미리보기(정지 프레임 · 안전영역) ───────────────────
class WPFullPreview extends StatefulWidget {
  const WPFullPreview({super.key, required this.room, required this.items, required this.onClose});
  final WishRoom room; final List<WrItem> items; final VoidCallback onClose;
  @override
  State<WPFullPreview> createState() => _WPFullPreviewState();
}

class _WPFullPreviewState extends State<WPFullPreview> {
  bool _safe = true;
  @override
  Widget build(BuildContext context) {
    return Material(color: Colors.black, child: Stack(fit: StackFit.expand, children: [
      WrCanvasScaler(child: RoomScene(room: widget.room, items: widget.items, frozen: true)),
      if (_safe) ...[
        Positioned(left: 0, right: 0, top: 0, height: 0.14 * MediaQuery.of(context).size.height, child: Container(
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Color(0xE6A0DCFF), width: 1.5)),
            color: Color(0x3878C8FF),
          ),
          alignment: Alignment.bottomRight,
          padding: const EdgeInsets.only(right: 12, bottom: 6),
          child: const Text('SAFE TOP · 14% · 시계', style: TextStyle(fontFamily: 'IBMPlexMono', fontSize: 9, color: Color(0xFFCDEEFF))),
        )),
        Positioned(left: 0, right: 0, bottom: 0, height: 0.08 * MediaQuery.of(context).size.height, child: Container(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: Color(0xE6A0DCFF), width: 1.5)),
            color: Color(0x3878C8FF),
          ),
          alignment: Alignment.topRight,
          padding: const EdgeInsets.only(right: 12, top: 6),
          child: const Text('SAFE BOTTOM · 8% · 독', style: TextStyle(fontFamily: 'IBMPlexMono', fontSize: 9, color: Color(0xFFCDEEFF))),
        )),
      ],
      Positioned(left: 14, right: 14, bottom: MediaQuery.of(context).size.height * .1, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        GestureDetector(onTap: () => setState(() => _safe = !_safe), child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8), decoration: WrDeco.chip,
          child: Text(_safe ? '안전영역 숨기기' : '안전영역 보기', style: WrF.body(12.5, w: FontWeight.w700)),
        )),
        const SizedBox(width: 8),
        GestureDetector(onTap: widget.onClose, child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), decoration: WrDeco.chip,
          child: Text('✕ 닫기', style: WrF.body(12.5, w: FontWeight.w700)),
        )),
      ])),
    ]));
  }
}

// ─────────────────── S-04 Live Photo 생성 진행(iOS) ───────────────────
class WPMaking extends StatelessWidget {
  const WPMaking({super.key, required this.state, required this.onCancel});
  final MakingState state; final VoidCallback onCancel;
  static const _labels = ['소원방을 그리는 중', '움직임을 담는 중', '사진에 저장하는 중'];
  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      GestureDetector(onTap: () {}, child: Container(color: const Color(0x99000000))),
      Center(child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 32), padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
        decoration: WrDeco.sheet,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 96, height: 96 * 19.5 / 9, clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), color: const Color(0xFF1A0A14),
                border: Border.all(color: const Color(0xFF3A2C38), width: 3)),
            child: state.thumb != null ? Image.memory(state.thumb!, fit: BoxFit.cover)
                : const DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(colors: [Color(0x59FFD28C), Colors.transparent]))),
          ),
          const SizedBox(height: 14),
          Text('LIVE PHOTO · ${(state.stage + 1).toString().padLeft(2, '0')} / 03', style: WrF.mono(color: WrC.blossom2)),
          const SizedBox(height: 6),
          Text(_labels[state.stage], style: WrF.display(18)),
          const SizedBox(height: 14),
          ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(
              value: state.p / 100, minHeight: 8, backgroundColor: const Color(0x14FFFFFF),
              valueColor: const AlwaysStoppedAnimation(WrC.glow))),
          const SizedBox(height: 8),
          Text('${state.p}%', style: WrF.display(14, color: WrC.glow)),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onCancel, style: OutlinedButton.styleFrom(side: BorderSide(color: WrC.line)), child: const Text('그만두기')),
        ]),
      )),
    ]);
  }
}

// ─────────────────── S-05 저장 완료 · 설정 안내(iOS) ───────────────────
class WPIosDone extends StatelessWidget {
  const WPIosDone({super.key, required this.thumb, required this.room, required this.items, required this.onClose});
  final Uint8List? thumb; final WishRoom room; final List<WrItem> items; final VoidCallback onClose;
  static const _steps = [
    ('설정 앱', '배경화면 → 새로운 배경화면 추가'),
    ('사진', 'Live Photo 선택'),
    ('소원방', '방금 저장된 소원방 선택'),
    ('재생 버튼', '켜두면 깨울 때마다 움직여요'),
    ('추가', '배경화면 세트로 설정'),
  ];
  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      GestureDetector(onTap: onClose, child: Container(color: const Color(0x99000000))),
      Align(alignment: Alignment.bottomCenter, child: Container(
        margin: const EdgeInsets.all(10), padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
        decoration: WrDeco.sheet,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 64, height: 64 * 19.5 / 9, clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFF3A2C38), width: 2)),
              child: thumb != null ? Image.memory(thumb!, fit: BoxFit.cover) : const ColoredBox(color: Color(0xFF1A0A14)),
            ),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('SAVED · 사진 앱', style: WrF.mono(color: WrC.blossom2)),
              const SizedBox(height: 4),
              Text('소원방을\n사진에 담았어요', style: WrF.display(19, height: 1.35)),
            ])),
          ]),
          const SizedBox(height: 12),
          Text('iPhone 은 배경화면을 직접 바꿀 수 없어서, 아래 순서로 한 번만 설정해 주세요.',
              style: WrF.body(12.5, color: WrC.muted, height: 1.6)),
          const SizedBox(height: 10),
          ...List.generate(_steps.length, (i) {
            final (a, b) = _steps[i];
            return Padding(padding: const EdgeInsets.only(bottom: 6), child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: WrC.card,
                  border: Border.all(color: i == 3 ? const Color(0x80F5CF6A) : WrC.cardBorder)),
              child: Row(children: [
                Container(width: 22, height: 22, alignment: Alignment.center,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: i == 3 ? WrC.glow : const Color(0x40F2628F)),
                  child: Text('${i + 1}', style: TextStyle(fontFamily: 'NotoSerifKR', fontWeight: FontWeight.w900, fontSize: 11, color: i == 3 ? const Color(0xFF2A1A14) : Colors.white))),
                const SizedBox(width: 10),
                Expanded(child: Text.rich(TextSpan(children: [
                  TextSpan(text: a, style: const TextStyle(fontWeight: FontWeight.w700)),
                  TextSpan(text: ' · $b'),
                ]), style: WrF.body(12, height: 1.45))),
              ]),
            ));
          }),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: OutlinedButton(
              onPressed: () => showDialog(context: context, barrierColor: Colors.transparent, builder: (_) => WPApplied(room: room, items: items, target: 'LOCK', ios: true, onClose: () => Navigator.of(context).pop())),
              style: OutlinedButton.styleFrom(side: BorderSide(color: WrC.line)), child: const Text('잠금 화면 보기'))),
            const SizedBox(width: 8),
            Expanded(child: ElevatedButton(
              onPressed: onClose,
              style: ElevatedButton.styleFrom(backgroundColor: WrC.blossom),
              child: const Text('확인', style: TextStyle(color: Colors.white)))),
          ]),
        ]),
      )),
    ]);
  }
}

// ─────────────────── 적용 시뮬레이션 — 잠금 화면 ↔ 홈 화면 ───────────────────
// [방침] Android: syncManifest()로 네이티브가 이미 실제 OS 배경화면을 그리고 있으므로,
// 여기서는 "설정이 잘 적용됐는지" 사용자에게 보여주는 확인 연출이다(실동작은 네이티브).
// iOS: 네이티브 빌드 기반이 없어 이 오버레이 자체가 곧 전체 시뮬레이션이다.
class WPApplied extends StatefulWidget {
  const WPApplied({super.key, required this.room, required this.items, required this.target, this.ios = false, required this.onClose});
  final WishRoom room; final List<WrItem> items; final String? target; final bool ios; final VoidCallback onClose;
  @override
  State<WPApplied> createState() => _WPAppliedState();
}

class _WPAppliedState extends State<WPApplied> {
  late String _scene = widget.target == 'HOME' ? 'home' : 'lock';
  late DateTime _clock = DateTime.now();
  Timer? _clockTimer;
  bool _playing = true;
  Timer? _playTimer;

  @override
  void initState() {
    super.initState();
    _clockTimer = Timer.periodic(const Duration(seconds: 15), (_) { if (mounted) setState(() => _clock = DateTime.now()); });
    if (widget.ios) _armPlay();
  }

  void _armPlay() {
    setState(() => _playing = true);
    _playTimer?.cancel();
    _playTimer = Timer(const Duration(seconds: 3), () { if (mounted) setState(() => _playing = false); });
  }

  @override
  void dispose() { _clockTimer?.cancel(); _playTimer?.cancel(); super.dispose(); }

  static const _apps = ['메시지', '사진', '카메라', '날씨', '캘린더', '지도', '음악', '메모'];

  @override
  Widget build(BuildContext context) {
    final showWp = _scene == 'lock' ? widget.target != 'HOME' : widget.target != 'LOCK';
    final hh = _clock.hour, mm = _clock.minute.toString().padLeft(2, '0');
    const days = ['일', '월', '화', '수', '목', '금', '토'];
    return Material(color: Colors.black, child: GestureDetector(
      onTap: () { if (widget.ios && _scene == 'lock') _armPlay(); },
      child: Stack(fit: StackFit.expand, children: [
        if (showWp)
          (widget.ios && !_playing)
              ? WrCanvasScaler(child: RoomScene(room: widget.room, items: widget.items, frozen: true))
              : WrCanvasScaler(child: RoomScene(room: widget.room, items: widget.items))
        else
          const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF223344), Color(0xFF111122)]))),
        if (_scene == 'lock') IgnorePointer(child: Stack(children: [
          Positioned(top: 64, left: 0, right: 0, child: Column(children: [
            Text('${_clock.month}월 ${_clock.day}일 ${days[_clock.weekday % 7]}요일', style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600)),
            Text('$hh:$mm', style: const TextStyle(color: Colors.white, fontSize: 84, height: 1, fontWeight: FontWeight.w700)),
          ])),
          if (widget.ios) Positioned(top: 210, left: 0, right: 0, child: Center(child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: WrDeco.chip,
            child: Text(_playing ? '◉ LIVE · 재생 중' : '화면을 눌러 다시 깨우기', style: const TextStyle(fontSize: 11, color: Colors.white)))),
          ),
        ])) else IgnorePointer(child: Padding(padding: const EdgeInsets.only(top: 70, left: 22, right: 22), child: Wrap(
          spacing: 8, runSpacing: 18,
          children: _apps.map((a) => SizedBox(width: 58, child: Column(children: [
            Container(width: 58, height: 58, decoration: BoxDecoration(borderRadius: BorderRadius.circular(15), color: Colors.white.withValues(alpha: .16))),
            const SizedBox(height: 5),
            Text(a, style: const TextStyle(fontSize: 11, color: Colors.white)),
          ]))).toList(),
        ))),
        Positioned(left: 0, right: 0, bottom: _scene == 'lock' ? 110 : 128, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (!widget.ios && widget.target == 'BOTH') Padding(padding: const EdgeInsets.only(right: 8), child: GestureDetector(
            onTap: () => setState(() => _scene = _scene == 'lock' ? 'home' : 'lock'),
            child: Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8), decoration: WrDeco.chip,
              child: Text(_scene == 'lock' ? '↑ 홈 화면 보기' : '↓ 잠금 화면 보기', style: WrF.body(12.5, w: FontWeight.w700))))),
          GestureDetector(onTap: widget.onClose, child: Container(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), decoration: WrDeco.chip,
            child: Text('소원방으로', style: WrF.body(12.5, w: FontWeight.w700)))),
        ])),
        Positioned(top: 58, right: 14, child: Text(widget.ios ? 'SIMULATION · iOS' : 'SIMULATION · ANDROID', style: WrF.mono(color: Colors.white54))),
      ]),
    ));
  }
}

// ─────────────────── [v2.1 §14.4] 웹 전용 "앱 미설치·연결 실패" 설치 안내 ───────────────────
// 승인된 Play 스토어 주소(_kPlayStoreUrl, guinji_share_kakao.dart의 playPackage와
// 같은 패키지명)만 사용한다. 임의 설치 주소를 만들지 않는다 — §14.4 마지막 문단.
class WPWebInstallGuide extends StatelessWidget {
  const WPWebInstallGuide({super.key, required this.onClose});
  final VoidCallback onClose;

  Future<void> _openStore() async {
    try {
      await launchUrl(Uri.parse(_kPlayStoreUrl), mode: LaunchMode.externalApplication);
    } catch (_) {/* 스토어를 열 수 없어도 시트는 유지해 사용자가 다시 시도할 수 있게 한다 */}
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      GestureDetector(onTap: onClose, child: Container(color: const Color(0x99000000))),
      Center(child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 32), padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
        decoration: WrDeco.sheet,
        // [반응형 화면 규격 통일 지시서] Column(mainAxisSize: min)만 쓰면
        // 좁은 화면(320x568)에서 textScale을 올릴 때 안내 문구 3줄 + 버튼
        // 2개가 Center의 암묵적 세로 제약을 넘어서면서 바닥이 잘린다.
        // 실측 @2.0 226px, @2.5 698px 세로 오버플로 확인
        // (test/wallpaper_screen_overflow_test.dart 참고).
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('앱 연결이 필요해요', style: WrF.display(18)),
          const SizedBox(height: 8),
          Text(
            '라이브 배경화면은 휴대폰에 설치된 귀인지도 앱이 직접 설정해요.\n'
            '앱이 없거나 열리지 않았다면 아래에서 설치한 뒤, 같은 계정으로 들어와\n'
            '같은 소원방을 다시 확인해 주세요.',
            style: WrF.body(12.5, color: WrC.muted, height: 1.6),
          ),
          const SizedBox(height: 16),
          SizedBox(width: double.infinity, height: 48, child: ElevatedButton(
            onPressed: _openStore,
            style: ElevatedButton.styleFrom(backgroundColor: WrC.blossom, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
            child: const Text('앱 설치하러 가기', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14.5)),
          )),
          const SizedBox(height: 8),
          SizedBox(width: double.infinity, child: OutlinedButton(
            onPressed: onClose,
            style: OutlinedButton.styleFrom(side: BorderSide(color: WrC.line)),
            child: const Text('나중에 하기'),
          )),
        ])),
      )),
    ]);
  }
}

// ─────────────────── S-01 진입 카드(RoomMenu · 소원방 돌보기 시트) ───────────────────
class WPEntryCard extends StatelessWidget {
  const WPEntryCard({super.key, required this.room});
  final WishRoom room;
  @override
  Widget build(BuildContext context) {
    final p = context.watch<WishRoomProvider>();
    final st = p.wallpaperStatus;
    final set = st.isSet && st.roomId == room.id;
    final hot = room.level >= 3 && !set;
    return GestureDetector(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WallpaperScreen())),
      child: Container(
        width: double.infinity, margin: const EdgeInsets.only(top: 12), padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16), color: WrC.card,
          border: Border.all(color: hot ? const Color(0x8CF5CF6A) : WrC.cardBorder),
          boxShadow: hot ? const [BoxShadow(color: Color(0x2EF5CF6A), blurRadius: 20)] : null,
        ),
        child: Row(children: [
          Container(
            width: 34, height: 60, clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: const Color(0xFF3A2C38), width: 2)),
            // G-4 RoomThumb — [버그수정 — 전수감사] items:const[] 고정으로 장식이 전혀 반영되지 않던 버그.
            // [버그수정 — 전수감사] app2/wallpaper2.jsx › WPEntryCard(): `<RoomThumb ... focus={.45}
            // zoom={1}/>` — 세로형 34×60 썸네일에 다른 카드의 focus/zoom 값이 섞여 있었다.
            child: RoomThumb(room: room, items: p.items, w: 34, h: 60, focus: .45, zoom: 1),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('배경화면으로 설정', style: WrF.body(13.5, w: FontWeight.w700)),
            const SizedBox(height: 2),
            // [v2.1 §14.4] 웹에서는 이 카드가 곧바로 OS 배경화면을 바꾸지
            // 않고 "앱에서 라이브 배경화면 설정" 화면으로 안내하므로 문구를
            // 구분한다(set 상태는 플랫폼과 무관하게 서버 st 기준 그대로 유지).
            Text(
              set
                  ? '설정됨 · 소원방과 함께 자라요'
                  : hot
                      ? '지금 소원방이 가장 예쁠 때예요'
                      : (kIsWeb ? '앱에서 매일 보이는 배경화면으로 설정해요' : '앱을 열지 않아도 매일 보여요'),
              style: WrF.body(11, color: WrC.muted),
            ),
          ])),
          if (set) Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), border: Border.all(color: const Color(0xFF7BE0A8))),
            child: const Text('설정됨', style: TextStyle(fontSize: 10, color: Color(0xFFAEF0C8))),
          )
          else Text('›', style: TextStyle(color: WrC.blossom2, fontSize: 15)),
        ]),
      ),
    );
  }
}
