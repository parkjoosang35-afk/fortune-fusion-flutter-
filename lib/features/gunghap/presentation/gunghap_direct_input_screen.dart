// ═══════════════════════════════════════════════════════════════
// FILE: gunghap_direct_input_screen.dart
// [궁합지도 Phase 4 — Flutter 개발 지시서 §2] 직접 궁합 입력 화면.
//
// 로그인 회원이 상대방에게 초대장을 보내지 않고, 상대방 정보를 직접
// 입력해 즉시 궁합 결과를 받는다(`POST /api/public/gunghap/direct`).
//
// [절대 금지] 이 화면은 초대장을 생성하지 않는다 — `GunghapProvider`의
// [GunghapProvider.createDirect]만 호출하며, `createInviteForUser`는
// 어떤 경로로도 호출하지 않는다. 기존 `GunghapInviteScreen`(초대장
// 생성 전용)과는 완전히 독립된 화면이다.
//
// [기존 흐름과의 관계] 홈의 "궁합 시작하기" CTA → `GunghapMajorScreen
// (method:'direct')` → `GunghapSubScreen(method:'direct')`까지는 기존
// 대분류/세부 카테고리 선택 UI를 그대로 재사용하고, 그 다음 단계에서만
// 이 화면으로 분기한다(`method == 'invite'`일 때는 기존
// `GunghapInviteScreen`으로, `method == 'direct'`일 때만 이 화면으로
// 연결 — `gunghap_sub_screen.dart` 분기 참고).
//
// [2026-11 궁합 주제 반영 지시서 — Section 1/2] 카테고리(majorId/subName)는
// 화면 타이틀 안내 문구뿐 아니라 `/direct` API 요청 본문에도 포함된다 —
// 서버가 이 값을 저장해 결과 화면/카카오 공유 메시지가 선택한 주제 1개만
// 노출하도록 필터링한다(과거에는 표시용 컨텍스트로만 쓰이고 요청 본문에는
// 포함되지 않았으나, 이번 지시서로 그 설계를 반대로 뒤집었다).
//
// [입력 UI 재사용] `GunghapGuestInputScreen`(게스트 본인 정보 입력)의
// 생년월일/양력·음력·윤달/출생시간/출생시간모름/성별 입력 패턴을 그대로
// 재사용한다 — 동일한 입력 요구사항(상대방 정보)이므로 새 입력 위젯을
// 발명하지 않는다. 차이점: 동의 체크박스(개인정보/연령) 없음(로그인
// 회원 본인이 입력), 이름 필드는 "별칭"도 허용하는 자유 텍스트.
//
// [멱등성 — requestKey] "궁합 확인하기" 버튼을 누르는 시점에
// [GunghapProvider.newDirectRequestKey]로 새 UUID를 발급받아 로컬 상태
// ([_requestKey])에 보관한다. 같은 버튼 클릭에 대한 네트워크 재시오는
// 이 값을 재사용하고, 제출이 성공하거나 사용자가 폼을 다시 바꿔 처음부터
// 다시 제출하면 값을 버리고 다음 제출 시 새로 발급한다 — "재시도"와
// "의도적 새 조회"를 requestKey 값으로 명확히 구분한다.
// ═══════════════════════════════════════════════════════════════
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/router/main_bottom_nav_bar.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/birthday_picker/birthday_picker_modal.dart';
import '../../auth/application/auth_provider.dart';
import '../../auth/application/login_required_navigator.dart';
import '../../home/domain/manseryeok/jeontong_python_engine_gateway.dart';
import '../../saju_renewal/data/saju_visual_adapter.dart';
import '../../saju_renewal/screens/birth_input_screen.dart';
import '../../saju_renewal/theme/saju_dark_tokens.dart';
import '../../saju_renewal/widgets/saju_base_widgets.dart';
import '../../saju_renewal/widgets/saju_visual_widgets.dart';
import '../application/gunghap_provider.dart';
import '../domain/gunghap_data.dart';
import '../widgets/gh_error_view.dart';
import '../widgets/gh_screen.dart';
import 'gunghap_calculating_screen.dart';
import 'gunghap_result_screen.dart';

