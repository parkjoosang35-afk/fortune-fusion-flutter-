import 'package:flutter/material.dart';
import '../../../core/router/app_navigator_key.dart';
import '../../auth/application/login_required_navigator.dart';
import '../../../core/theme/app_unified_style.dart';
import '../../../core/widgets/app_dialog.dart';
import '../domain/pending_pass_request.dart';
import 'coupang_pass_sheet.dart';
import 'coupang_pass_sheet_v3.dart';
// @deprecated [결과보기 통합 권한 시스템 v1.0 §1/§2 무력화] navigateWithPassGate가
// 더 이상 이 4개를 참조하지 않아(주석의 "삭제 보류된 원래 로직" 참고) import를
// 제거했다 — provider/AccessChecker/AuthProvider/PassProvider 자체는 삭제하지
// 않고 앱 다른 곳에서 여전히 정상 동작한다.

/// [6단계 운세 탭 정리] 열림패스 기반 이용 구조 공통화.
///
/// 홈 화면(운세 카테고리 그리드)과 FortuneHubScreen(운세 탭) 양쪽에서 동일하게
/// 사용하는 공통 진입 흐름. "각 카테고리 상세 흐름에 공통 패스 체크를 붙인다 /
/// 중복된 진입 흐름이 있으면 공통화한다"는 요구사항에 따라 단일 함수로 통합한다.
///
/// - [requiresPass]가 false면 게이트체크 없이 즉시 라우팅한다(무료 콘텐츠).
/// - [열림패스/복주머니/복주머니 통합정책 §7] AccessChecker.canAccessFortuneScope()가
///   이미 true면(=열림패스 활성) 서버 재검증 없이 즉시 통과시킨다.
/// - 그 외에는 PassProvider.consume()으로 서버 게이트체크 후, 실패 시(유효한
///   열림패스 없음) 발급 유도 바텀시트를 노출한다.
///
/// @deprecated [결과보기 통합 권한 시스템 v1.0, §1/§2 자유 이용 원칙(P1/P2)]
/// 위 판정 로직(레거시 CATEGORY_LIMIT_REACHED 안내 포함)은 "프리패스가 없으면
/// 화면 진입 자체를 막는다"는 옛 정책 기준으로 작성됐다. 신규 정책에서는
/// 프리패스 유무와 무관하게 전체 콘텐츠(카테고리 탐색·입력화면)를 항상
/// 자유롭게 열람할 수 있어야 하고, 결제 판정은 오직 [결과보기] 버튼을 누른
/// 시점에만([ResultAccessGateSheet]가 §8 공통 ResultAccessService로 처리)
/// 발생해야 한다. 따라서 이 함수는 이제 [requiresPass] 값과 무관하게 항상
/// 즉시 라우팅한다 — 아래의 로그인 강제/PassProvider.consume()/게이트 시트
/// 분기는 모두 도달하지 않는 죽은 코드다. 호출부([_categoryKeyByRoute]에
/// 등록된 15곳 포함)의 `requiresPass: true` 인자도 더 이상 실제 게이트 여부를
/// 결정하지 않는 의미 없는 파라미터가 되었지만, 마이그레이션 전 호출부를
/// 일일이 고치지 않기 위해 시그니처와 인자 값은 그대로 남겨둔다. saju
/// 프로토타입 검증(§14.2/§14.6/§14.8) 통과 후 tarot/name/face/palm 확산이
/// 끝나면 이 함수와 15곳의 requiresPass 인자, 그리고 아래 죽은 코드 전체를
/// 함께 정리한다.
Future<void> navigateWithPassGate(
  BuildContext context, {
  required String title,
  required String route,
  required bool requiresPass,
  // [운세 카테고리 확장] 관리자 카테고리(categoryKey) 탭 시 saju/tarot 공용
  // 입력화면에 초기 토픽/스프레드를 미리 넘겨주기 위한 선택적 라우트 인자.
  // null이면(기존 모든 호출부) 기존 동작과 100% 동일하게 pushNamed(route)만
  // 호출한다(회귀 없음).
  Object? arguments,
  // [STEP8 - Flutter categoryKey 연동] fortune_categories.category_key와
  // 동일한 값(예: 'saju', 'name', 'face', 'palm', 'compatibility')을 넘기면
  // 서버가 "이 프리패스로 이 카테고리를 이미 2회 이용했는지"도 함께 확인한다.
  // null이면 [route]를 기준으로 [_categoryKeyByRoute]에서 자동으로 추론한다
  // (모든 호출부를 일일이 수정하지 않아도 되도록, 그리고 누락을 방지하기
  // 위해 이 헬퍼 한 곳에서 매핑을 관리한다). 명시적으로 categoryKey를
  // 넘기면 그 값이 항상 우선한다.
  //
  // [주의 - 타로] 타로는 topic/spreadType에 따라 서버가 categoryKey를
  // tarot/tarot_yesno/tarot_love 중 하나로 동적 결정하는데, 이 게이트 시점
  // (카드 목록 탭)에는 아직 topic이 확정되지 않은 경우가 많아 여기서 잘못된
  // categoryKey를 넘기면 "정상 이용 가능한데 오탐 차단"이 발생할 수 있다.
  // 따라서 타로 라우트는 [_categoryKeyByRoute]에 포함하지 않는다(NO_ACTIVE_PASS만
  // 게이트 확인, 정확한 카테고리별 2회 제한은 tarot API 자신이 최종 담당).
  String? categoryKey,
}) async {
  // [결과보기 통합 권한 시스템 v1.0 §1/§2 자유 이용 원칙 - 무력화] 위 클래스
  // 주석대로, [requiresPass] 값과 무관하게 항상 즉시 라우팅한다. 카테고리
  // 탐색/입력화면 진입은 이제 결제 판정 지점이 아니다(그 판정은 오직
  // [결과보기] 버튼 클릭 시 ResultAccessGateSheet가 전담). 아래 로그인
  // 강제/PassProvider.consume()/게이트 시트 분기는 도달하지 않는 죽은
  // 코드이므로 삭제하지 않고 주석으로만 남겨 마이그레이션 안정화 후 정리
  // 대상임을 표시한다.
  //
  // 삭제 보류된 원래 로직(참고용, 실행되지 않음):
  //   if (!requiresPass) { push; return; }
  //   if (!auth.isLoggedIn) { PendingPassRequestStore.save(...); showLoginRequiredSheet; return; }
  //   if (access.canAccessFortuneScope()) { push; return; }
  //   final ok = await pass.consume(...);
  //   if (ok) { push; return; }
  //   if (pass.lastErrorReason == 'CATEGORY_LIMIT_REACHED') { showCategoryLimitReachedSheet; return; }
  //   await showPassRequiredSheet(...);
  Navigator.of(context).pushNamed(route, arguments: arguments);
}

