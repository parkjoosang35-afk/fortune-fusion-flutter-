import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/config/env_config.dart';
import '../../../core/router/main_bottom_nav_bar.dart';
import '../application/guinji_provider.dart';
import 'guinji_calculating_screen.dart';
import 'guinji_guest_result_screen.dart';
import 'guinji_invitation_letter.dart';
import 'guinji_invitation_story_hero.dart';
import 'guinji_invitation_theme.dart';
import 'guinji_invite_expired_screen.dart';
import 'guinji_policy_webview.dart';

/// 게스트 참여+입력 — `/g/:mapToken`
///
/// [design_handoff_guinji_web/Guinji Section.html] `flow-map`(2230~2245줄)
/// 게스트 플로우 스펙: `/g/:mapToken` → 참여 안내·사주 입력 → `/g/:mapToken/calc`
/// (C·Calculating 재사용) → `/g/:mapToken/result`(Y·Guest Result).
///
/// [2026-10 귀인지도 초대장 리디자인 — design_handoff_guiin_invitation.zip]
/// 이 화면은 "심야의 신전(Midnight Temple)" 하이파이 디자인으로 전면
/// 재도색됐다. 이전(2026-09) 리스킨의 아이보리+로즈골드 팔레트
/// (`guinji_map_theme.dart`의 `GmColors`/`GmText`)는 더 이상 사용하지
/// 않으며, 이 화면 전용 토큰(`guinji_invitation_theme.dart`)을 새로 만들어
/// 사용한다. 추가된 구성 요소:
///   - [A] `GuinjiInvitationStoryHero` — 홈 StoryHero의 변형(풀블리드 430,
///     마법진·금가루 레이어, 하단 STORY 버튼)
///   - [B] `GuinjiInvitationLetter` — 한지 두루마리 초대 편지(緣 인장 애니메이션)
/// 데이터 흐름·API 호출·다음 화면 이동 로직([_handleSubmit])은 이번
/// 리디자인에서도 절대 변경하지 않았다 — 오직 시각 레이어만 교체했다.
///
/// [절대 원칙 — 바이럴 게스트 플로우] 이 화면은:
///  (a) 회원가입 없이 도달·완료 가능해야 하고([GuinjiProvider.joinAnonymous]는
///      `AuthTokenStore.authHeader()`를 사용하지 않는 순수 비로그인 API),
///  (b) 결과(Y화면)까지 완결된 경험을 제공하며,
///  (c) "나도 내 지도 만들기" CTA는 게스트가 스스로 원할 때만 누르는 선택적
///      전환일 뿐, 자동 리다이렉트는 절대 포함하지 않는다.
///
/// [기존 로그인-필요 GuinjiJoinScreen과의 관계] `guinji_join_screen.dart`의
/// `GuinjiJoinScreen`은 로그인을 요구하는 완전히 별개의 지인 참여 플로우
/// (`POST /guinji/maps/{mapId}/members`, 인증 필수)를 위한 화면이다. 이
/// 화면은 그 파일/클래스를 전혀 참조하지 않으며, 오직 인증이 필요 없는
/// `POST /guinji/g/{token}/join`([GuinjiProvider.joinAnonymous])만 사용한다.
///
/// [초대자 이름/성별 표시 제약] `GET /guinji/g/{token}`([fetchInvite])는
/// 인증이 필요한 API라 비로그인 게스트가 사전에 초대자 이름·성별을 조회할
/// 수 없다. 초대자 이름은 [joinAnonymous] 응답의 `ownerName` 필드로,
/// 초대한 사람(호스트)의 성별 기반 캐릭터는 같은 응답의 `ownerGender`
/// 필드로 제출 *이후*에만 알 수 있다(백엔드 `join/route.ts`에 `ownerGender`
/// 반환 추가 완료 — `User.gender` 필드를 select에 포함). 따라서:
///  - 이 화면(제출 전)의 편지 카드는 특정 이름 없이 일반화된 문구를 쓴다.
///  - 초대한 사람의 성별 캐릭터(도령/선녀)는 제출 *이후* 화면인
///    Y(Guest Result, [GuinjiGuestResultScreen])에서 `hostGender`로
///    표시한다.
///  - [2026-12 업데이트 — "보낸사람 이미지가 캐릭터이니까 초대장에 보여도
///    되지 않냐"는 사용자 요청] 위 도령/선녀 마스코트와는 별개로, 이
///    화면(제출 전 편지 카드)에도 호스트의 20종 캐릭터 얼굴 자산
///    (`assets/images/guinji/chars/`)으로 호스트 얼굴을 보여준다 — 실제
///    사진이 아니라 항상 일러스트이므로 개인정보 노출 우려가 없고,
///    admin_web 웹 버전 `/g/[token]`의 기존 동작과도 일치시킨다.
///  - [2026-12 추가 버그수정 — "왜 다른 이미지가 들어가냐" 재발견] 최초
///    구현은 `ownerGender`만으로 고정된 기본 얼굴(m30/f30)을 보여줬으나,
///    지도 생성 시 실제로 고른 구체적 캐릭터(`GuinjiCharacter.of`, 20종
///    중 1장, 해시 기반)는 서버에 저장되지 않고 호스트 기기에만 있어
///    지도 중앙 "나" 캡슐과 다른 사람으로 보이는 회귀가 있었다. `/profile`
///    응답에 `ownerFacePath`를 추가로 저장·반환하도록 서버를 고쳐
///    (`GuinjiMap.ownerFacePath` 컬럼 신설), 이제 이 화면도 그 구체적
///    얼굴을 최우선으로 쓴다 — null(레거시 지도)일 때만 `ownerGender`
///    기반 기본 얼굴로 폴백한다(`GuinjiCharacter.resolveOwnerFace`).
class GuinjiMapGuestJoinScreen extends StatefulWidget {
  const GuinjiMapGuestJoinScreen({super.key, required this.token});

