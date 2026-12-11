import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:provider/provider.dart';

import '../../../core/auth/auth_token_store.dart';
import '../../auth/application/auth_provider.dart';
import '../../auth/application/login_required_navigator.dart';
import '../../mypage/presentation/theme/mypage_minimal_theme.dart';
import '../../../core/widgets/app_toast.dart';
import '../../ads_test/domain/admob_ad_ids.dart';
import '../../pass/presentation/coupang_pass_sheet.dart';
import '../../pass/application/pass_provider.dart';
import '../../shrine_v3/presentation/theme/shrine_v3_theme.dart';
import '../../shrine_v3/presentation/widgets/shrine_asset_path.dart';
import '../application/result_access_provider.dart';
import '../data/result_access_repository.dart';
import '../domain/pending_result_access_return.dart';
import '../domain/result_access_model.dart';

/// [결과보기 통합 권한 시스템 v1.0, §6] 결과보기 화면 3택 UI — §8 공통
/// ResultAccessService(getQuote/begin/ad-session)만 호출하는 단일 게이트
/// 바텀시트. 정통사주 69종·타로 65종·운세 전체가 이 위젯 하나만 재사용한다
/// (§8.1 공통화 원칙 — 콘텐츠별 전용 게이트 위젯을 새로 만들지 않는다).
///
/// [자유 이용 원칙, P1/P2] 이 시트는 오직 "[결과보기] 버튼을 누른 시점"에만
/// 뜬다 — 입력화면/카테고리 탐색 자체는 프리패스 유무와 무관하게 항상
/// 자유롭게 가능해야 하며, 그 자유 탐색 흐름을 이 파일이 막아서는 안 된다.
///
/// [반환값] 성공(§8.5 결제 확정)하면 [ResultAccessBeginResult]를 그대로
/// 반환한다 — 호출부는 이 결과의 `transactionId`를 콘텐츠 API(saju/tarot/...)
/// 호출에 그대로 실어 보내야 한다. 사용자가 취소했거나 쿠팡 이동으로
/// 이어졌으면 null을 반환한다(쿠팡 이동은 §7에 따라 별도 상태 저장/복원으로
/// 처리되므로, 이 시트가 그 결과까지 기다렸다가 반환할 필요가 없다).
///
/// [비로그인 결과보기 복귀 지시서 R2] 로그인/회원가입 성공 직후 호출되는
/// 공통 진입점. [PendingResultAccessReturnStore]에 저장된 값이 있으면(=이
/// 시트의 "로그인하고 결과보기" CTA를 거쳐 로그인하러 갔던 경우) 그 값을
/// 소비해 **원래 화면으로 `replace` 복귀**한 뒤, 같은 프레임에 이 게이트
/// 시트를 다시 띄운다(사용자가 로그인만 마치면 별도 조작 없이 곧바로 3택
/// 화면을 다시 보게 된다). 저장된 값이 없으면(일반 로그인) 아무 것도 하지
/// 않는다 — 호출부(login_screen.dart/signup_screen.dart)는 이 함수 호출
/// 여부와 무관하게 기존 `/home` 이동 로직을 그대로 유지해야 한다(반환값
/// true면 이 함수가 이미 복귀 라우팅까지 처리했다는 뜻이므로 호출부의
/// `/home` 이동을 건너뛰어야 한다).
Future<bool> restorePendingResultAccessAfterLogin(BuildContext context) async {
  final pending = await PendingResultAccessReturnStore.consume();
  if (pending == null) return false;
  if (!context.mounted) return false;

  if (pending.contentType == 'compatibility') {
    // 라우트 Future는 화면이 닫힐 때 완료된다. 기다리지 말고 복원 화면이 게이트를 소유한다.
    Navigator.of(context).pushReplacementNamed(
      pending.returnRoute,
      arguments: {
        'restoredInput': pending.userInput,
        'resumeResultAccess': true,
      },
    );
    return true;
  }

  // [뒤로가기 시 로그인 화면으로 돌아가지 않도록] replace로 원래 화면에
  // 복귀한다 — 로그인 화면(및 그 이전 결과보기 시트를 띄웠던 화면)은
  // 스택에서 제거된다.
  await Navigator.of(context).pushReplacementNamed(
    pending.returnRoute,
    arguments: pending.userInput.isEmpty
        ? null
        : {'restoredInput': pending.userInput},
  );
  if (!context.mounted) return true;

  // 복귀한 화면 위에 곧바로 결과보기 시트를 다시 띄운다 — 로그인 전에
  // 보고 있던 콘텐츠 컨텍스트 그대로. 이 시점에는 이미 로그인이 완료된
  // 상태이므로 quote 조회가 정상적으로 성공한다.
  await showResultAccessGateSheet(
    context,
    contentType: pending.contentType,
    contentId: pending.contentId,
    categoryKey: pending.categoryKey,
    contentTitle:
        pending.contentTitle ?? pending.selectedCategory ?? pending.contentType,
    returnRoute: pending.returnRoute,
    userInputForRestore: pending.userInput,
    selectedCategory: pending.selectedCategory,
    question: pending.question,
    resultRequestId: pending.resultRequestId,
  );
  return true;
}

