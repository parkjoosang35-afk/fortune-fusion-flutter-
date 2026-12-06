import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';
import '../../ads_test/domain/admob_ad_ids.dart';
import '../../mypage/presentation/theme/mypage_v3_icons.dart';
import '../../mypage/presentation/theme/mypage_v3_theme.dart';
import '../../pass/presentation/coupang_pass_sheet_v3.dart' show CoupangPassSheetV3DashedBox, CoupangPassSheetV3SuccessCelebration;
import '../application/fortune_ad_provider.dart';
import '../domain/fortune_ad_model.dart';
// [S04 v3 리스킨] FortuneAdWatchResult/FortuneAdWatchOutcome 결과 타입은
// 원본 다이얼로그가 정의한 공용 타입을 그대로 재사용한다(지급 로직은
// 바꾸지 않으므로 호출부와 동일한 결과 타입을 공유해야 한다).
export 'fortune_ad_watch_dialog.dart' show FortuneAdWatchResult, FortuneAdWatchOutcome;
import 'fortune_ad_watch_dialog.dart' show FortuneAdWatchResult;

/// [마이페이지 v3 리뉴얼 — S04 복주머니 광고 시트]
///
/// `design_handoff_mypage_v3.zip` README §4 S04 스펙("S02와 같은 형태.
/// '광고 보고 / 복주머니 받기', 받으면 +3")에 따른 신규 시트다. 직전
/// "미니멀(한지 크림)" 버전(`fortune_ad_watch_dialog.dart`)을 대체하며,
/// 기존 파일은 프로젝트 관례에 따라 삭제하지 않고 유지한다(이 다이얼로그를
/// 호출하는 다른 화면들 — wallet_minimal_screen.dart, wallet_content.dart,
/// guinji 관련 화면, gotgan_sheet.dart 등 — 은 여전히 기존
/// `FortuneAdWatchDialog`를 그대로 호출하며, 이번 작업 범위 밖이라 손대지
/// 않는다. 이 v3 다이얼로그는 마이페이지 v3 지갑 화면(`wallet_screen_v3.dart`)
/// 호출부에서만 사용한다).
///
/// 상태 머신(`_Stage`: starting/watching/verifying/granted/error)·서버 세션
/// 발급(`startWatch`)·AdMob SDK 로드/표시·`onUserEarnedReward` 콜백 처리
/// (절대 지급량으로 신뢰하지 않음)·서버 최종 검증(`completeWatch`) 등 기능
/// 로직은 원본 `fortune_ad_watch_dialog.dart`와 단 한 줄도 다르지 않다 —
/// 스킨(색상/폰트/레이아웃 톤)만 `MyPageColors` → `MpV3Colors`로 교체했다.
class FortuneAdWatchDialogV3 extends StatefulWidget {
  final FortuneAdModel ad;
  const FortuneAdWatchDialogV3({super.key, required this.ad});

  static Future<FortuneAdWatchResult> show(
    BuildContext context, {
    required FortuneAdModel ad,
  }) async {
    final result = await showModalBottomSheet<FortuneAdWatchResult>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x99000000),
      builder: (_) => FortuneAdWatchDialogV3(ad: ad),
    );
    return result ?? FortuneAdWatchResult.cancelled();
  }

  @override
  State<FortuneAdWatchDialogV3> createState() => _FortuneAdWatchDialogV3State();
}

enum _Stage { starting, watching, verifying, granted, error }

class _FortuneAdWatchDialogV3State extends State<FortuneAdWatchDialogV3> {
  _Stage _stage = _Stage.starting;
  String? _sessionId;
  int _totalSeconds = 15;
  int _remaining = 15;
  int? _grantedAmount;
  int? _balanceAfter;
  String? _errorMessage;
  VideoPlayerController? _videoController;
  bool _closed = false;

  bool get _isAdmob => widget.ad.adType == 'admob';

  bool _admobRewardEarned = false;

  @override
  void initState() {
    super.initState();
    _totalSeconds = widget.ad.watchSeconds;
    _remaining = _totalSeconds;
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    _videoController?.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final provider = context.read<FortuneAdProvider>();
    final result = await provider.startWatch(widget.ad);
    if (!mounted) return;
    if (!result.success) {
      setState(() {
        _stage = _Stage.error;
        _errorMessage = result.errorMessage ?? '지금은 시청할 수 없습니다.';
      });
      return;
    }
    final session = result.data!;
    _sessionId = session.sessionId;
    _totalSeconds = session.watchSeconds;
    _remaining = _totalSeconds;

    if (_isAdmob) {
      setState(() => _stage = _Stage.watching);
      _loadAndShowAdmobRewardedAd();
      return;
    }

    if (widget.ad.adType == 'video' && (widget.ad.videoUrl ?? '').isNotEmpty) {
      _videoController =
          VideoPlayerController.networkUrl(Uri.parse(widget.ad.videoUrl!))
            ..initialize().then((_) {
              if (!mounted) return;
              _videoController!.play();
            });
    }

    setState(() => _stage = _Stage.watching);
    _tick();
  }