  final String token;

  @override
  State<GuinjiMapGuestJoinScreen> createState() =>
      _GuinjiMapGuestJoinScreenState();
}

class _GuinjiMapGuestJoinScreenState extends State<GuinjiMapGuestJoinScreen> {
  final _nameController = TextEditingController();
  final _yearController = TextEditingController();
  final _monthController = TextEditingController();
  final _dayController = TextEditingController();
  final _hourController = TextEditingController();
  final _minuteController = TextEditingController();
  final _scrollController = ScrollController();

  int _calendarIndex = 0; // 0=양력, 1=음력, 2=음력(윤달)
  bool _timeUnknown = false;
  String? _gender; // 'female' | 'male'
  bool _agreePolicy = false;
  bool _agreeAge14 = false;
  bool _submitting = false;
  String? _formError;
  bool _topBarSolid = false;

  // [2026-10 추가 — 경쟁사 레퍼런스 반영] 제출 전 초대장 카드를 개인화하기
  // 위한 호스트 프로필(이름 + 오행 캐릭터 유형). `GET
  // /guinji/g/{token}/profile`은 비로그인 전용 API라 initState에서 바로
  // 호출할 수 있다(기존 [fetchInvite]와 달리 401 제약이 없음). 실패해도
  // 화면 전체를 막지 않는다 — null이면 GuinjiInvitationLetter가 알아서
  // 기존 일반화된 문구로 폴백한다.
  String? _hostName;
  GuinjiHostCharacterType? _hostCharacterType;
  // [2026-12 추가 — "보낸사람 이미지가 캐릭터이니까 초대장에 보여도 되지
  // 않냐"는 사용자 요청] `/profile` API는 이미 `ownerGender`를 화이트리스트
  // 필드로 반환하고 있었다(위 [절대 원칙] 주석의 2026-10 업데이트 당시
  // 추가됨 — 단지 이 화면에서 읽어서 쓰지 않고 있었을 뿐).
  String? _hostGender;
  // [2026-12 추가 버그수정 — "왜 다른 이미지가 들어가냐" 재발견] 서버가
  // 이제 `ownerFacePath`(지도 생성 시 해시로 구체적으로 고른 20종 중 1장)
  // 를 영속 저장·반환한다. 이 값이 있으면 지도 중앙 "나" 캡슐과 완전히
  // 동일한 얼굴을 보여줄 수 있다(null이면 레거시 지도 — [_hostGender]
  // 기반 기본 얼굴로 폴백, [GuinjiCharacter.resolveOwnerFace] 참고).
  String? _hostFacePath;