Future<ResultAccessBeginResult?> showResultAccessGateSheet(
  BuildContext context, {
  required String contentType,
  String? contentId,
  String? categoryKey,
  required String contentTitle,
  required String returnRoute,
  Map<String, dynamic>? userInputForRestore,
  String? selectedCategory,
  String? question,
  String? resultRequestId,
  // [01_부탁하기_이후_화면_개발지시서 §2 P1 g-top] shrine_bujeok 전용 —
  // "{부적 한 줄 설명}. {회원이름}님 몫으로 한 장, 정성껏 올리겠습니다."에
  // 들어갈 부적 한 줄 설명(app.jsx의 `k.info.sub || k.aim`에 대응). 다른
  // contentType은 이 값을 쓰지 않으므로 항상 null로 전달해도 무방하다.
  String? shrineTalismanAim,
}) async {
  // [Freepass-first 강제 퍼널, 2026-11] 결제 게이트(프리패스/복주머니/광고
  // 3택)를 열기 전에, 지금 쓸 수 있는 프리패스가 0개이고 오늘(KST) 쿠팡
  // 프리패스를 아직 받지 않았다면 — 결제 게이트는 아예 열지 않고, 쿠팡
  // 프리패스 발급 화면([showCoupangPassSheet])부터 반드시 먼저 보여준다.
  //
  // [사용자 지시 원문] "무조건 프리패스을 이용권 2회울 받으면 받고 나서
  // 자기가 결과울 보든 다움에 보든 할거 아니야 프리패스을 거치면 그다음에는
  // 결제 게이트을 열어줘 프리패스 이용권을 안하면 그 다움애도 프리패스가
  // 나와야하고" — 즉:
  //   1) 프리패스를 "받으면"(claim 성공) → 그 즉시 이어서 결제 게이트를
  //      열어준다. 지금 당장 보든 나중에 보든은 그 안에서 사용자 자유.
  //   2) 프리패스를 "받지 않으면"(나중에 할게요/닫기로 스킵) → 이번
  //      시도에서는 결제 게이트를 열지 않는다. 다음 번 결과보기 시도에서도
  //      조건이 그대로(0개·미수령)이므로 쿠팡 프리패스 화면이 다시 뜬다 —
  //      결제 게이트로 건너뛸 방법이 없다(쿠팡 광고 노출 보장이 설계 목적).
  final resultAccessProvider = context.read<ResultAccessProvider>();
  await resultAccessProvider.loadQuote(
    contentType: contentType,
    categoryKey: categoryKey,
  );
  final preQuote = resultAccessProvider.quote;
  // preQuote == null은 비로그인(UNAUTHORIZED)/네트워크 오류 등 조회 자체가
  // 실패한 경우다 — 이 경우는 기존 동작 그대로 3택 게이트를 열어, 그 안의
  // "로그인하고 결과보기" 안내(§_buildLoadError)로 처리되게 둔다(여기서
  // 임의로 가로채지 않는다).
  if (preQuote != null && !preQuote.freePassAvailable && !preQuote.todayClaimed) {
    if (!context.mounted) return null;
    await showCoupangPassSheet(context, categoryTitle: contentTitle);
    if (!context.mounted) return null;
    // 쿠팡 화면에서 실제로 받았는지(또는 그사이 다른 경로로 잔액이
    // 생겼는지) 다시 확인한다 — claimAd 성공 여부를 이 시점에 직접 알 수
    // 없으므로(쿠팡 시트가 내부에서 처리하고 void를 반환) 서버 최신
    // 상태를 재조회해 판정한다.
    await resultAccessProvider.loadQuote(
      contentType: contentType,
      categoryKey: categoryKey,
    );
    final postQuote = resultAccessProvider.quote;
    final stillNoPass =
        postQuote == null ||
        (!postQuote.freePassAvailable && !postQuote.todayClaimed);
    if (stillNoPass) {
      // 받지 않고 건너뜀(나중에 할게요/닫기) → 이번 시도는 여기서 종료.
      // 결제 게이트를 열지 않는다(위 설계 2번).
      return null;
    }
    // 받음 → 아래로 이어져 결제 게이트를 바로 연다(위 설계 1번).
  }

  if (!context.mounted) return null;
  // [01_부탁하기_이후_화면_개발지시서 §2 P1] shrine_bujeok(도완녀의 부적)만
  // v5.css `.sheet`의 남색 그라데이션(#16224a→#0d1534) + 반투명 검정 dim으로
  // 띄운다 — 그 외 콘텐츠(사주/타로/운세 등)는 기존 한지 크림 톤을 그대로
  // 유지한다(§8.1 공통화 원칙 — 다른 콘텐츠의 기존 동작은 1px도 바뀌지 않음).
  final isShrine = contentType == 'shrine_bujeok';
  return showModalBottomSheet<ResultAccessBeginResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: isShrine ? Colors.transparent : MyPageColors.surface,
    // [결과보기 게이트 시각 통일] 쿠팡 프리패스 시트(coupang_pass_sheet.dart)와
    // 동일한 한지 크림 톤 dim으로 맞춰, 같은 플로우 안에서 배경 톤이
    // 갑자기 다크→라이트로 튀어 보이지 않게 한다.
    barrierColor: isShrine
        ? const Color(0xB8050814) // v5.css `.ov{background:rgba(5,8,20,.72)}`
        : const Color(0x731E120A),
    shape: isShrine
        ? null
        : const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(MyPageRadius.sheet)),
          ),
    builder: (ctx) => ResultAccessGateSheet(
      contentType: contentType,
      contentId: contentId,
      categoryKey: categoryKey,
      contentTitle: contentTitle,
      returnRoute: returnRoute,
      userInputForRestore: userInputForRestore ?? const {},
      selectedCategory: selectedCategory,
      question: question,
      resultRequestId: resultRequestId,
      shrineTalismanAim: shrineTalismanAim,
    ),
  );
}

class ResultAccessGateSheet extends StatefulWidget {
  const ResultAccessGateSheet({
    super.key,
    required this.contentType,
    this.contentId,
    this.categoryKey,
    required this.contentTitle,
    required this.returnRoute,
    required this.userInputForRestore,
    this.selectedCategory,
    this.question,
    this.resultRequestId,
    this.shrineTalismanAim,
  });