/// [S30 계산 오류 — 00_DEV_MAPPING.md §5 "### S29 · S30 · S31 오류"
/// (598-625줄)] 서버가 「상대방 생년월일을 다시 확인해 주세요(달력상
/// 존재하지 않는 날짜일 수 있어요).」를 반환하는 경우(direct/route.ts의
/// `calculateSaju` catch 분기, 전용 errorCode가 없어 메시지로 식별한다)를
/// 가리키는 공용 마커. join/route.ts(게스트 경로)도 동일 문구를 쓴다.
const _kCalcErrorMarker = '달력상 존재하지 않는';

class GunghapDirectInputScreen extends StatefulWidget {
  const GunghapDirectInputScreen({super.key, this.majorId, this.subName});

  /// 대분류/세부 카테고리(표시 전용 — API 요청 본문에는 포함되지 않음).
  final String? majorId;
  final String? subName;

  @override
  State<GunghapDirectInputScreen> createState() =>
      _GunghapDirectInputScreenState();
}

class _GunghapDirectInputScreenState extends State<GunghapDirectInputScreen> {
  final _nameController = TextEditingController();
  final GlobalKey _nameFieldKey = GlobalKey();
  bool _nameBlinking = false;

  BirthdayPickerValue? _birthValue;
  final GlobalKey _birthDateFieldKey = GlobalKey();
  bool _birthDateBlinking = false;

  bool _isLunar = false;
  bool _isLeapMonth = false;

  /// [사주 입력창 통일 — 2026-12] 정통사주 02화면(birth_input_screen.dart)의
  /// [SajuSegToggle]은 항상 한쪽이 선택된 상태를 전제로 한다 — 다른 모든
  /// 통일 화면(귀인지도 입력·궁합 게스트 입력 등)과 동일하게 기본값
  /// 'female'로 둔다(제출 시 별도 null 체크 불필요).
  String _gender = 'female'; // 'male' | 'female'
  bool _submitting = false;
  String? _formError;

  final ScrollController _scrollController = ScrollController();

  /// [멱등성] 현재 제출 시도에 사용 중인 requestKey. null이면 아직 발급
  /// 전(또는 이전 제출이 끝나 폐기됨) — 다음 제출 시 새로 발급한다.
  String? _requestKey;

  GHMajor? get _major =>
      widget.majorId == null ? null : ghMajorById(widget.majorId);

  // [사주 정보창 통일 — 입력창 실시간 미리보기, 2026-12] 정통사주
  // 02화면(birth_input_screen.dart)과 동일하게, 상대방 정보 입력값이
  // 바뀔 때마다 SajuPillarGrid 실시간 미리보기를 보여준다. 계산은 동일한
  // [SajuVisualAdapter.buildViaPythonEngine]을 그대로 호출할 뿐(엔진/
  // 야자시 정책 불변), 화면에 결과를 "보여주는" 부분만 추가한다.
  SajuVisualProfile? _preview;
  Object? _previewRequestToken;

  Future<void> _recomputePreview() async {
    final v = _birthValue;
    if (v == null) {
      _previewRequestToken = null;
      if (mounted) setState(() => _preview = null);
      return;
    }
    final token = Object();
    _previewRequestToken = token;
    final dt = v.toDateTime();
    final timeUnknown = v.time == null;
    SajuVisualProfile? computed;
    try {
      computed = await SajuVisualAdapter.buildViaPythonEngine(
        gateway: const DefaultJeontongPythonEngineGateway(),
        kst: DateTime(dt.year, dt.month, dt.day, timeUnknown ? 0 : dt.hour, 0),
        gender: _gender,
        isLunar: _isLunar,
        isLeapMonth: _isLunar ? _isLeapMonth : false,
        timeUnknown: timeUnknown,
        referenceDate: DateTime.now(),
      );
    } catch (e) {
      debugPrint('[GunghapDirectInputScreen] [_recomputePreview] 실패 -> $e');
      computed = null;
    }
    if (!mounted || _previewRequestToken != token) return;
    setState(() => _preview = computed);
  }