  // [COPY.md "f.gender / birth / cal" — 양력 / 음력 / 윤달] H2(guinji_input_
  // screen.dart)의 3종 칩과 동일하게 맞춘다(위 [_handleSubmit] 주석 참고).
  static const _calendarChips = ['양력', '음력', '음력(윤달)'];

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadHostProfile());
  }

  Future<void> _loadHostProfile() async {
    final provider = context.read<GuinjiProvider>();
    final data = await provider.fetchHostProfile(widget.token);
    if (!mounted) return;
    // [귀인지도 v5 — W3 링크 만료 연결, SPEC §6 G1/W1 "동작: 링크 무효 → W3"]
    // `profile` API가 반환할 수 있는 유일한 실패 코드는 `NOT_FOUND`(지도
    // 삭제·비활성, `profile/route.ts` 참고 — 이 API는 비로그인 전용이라
    // `REVOKED` 판정 로직 자체가 없다). 최초 진입 시점에 이미 토큰이 죽어
    // 있다는 걸 알면, 폼을 보여주고 제출까지 기다렸다가 실패시키는 대신
    // 곧바로 W3로 안내한다(게스트가 헛되이 이름·생년월일을 입력하는 것을
    // 방지).
    if (data == null) {
      if (provider.errorCode == 'NOT_FOUND') {
        _goToInviteExpired();
      }
      return;
    }
    final characterJson = data['characterType'] as Map<String, dynamic>?;
    setState(() {
      _hostName = data['ownerName'] as String?;
      _hostCharacterType = characterJson == null
          ? null
          : GuinjiHostCharacterType.fromJson(characterJson);
      _hostGender = data['ownerGender'] as String?;
      _hostFacePath = data['ownerFacePath'] as String?;
    });
  }

  /// SPEC §6 W3 "링크 만료·중단" 화면으로 교체 진입(뒤로가기로 다시 죽은
  /// 폼에 못 돌아오게 `pushReplacement` 사용).
  void _goToInviteExpired() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const GuinjiInviteExpiredScreen()),
    );
  }

  void _handleScroll() {
    final solid =
        _scrollController.hasClients && _scrollController.offset > 300;
    if (solid != _topBarSolid) {
      setState(() => _topBarSolid = solid);
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    _nameController.dispose();
    _yearController.dispose();
    _monthController.dispose();
    _dayController.dispose();
    _hourController.dispose();
    _minuteController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    final name = _nameController.text.trim();
    final year = _yearController.text.trim();
    final month = _monthController.text.trim();
    final day = _dayController.text.trim();

    if (name.isEmpty) {
      setState(() => _formError = '이름(닉네임)을 입력해주세요.');
      return;
    }
    if (year.length != 4 || month.isEmpty || day.isEmpty) {
      setState(() => _formError = '생년월일을 정확히 입력해주세요.');
      return;
    }
    if (_gender == null) {
      setState(() => _formError = '성별을 선택해주세요.');
      return;
    }
    if (!_agreePolicy || !_agreeAge14) {
      setState(() => _formError = '개인정보 처리 및 연령 확인에 동의해주세요.');
      return;
    }

    final birthDate = '$year-${month.padLeft(2, '0')}-${day.padLeft(2, '0')}';
    String? birthTime;
    if (!_timeUnknown && _hourController.text.trim().isNotEmpty) {
      final hh = _hourController.text.trim().padLeft(2, '0');
      final mmRaw = _minuteController.text.trim();
      final mm = mmRaw.isEmpty ? '00' : mmRaw.padLeft(2, '0');
      birthTime = '$hh:$mm';
    }

    setState(() {
      _submitting = true;
      _formError = null;
    });

    final provider = context.read<GuinjiProvider>();
    final result = await provider.joinAnonymous(
      token: widget.token,
      name: name,
      birthDate: birthDate,
      // [2026-11 추가 — COPY.md "양력/음력/윤달"] 윤달은 H2(guinji_input_
      // screen.dart)와 동일하게 서버 계산상 '음력'과 동일하게 취급한다(백엔드
      // `join/route.ts`가 윤달 전용 필드를 받지 않음 — `calendarType`은
      // 'solar'|'lunar' 2종뿐). 사용자에게는 입력 단계의 선택지 차이일 뿐,
      // 계산 결과에 윤달 여부가 반영되지 않는다는 제약은 H2와 동일하다.
      calendarType: _calendarIndex == 0 ? 'solar' : 'lunar',
      birthTime: birthTime,
      gender: _gender!,
      agreePolicy: _agreePolicy,
      agreeAge14: _agreeAge14,
    );

    if (!mounted) return;
    setState(() => _submitting = false);

    if (result == null) {
      // [귀인지도 v5 — W3 링크 만료 연결] 제출 시점에 비로소 토큰이 죽은
      // 것으로 밝혀지는 경우(소유자가 방금 링크를 중단했거나, 최초 진입
      // 이후 지도가 삭제된 경합 상황 등) — `join/route.ts`가 반환 가능한
      // 두 코드(`NOT_FOUND`·`REVOKED`) 모두 W3로 안내한다. 그 외 입력
      // 검증 실패(400) 등은 기존처럼 폼 내 에러 텍스트로 유지한다(사용자가
      // 값을 고쳐서 바로 재시도할 수 있어야 하므로).
      if (provider.errorCode == 'NOT_FOUND' ||
          provider.errorCode == 'REVOKED') {
        _goToInviteExpired();
        return;
      }
      setState(() => _formError = provider.error ?? '참여에 실패했습니다. 다시 시도해주세요.');
      return;
    }

    // [절대 원칙] joinAnonymous 성공 직후에만 다음 화면(C→Y)으로 진행한다.
    // 타이머/딜레이로 자동 진행되는 코드가 아니라 사용자가 직접 제출한
    // 결과이므로 이 흐름은 "자동 리다이렉트 금지" 원칙을 위반하지 않는다.
    final hostName = result['ownerName'] as String? ?? '지도 주인';
    // [초대한사람 캐릭터 부여] 백엔드 `join/route.ts`가 반환하는
    // `ownerGender`('male'/'female'/null) — 제출 이후에만 알 수 있어
    // Y(Guest Result) 화면으로 그대로 전달한다.
    final hostGender = result['ownerGender'] as String?;
    final relationKey = result['relationType'] as String? ?? 'CHEON_GWII';
    final score = (result['chemistryScore'] as num?)?.toInt() ?? 0;
    final mapSummary = result['mapSummary'] as Map<String, dynamic>?;
    final mapTotal = (mapSummary?['total'] as num?)?.toInt();

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GuinjiCalculatingScreen(
          onComplete: () {
            if (!mounted) return;
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (_) => GuinjiGuestResultScreen(
                  hostName: hostName,
                  hostGender: hostGender,
                  relationKey: relationKey,
                  score: score,
                  guestName: name,
                  mapTotal: mapTotal,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // [2026-11 회원약관 보기 수정] 과거에는 '보기'를 누르면 하드코딩된
  // 4문장짜리 개인정보 안내문만 보여줬고, 실제 공식 "이용약관"을 확인할
  // 방법이 이 화면 어디에도 없었다(개인정보 안내와 회원 이용약관이
  // 혼동·혼재되어 있던 근본 원인). 이제는 두 문서를 명확히 분리한다:
  //   - [기존 체크박스 '보기'] admin_web `/privacy-policy`(개인정보
  //     처리방침) 전체를 WebView로 보여준다 — 더 이상 하드코딩 블러브가
  //     아니라 실제 공식 문서.
  //   - [신규 '회원약관 보기' 링크] admin_web `/terms`(이용약관) 전체를
  //     WebView로 보여준다 — 회원가입 화면(signup_screen.dart)의 공식
  //     약관과 동일한 소스(단일 진실 공급원), 별도 복제본이 아니다.
  // 두 시트 모두 동일한 구조(제목으로 어떤 문서인지 명시 + 스크롤 가능한
  // WebView + '닫기' 버튼으로 초대장 화면 복귀)를 공유해 혼동 가능성을
  // 없앤다. 외부 브라우저로 나가지 않고(기존 signup_screen의
  // launchUrl(externalApplication) 패턴과 달리) 시트 안에서 완결되므로
  // '닫기'를 누르면 항상 이 초대장 화면으로 정상 복귀한다.
  void _showPolicyWebViewSheet({required String title, required String path}) {
    final url = '${EnvConfig.adminApiBaseUrl}$path';
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: FractionallySizedBox(
            heightFactor: 0.88,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(GiRadius.sheet),
              ),
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF24133D), GiColors.bg2],
                  ),
                  border: Border(top: BorderSide(color: Color(0x40F5CF6A))),
                ),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 12, 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: const TextStyle(
                                fontFamily: GiFonts.display,
                                fontWeight: FontWeight.w900,
                                fontSize: 17,
                                color: GiColors.fg,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(sheetContext).pop(),
                            icon: const Icon(
                              Icons.close,
                              color: GiColors.muted,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1, color: GiColors.line),
                    Expanded(
                      child: Container(
                        color: Colors.white,
                        child: PolicyWebView(url: url),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                      child: SizedBox(
                        width: double.infinity,
                        child: TextButton(
                          onPressed: () => Navigator.of(sheetContext).pop(),
                          style: TextButton.styleFrom(
                            // [SPEC.md §2 전역 버튼색 — G1/W1 적용]
                            backgroundColor: GiColors.primary,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                GiRadius.field,
                              ),
                            ),
                          ),
                          child: const Text(
                            '닫기',
                            style: TextStyle(
                              fontFamily: GiFonts.body,
                              fontWeight: FontWeight.w700,
                              color: GiColors.onPrimary,
                            ),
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
      },
    );
  }

  void _showPrivacyPolicySheet() =>
      _showPolicyWebViewSheet(title: '개인정보처리방침', path: '/privacy-policy');

  void _showTermsSheet() =>
      _showPolicyWebViewSheet(title: '이용약관(회원약관)', path: '/terms');

  bool get _canSubmit =>
      _nameController.text.trim().isNotEmpty && _agreePolicy && _agreeAge14;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [GiColors.bg1, GiColors.bg2],
          ),
        ),
        child: Stack(
          children: [
            const Positioned.fill(
              child: IgnorePointer(child: _InvitationBackgroundOverlays()),
            ),
            const Positioned.fill(
              child: IgnorePointer(child: _InvitationStarField()),
            ),
            SingleChildScrollView(
              controller: _scrollController,
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // [A] StoryHero — 풀블리드, 높이 430.
                  const GuinjiInvitationStoryHero(),
                  // [주의 — 음수 Padding 크래시 방지] 원래 "Hero 아래
                  // Padding(bottom:-70)으로 Letter를 70px 겹친다"는 방식은
                  // Flutter의 `Padding`이 음수 값을 허용하지 않아
                  // (`assert(padding.isNonNegative)`) debug/테스트 빌드에서
                  // 크래시를 일으킨다(release에선 assert가 꺼져 있어 겉으로는
                  // 안 보일 뿐, 근본적으로 잘못된 코드). 대신 [B] 이하 전체를
                  // `Transform.translate(-70)`로 위로 당겨 Hero와 70px 겹치게
                  // 한다 — Column 레이아웃 계산(픽셀 예약)은 그대로 유지한 채
                  // 페인트 위치만 옮기므로, 최종 스크롤 영역 맨 아래에 70px
                  // 여백이 조금 더 생기는 정도의 아주 미세한 트레이드오프만
                  // 남고 크래시 위험은 완전히 제거된다.
                  Transform.translate(
                    offset: const Offset(0, -70),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // [B] InvitationLetter
                        GuinjiInvitationLetter(
                          hostName: _hostName,
                          characterType: _hostCharacterType,
                          hostGender: _hostGender,
                          hostFacePath: _hostFacePath,
                        ),
                        // [C] SajuForm
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 34, 20, 0),
                          child: _buildSajuForm(),
                        ),
                        // [D] CTA + 보조 링크
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
                          child: _buildCta(),
                        ),
                        // [E] 하단 인용구
                        const Padding(
                          padding: EdgeInsets.fromLTRB(20, 30, 20, 8),
                          child: Text(
                            '"닿을 인연은, 결국 닿게 되어 있어요"',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: GiFonts.body,
                              fontSize: 12.5,
                              color: Color(0x66E8DCC8),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: _InvitationTopBar(
                solid: _topBarSolid,
                onBack: () => Navigator.of(context).maybePop(),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const MainBottomNavBar(currentIndex: 0),
    );
  }

  Widget _buildSajuForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'YOUR SAJU · 01',
          style: TextStyle(
            fontFamily: GiFonts.mono,
            fontWeight: FontWeight.w500,
            fontSize: 10,
            letterSpacing: 10 * 0.32,
            color: Color(0xD9F5CF6A), // glow opacity .85
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          '당신의 사주',
          style: TextStyle(
            fontFamily: GiFonts.display,
            fontWeight: FontWeight.w900,
            fontSize: 26,
            letterSpacing: -0.52,
            color: GiColors.fg,
            height: 1.25,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          '내 정보를 담으면\n초대한 친구와의 관계가 지도에 채워져요.',
          style: TextStyle(
            fontFamily: GiFonts.body,
            fontSize: 13.5,
            color: GiColors.muted,
            height: 1.6,
          ),
        ),
        const SizedBox(height: 18),

        // [2026-10 추가 — 경쟁사 레퍼런스 반영, 사용자 명시 요청]
        // "🙋 나는 OOO님에게 어떤 사람일까?" 설명 박스. 생년월일만 넣으면
        // 바로 관계가 나온다는 점과, 연주·월주·일주(생년월일)는 관계
        // 판정 기준이고 태어난 시간은 호스트가 보는 귀인 궁합(상세 해설)에
        // 반영된다는 점을 안내한다. 호스트 이름을 알면 문구에 반영하고,
        // 모르면 "친구"로 일반화한다.
        _GiExplainCard(hostName: _hostName),
        const SizedBox(height: 22),

        // [2026-12 보강 — COPY.md G1 "f.name" 라벨은 "이름"] 기존 "이름 ·
        // 닉네임"에서 라벨을 COPY.md 원문에 맞춘다.
        _GiFieldLabel('이름'),
        const SizedBox(height: 8),
        _GiTextField(
          controller: _nameController,
          // [COPY.md "f.name" 반영] "{호스트}님 지도에 표시될 이름".
          hint: '${_hostName ?? '친구'}님 지도에 표시될 이름',
          maxLength: 24,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 6),
        const Text(
          '지도 소유자에게만 표시돼요.',
          style: TextStyle(fontSize: 11, color: GiColors.mutedFaint),
        ),
        const SizedBox(height: 20),

        _GiFieldLabel('생년월일'),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              flex: 15,
              child: _GiNumberUnit(
                controller: _yearController,
                placeholder: '2003',
                maxLength: 4,
                unit: '년',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 10,
              child: _GiNumberUnit(
                controller: _monthController,
                placeholder: '05',
                maxLength: 2,
                unit: '월',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 10,
              child: _GiNumberUnit(
                controller: _dayController,
                placeholder: '14',
                maxLength: 2,
                unit: '일',
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),

        _GiFieldLabel('달력'),
        const SizedBox(height: 8),
        Row(
          children: [
            for (var i = 0; i < _calendarChips.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: _GiChip(
                  label: _calendarChips[i],
                  active: _calendarIndex == i,
                  onTap: () => setState(() => _calendarIndex = i),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 20),

        _GiFieldLabel('태어난 시간'),
        const SizedBox(height: 8),
        AnimatedOpacity(
          opacity: _timeUnknown ? 0.35 : 1.0,
          duration: const Duration(milliseconds: 400),
          child: IgnorePointer(
            ignoring: _timeUnknown,
            child: Row(
              children: [
                Expanded(
                  child: _GiNumberUnit(
                    controller: _hourController,
                    placeholder: '09',
                    maxLength: 2,
                    unit: '시',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _GiNumberUnit(
                    controller: _minuteController,
                    placeholder: '20',
                    maxLength: 2,
                    unit: '분',
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        _GiInlineCheck(
          value: _timeUnknown,
          onChanged: (v) => setState(() => _timeUnknown = v),
          title: '태어난 시간을 몰라요',
          subtitle: '3기둥으로 계산해요. 정확도가 조금 낮아질 수 있어요.',
        ),
        const SizedBox(height: 20),

        _GiFieldLabel('성별'),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _GiChip(
                label: '여성',
                active: _gender == 'female',
                onTap: () => setState(() => _gender = 'female'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _GiChip(
                label: '남성',
                active: _gender == 'male',
                onTap: () => setState(() => _gender = 'male'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),

        _GiConsentCard(
          children: [
            // [2026-11 회원약관 보기 수정] '보기'는 이제 하드코딩 블러브가
            // 아니라 실제 admin_web `/privacy-policy`(개인정보처리방침)
            // 전문을 WebView로 보여준다.
            _GiConsentRow(
              value: _agreePolicy,
              onChanged: (v) => setState(() => _agreePolicy = v),
              label: '개인정보 수집 · 이용에 동의합니다',
              moreLabel: '보기',
              onMore: _showPrivacyPolicySheet,
            ),
            const Divider(height: 1, color: GiColors.line),
            _GiConsentRow(
              value: _agreeAge14,
              onChanged: (v) => setState(() => _agreeAge14 = v),
              label: '만 14세 이상입니다',
            ),
          ],
        ),
        const SizedBox(height: 16),
        // [2026-11 추가 — COPY.md "point" 반영, 역할분담 결정 B] SPEC 원문은
        // "앱: +20P 금박스 / 웹: 점선박스+앱에서 열기"를 요구하지만, 실제
        // 백엔드(admin_web `g/[token]/join/route.ts` 설계 결정 1)는 이
        // 화면이 호출하는 [joinAnonymous](익명 참여) 경로에서는 앱/웹
        // 구분 없이 포인트를 절대 지급하지 않는다(동일인 반복 제출로 소유자
        // 포인트를 무한 farming하는 악용 방지). "+20P" 문구를 그대로 쓰면
        // 실제로 받지 못하는 포인트를 받는다고 사용자를 속이게 되므로,
        // 사용자 결정에 따라 COPY.md "point(웹)" 문구로 플랫폼 구분 없이
        // 통일한다 — 사실과 일치하는 안내만 남긴다.
        //
        // [kIsWeb 분기를 쓰지 않는 이유] 이 Dart 파일은 네이티브 앱이든
        // Flutter 웹 빌드(`sintong.kr/app/`)든 항상 SPEC의 "G1(앱)" 화면
        // 역할만 한다 — SPEC이 말하는 진짜 "W1(웹)"은 완전히 별개인
        // admin_web Next.js 페이지(`g/[token]/guinji-invite-interactive.tsx`)
        // 다. 즉 이 화면 안에서 "귀인지도 앱에서 열기" 버튼은 이미 앱 안에
        // 있으므로 의미가 없어 넣지 않는다.
        const _GiDashedPointNotice(),
        const SizedBox(height: 10),
        // [2026-11 추가 — COPY.md "privacy" 반영] "{호스트}님에게는 이름과
        // 관계 결과만 보여요. 생년월일은 공개되지 않아요." 안내 문구.
        Text(
          '${_hostName ?? '친구'}님에게는 이름과 관계 결과만 보여요. '
          '생년월일은 공개되지 않아요.',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: GiFonts.ui,
            fontSize: 11.5,
            height: 1.5,
            color: GiColors.mutedFaint,
          ),
        ),
        const SizedBox(height: 10),
        // [2026-11 회원약관 보기 수정 — 신규] 개인정보처리방침과는 별개로,
        // 회원 가입 시 보는 것과 동일한 공식 "이용약관"(서비스 전반의
        // 권리·의무)을 게스트 참여 화면에서도 확인할 수 있게 한다. 체크박스
        // 동의 항목은 아니다(게스트 참여는 회원가입이 아니므로 별도 필수
        // 동의 대상이 아님) — 열람 전용 링크로만 제공해 "참여 전 궁금하면
        // 확인할 수 있다"는 투명성만 보장한다.
        Center(
          child: GestureDetector(
            onTap: _showTermsSheet,
            child: const Text(
              '회원약관 보기',
              style: TextStyle(
                fontFamily: GiFonts.ui,
                fontWeight: FontWeight.w600,
                fontSize: 12,
                color: GiColors.muted,
                decoration: TextDecoration.underline,
                decorationColor: GiColors.muted,
              ),
            ),
          ),
        ),

        if (_formError != null) ...[
          const SizedBox(height: 14),
          Text(
            _formError!,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: Color(0xFFEF7A55)),
          ),
        ],
      ],
    );
  }

  Widget _buildCta() {
    final enabled = _canSubmit && !_submitting;
    return Column(
      children: [
        _GiCtaButton(
          enabled: enabled,
          loading: _submitting,
          label: '관계 확인하기',
          onPressed: enabled ? _handleSubmit : null,
        ),
        const SizedBox(height: 16),
        Center(
          child: TextButton(
            onPressed: () => Navigator.of(context).pushNamed('/guinji-map'),
            child: const Text(
              '나도 내 지도 만들기 →',
              style: TextStyle(
                fontFamily: GiFonts.body,
                fontSize: 13.5,
                color: Color(0xD9F5CF6A),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          '입력한 정보는 지도 소유자에게만 공유돼요.\n'
          '상대방의 개인정보는 동의 없이 입력하지 말아 주세요.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 10,
            height: 1.5,
            color: GiColors.mutedFaintest,
          ),
        ),
      ],
    );
  }
}

/// 배경 오버레이 — 좌상단 보라빛 / 우하단 인장 빨강빛 radial gradient.
class _InvitationBackgroundOverlays extends StatelessWidget {
  const _InvitationBackgroundOverlays();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(
          top: -40,
          left: -60,
          child: Container(
            width: 360,
            height: 260,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [GiColors.overlayTopLeft, Colors.transparent],
              ),
            ),
          ),
        ),
        Positioned(
          bottom: -60,
          right: -60,
          child: Container(
            width: 340,
            height: 260,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [GiColors.overlayBottomRight, Colors.transparent],
              ),
            ),
          ),
        ),
        // [2026-12 보강 — SPEC §2 `bgGlow` ③] 하단 중앙 금빛 — TpBg의
        // 세 번째 타원(60%×30% at 50% 100%)을 추가해 3겹 글로우를 완성.
        Positioned(
          bottom: -80,
          left: 0,
          right: 0,
          child: Center(
            child: Container(
              width: 420,
              height: 220,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [GiColors.overlayBottomCenter, Colors.transparent],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 별 점 — [2026-12 보강 — SPEC §2 `stars`] `design_files/guinji-temple.jsx`
/// `TpBg()`(63~71줄)의 44개 별 배치 공식(`x=(i*37+11)%100, y=(i*61+7)%100`)을
/// 그대로 이식 — 기존 6개 고정 점은 TpBg 스펙(44개)에 크게 못 미쳤다.
class _InvitationStarField extends StatelessWidget {
  const _InvitationStarField();

  static final List<(double, double, double)> _stars = List.generate(44, (i) {
    final x = (i * 37 + 11) % 100 / 100;
    final y = (i * 61 + 7) % 100 / 100;
    return (x, y, 0.55);
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _StarFieldPainter(_stars), size: Size.infinite);
  }
}

class _StarFieldPainter extends CustomPainter {
  const _StarFieldPainter(this.stars);

  final List<(double, double, double)> stars;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (dx, dy, alpha) in stars) {
      final paint = Paint()..color = Colors.white.withValues(alpha: alpha);
      canvas.drawCircle(Offset(dx * size.width, dy * size.height), 1, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// [F] TopBar — 투명 → 스크롤 300px 이후 블러 배경.
class _InvitationTopBar extends StatelessWidget {
  const _InvitationTopBar({required this.solid, required this.onBack});

  final bool solid;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.of(context).padding.top;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOut,
      padding: EdgeInsets.only(top: topInset),
      decoration: BoxDecoration(
        color: solid ? const Color(0xB80A0716) : Colors.transparent,
        border: solid
            ? const Border(bottom: BorderSide(color: GiColors.line))
            : null,
      ),
      child: ClipRect(
        child: BackdropFilter(
          filter: solid
              ? ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20)
              : ui.ImageFilter.blur(sigmaX: 0, sigmaY: 0),
          child: SizedBox(
            height: 44,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned(left: 16, child: _TopBarBackButton(onTap: onBack)),
                // [2026-12 보강 — COPY.md G1 "bar.title (앱) = 귀인지도 초대"
                // 대조] 기존 "귀인지도 참여"는 COPY.md/원본 jsx(`title="귀인지도
                // 초대"`)와 다른 문구였다.
                const Text(
                  '귀인지도 초대',
                  style: TextStyle(
                    fontFamily: GiFonts.body,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    letterSpacing: 0.3,
                    color: GiColors.fg,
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

class _TopBarBackButton extends StatelessWidget {
  const _TopBarBackButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: const Color(0x730A0716),
              shape: BoxShape.circle,
              border: Border.all(color: GiColors.line),
            ),
            alignment: Alignment.center,
            child: const Icon(Icons.arrow_back, size: 16, color: GiColors.fg),
          ),
        ),
      ),
    );
  }
}

/// [2026-11 추가 — COPY.md "point(웹)" 반영, 역할분담 결정 B] 점선 테두리
/// 포인트 안내 박스. `gunghap_guest_result_screen.dart`의
/// `_DashedMintNotice`/`_DashedRectPainter`와 동일한 패키지-불필요
/// `CustomPaint` 점선 패턴을 재사용한다(색만 민트→금색으로 교체).
class _GiDashedPointNotice extends StatelessWidget {
  const _GiDashedPointNotice();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: const _GiDashedRectPainter(color: GiColors.glow, radius: 14),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: const Text(
          '참여하면 포인트는 쌓이지 않아요.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: GiFonts.ui,
            fontFamilyFallback: [GiFonts.body],
            fontSize: 12.5,
            height: 1.6,
            color: GiColors.muted,
          ),
        ),
      ),
    );
  }
}

class _GiDashedRectPainter extends CustomPainter {
  const _GiDashedRectPainter({required this.color, required this.radius});
  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        const dashLen = 5.0, gapLen = 3.5;
        final next = (distance + dashLen).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dashLen + gapLen;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GiDashedRectPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}

/// [2026-10 추가] "🙋 나는 OOO님에게 어떤 사람일까?" 설명 카드 —
/// 경쟁사 레퍼런스의 동일 섹션을 참고해 사용자가 명시적으로 요청한 문구.
class _GiExplainCard extends StatelessWidget {
  const _GiExplainCard({required this.hostName});

  final String? hostName;

  @override
  Widget build(BuildContext context) {
    final name = (hostName != null && hostName!.isNotEmpty) ? hostName! : '친구';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: GiColors.card,
        borderRadius: BorderRadius.circular(GiRadius.consentCard),
        border: Border.all(color: GiColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('🙋', style: TextStyle(fontSize: 15)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '나는 $name님에게 어떤 사람일까?',
                  style: const TextStyle(
                    fontFamily: GiFonts.ui,
                    fontFamilyFallback: [GiFonts.body],
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: GiColors.fg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '생일만 넣으면 바로 나와요. 지도 관계는 연주·월주·일주를 '
            '기준으로 보고, 태어난 시간은 $name님이 나와의 귀인 궁합을 '
            '볼 때 반영돼요.',
            style: const TextStyle(
              fontFamily: GiFonts.body,
              fontSize: 12.5,
              height: 1.6,
              color: GiColors.muted,
            ),
          ),
        ],
      ),
    );
  }
}

class _GiFieldLabel extends StatelessWidget {
  const _GiFieldLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('◇ ', style: TextStyle(fontSize: 9, color: GiColors.glow)),
        Text(
          label,
          style: const TextStyle(
            fontFamily: GiFonts.ui,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: GiColors.muted,
            letterSpacing: 0.02,
          ),
        ),
      ],
    );
  }
}

class _GiTextField extends StatelessWidget {
  const _GiTextField({
    required this.controller,
    required this.hint,
    required this.maxLength,
    this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final int maxLength;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: GiColors.card,
        borderRadius: BorderRadius.circular(GiRadius.field),
        border: Border.all(color: GiColors.line),
      ),
      alignment: Alignment.center,
      child: TextField(
        controller: controller,
        maxLength: maxLength,
        onChanged: onChanged,
        style: const TextStyle(
          fontFamily: GiFonts.ui,
          fontWeight: FontWeight.w600,
          fontSize: 14.5,
          color: GiColors.fg,
        ),
        decoration: InputDecoration(
          isDense: true,
          counterText: '',
          hintText: hint,
          hintStyle: const TextStyle(color: GiColors.mutedFaintest),
          border: InputBorder.none,
        ),
      ),
    );
  }
}

class _GiNumberUnit extends StatelessWidget {
  const _GiNumberUnit({
    required this.controller,
    required this.placeholder,
    required this.maxLength,
    required this.unit,
  });

  final TextEditingController controller;
  final String placeholder;
  final int maxLength;
  final String unit;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 46,
      decoration: BoxDecoration(
        color: GiColors.card,
        borderRadius: BorderRadius.circular(GiRadius.field),
        border: Border.all(color: GiColors.line),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 20),
            child: TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: maxLength,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: GiFonts.ui,
                fontWeight: FontWeight.w600,
                fontSize: 14.5,
                color: GiColors.fg,
              ),
              decoration: InputDecoration(
                isDense: true,
                counterText: '',
                hintText: placeholder,
                hintStyle: const TextStyle(color: GiColors.mutedFaintest),
                border: InputBorder.none,
              ),
            ),
          ),
          Positioned(
            right: 12,
            child: IgnorePointer(
              child: Text(
                unit,
                style: const TextStyle(fontSize: 11, color: GiColors.muted),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GiChip extends StatelessWidget {
  const _GiChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 500),
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? const Color(0x1FF5CF6A) : GiColors.card,
          borderRadius: BorderRadius.circular(GiRadius.field),
          border: Border.all(
            color: active ? const Color(0x8CF5CF6A) : GiColors.line,
          ),
          boxShadow: active
              ? const [
                  BoxShadow(
                    color: Color(0x30F5CF6A),
                    blurRadius: 18,
                    spreadRadius: -6,
                  ),
                ]
              : null,
        ),
        child: Text(
          active ? '✦ $label' : label,
          style: TextStyle(
            fontFamily: GiFonts.ui,
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: active ? GiColors.glow : GiColors.muted,
          ),
        ),
      ),
    );
  }
}

class _GiInlineCheck extends StatelessWidget {
  const _GiInlineCheck({
    required this.value,
    required this.onChanged,
    required this.title,
    this.subtitle,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      behavior: HitTestBehavior.opaque,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _GiCheckboxBox(value: value),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: GiColors.muted,
                    height: 1.4,
                  ),
                ),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      subtitle!,
                      style: const TextStyle(
                        fontSize: 11,
                        color: GiColors.mutedFaint,
                        height: 1.4,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GiCheckboxBox extends StatelessWidget {
  const _GiCheckboxBox({required this.value});

  final bool value;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      width: 20,
      height: 20,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: value ? GiColors.glow : GiColors.card,
        borderRadius: BorderRadius.circular(GiRadius.checkbox),
        border: Border.all(
          color: value ? GiColors.glow : const Color(0x47FFEBC8),
        ),
        boxShadow: value
            ? const [BoxShadow(color: Color(0x59F5CF6A), blurRadius: 12)]
            : null,
      ),
      child: value
          ? const Text(
              '✓',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: GiColors.bg1,
                height: 1,
              ),
            )
          : null,
    );
  }
}

class _GiConsentCard extends StatelessWidget {
  const _GiConsentCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: GiColors.card,
        borderRadius: BorderRadius.circular(GiRadius.consentCard),
        border: Border.all(color: GiColors.line),
      ),
      child: Column(children: children),
    );
  }
}