  void _loadAndShowAdmobRewardedAd() {
    if (!AdmobAdIds.isSupportedPlatform) {
      setState(() {
        _stage = _Stage.error;
        _errorMessage = '이 플랫폼(Web 등)에서는 애드몹 보상형 광고를 지원하지 않아요.';
      });
      return;
    }
    RewardedAd.load(
      adUnitId: AdmobAdIds.rewardedUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          if (!mounted) {
            ad.dispose();
            return;
          }
          ad.fullScreenContentCallback = FullScreenContentCallback(
            onAdDismissedFullScreenContent: (ad) {
              ad.dispose();
              if (!mounted) return;
              if (_admobRewardEarned) {
                _complete();
              } else {
                _closeAsCancelled();
              }
            },
            onAdFailedToShowFullScreenContent: (ad, error) {
              ad.dispose();
              if (kDebugMode) {
                debugPrint('[FortuneAdWatchDialogV3] 애드몹 표시 실패 -> $error');
              }
              if (!mounted) return;
              setState(() {
                _stage = _Stage.error;
                _errorMessage = '광고 표시에 실패했어요. 잠시 후 다시 시도해주세요.';
              });
            },
          );
          ad.show(
            onUserEarnedReward: (ad, reward) {
              _admobRewardEarned = true;
            },
          );
        },
        onAdFailedToLoad: (error) {
          if (kDebugMode) {
            debugPrint('[FortuneAdWatchDialogV3] 애드몹 로드 실패 -> $error');
          }
          if (!mounted) return;
          setState(() {
            _stage = _Stage.error;
            _errorMessage = '지금은 광고를 불러올 수 없어요. 잠시 후 다시 시도해주세요.';
          });
        },
      ),
    );
  }

  void _tick() {
    Future.delayed(const Duration(seconds: 1), () {
      if (!mounted || _stage != _Stage.watching) return;
      setState(() {
        _remaining = _remaining > 0 ? _remaining - 1 : 0;
      });
      if (_remaining > 0) {
        _tick();
      } else {
        _complete();
      }
    });
  }

  Future<void> _complete() async {
    if (_sessionId == null || _closed) return;
    setState(() => _stage = _Stage.verifying);
    final provider = context.read<FortuneAdProvider>();
    final result = await provider.completeWatch(
      adId: widget.ad.id,
      sessionId: _sessionId!,
      watchSeconds: _totalSeconds,
    );
    if (!mounted) return;
    if (!result.success) {
      setState(() {
        _stage = _Stage.error;
        _errorMessage = result.errorMessage ?? '보상 지급에 실패했습니다.';
      });
      return;
    }
    final reward = result.data!;
    unawaited(provider.refreshStatus(widget.ad));
    setState(() {
      _stage = _Stage.granted;
      _grantedAmount = reward.rewardAmount;
      _balanceAfter = reward.balance;
    });
  }

  void _closeAsCancelled() {
    if (_closed) return;
    _closed = true;
    Navigator.of(context).pop(FortuneAdWatchResult.cancelled());
  }

  void _closeAsGranted() {
    if (_closed) return;
    _closed = true;
    Navigator.of(
      context,
    ).pop(FortuneAdWatchResult.granted(_grantedAmount ?? 0, _balanceAfter));
  }

  void _closeAsFailed() {
    if (_closed) return;
    _closed = true;
    Navigator.of(
      context,
    ).pop(FortuneAdWatchResult.failed(_errorMessage ?? '처리 중 오류가 발생했습니다.'));
  }

  @override
  Widget build(BuildContext context) {
    // README §4-S02/S04: 위쪽 모서리 30, 배경 #16285a→#0b1530, 위 테두리 금색
    // — S02 v3 시트와 동일한 패널 톤을 공유한다.
    return Container(
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(MpV3Radius.sheet),
        ),
        border: const Border(top: BorderSide(color: MpV3Colors.gold, width: 1)),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF16285A), Color(0xFF0B1530)],
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(
            left: MpV3Spacing.subX,
            right: MpV3Spacing.subX,
            top: 12,
            bottom: 40 + MediaQuery.of(context).viewInsets.bottom,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 460),
            child: SingleChildScrollView(child: _buildBody()),
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    switch (_stage) {
      case _Stage.starting:
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: Center(child: CircularProgressIndicator(color: MpV3Colors.gold)),
        );
      case _Stage.watching:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildHandle(),
            _WatchingViewV3(
              ad: widget.ad,
              videoController: _videoController,
              remaining: _remaining,
              total: _totalSeconds,
              onClose: _closeAsCancelled,
            ),
          ],
        );
      case _Stage.verifying:
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: MpV3Colors.gold),
                SizedBox(height: 14),
                Text(
                  '서버에서 시청 결과를 확인하고 있어요...',
                  style: MpV3TextStyles.caption,
                ),
              ],
            ),
          ),
        );
      case _Stage.granted:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CoupangPassSheetV3SuccessCelebration(
              title: '복주머니가 열렸습니다!',
              subtitle: '+${_grantedAmount ?? 0}개가 담겼어요',
            ),
            _buildDoneButton('확인', _closeAsGranted),
          ],
        );
      case _Stage.error:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Icon(
                Icons.error_outline_rounded,
                color: MpV3Colors.danger,
                size: 48,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                _errorMessage ?? '오류가 발생했습니다.',
                textAlign: TextAlign.center,
                style: MpV3TextStyles.body,
              ),
            ),
            _buildDoneButton('확인', _closeAsFailed),
          ],
        );
    }
  }

  // README §4-S02/S04: 그랩바 40×4.
  Widget _buildHandle() {
    return Container(
      width: 40,
      height: 4,
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: MpV3Colors.hair,
        borderRadius: BorderRadius.circular(MpV3Radius.pill),
      ),
    );
  }

  Widget _buildDoneButton(String label, VoidCallback onPressed) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: SizedBox(
        width: double.infinity,
        height: 52,
        child: ElevatedButton(
          onPressed: onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: MpV3Colors.gold,
            foregroundColor: MpV3Colors.onGold,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(MpV3Radius.pill),
            ),
          ),
          child: Text(
            label,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
        ),
      ),
    );
  }
}