  Future<void> _openPicker() async {
    final result = await showBirthdayPicker(
      context,
      palette: BirthdayPickerPalette.midnight,
      requireTime: false,
      initialValue: _birthValue,
      title: '상대방이 태어난 날을 알려주세요',
    );
    if (result == null) return;
    setState(() {
      _birthValue = result;
      _formError = null;
    });
    unawaited(_recomputePreview());
  }

  @override
  void dispose() {
    _nameController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _highlightMissingName() async {
    final ctx = _nameFieldKey.currentContext;
    if (ctx != null) {
      await Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
        alignment: 0.1,
      );
    }
    if (!mounted) return;
    setState(() {
      _nameBlinking = true;
      _formError = '상대방 이름(별칭)을 입력해주세요.';
    });
    await Future.delayed(const Duration(milliseconds: 1000));
    if (!mounted) return;
    setState(() => _nameBlinking = false);
  }

  Future<void> _highlightMissingBirthDate() async {
    final ctx = _birthDateFieldKey.currentContext;
    if (ctx != null) {
      await Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
        alignment: 0.1,
      );
    }
    if (!mounted) return;
    setState(() {
      _birthDateBlinking = true;
      _formError = '상대방의 생년월일을 입력해주세요.';
    });
    await Future.delayed(const Duration(milliseconds: 1000));
    if (!mounted) return;
    setState(() => _birthDateBlinking = false);
  }

  bool get _canSubmit => _nameController.text.trim().isNotEmpty;

  Future<void> _handleSubmit() async {
    final auth = context.read<AuthProvider>();
    if (!auth.isLoggedIn) {
      await requireLogin(context);
      return;
    }
    final user = auth.currentUser;
    if (user == null) return;

    final name = _nameController.text.trim();
    if (name.isEmpty) {
      await _highlightMissingName();
      return;
    }
    if (name.length > 20) {
      setState(() => _formError = '이름은 20자 이내로 입력해주세요.');
      return;
    }
    final value = _birthValue;
    if (value == null) {
      await _highlightMissingBirthDate();
      return;
    }

    DateTime birthDate;
    try {
      birthDate = DateTime(value.year, value.month, value.day);
    } catch (_) {
      setState(() => _formError = '생년월일을 정확히 입력해주세요.');
      return;
    }
    if (birthDate.isAfter(DateTime.now())) {
      setState(() => _formError = '생년월일은 오늘 이전 날짜여야 해요.');
      return;
    }

    final birthTime = value.time != null
        ? '${value.time!.rangeStart.toString().padLeft(2, '0')}:00'
        : null;

    // [중복 요청 방지] 이미 제출 중이면 재진입하지 않는다(버튼 비활성화와
    // 이중 방어). requestKey가 아직 없으면(최초 제출) 새로 발급하고,
    // 있으면(동일 폼 재시도) 그대로 재사용한다.
    if (_submitting) return;
    _requestKey ??= context.read<GunghapProvider>().newDirectRequestKey();

    setState(() {
      _submitting = true;
      _formError = null;
    });

    final provider = context.read<GunghapProvider>();
    // [S15 명세 — 00_DEV_MAPPING.md §5] 제출 직후 공용 "분석 로딩" 화면을
    // 끼워넣는다. `createDirect(...)`가 반환하는 Future는 아직 await하지
    // 않고 그대로 [GunghapCalculatingScreen]에 넘겨, 그 화면이 최소 표시
    // 시간(4.3s)을 채운 뒤 [_handleDirectResult]로 결과를 돌려주게 한다
    // — 기존 `createDirect` 호출 로직·파라미터는 전혀 변경하지 않았다.
    final future = provider.createDirect(
      user: user,
      requestKey: _requestKey!,
      partnerName: name,
      partnerBirthDate: birthDate,
      partnerIsLunar: _isLunar,
      partnerIsLeapMonth: _isLunar ? _isLeapMonth : false,
      partnerBirthTime: birthTime,
      partnerGender: _gender,
      majorId: widget.majorId,
      subName: widget.subName,
    );

    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GunghapCalculatingScreen(
          future: future,
          aName: user.nickname,
          bName: name,
          onResult: _handleDirectResult,
        ),
      ),
    );
  }

  /// [S15] [GunghapCalculatingScreen]이 최소 표시 시간을 채운 뒤 호출하는
  /// 콜백 — 기존 `_handleSubmit`에 있던 성공/실패 분기 로직을 그대로
  /// 옮겨 왔다(로직 변경 없음, 호출 시점만 로딩 화면 뒤로 이동).
  void _handleDirectResult(Map<String, dynamic>? result) {
    final provider = context.read<GunghapProvider>();
    if (!mounted) return;
    setState(() => _submitting = false);

    if (result == null) {
      // 로딩 화면(최상단 라우트)을 닫고 입력 폼으로 돌아간 뒤 오류를 안내한다.
      Navigator.of(context).pop();
      // [v4 핸드오프 반영 — S10 삭제 결정] 궁합지도 플로우 안에 내 정보
      // 입력 화면을 따로 두지 않고, 기존 마이페이지 수정 화면으로
      // 안내한다(위 gunghap_invite_screen.dart와 동일한 원칙).
      if (provider.errorCode == 'PROFILE_INCOMPLETE') {
        setState(() {
          _formError = provider.error ?? '내 사주 정보가 없어 궁합을 계산할 수 없어요. 프로필을 먼저 완성해 주세요.';
        });
        AppToast.show(
          context,
          provider.error ?? '내 사주 정보가 없어 궁합을 계산할 수 없어요. 프로필을 먼저 완성해 주세요.',
          isError: true,
          onRetry: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const BirthInputScreen(isEditMode: true),
            ),
          ),
          retryLabel: '프로필 완성하기',
        );
        return;
      }
      // [S30 계산 오류 — 서버(direct/route.ts)가 calculateSaju 실패 시
      // 전용 errorCode 없이 이 문구로만 구분해 내려준다] 재시도해도 같은
      // 입력값이면 또 실패할 것이므로, 토스트가 아니라 "출생 정보 다시
      // 확인하기" 버튼이 있는 전용 안내 화면으로 보낸다(명세: AppBar←
      // + 하단바 있음 — 이 화면이 이미 둘 다 가지고 있으므로 전용
      // MaterialPageRoute로 push해도 동일한 chrome을 재사용한다).
      final message = provider.error ?? '';
      if (message.contains(_kCalcErrorMarker)) {
        setState(() => _formError = message);
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => _CalcErrorScreen(
              message: message,
              onFixInput: () => Navigator.of(context).pop(),
            ),
          ),
        );
        return;
      }
      final isNetworkError = provider.errorCode == 'NETWORK_ERROR';
      // [네트워크 오류 안내] 재시도 시 동일 requestKey를 유지한다(위
      // `_requestKey ??=` 로직이 이미 null이 아니므로 재발급하지 않음) —
      // 사용자가 다시 "궁합 확인하기"를 누르면 같은 요청으로 간주되어
      // 서버가 중복 생성 없이 안전하게 재시도를 처리한다.
      setState(() {
        _formError = isNetworkError
            ? (provider.error ?? '서비스 연결이 원활하지 않습니다.')
            : (provider.error ?? '궁합을 만들지 못했습니다. 잠시 후 다시 시도해 주세요.');
      });
      AppToast.show(
        context,
        isNetworkError
            ? (provider.error ?? '서비스 연결이 원활하지 않습니다.')
            : (provider.error ?? '궁합을 만들지 못했습니다. 잠시 후 다시 시도해 주세요.'),
        isError: true,
        onRetry: _handleSubmit,
      );
      return;
    }

    // [성공] 이 제출 시도는 완전히 끝났으므로 requestKey를 폐기한다 —
    // 사용자가 같은 화면에서 또 "궁합 확인하기"를 누르면(이론상 거의
    // 불가능하지만, 결과 화면으로 이동하기 전 재탭 등) 새 조회로 취급돼
    // 새 requestKey가 발급된다.
    _requestKey = null;

    final resultId = result['resultId'] as String?;
    if (resultId == null) {
      Navigator.of(context).pop();
      AppToast.show(context, '결과를 확인하지 못했습니다. 잠시 후 다시 시도해 주세요.', isError: true);
      return;
    }

    // [실제 결과 화면으로 이동] 로딩 화면(최상단 라우트)을 결과 화면으로
    // 교체한다 — 새로 계산/생성하지 않고, 방금 만든 resultId로 기존
    // `GunghapResultScreen`(소유자 전용 조회)에 진입한다 — 이 화면이
    // 다시 `fetchResult(resultId)`를 호출해 데이터를 가져오므로 추가
    // 네트워크 트래픽이 1회 더 발생하지만, 캐시 없이도 "소유자 본인
    // 조회" 권한 검증을 동일 경로로 통일할 수 있어 일관성을 지킨다
    // (회귀 위험 최소화 — 새로운 결과 렌더링 로직을 만들지 않는다).
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => GunghapResultScreen(resultId: resultId),
      ),
    );
  }

  /// [사주 입력창 통일 — "통째로 교체", 2026-12] 사용자 지시(원문: "정통사주
  /// 입력창을 다른데 하는데 똑같이 통째로 넣으라고 ... 있는 기능은 그대로
  /// 두고")에 따라, 이 화면의 입력 UI 전체를 `guinji_input_screen.dart`와
  /// 동일하게 정통사주 02 화면([BirthInputScreen]) 디자인으로 완전히
  /// 교체한다. 제출 로직(`_handleSubmit`)·멱등성(requestKey)·오류 분기는
  /// 1도 바뀌지 않았다 — 오직 입력 UI만 교체한다.
  ///
  /// [유지되는 기존 기능] 진행 단계 표시([GHSteps], 3단계 중 2번째)와
  /// 카테고리 안내 문구([GHTitle]의 major/subName 컨텍스트)는 이 화면
  /// 고유의 "흐름" 정보이지 입력 필드 스타일이 아니므로 그대로 유지한다.
  @override
  Widget build(BuildContext context) {
    final major = _major;
    final timeUnknown = _birthValue?.time == null;

    return Scaffold(
      body: SajuDarkBase(
        child: SafeArea(
          child: Column(
            children: [
              SajuTopBar(
                left: SajuIconButton(
                  icon: '←',
                  onTap: () => Navigator.of(context).maybePop(),
                ),
                title: '상대방 정보 입력',
              ),
              Expanded(
                child: SingleChildScrollView(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const GHSteps(
                        step: 2,
                        total: 3,
                        labels: ['분야', '상대', '분석'],
                      ),
                      Text(
                        '궁합을 확인할 상대방의\n정보를 입력해 주세요',
                        style: const TextStyle(
                          fontFamily: SajuType.serif,
                          fontWeight: FontWeight.w700,
                          fontSize: 24,
                          height: 1.35,
                          letterSpacing: -0.02 * 24,
                          color: SajuGold.g100,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        major == null
                            ? '초대장 없이 바로 두 사람의 궁합을 확인할 수 있어요.'
                            : '${major.name}${widget.subName != null ? ' · ${widget.subName}' : ''}\n'
                                  '초대장 없이 바로 두 사람의 궁합을 확인할 수 있어요.',
                        style: const TextStyle(
                          fontFamily: SajuType.body,
                          fontSize: 14,
                          height: 1.6,
                          color: SajuText.muted,
                        ),
                      ),
                      const SizedBox(height: 20),

                      KeyedSubtree(
                        key: _nameFieldKey,
                        child: SajuFieldLabel(
                          label: '상대방 이름 · 별칭',
                          done: _nameController.text.trim().isNotEmpty,
                          blinking: _nameBlinking,
                        ),
                      ),
                      TextField(
                        controller: _nameController,
                        maxLength: 20,
                        style: const TextStyle(
                          fontFamily: SajuType.ui,
                          fontSize: 15,
                          color: SajuGold.g100,
                        ),
                        decoration: InputDecoration(
                          isDense: true,
                          counterText: '',
                          hintText: '어떻게 불릴까요',
                          hintStyle: const TextStyle(
                            fontFamily: SajuType.ui,
                            fontSize: 15,
                            color: SajuText.faint,
                          ),
                          filled: true,
                          fillColor: SajuText.fg.withValues(alpha: 0.035),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: SajuText.line),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: SajuText.line),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: SajuGold.g100,
                              width: 1.4,
                            ),
                          ),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 14),

                      // 원국 프리뷰 카드 — 정통사주 02 화면과 동일한 위치
                      // (이름 바로 아래, 생년월일 위).
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: SajuText.line),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              SajuViolet.v700.withValues(alpha: 0.4),
                              SajuInk.i900.withValues(alpha: 0.2),
                            ],
                          ),
                        ),
                        child: Column(
                          children: [
                            Center(
                              child: SajuPillarGrid(
                                pillars:
                                    _preview?.pillars ??
                                    const [null, null, null, null],
                                cell: 44,
                                gap: 10,
                                reveal: 8,
                                useHangul: true,
                              ),
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              '입력한 순간이 여덟 글자로 새겨져요',
                              style: TextStyle(
                                fontFamily: SajuType.ui,
                                fontSize: 11,
                                color: SajuText.faint,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),

                      KeyedSubtree(
                        key: _birthDateFieldKey,
                        child: SajuFieldLabel(
                          label: '생년월일',
                          done: _birthValue != null,
                          blinking: _birthDateBlinking,
                        ),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: SajuInputBoxTap(
                              onTap: _openPicker,
                              child: Text(
                                _birthValue == null
                                    ? '생년월일을 선택해주세요'
                                    : _birthValue!.iso.replaceAll('-', '. '),
                                style: TextStyle(
                                  fontFamily: SajuType.ui,
                                  fontSize: 15,
                                  color: _birthValue == null
                                      ? SajuText.faint
                                      : SajuGold.g100,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 132,
                            child: SajuSegToggle(
                              options: const ['양력', '음력'],
                              value: _isLunar ? '음력' : '양력',
                              onChange: (v) {
                                setState(() {
                                  _isLunar = v == '음력';
                                  if (!_isLunar) _isLeapMonth = false;
                                });
                                unawaited(_recomputePreview());
                              },
                            ),
                          ),
                        ],
                      ),
                      if (_isLunar)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: InkWell(
                            onTap: () {
                              setState(() => _isLeapMonth = !_isLeapMonth);
                              unawaited(_recomputePreview());
                            },
                            borderRadius: BorderRadius.circular(8),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 20,
                                  height: 20,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(6),
                                    color: _isLeapMonth
                                        ? SajuGold.g300
                                        : Colors.transparent,
                                    border: Border.all(
                                      color: _isLeapMonth
                                          ? SajuGold.g300
                                          : SajuText.line,
                                    ),
                                  ),
                                  child: _isLeapMonth
                                      ? const Icon(
                                          Icons.check,
                                          size: 13,
                                          color: SajuInk.i900,
                                        )
                                      : null,
                                ),
                                const SizedBox(width: 8),
                                const Text(
                                  '윤달에 태어났어요',
                                  style: TextStyle(
                                    fontFamily: SajuType.ui,
                                    fontSize: 13,
                                    color: SajuText.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      const SizedBox(height: 14),

                      SajuFieldLabel(label: '태어난 시간', done: !timeUnknown),
                      Row(
                        children: [
                          Expanded(
                            child: Opacity(
                              opacity: timeUnknown ? 0.35 : 1,
                              child: SajuInputBoxTap(
                                onTap: _openPicker,
                                child: Text(
                                  timeUnknown
                                      ? '— : —'
                                      : (_birthValue?.time?.label ?? '— : —'),
                                  style: const TextStyle(
                                    fontFamily: SajuType.ui,
                                    fontSize: 15,
                                    color: SajuGold.g100,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SajuTimeUnknownButton(
                            active: timeUnknown,
                            onTap: _openPicker,
                          ),
                        ],
                      ),
                      if (timeUnknown)
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: Text(
                            '시간을 몰라도 핵심 이야기는 볼 수 있습니다.',
                            style: TextStyle(
                              fontFamily: SajuType.ui,
                              fontSize: 12,
                              color: SajuGold.g300,
                            ),
                          ),
                        ),
                      const SizedBox(height: 14),

                      const SajuFieldLabel(label: '성별', done: true),
                      SajuSegToggle(
                        options: const ['여성', '남성'],
                        value: _gender == 'male' ? '남성' : '여성',
                        onChange: (v) {
                          setState(
                            () => _gender = v == '남성' ? 'male' : 'female',
                          );
                          unawaited(_recomputePreview());
                        },
                      ),

                      if (_formError != null) ...[
                        const SizedBox(height: 16),
                        Text(
                          _formError!,
                          style: const TextStyle(
                            fontFamily: SajuType.ui,
                            fontSize: 13,
                            color: Color(0xFFE08A7E),
                          ),
                        ),
                      ],

                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: SajuText.line),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '✦',
                              style: TextStyle(
                                fontSize: 13,
                                color: SajuGold.g300,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '내 사주 정보로 바로 궁합을 계산해요. 초대장은 발송되지 않아요.',
                                style: const TextStyle(
                                  fontFamily: SajuType.ui,
                                  fontSize: 12,
                                  height: 1.6,
                                  color: SajuText.muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!context.read<AuthProvider>().isLoggedIn) ...[
                        const SizedBox(height: 16),
                        const Center(
                          child: Text(
                            '직접 궁합 입력은 로그인 후 이용할 수 있어요.',
                            style: TextStyle(
                              fontFamily: SajuType.ui,
                              fontSize: 12,
                              color: SajuText.muted,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, SajuInk.i900],
                    stops: [0.0, 0.5],
                  ),
                ),
                child: SajuButton(
                  label: _submitting ? '궁합을 확인하는 중…' : '궁합 확인하기',
                  loading: _submitting,
                  onTap: (_canSubmit && !_submitting) ? _handleSubmit : null,
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: const MainBottomNavBar(currentIndex: 0),
    );
  }
}

/// [S30 계산 오류 — 00_DEV_MAPPING.md §5 598-625줄] mono「ERR·ENGINE」·
/// 제목「궁합을 계산하지 못했어요」· 주버튼「출생 정보 다시 확인하기」
/// (→ 이 화면을 닫고 입력 폼으로 복귀) · 보조「이전 화면으로」(→ 입력
/// 화면까지 완전히 벗어난다). AppBar←/bottomNav는 명세대로 모두 갖춘다.
class _CalcErrorScreen extends StatelessWidget {
  const _CalcErrorScreen({required this.message, required this.onFixInput});
  final String message;
  final VoidCallback onFixInput;

  @override
  Widget build(BuildContext context) => GHScreen(
    bottomNav: const MainBottomNavBar(currentIndex: 0),
    appBar: GHAppBar(
      title: '궁합 확인 오류',
      onBack: () => Navigator.of(context).pop(),
    ),
    child: GHErrorView(
      monoLabel: '오류 · 계산',
      title: '궁합을 계산하지\n못했어요',
      message: '출생 정보를 다시 한 번 확인해 주세요.\n음력 윤달 여부가 맞지 않으면 계산이 멈출 수 있어요.',
      primaryLabel: '출생 정보 다시 확인하기',
      onPrimary: onFixInput,
      secondaryLabel: '이전 화면으로',
      onSecondary: () {
        // [이전 화면으로] 이 오류 화면과 입력 화면을 함께 벗어난다.
        Navigator.of(context).pop();
        Navigator.of(context).pop();
      },
    ),
  );
}