class _GiConsentRow extends StatelessWidget {
  const _GiConsentRow({
    required this.value,
    required this.onChanged,
    required this.label,
    this.moreLabel,
    this.onMore,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final String label;
  final String? moreLabel;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        child: Row(
          children: [
            _GiCheckboxBox(value: value),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(fontSize: 13, color: GiColors.fg),
              ),
            ),
            if (moreLabel != null)
              GestureDetector(
                onTap: onMore,
                child: Text(
                  moreLabel!,
                  style: const TextStyle(
                    fontSize: 11,
                    color: GiColors.muted,
                    decoration: TextDecoration.underline,
                    decorationColor: GiColors.muted,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _GiCtaButton extends StatefulWidget {
  const _GiCtaButton({
    required this.enabled,
    required this.loading,
    required this.label,
    required this.onPressed,
  });

  final bool enabled;
  final bool loading;
  final String label;
  final VoidCallback? onPressed;

  @override
  State<_GiCtaButton> createState() => _GiCtaButtonState();
}

class _GiCtaButtonState extends State<_GiCtaButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: widget.enabled ? (_) => setState(() => _pressed = true) : null,
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) => setState(() => _pressed = false),
      onTap: widget.onPressed,
      child: AnimatedScale(
        scale: _pressed ? 0.96 : 1.0,
        duration: const Duration(milliseconds: 150),
        child: AnimatedOpacity(
          opacity: widget.enabled ? 1.0 : 0.32,
          duration: const Duration(milliseconds: 600),
          child: Container(
            height: 54,
            decoration: BoxDecoration(
              // [2026-12 보강 — G1/W1 디자인체계 충돌 해소, 사용자 결정:
              // "노란색으로 간다"] SPEC.md §2 전역 primary(`#FEE500`)로
              // 통일. 기존 `GiColors.glow`(촛불 금색)는 장식·강조
              // 텍스트에만 남기고, 이 화면의 유일한 주요 CTA 버튼은
              // QA_CHECKLIST.md §1 기준에 맞춘다.
              color: GiColors.primary,
              borderRadius: BorderRadius.circular(GiRadius.field),
              boxShadow: widget.enabled
                  ? const [
                      BoxShadow(
                        color: Color(0x47FEE500), // rgba(254,229,0,.28)
                        blurRadius: 24,
                        offset: Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            alignment: Alignment.center,
            child: widget.loading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: GiColors.onPrimary,
                    ),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        '緣',
                        style: TextStyle(
                          fontFamily: GiFonts.display,
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                          color: GiColors.onPrimary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        widget.label,
                        style: const TextStyle(
                          fontFamily: GiFonts.body,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                          letterSpacing: 0.02,
                          color: GiColors.onPrimary,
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