/// [STEP8 - Flutter categoryKey 연동] 라우트 문자열 → 서버
/// fortune_categories.category_key 자동 매핑표.
///
/// [navigateWithPassGate]를 호출하는 모든 화면(all_categories_screen.dart,
/// home_screen.dart, fortune_hub_screen.dart 등)을 일일이 찾아 categoryKey를
/// 수동으로 넘기게 하면 누락 위험이 크므로, "이 라우트로 들어가면 항상 이
/// categoryKey"라는 1:1 관계가 성립하는 항목만 여기 한 곳에 모아 관리한다.
///
/// - saju/name/face/palm/compatibility는 입력 토픽과 무관하게 서버가 항상
///   고정된 categoryKey 하나만 사용하므로(각 route.ts 확인됨) 안전하게 매핑.
/// - 타로(`/tarot/home` 등)와 오늘의 운세(`/home/daily-fortune-detail`,
///   `/fortune/today/intro`)는 이 표에 포함하지 않는다:
///   * 타로는 topic/spreadType에 따라 서버가 tarot/tarot_yesno/tarot_love 중
///     하나로 동적 결정하므로, 게이트 시점에는 아직 확정되지 않아 오탐 차단
///     위험이 있다(정확한 검증은 tarot API 자신이 최종 담당).
///   * 오늘의 운세(daily)는 fortune_categories.requires_pass=0(무료
///     카테고리)이라 서버 개별 API(daily/route.ts)에 categoryKey 검증 로직이
///     아예 없다 — 게이트에서 categoryKey를 보내도 서버가 무시하지만, 굳이
///     보낼 필요가 없으므로 매핑을 생략한다.
// [귀인지도 정통사주 리뉴얼] '/ai-fortune/saju/input'(기존 AI 사주)은
// app_router.dart에서 더 이상 실제 화면으로 연결되지 않고 '/saju-renewal'로
// legacy redirect 처리된다. saju_renewal은 서버 게이트체크(checkOnly)를
// 자체 흐름(story_preview_screen) 내부에서 수행하므로 이 매핑에서 제외한다.
const Map<String, String> _categoryKeyByRoute = {
  '/ai-fortune/name/input': 'name',
  '/ai-fortune/face/capture': 'face',
  '/ai-fortune/palm/capture': 'palm',
  // [주의] 관리자 DB(fortune_categories.route)에는 '/ai-fortune/compatibility/input'로
  // 저장되어 있고, 앱 자체 정적 목록/라우터에는 '/compatibility/input'가
  // 쓰인다(app_router.dart에 등록된 실제 라우트는 후자뿐). 두 값 모두 같은
  // 서버 categoryKey('compatibility')로 매핑해 어느 경로로 진입해도 정상
  // 동작하게 한다(라우팅 자체를 바꾸는 작업은 이번 범위 밖이므로 손대지 않음).
  '/ai-fortune/compatibility/input': 'compatibility',
  '/compatibility/input': 'compatibility',
};