  final String contentType;
  final String? contentId;
  final String? categoryKey;
  final String contentTitle;
  final String returnRoute;
  final Map<String, dynamic> userInputForRestore;
  final String? selectedCategory;
  final String? question;
  final String? resultRequestId;
  final String? shrineTalismanAim;

  /// shrine_bujeok(도완녀의 부적) 전용 P1 결제 게이트 여부 — 이 플래그가
  /// true일 때만 v5.css 남색/금색 스타일 + "...부탁하기" 문구로 렌더링하고,
  /// 그 외 모든 contentType은 기존 MyPage 한지 톤 렌더링을 그대로 쓴다.
  bool get isShrineBujeok => contentType == 'shrine_bujeok';

  @override
  State<ResultAccessGateSheet> createState() => _ResultAccessGateSheetState();
}

class _ResultAccessGateSheetState extends State<ResultAccessGateSheet> {
  /// [§8.4 더블탭 방지] 3개 버튼 중 어느 것이라도 처리 중이면 전체 비활성화.
  /// null이면 대기 상태, 값이 있으면 "그 결제수단으로 처리 중"을 의미한다.
  ResultAccessPaymentMethod? _processingMethod;

  /// 쿠팡 프리패스 발급 흐름(별도 결제수단이 아니라 §7 상태저장+시트 전환)도
  /// 동일하게 다른 버튼들을 잠가야 하므로 별도 플래그로 관리한다.
  bool _launchingCoupang = false;