class _WatchingViewV3 extends StatelessWidget {
  final FortuneAdModel ad;
  final VideoPlayerController? videoController;
  final int remaining;
  final int total;
  final VoidCallback onClose;

  const _WatchingViewV3({
    required this.ad,
    required this.videoController,
    required this.remaining,
    required this.total,
    required this.onClose,
  });

  bool get _isAdmob => ad.adType == 'admob';

  @override
  Widget build(BuildContext context) {
    if (_isAdmob) {
      return _buildAdmobWaitingView();
    }
    final progress = total == 0 ? 1.0 : 1 - (remaining / total);
    return Stack(
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // README §4-S04: 제목 "광고 보고 / 복주머니 받기" 21px/800 2줄.
            const Text(
              '광고 보고\n복주머니 받기',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: MpV3Fonts.ui,
                fontWeight: FontWeight.w800,
                fontSize: 21,
                height: 1.3,
                color: MpV3Colors.ink,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              '광고를 끝까지 보면 복주머니 ${ad.rewardAmount}개가 담겨요',
              textAlign: TextAlign.center,
              style: MpV3TextStyles.body,
            ),
            const SizedBox(height: 18),
            // README §4-S04: 광고 영역 150px — S02와 동일한 점선 박스 재사용.
            CoupangPassSheetV3DashedBox(
              radius: MpV3Radius.btn,
              height: 150,
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(MpV3Radius.btn - 1),
                    child: Center(child: _buildContent()),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(MpV3Radius.btn - 1),
                      ),
                      child: SizedBox(
                        height: 3,
                        child: LinearProgressIndicator(
                          value: progress.clamp(0.0, 1.0),
                          minHeight: 3,
                          backgroundColor: Colors.transparent,
                          color: MpV3Colors.gold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0x24D9B45A),
                borderRadius: BorderRadius.circular(MpV3Radius.btn),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor: AlwaysStoppedAnimation(MpV3Colors.gold),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      '광고 재생 중... $remaining초 후 +${ad.rewardAmount}개 자동 지급',
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: MpV3Fonts.ui,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                        color: MpV3Colors.gold2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        Positioned(
          top: 0,
          right: 0,
          child: SizedBox(
            width: 36,
            height: 36,
            child: InkWell(
              onTap: onClose,
              customBorder: const CircleBorder(),
              child: const Center(
                child: MpV3Icon('x', size: 18, color: MpV3Colors.ink3),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAdmobWaitingView() {
    return Stack(
      children: [
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(color: MpV3Colors.gold),
              const SizedBox(height: 18),
              Text(
                ad.title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: MpV3TextStyles.cardTitle,
              ),
              const SizedBox(height: 8),
              const Text(
                '광고를 불러오고 있어요...\n끝까지 시청하면 복주머니가 지급돼요',
                textAlign: TextAlign.center,
                style: MpV3TextStyles.caption,
              ),
            ],
          ),
        ),
        Positioned(
          top: 0,
          right: 0,
          child: SizedBox(
            width: 36,
            height: 36,
            child: InkWell(
              onTap: onClose,
              customBorder: const CircleBorder(),
              child: const Center(
                child: MpV3Icon('x', size: 18, color: MpV3Colors.ink3),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildContent() {
    if (ad.adType == 'video' &&
        videoController != null &&
        videoController!.value.isInitialized) {
      return AspectRatio(
        aspectRatio: videoController!.value.aspectRatio,
        child: VideoPlayer(videoController!),
      );
    }
    if (ad.adType == 'image' && (ad.imageUrl ?? '').isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(MpV3Radius.btn - 1),
        child: Image.network(
          ad.imageUrl!,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => _fallbackIcon(),
        ),
      );
    }
    return _fallbackIcon();
  }

  Widget _fallbackIcon() {
    return const MpV3Icon('play', size: 48, color: MpV3Colors.gold);
  }
}