/// [운섹션 87 카테고리 통합 - _openMatrixEntry 서버 검증 연동] 라우트 문자열에
/// 대응하는 서버 categoryKey를 조회한다.
///
/// [_categoryKeyByRoute]는 이 파일 내부에서만 쓰이도록 private였지만,
/// all_categories_screen.dart의 [_openMatrixEntry]가 [CategoryGate.decide]
/// (순수 로컬 판정)로만 진입을 허용해 서버측 카테고리별 2회 제한 검증을
/// 완전히 건너뛰는 구조적 갭이 있어, 동일한 라우트→categoryKey 매핑을
/// 재사용할 수 있도록 공개 함수로 노출한다(매핑표를 두 곳에 중복 관리하지
/// 않기 위함).
String? categoryKeyForRoute(String route) => _categoryKeyByRoute[route];

/// 프리패스 발급 유도 바텀시트 — 진입점.
///
/// [프리패스 단순화 - 쿠팡파트너스 전용] §10 "프리패스는 쿠팡 파트너스 광고
/// 전용 기능으로 운영" 결정에 따라, 과거 광고 시청/파트너 방문/구독 3갈래
/// 선택 목록 + 어드민 광고소스 바인딩 기반 복잡한 OpenPassRewardController
/// 시뮬레이션 플로우를 전부 제거하고, 단일 쿠팡 파트너스 흐름
/// ([showCoupangPassSheet])으로 완전히 대체한다.
///
/// 함수 시그니처(이름 + categoryTitle 파라미터)는 기존과 동일하게 유지해,
/// 이 함수를 호출하는 다른 화면들(all_categories_screen.dart,
/// daily_fortune_result_screen.dart, my_screen.dart 등)은 코드 변경 없이
/// 자동으로 신규 플로우로 전환된다.
Future<void> showPassRequiredSheet(
  BuildContext context, {
  required String categoryTitle,
}) {
  return showCoupangPassSheet(context, categoryTitle: categoryTitle);
}

/// [마이페이지 v3 리뉴얼 — S02] 위 [showPassRequiredSheet]의 v3(Midnight
/// Navy + Gold) 스킨 버전. 마이페이지 v3 화면(`my_screen_v3.dart`,
/// `wallet_screen_v3.dart` 등)에서만 이 함수를 호출하고, 그 외 기존 호출부
/// (all_categories_screen.dart, guinji_free_pass_bar.dart 등)는 계속
/// [showPassRequiredSheet](미니멀 한지 테마)를 그대로 쓴다 — "신규 파일 +
/// 라우트/호출부만 교체" 관례에 따라 기존 함수는 건드리지 않는다.
Future<void> showPassRequiredSheetV3(
  BuildContext context, {
  required String categoryTitle,
}) {
  return showCoupangPassSheetV3(context, categoryTitle: categoryTitle);
}

/// [STEP8 - Flutter categoryKey 연동] 카테고리별 이용횟수 초과
/// (CATEGORY_LIMIT_REACHED) 안내 다이얼로그.
///
/// "패스가 없어서 못 본다"는 [showPassRequiredSheet](쿠팡 광고 유도)와는
/// 성격이 완전히 다르다 — 이미 유효한 열림패스를 갖고 있지만 해당 카테고리를
/// 이번 패스로 이미 최대 횟수(기본 2회)만큼 이용했다는 뜻이므로, 광고를 다시
/// 보라고 유도하지 않고 서버가 내려준 안내 문구만 보여주고 닫는다.
Future<void> showCategoryLimitReachedSheet(
  BuildContext context, {
  required String categoryTitle,
  String? message,
}) {
  return showAppInfoDialog(
    context,
    title: '이용 횟수 초과',
    message: message ?? '$categoryTitle 운세는 이번 프리패스로 이용할 수 있는 횟수를 모두 사용했습니다.',
    confirmLabel: '확인',
  );
}