  bool get _busy => _processingMethod != null || _launchingCoupang;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadQuote());
  }

  Future<void> _loadQuote() async {
    await context.read<ResultAccessProvider>().loadQuote(
      contentType: widget.contentType,
      categoryKey: widget.categoryKey,
    );
  }

  /// §8.5 "결제 확정" 공통 처리 — FREEPASS/POUCH/AD 3가지 결제수단이 모두
  /// 이 메서드를 거쳐 begin()을 호출하고, 성공하면 시트를 닫으며 결과를
  /// 호출부에 그대로 반환한다.
  Future<void> _beginAndClose(
    ResultAccessPaymentMethod method, {
    String? adSessionId,
  }) async {
    final provider = context.read<ResultAccessProvider>();
    final pending = widget.contentType == 'compatibility'
        ? await PendingResultAccessReturnStore.peek()
        : null;
    final savedAccess = pending?.userInput['_resultAccess'];
    final sameOwner =
        pending?.userInput['_ownerUserId'] ==
        await AuthTokenStore.getCurrentUserId();
    if (savedAccess is Map && sameOwner) {
      // begin 응답 유실 뒤 다른 선택으로 재차감하지 않고 먼저 같은 거래를 확인한다.
      if (mounted) {
        Navigator.of(context).pop(
          ResultAccessBeginResult.fromJson(savedAccess.cast<String, dynamic>()),
        );
      }
      return;
    }
    final transactionId = generateResultAccessTransactionId();
    if (widget.contentType == 'compatibility') {
      // begin 응답 유실/앱 종료 전에도 같은 거래 번호를 복원할 수 있도록 요청 전에 저장.
      await PendingResultAccessReturnStore.save(
        PendingResultAccessReturn(
          contentType: widget.contentType,
          returnRoute: widget.returnRoute,
          savedAt: DateTime.now(),
          contentTitle: widget.contentTitle,
          categoryKey: widget.categoryKey,
          userInput: {
            ...widget.userInputForRestore,
            '_ownerUserId': await AuthTokenStore.getCurrentUserId(),
            '_resultAccess': {
              'transactionId': transactionId,
              'paymentMethod': method.code,
              'status': 'pending',
              'amount': 0,
              'idempotent': true,
            },
            if (adSessionId != null) '_adSessionId': adSessionId,
          },
        ),
      );
    }
    final result = await provider.begin(
      transactionId: transactionId,
      contentType: widget.contentType,
      contentId: widget.contentId,
      categoryKey: widget.categoryKey,
      paymentMethod: method,
      adSessionId: adSessionId,
    );
    if (!mounted) return;
    if (result == null) {
      // 서버 거절이 명확할 때만 저장 제거. 네트워크 오류는 같은 거래 확인용으로 유지.
      if (provider.lastErrorReason != null) {
        await PendingResultAccessReturnStore.clearTransaction(transactionId);
      }
      if (!mounted) return;
      setState(() => _processingMethod = null);
      AppToast.show(
        context,
        provider.lastError ?? '결과보기에 실패했습니다.',
        isError: true,
      );
      return;
    }
    // 차감된 잔여 횟수를 마이페이지/홈 상태에도 반영한다.
    context.read<PassProvider>().load();
    Navigator.of(context).pop(result);
  }

  void _handleFreePass() {
    if (_busy) return;
    setState(() => _processingMethod = ResultAccessPaymentMethod.freepass);
    _beginAndClose(ResultAccessPaymentMethod.freepass);
  }

  void _handlePouch() {
    if (_busy) return;
    setState(() => _processingMethod = ResultAccessPaymentMethod.pouch);
    _beginAndClose(ResultAccessPaymentMethod.pouch);
  }

  /// [§8.3 광고 서버 재검증] "시트에서 선택 → AdMob 표시 → 서버가 광고 완료
  /// 확인 → begin 승인" 순서를 그대로 지킨다. 클라이언트의 onUserEarnedReward
  /// 콜백만으로는 절대 begin()을 호출하지 않고, completeAdSession()의 서버
  /// 응답이 성공했을 때만 begin()으로 넘어간다.
  Future<void> _handleAd() async {
    if (_busy) return;
    if (!AdmobAdIds.isSupportedPlatform) {
      AppToast.show(context, '이 플랫폼(Web 등)에서는 광고를 지원하지 않아요.', isError: true);
      return;
    }
    setState(() => _processingMethod = ResultAccessPaymentMethod.ad);

    final provider = context.read<ResultAccessProvider>();
    final sessionId = await provider.startAdSession();
    if (!mounted) return;
    if (sessionId == null) {
      setState(() => _processingMethod = null);
      AppToast.show(
        context,
        provider.lastError ?? '광고를 시작할 수 없어요.',
        isError: true,
      );
      return;
    }

    var earned = false;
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
            onAdDismissedFullScreenContent: (ad) async {
              ad.dispose();
              if (!mounted) return;
              if (!earned) {
                // [§5 중도 종료 시 권한 승인 안 함] 끝까지 보지 않았으면
                // completeAdSession/begin 둘 다 절대 호출하지 않는다.
                setState(() => _processingMethod = null);
                AppToast.show(
                  context,
                  '광고를 끝까지 시청해야 무료로 볼 수 있어요.',
                  isError: true,
                );
                return;
              }
              final completed = await provider.completeAdSession(sessionId);
              if (!mounted) return;
              if (!completed) {
                setState(() => _processingMethod = null);
                AppToast.show(
                  context,
                  provider.lastError ?? '광고 시청 완료 처리에 실패했습니다.',
                  isError: true,
                );
                return;
              }
              await _beginAndClose(
                ResultAccessPaymentMethod.ad,
                adSessionId: sessionId,
              );
            },
            onAdFailedToShowFullScreenContent: (ad, error) {
              ad.dispose();
              if (!mounted) return;
              setState(() => _processingMethod = null);
              AppToast.show(
                context,
                '광고 표시에 실패했어요. 잠시 후 다시 시도해주세요.',
                isError: true,
              );
            },
          );
          ad.show(
            onUserEarnedReward: (ad, reward) {
              // reward.amount는 사용하지 않는다 — "끝까지 봤다"는 사실만 기록.
              earned = true;
            },
          );
        },
        onAdFailedToLoad: (error) {
          if (!mounted) return;
          setState(() => _processingMethod = null);
          AppToast.show(
            context,
            '지금은 광고를 불러올 수 없어요. 잠시 후 다시 시도해주세요.',
            isError: true,
          );
        },
      ),
    );
  }

  /// [§7 쿠팡 이동 후 상태 복원] 쿠팡 방문 직전에 지금 화면 복원에 필요한
  /// 최소 정보를 디스크(SharedPreferences)에 저장한다 — OS가 쿠팡 이동 중
  /// Flutter 프로세스를 kill해도 복원할 수 있도록.
  ///
  /// [설계 - 이 시트를 닫지 않고 그 위에 쿠팡 시트를 띄운다] 프로세스가
  /// 살아남는 일반적인 경우(대부분의 최신 기기)에는 이 게이트 시트를 그대로
  /// 유지한 채 쿠팡 흐름(showCoupangPassSheet)을 그 위에 쌓아 올린다 —
  /// 그러면 쿠팡 지급이 끝나고 돌아왔을 때 "원래 결과보기 화면(게이트
  /// 시트)"이 이미 그 자리에 있으므로 별도 복원 로직 없이도 §7 요구사항이
  /// 자연스럽게 충족된다. 프로세스가 실제로 kill된 경우에만(이 async 함수
  /// 자체가 통째로 중단됨) [PendingResultAccessReturnStore]에 저장된 정보가
  /// 다음 앱 부팅 시(스플래시) 복원 로직에 의해 대신 소비된다.
  Future<void> _handleCoupangClaim() async {
    if (_busy) return;
    setState(() => _launchingCoupang = true);

    await PendingResultAccessReturnStore.save(
      PendingResultAccessReturn(
        contentType: widget.contentType,
        contentId: widget.contentId,
        selectedCategory: widget.selectedCategory,
        question: widget.question,
        userInput: widget.userInputForRestore,
        resultRequestId: widget.resultRequestId,
        returnRoute: widget.returnRoute,
        savedAt: DateTime.now(),
        contentTitle: widget.contentTitle,
        categoryKey: widget.categoryKey,
      ),
    );
    if (!mounted) return;

    // 쿠팡 흐름은 기존에 검증된 showCoupangPassSheet를 그대로 재사용한다
    // (§10 프리패스는 쿠팡 파트너스 전용 원칙 — 신규 쿠팡 흐름을 새로
    // 만들지 않는다). 이 게이트 시트는 닫지 않고 그 위에 쌓는다.
    await showCoupangPassSheet(context, categoryTitle: widget.contentTitle);

    // 이 지점에 도달했다는 것 자체가 "프로세스가 살아서 정상적으로
    // 돌아왔다"는 뜻이므로(§7이 대비하는 kill 시나리오라면 이 줄은 절대
    // 실행되지 않는다) 저장된 복원 상태를 정리하고, 갱신된 프리패스
    // 잔여횟수를 반영하기 위해 견적을 다시 불러온다.
    await PendingResultAccessReturnStore.clear();
    if (!mounted) return;
    setState(() => _launchingCoupang = false);
    await _loadQuote();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isShrineBujeok) return _buildShrine(context);

    final provider = context.watch<ResultAccessProvider>();
    // [반응형 전수 점검 · 2026-11-11] 이 시트는 옵션이 최대 4개
    // (프리패스/복주머니/광고/쿠팡 클레임) + 안내문구까지 포함돼 다른
    // 시트들보다 세로 길이가 길다. 기존에는 `Column`을 바로
    // `Padding`/`SafeArea` 아래 두어 시스템 글자배율이 커지면(2.5배) 내용
    // 높이가 바텀시트 가용 높이(524px)를 272px나 초과해도 흡수할 방법이
    // 없었다(`RenderFlex#...OVERFLOWING`). 다른 S02/S04 공용 시트들
    // (fortune_ad_watch_dialog, coupang_pass_sheet)과 동일한 패턴으로
    // `SingleChildScrollView`를 추가해, 공간이 부족하면 스크롤로
    // 흡수하도록 한다 — 시트 자체 높이는 `showModalBottomSheet`가
    // 화면의 최대 92% 정도로 이미 제한하므로 별도 `ConstrainedBox`는
    // 불필요하다.
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: MyPageSpacing.sp6,
          right: MyPageSpacing.sp6,
          top: MyPageSpacing.sp3,
          bottom: MyPageSpacing.sp8 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHandle(),
              const Text(
                '결과보기',
                style: TextStyle(
                  fontFamily: MyPageFonts.ui,
                  fontWeight: FontWeight.w800,
                  fontSize: 21,
                  height: 1.3,
                  color: MyPageColors.ink,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: MyPageSpacing.sp2),
              Text(
                '${widget.contentTitle} 결과를 아래 3가지 중 하나로 확인할 수 있어요.',
                style: MyPageTextStyles.body,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: MyPageSpacing.sp5),
              if (provider.isLoadingQuote)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(
                    child: CircularProgressIndicator(color: MyPageColors.red),
                  ),
                )
              else if (provider.quote == null)
                _buildLoadError(provider)
              else
                _buildOptions(provider.quote!),
            ],
          ),
        ),
      ),
    );
  }

  /// [01_부탁하기_이후_화면_개발지시서 §2 P1] shrine_bujeok(도완녀의 부적)
  /// 전용 렌더링 — v5.css `.ov`/`.sheet`/`.g-top`/`.opt` 스타일 그대로.
  /// 결제 로직(_handleFreePass/_handlePouch/_handleAd/_beginAndClose 등)은
  /// 전혀 건드리지 않고 재사용한다 — contentType에 따라 "그릴 모양"만
  /// 달라질 뿐, "무엇을 하는지"는 다른 콘텐츠와 완전히 동일하다(§8.1).
  Widget _buildShrine(BuildContext context) {
    final provider = context.watch<ResultAccessProvider>();
    final user = context.watch<AuthProvider>().currentUser;
    final heroName = (user?.realName?.isNotEmpty == true)
        ? user!.realName!
        : (user?.nickname ?? '회원');

    return GestureDetector(
      // v5.css `.ov{display:flex;align-items:flex-end}` — 바깥(배경) 탭하면
      // 닫힘(진행 중에는 막는다). showModalBottomSheet의 barrierColor가
      // `.ov` 배경을 대신하므로 여기서는 시트 자체 탭 전파만 막으면 된다.
      onTap: _busy ? null : () => Navigator.of(context).maybePop(),
      behavior: HitTestBehavior.opaque,
      child: GestureDetector(
        onTap: () {}, // .sheet { onClick: stopPropagation }
        child: SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 520,
              maxHeight: MediaQuery.of(context).size.height * 0.92,
            ),
            child: Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(
                20,
                14,
                20,
                28 + MediaQuery.of(context).viewInsets.bottom,
              ),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF16224A), Color(0xFF0D1534)],
                ),
                border: Border.fromBorderSide(
                  BorderSide(color: ShrineV3Colors.line, width: 1),
                ),
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Stack(
                      alignment: Alignment.topCenter,
                      children: [
                        // v5.css `.grab{width:44px;height:4px;radius:2px;
                        // background:rgba(243,234,215,.25);margin:0 auto 12}`
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12, top: 2),
                          child: Container(
                            width: 44,
                            height: 4,
                            decoration: BoxDecoration(
                              color: ShrineV3Colors.ink.withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        if (!_busy)
                          Positioned(
                            right: -6,
                            top: -2,
                            // v5.css `.x{width:32px;height:32px;radius:50%;
                            // border:1px solid line;background:card}`
                            child: InkWell(
                              onTap: () => Navigator.of(context).maybePop(),
                              customBorder: const CircleBorder(),
                              child: Container(
                                width: 32,
                                height: 32,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: ShrineV3Colors.card,
                                  border: Border.all(
                                    color: ShrineV3Colors.line,
                                    width: 1,
                                  ),
                                ),
                                child: const Text(
                                  '✕',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: ShrineV3Colors.ink,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    // v5.css `.g-top` — 선생님 사진(원형52) + 개인화 인용구
                    // + "◆ {부적명} · 도완녀 선생님 부적 의뢰".
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: ShrineV3Colors.card,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: ShrineV3Colors.line, width: 1),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(26),
                            child: Image.asset(
                              shrineSceneImage('dowannyeo'),
                              width: 52,
                              height: 52,
                              fit: BoxFit.cover,
                              alignment: Alignment.topCenter,
                              errorBuilder: (_, __, ___) => Container(
                                width: 52,
                                height: 52,
                                color: const Color(0xFF1C2C5E),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '"${widget.shrineTalismanAim ?? widget.contentTitle}. $heroName님 몫으로 한 장, 정성껏 올리겠습니다."',
                                  style: ShrineV3TextStyles.body.copyWith(
                                    fontSize: 13,
                                    height: 1.55,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '◆ ${widget.contentTitle} · 도완녀 선생님 부적 의뢰',
                                  style: ShrineV3TextStyles.ui.copyWith(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: ShrineV3Colors.gold,
                                    height: 1,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      '이 부적을\n도완녀 선생님께 부탁할까요?',
                      textAlign: TextAlign.center,
                      style: ShrineV3TextStyles.title.copyWith(
                        fontSize: 21,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '아래 3가지 중 하나로 열 수 있어요',
                      textAlign: TextAlign.center,
                      style: ShrineV3TextStyles.ui.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: ShrineV3Colors.ink3,
                        height: 1,
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (provider.isLoadingQuote)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 32),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: ShrineV3Colors.gold,
                          ),
                        ),
                      )
                    else if (provider.quote == null)
                      _buildShrineLoadError(provider)
                    else
                      _buildShrineOptions(provider.quote!),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildShrineLoadError(ResultAccessProvider provider) {
    final needsLogin = provider.lastErrorReason == 'UNAUTHORIZED';
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Text(
            needsLogin
                ? '로그인 후 부탁할 수 있어요.'
                : (provider.lastError ?? '정보를 불러오지 못했습니다.'),
            style: ShrineV3TextStyles.ui.copyWith(fontSize: 13),
            textAlign: TextAlign.center,
          ),
        ),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            onPressed: needsLogin ? _handleLoginRequired : _loadQuote,
            style: ElevatedButton.styleFrom(
              backgroundColor: ShrineV3Colors.gold,
              foregroundColor: ShrineV3Colors.paper,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: Text(
              needsLogin ? '로그인하고 부탁하기' : '다시 시도',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }

  /// v5.css `.opt` 3택 — 프리패스/복주머니/광고 "...부탁하기" (app.jsx `Pay()`
  /// 의 `O` 배열과 1:1 동일한 문구/조건).
  Widget _buildShrineOptions(ResultAccessQuote quote) {
    final showCoupangClaim = !quote.freePassAvailable && !quote.todayClaimed;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ShrineOptionButton(
          icon: const Text(
            'P',
            style: TextStyle(
              fontFamily: 'NotoSerifKR',
              fontWeight: FontWeight.w900,
              fontSize: 18,
              color: Color(0xFF3A220C),
            ),
          ),
          iconDecoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFE8C88A), Color(0xFFA9783A)],
            ),
            borderRadius: BorderRadius.all(Radius.circular(10)),
          ),
          title: '프리패스로 부탁하기',
          subtitle: '프리패스 1회 사용',
          trailing: quote.freePassHasLegacyUnlimited &&
                  quote.freePassRemaining <= 0
              ? '무제한 이용중'
              : '보유 ${quote.freePassRemaining}회',
          enabled: quote.freePassAvailable && !_busy,
          loading: _processingMethod == ResultAccessPaymentMethod.freepass,
          onTap: _handleFreePass,
        ),
        const SizedBox(height: 9),
        _ShrineOptionButton(
          icon: const Text(
            '✦',
            style: TextStyle(
              fontFamily: 'NotoSerifKR',
              fontWeight: FontWeight.w900,
              fontSize: 18,
              color: Color(0xFFF0D595),
            ),
          ),
          iconDecoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -0.3),
              colors: [Color(0xFFE0412F), Color(0xFF8F1712)],
            ),
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(12),
              topRight: Radius.circular(12),
              bottomLeft: Radius.circular(16),
              bottomRight: Radius.circular(16),
            ),
          ),
          title: '복주머니로 부탁하기',
          subtitle: '복주머니 ${quote.pouchPrice}개 사용',
          trailing: '보유 ${quote.pouchBalance}개',
          enabled: quote.pouchAvailable && quote.pouchSufficient && !_busy,
          loading: _processingMethod == ResultAccessPaymentMethod.pouch,
          onTap: _handlePouch,
        ),
        const SizedBox(height: 9),
        _ShrineOptionButton(
          icon: const Text(
            '▶',
            style: TextStyle(fontSize: 14, color: ShrineV3Colors.gold),
          ),
          iconDecoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: ShrineV3Colors.line, width: 1),
          ),
          title: '광고 보고 무료로 부탁하기',
          subtitle: quote.adUsedToday
              ? '오늘의 무료 부탁을 이미 쓰셨어요'
              : '짧은 광고 한 편이면 열려요',
          trailing: '무료',
          enabled: quote.adAvailable &&
              !quote.adUsedToday &&
              AdmobAdIds.isSupportedPlatform &&
              !_busy,
          loading: _processingMethod == ResultAccessPaymentMethod.ad,
          onTap: _handleAd,
        ),
        if (showCoupangClaim) ...[
          const SizedBox(height: 14),
          Container(height: 1, color: ShrineV3Colors.line),
          const SizedBox(height: 14),
          _ShrineOptionButton(
            icon: const Text('🎁', style: TextStyle(fontSize: 16)),
            iconDecoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: ShrineV3Colors.line, width: 1),
            ),
            title: '오늘의 프리패스 2회 받기',
            subtitle: '쿠팡 방문',
            trailing: '',
            enabled: !_busy,
            loading: _launchingCoupang,
            onTap: _handleCoupangClaim,
          ),
        ] else if (!quote.freePassAvailable && quote.todayClaimed)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              '오늘의 프리패스는 이미 받았어요. 내일 다시 받을 수 있어요.',
              style: ShrineV3TextStyles.ui.copyWith(
                fontSize: 11.5,
                color: ShrineV3Colors.ink3,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        // v5.css `.fine{margin:10px 0 0;font:600 11.5px/1.5 ui;color:ink3}`
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(
            '신통방통 지갑에서 차감돼요 · 의식이 시작되면 되돌릴 수 없어요',
            textAlign: TextAlign.center,
            style: ShrineV3TextStyles.ui.copyWith(
              fontSize: 11.5,
              height: 1.5,
              color: ShrineV3Colors.ink3,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHandle() {
    return Center(
      child: Container(
        width: 40,
        height: 4,
        margin: const EdgeInsets.only(bottom: MyPageSpacing.sp4),
        decoration: BoxDecoration(
          color: MyPageColors.hair,
          borderRadius: BorderRadius.circular(MyPageRadius.pill),
        ),
      ),
    );
  }

  /// [비로그인 결과보기 복귀 지시서 R1/R4] 조회 실패 사유가 'UNAUTHORIZED'
  /// (=서버가 401을 반환, 비로그인 상태)이면 "다시 시도"(=동일 요청 재실행,
  /// 로그인 상태가 안 바뀌었으니 똑같이 실패해 사실상 무동작으로 보였다)가
  /// 아니라 "로그인 / 회원가입" CTA를 보여준다. 그 외(네트워크/5xx 등
  /// 진짜 일시적 오류)에는 기존과 동일하게 재시도 버튼을 유지한다 — 재시도는
  /// 순수 네트워크/서버 오류 문맥에서만 의미 있다는 지시서 R1 원칙 그대로.
  Widget _buildLoadError(ResultAccessProvider provider) {
    final needsLogin = provider.lastErrorReason == 'UNAUTHORIZED';
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Column(
            children: [
              if (needsLogin) ...[
                const Text('🔒', style: TextStyle(fontSize: 32)),
                const SizedBox(height: MyPageSpacing.sp2),
              ],
              Text(
                needsLogin
                    ? '로그인 후 결과보기를 이용할 수 있어요.'
                    : (provider.lastError ?? '결과보기 권한 정보를 불러오지 못했습니다.'),
                style: needsLogin
                    ? MyPageTextStyles.row
                    : MyPageTextStyles.body,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            onPressed: needsLogin ? _handleLoginRequired : _loadQuote,
            style: ElevatedButton.styleFrom(
              backgroundColor: MyPageColors.red,
              foregroundColor: const Color(0xFFFBF1DE),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(MyPageRadius.pill),
              ),
            ),
            child: Text(
              needsLogin ? '로그인하고 결과보기' : '다시 시도',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }

  /// [비로그인 결과보기 복귀 지시서 R2] 로그인/회원가입으로 보내기 직전에
  /// 지금 보고 있던 콘텐츠 컨텍스트(어떤 화면·어떤 입력값으로 돌아와야
  /// 하는지)를 저장한다. 이미 존재하는 [PendingResultAccessReturnStore]
  /// (§7 "쿠팡 이동 후 복귀"용으로 만들어진 디스크 저장소)를 그대로
  /// 재사용한다 — 로그인 왕복도 쿠팡 왕복과 동일하게 "이 화면을 떠났다가
  /// 돌아와야 한다"는 구조가 같으므로 신규 저장소를 만들지 않는다(§8.1
  /// 공통화 원칙과 동일한 이유). 저장 후 이 시트를 닫고 `/login`으로
  /// 이동한다 — 로그인 성공 시 login_screen.dart가 이 저장값을 소비해
  /// 원래 화면 + 이 시트를 자동으로 복원한다(R2).
  Future<void> _handleLoginRequired() async {
    await PendingResultAccessReturnStore.save(
      PendingResultAccessReturn(
        contentType: widget.contentType,
        contentId: widget.contentId,
        selectedCategory: widget.selectedCategory,
        question: widget.question,
        userInput: widget.userInputForRestore,
        resultRequestId: widget.resultRequestId,
        returnRoute: widget.returnRoute,
        savedAt: DateTime.now(),
        contentTitle: widget.contentTitle,
        categoryKey: widget.categoryKey,
      ),
    );
    if (!mounted) return;
    // 이 시트를 닫고(null 반환 — 호출부는 "사용자가 취소함"과 동일하게
    // 처리하면 되므로 별도 분기 불필요) 로그인 화면으로 이동한다. 뒤로가기
    // 시 이 시트가 다시 뜨지 않도록 pop 후 push(로그인 화면은 스택에
    // 쌓인다 — 로그인 화면 자체의 "뒤로가기" 버튼으로 원래 화면에 돌아올
    // 수 있어야 하므로 replace가 아니라 일반 push를 쓴다).
    await requireLogin(context, beforeNavigate: () => Navigator.of(context).pop());
  }

  Widget _buildOptions(ResultAccessQuote quote) {
    final showCoupangClaim = !quote.freePassAvailable && !quote.todayClaimed;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _GateOptionButton(
          icon: Icons.confirmation_number_rounded,
          label: _freePassLabel(quote),
          enabled: quote.freePassAvailable && !_busy,
          loading: _processingMethod == ResultAccessPaymentMethod.freepass,
          onTap: _handleFreePass,
        ),
        const SizedBox(height: MyPageSpacing.sp3),
        _GateOptionButton(
          icon: Icons.savings_rounded,
          label:
              '복주머니로 보기 (-${quote.pouchPrice}개)'
              '${quote.pouchAvailable ? '' : ' · 이용 불가'}',
          subLabel: '보유 ${quote.pouchBalance}개',
          enabled: quote.pouchAvailable && quote.pouchSufficient && !_busy,
          loading: _processingMethod == ResultAccessPaymentMethod.pouch,
          onTap: _handlePouch,
        ),
        const SizedBox(height: MyPageSpacing.sp3),
        _GateOptionButton(
          icon: Icons.smart_display_rounded,
          // [Freepass-first 강제 퍼널, 2026-11] 광고 결제수단 1일 1회 캡 —
          // 오늘 이미 썼으면 라벨로 미리 안내해 눌러보고 실패 토스트를
          // 받는 혼란을 줄인다(실제 차단은 enabled + 서버 재검증 2중).
          label: quote.adUsedToday ? '광고 보고 무료로 보기 (오늘 사용 완료)' : '광고 보고 무료로 보기',
          enabled: quote.adAvailable &&
              !quote.adUsedToday &&
              AdmobAdIds.isSupportedPlatform &&
              !_busy,
          loading: _processingMethod == ResultAccessPaymentMethod.ad,
          onTap: _handleAd,
        ),
        if (showCoupangClaim) ...[
          const SizedBox(height: MyPageSpacing.sp5),
          Container(height: 1, color: MyPageColors.hair),
          const SizedBox(height: MyPageSpacing.sp5),
          _GateOptionButton(
            icon: Icons.card_giftcard_rounded,
            label: '오늘의 프리패스 2회 받기 (쿠팡 방문)',
            highlighted: true,
            enabled: !_busy,
            loading: _launchingCoupang,
            onTap: _handleCoupangClaim,
          ),
        ] else if (!quote.freePassAvailable && quote.todayClaimed)
          Padding(
            padding: const EdgeInsets.only(top: MyPageSpacing.sp4),
            child: Text(
              '오늘의 프리패스는 이미 받았어요. 내일 다시 받을 수 있어요.',
              style: MyPageTextStyles.caption,
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }

  /// §6.1/6.2/6.3 프리패스 보유 상태별 라벨.
  String _freePassLabel(ResultAccessQuote quote) {
    if (quote.freePassHasLegacyUnlimited && quote.freePassRemaining <= 0) {
      return '프리패스로 보기 (무제한 이용중)';
    }
    if (quote.freePassRemaining <= 0) {
      return '프리패스로 보기 (보유 0회)';
    }
    if (quote.freePassRemaining == 1) {
      return '프리패스로 보기 (마지막 1회)';
    }
    return '프리패스로 보기 (${quote.freePassRemaining}회 남음)';
  }
}

class _GateOptionButton extends StatelessWidget {
  const _GateOptionButton({
    required this.icon,
    required this.label,
    this.subLabel,
    required this.enabled,
    required this.loading,
    required this.onTap,
    this.highlighted = false,
  });

  final IconData icon;
  final String label;
  final String? subLabel;
  final bool enabled;
  final bool loading;
  final VoidCallback onTap;
  final bool highlighted;

  // [결과보기 게이트 시각 통일] coupang_pass_sheet.dart의 한지/부적
  // 톤(MyPageColors)으로 교체 — 하이라이트 옵션(오늘의 프리패스
  // 받기)은 red(부적 주홍), 일반 활성 옵션은 surface+red 테두리로
  // 구분해 "가장 중요한 버튼"이 자연스럽게 눈에 띄도록 한다.
  @override
  Widget build(BuildContext context) {
    final bg = highlighted
        ? MyPageColors.red
        : (enabled ? MyPageColors.surface : MyPageColors.paper2);
    final fg = highlighted
        ? const Color(0xFFFBF1DE)
        : (enabled ? MyPageColors.ink : MyPageColors.ink3);
    final border = highlighted
        ? null
        : Border.all(color: enabled ? MyPageColors.red.withValues(alpha: 0.35) : MyPageColors.hair);

    return SizedBox(
      height: 56,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(MyPageRadius.pill),
          border: border,
          boxShadow: highlighted && enabled ? MyPageShadows.cta : null,
        ),
        child: ElevatedButton(
          onPressed: enabled ? onTap : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: bg,
            foregroundColor: fg,
            disabledBackgroundColor: MyPageColors.paper2,
            disabledForegroundColor: MyPageColors.ink3,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(MyPageRadius.pill),
            ),
          ),
          child: loading
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: fg),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: 18, color: highlighted ? fg : MyPageColors.red),
                    const SizedBox(width: MyPageSpacing.sp2),
                    Flexible(
                      child: Text(
                        label,
                        style: MyPageTextStyles.row.copyWith(
                          fontWeight: FontWeight.w700,
                          color: fg,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (subLabel != null) ...[
                      const SizedBox(width: MyPageSpacing.sp1),
                      // [반응형 화면 규격 통일 지시서] subLabel이 Flexible 없이
                      // 고정 크기로 추가되어 있어, label(이미 Flexible)이 최대로
                      // 줄어도 textScale이 높을 때(2.5) subLabel 자체 폭이 Row
                      // 전체 폭을 넘어 가로 오버플로가 발생했다(실측 320x568
                      // 기준 28px, test/result_access_gate_sheet_overflow_test.dart
                      // 참고). Flexible+ellipsis로 감싸 다른 버튼 라벨과 동일하게
                      // 필요시 줄어들도록 한다.
                      Flexible(
                        child: Text(
                          '($subLabel)',
                          style: MyPageTextStyles.caption.copyWith(color: fg),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}

/// shrine_bujeok(도완녀의 부적) 전용 P1 옵션 버튼 — v5.css `.opt{min-height:66px;
/// border-radius:14px;background:card;border:1px solid line}` 그대로.
/// `_GateOptionButton`(MyPage 톤)과는 완전히 별개 위젯이라 다른 콘텐츠의
/// 기존 옵션 버튼 스타일에는 전혀 영향을 주지 않는다.
class _ShrineOptionButton extends StatelessWidget {
  const _ShrineOptionButton({
    required this.icon,
    required this.iconDecoration,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.enabled,
    required this.loading,
    required this.onTap,
  });

  final Widget icon;
  final BoxDecoration iconDecoration;
  final String title;
  final String subtitle;
  final String trailing;
  final bool enabled;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      // v5.css `.opt:disabled{opacity:.38}`
      opacity: enabled ? 1 : 0.38,
      child: Material(
        color: ShrineV3Colors.card,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            constraints: const BoxConstraints(minHeight: 66),
            padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: ShrineV3Colors.line, width: 1),
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: iconDecoration,
                  child: icon,
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: ShrineV3TextStyles.body.copyWith(fontSize: 15),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: ShrineV3TextStyles.ui.copyWith(
                          fontSize: 11.5,
                          color: ShrineV3Colors.ink3,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (loading)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: ShrineV3Colors.gold2,
                    ),
                  )
                else
                  Text(
                    trailing,
                    style: ShrineV3TextStyles.ui.copyWith(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: ShrineV3Colors.gold2,
                      height: 1,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