/// [STEP8-2 로그인 필수 UI] 비로그인 상태에서 프리패스가 필요한 카테고리를
/// 탭했을 때 노출하는 로그인 유도 바텀시트.
///
/// "🔥 프리패스를 이용하려면 로그인이 필요합니다..." 안내 + "로그인/회원가입"
/// 버튼을 제공한다. 버튼을 누르면 `/login`으로 이동하고, 로그인이 완료되면
/// (login_screen.dart → profile_check_screen.dart 흐름을 거쳐 `/home` 도달 시)
/// [PendingPassRequestStore]에 저장된 요청을 [replayPendingPassRequest]가 자동
/// 재실행해 사용자가 원래 가려던 화면으로 곧바로 이동시킨다.
Future<void> showLoginRequiredSheet(
  BuildContext context, {
  required String categoryTitle,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: UnifiedColors.bg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: UnifiedTokens.spaceXl,
          right: UnifiedTokens.spaceXl,
          top: UnifiedTokens.spaceLg,
          bottom: UnifiedTokens.spaceXl + MediaQuery.of(ctx).viewInsets.bottom,
        ),
        // [반응형 화면 규격 통일 지시서] categoryTitle은 관리자 카테고리
        // 목록의 entry.title을 그대로 받아 길이가 보장되지 않는다 — 긴
        // 카테고리명 + 작은 화면(320px대) + textScale 2.0배 이상 조합에서
        // 고정 Column(SingleChildScrollView 없음)이 세로 RenderFlex
        // 오버플로를 일으켰다(실측 223px/522px). SingleChildScrollView로
        // 감싸 내용이 화면보다 작을 때는 기존과 동일, 넘칠 때만
        // 스크롤되게 한다 — 디자인/문구/버튼 변경 없음.
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: UnifiedTokens.spaceLg),
                  decoration: BoxDecoration(
                    color: UnifiedColors.border,
                    borderRadius: BorderRadius.circular(
                      UnifiedTokens.radiusPill,
                    ),
                  ),
                ),
              ),
              const Text('🔥', style: TextStyle(fontSize: 32)),
              const SizedBox(height: UnifiedTokens.spaceMd),
              Text(
                '프리패스를 이용하려면\n로그인이 필요합니다',
                style: UnifiedText.title(),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: UnifiedTokens.spaceSm),
              Text(
                '"$categoryTitle" 운세는 로그인 후 프리패스로\n이용할 수 있어요. 로그인하면 자동으로\n이어서 진행됩니다.',
                style: UnifiedText.body(),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: UnifiedTokens.spaceXl),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: () {
                    requireLogin(
                      context,
                      beforeNavigate: () => Navigator.of(ctx).pop(),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: UnifiedColors.black,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        UnifiedTokens.radiusPill,
                      ),
                    ),
                  ),
                  child: const Text(
                    '로그인 / 회원가입',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(height: UnifiedTokens.spaceSm),
              TextButton(
                onPressed: () {
                  PendingPassRequestStore.clear();
                  Navigator.of(ctx).pop();
                },
                child: Text('나중에 할게요', style: UnifiedText.caption()),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// [STEP8-2 로그인 필수 UI] 로그인 완료 후 저장된 pending 요청을 재실행한다.
///
/// ProfileCheckScreen이 `/home`으로 스택 교체(`pushNamedAndRemoveUntil`)를
/// 마친 *다음 프레임*에 호출해야 한다(전역 [appNavigatorKey]의 context는 그
/// 시점에는 아직 이전 화면 트리를 참조할 수 있어, addPostFrameCallback으로
/// 한 프레임 미뤄 새 라우트(AppShell)가 완전히 빌드된 뒤 안전하게 push한다).
/// 저장된 요청이 없으면(=일반 로그인, 프리패스 게이트를 거치지 않은 경우)
/// 아무 동작도 하지 않는다.
void replayPendingPassRequest() {
  final request = PendingPassRequestStore.consume();
  if (request == null) return;
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    final navState = appNavigatorKey.currentState;
    if (navState == null) return;
    final context = navState.context;

    // 로그인 직후이므로 이제는 반드시 로그인된 상태이지만, 프리패스 활성
    // 여부/카테고리 이용횟수는 다시 확인해야 하므로 navigateWithPassGate를
    // 그대로 재사용한다(로그인 체크는 이미 통과하므로 다시 안내 시트가 뜨지
    // 않는다).
    await navigateWithPassGate(
      context,
      title: request.title,
      route: request.route,
      requiresPass: true,
      arguments: request.arguments,
      categoryKey: request.categoryKey,
    );
  });
}
