import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/router/app_navigator_key.dart';
import '../../../core/router/main_bottom_nav_bar.dart';
import '../../../core/widgets/birthday_picker/birthday_picker_modal.dart';
import '../../auth/application/auth_provider.dart';
import '../../auth/application/login_required_navigator.dart';
import '../../auth/domain/user_model.dart';
import '../../fortune_period/domain/fortune_saju_profile.dart';
import '../../guinji/domain/pending_guinji_join.dart';
import '../../home/domain/manseryeok/jeontong_python_engine_gateway.dart';
import '../../saju_renewal/data/saju_visual_adapter.dart';
import '../../saju_renewal/theme/saju_dark_tokens.dart';
import '../../saju_renewal/widgets/saju_base_widgets.dart';
import '../../saju_renewal/widgets/saju_reality_info_section.dart';
import '../../saju_renewal/widgets/saju_visual_widgets.dart';
import '../application/guinji_provider.dart';
import '../character/guinji_character.dart';

/// [2026 디자인 핸드오프 — `/guinji-map/*`] 로그인 완료 후 저장된
/// "I(Input) 화면 재진입" 요청이 있으면, 원래 열려던
/// [GuinjiInputScreen]으로 자동 복귀시킨다.
void replayPendingGuinjiMapEntry() {
  final draft = PendingGuinjiMapEntryStore.consume();
  if (draft == null) return;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final navState = appNavigatorKey.currentState;
    if (navState == null) return;
    navState.push(
      MaterialPageRoute(builder: (_) => GuinjiInputScreen(initialDraft: draft)),
    );
  });
}

/// H2 · Input — `/guinji-map/new`.
///
/// [사주 입력창 통일 — "통째로 교체", 2026-12] 사용자 지시(원문: "정통사주
/// 입력창을 다른데 하는데 똑같이 통째로 넣으라고 ... 있는 기능은 그대로
/// 두고")에 따라, 이 화면의 입력 UI 전체를 정통사주 02
/// 화면([BirthInputScreen], `BIRTH · 02`)과 똑같은 디자인/상호작용으로
/// 완전히 교체한다 — 모든 사주 계산은 동일한 정통사주 엔진을 기반으로
/// 하므로, 그 입력값을 모으는 화면도 앱 전역에서 하나의 디자인이어야
/// 한다는 원칙(SajuPillarGrid로 이미 통일한 "결과 표시창"과 대칭).
///
/// 구체적으로 다음을 그대로 가져온다:
/// - 배경/상단바: [SajuDarkBase] + [SajuTopBar] (기존 GmTempleBg/GmTopBar 폐기)
/// - 생년월일·시간 입력: [showBirthdayPicker] (기존 연/월/일/시/분 텍스트
///   박스 + 달력 칩 폐기)
/// - 필드 라벨/입력박스/모름버튼/세그먼트: [SajuFieldLabel]/
///   [SajuInputBoxTap]/[SajuTimeUnknownButton]/[SajuSegToggle]
///   (`birth_input_screen.dart`에서 추출한 공용 위젯 — 1px도 다르지 않다)
/// - 원국 프리뷰 카드: 이름 입력 바로 아래, 생년월일 입력 위(정통사주
///   02화면과 동일한 위치) — 기존처럼 "태어난 시간" 섹션 아래 덩그러니
///   있던 것을 이동한다.
/// - CTA: [SajuButton]
///
/// [절대 불변 — "있는 기능은 그대로 두고"] 아래는 이번 리디자인에서 1도
/// 바뀌지 않는다:
/// - 제출 로직: [GuinjiProvider.createMapWithInput] 호출과 그 파라미터
///   (name/isLunar/birthDate/birthTime/gender/ownerFacePath) 전부 동일.
/// - 로그인 게이트: 비로그인 시 [PendingGuinjiMapEntryStore]에 담아
///   `/login`으로 보내고, 로그인 후 [replayPendingGuinjiMapEntry]가 이
///   화면을 동일 입력값으로 재오픈하는 흐름 그대로(단, draft의 내부 표현이
///   텍스트 문자열 → [BirthdayPickerValue] 호환 구조로 바뀌었을 뿐, "복귀
///   시 입력값이 그대로 복원된다"는 기능 자체는 동일).
/// - 캐릭터 자동 지정([GuinjiCharacter.of])은 여전히 ownerFacePath로
///   서버에 전달되지만, 정통사주 02 화면에 캐릭터 일러스트가 없으므로
///   화면에 더 이상 카드로 표시하지는 않는다(계산용 내부 로직만 유지).
/// - 엔진 계산([SajuVisualAdapter.buildViaPythonEngine])과 야자시 정책은
///   그대로다 — 이 화면은 입력값을 모아 동일한 어댑터를 호출할 뿐이다.
///
/// [2026-12 "재입력 방지" 설계] 로그인 + 사주 프로필이 이미 완전한
/// 회원(=[isFortuneSajuComplete]true, 예: 정통사주/궁합지도를 이미 거쳐간
/// 회원)은 이 화면에서 다시 입력 폼을 보지 않는다 — 대신 저장된 프로필로
/// 곧바로 [GuinjiProvider.createMapForUser]를 호출해 "자연스럽게" 계산
/// 화면으로 넘어간다([GuinjiOnboardingScreen]의 구 플로우가 이미 쓰던
/// 패턴과 동일한 메서드). 단, 정보가 틀렸을 수 있는 회원을 위해 자동 진행
/// 중 "정보가 다른가요? 직접 입력하기" 링크를 제공해 언제든 기존 폼(이미
/// 프로필 값으로 채워진 상태)으로 전환할 수 있다 — "자연스럽게 사라지되
/// 수정 가능"이라는 요구사항을 동시에 만족한다. 비로그인/프로필
/// 미완성/로그인 재진입 draft가 있는 경우는 기존처럼 폼을 그대로 보여준다
/// (동작 변경 없음).
class GuinjiInputScreen extends StatefulWidget {
  const GuinjiInputScreen({super.key, this.initialDraft});

  static const routeName = '/guinji-map/new';

  /// 로그인 리다이렉트 전에 저장해 둔 입력값(있으면 복원, 없으면 빈 폼).
  final GuinjiMapEntryDraft? initialDraft;

  @override
  State<GuinjiInputScreen> createState() => _GuinjiInputScreenState();
}

class _GuinjiInputScreenState extends State<GuinjiInputScreen> {
  final _nicknameController = TextEditingController();
  final GlobalKey _nicknameFieldKey = GlobalKey();
  bool _nicknameBlinking = false;

  BirthdayPickerValue? _birthValue;
  final GlobalKey _birthDateFieldKey = GlobalKey();
  bool _birthDateBlinking = false;

  /// 성별 — [GuinjiCharacter.of] 캐릭터 자동 지정(ownerFacePath) 및
  /// `createMapWithInput`의 gender 파라미터 양쪽에 그대로 쓰인다(엔진
  /// 입력 자체와는 무관 — 기존과 동일한 관례).
  String _gender = 'female'; // 'male' | 'female'
  bool _isLunar = false;
  bool _isLeapMonth = false;

  bool _submitting = false;
  String? _formError;

  final ScrollController _scrollController = ScrollController();

  // [사주 정보창 통일 — 입력창 실시간 미리보기] 입력값이 바뀔 때마다
  // SajuPillarGrid로 즉시 갱신되는 원국 미리보기. 계산 로직
  // ([SajuVisualAdapter])은 전혀 바뀌지 않았다.
  SajuVisualProfile? _preview;
  Object? _previewRequestToken;

  /// [재입력 방지] 이미 사주 프로필이 완전한 로그인 회원이면 true —
  /// true인 동안은 입력 폼 대신 "저장된 정보로 만드는 중" 안내를
  /// 보여주고, 자동으로 [GuinjiProvider.createMapForUser]를 호출한다.
  bool _autoMode = false;

  /// 자동 생성 API 호출이 진행 중인지(스피너 표시용).
  bool _autoCreating = false;

  /// 사용자가 자동 생성 도중 "직접 입력하기"를 눌러 취소했는지 — true면
  /// [_handleAutoCreate]의 비동기 결과가 돌아와도 무시하고 폼으로
  /// 전환된 상태를 유지한다.
  bool _autoCancelled = false;

  /// 자동 생성 실패 시 보여줄 에러(폼으로 자동 전환되며 상단에 노출).
  String? _autoError;

  /// [현실정보 입력 확장 — "정통사주 입력창 하고 귀인지도 궁합지도에도
  /// 넣기로 햇잔아"] [BirthInputScreen]과 동일한 로컬 state 패턴. 이
  /// 화면의 제출 로직([GuinjiProvider.createMapWithInput])은 현실정보를
  /// 모르므로(귀인지도 지도 생성 자체와는 무관한 값), 제출 직전에
  /// [AuthProvider.updateProfile]을 별도로 한 번 더 호출해 저장한다 —
  /// 지도 생성 성공/실패와 무관하게 "모두 선택 사항"이므로 이 저장이
  /// 실패해도 지도 생성 흐름을 막지 않는다.
  SajuRealityInput _reality = const SajuRealityInput();
  bool _saveReality = false;

  @override
  void initState() {
    super.initState();
    _seedFromProfileIfNeeded();

    final draft = widget.initialDraft;
    if (draft == null) {
      final user = _currentUserOrNull;
      final auth = _authOrNull;
      if (auth != null && auth.isLoggedIn && isFortuneSajuComplete(user)) {
        _autoMode = true;
      }
    }

    if (draft != null) {
      BirthdayPickerTimeValue? time;
      if (draft.timeRangeStart != null) {
        time = _zhiTimeForHour(draft.timeRangeStart!);
      }
      _birthValue = BirthdayPickerValue(
        year: draft.year,
        month: draft.month,
        day: draft.day,
        weekday: DateTime(draft.year, draft.month, draft.day).weekday % 7,
        time: time,
      );
      _isLunar = draft.isLunar;
      _isLeapMonth = draft.isLunar ? draft.isLeapMonth : false;
      _gender = draft.gender;
      _nicknameController.text = draft.nickname;
    }

    unawaited(_recomputePreview());

    if (_autoMode) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(_handleAutoCreate());
      });
    }
  }

  /// [재입력 방지] 프로필이 완전한 회원을 위한 자동 지도 생성.
  /// [GuinjiOnboardingScreen](구 플로우)이 이미 쓰던
  /// [GuinjiProvider.createMapForUser]를 그대로 재사용한다 — 새 계산
  /// 경로를 만들지 않는다.
  Future<void> _handleAutoCreate() async {
    if (!mounted || _autoCancelled) return;
    final auth = context.read<AuthProvider>();
    final user = auth.currentUser;
    if (user == null) {
      // 세션이 만료된 극단적 케이스 — 폼으로 폴백.
      setState(() => _autoMode = false);
      return;
    }

    setState(() => _autoCreating = true);
    // [백지 화면 버그수정] 아래와 동일한 이유로 로딩 프레임을 먼저
    // 제출한 뒤 무거운 계산에 들어간다.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || _autoCancelled) return;

    final provider = context.read<GuinjiProvider>();
    final ok = await provider.createMapForUser(user);

    if (!mounted || _autoCancelled) return;

    if (!ok) {
      // 자동 생성 실패 — 폼으로 전환해 직접 입력/재시도할 수 있게 한다.
      setState(() {
        _autoMode = false;
        _autoCreating = false;
        _autoError = provider.error ?? '지도 생성에 실패했습니다. 정보를 확인하고 다시 시도해주세요.';
        _formError = _autoError;
      });
      return;
    }

    Navigator.of(context).pushNamed('/guinji-map/calc');
  }

  /// "정보가 다른가요? 직접 입력하기" — 자동 생성을 취소하고 기존 입력
  /// 폼(이미 프로필 값으로 채워진 상태)으로 전환한다.
  void _switchToManualInput() {
    setState(() {
      _autoCancelled = true;
      _autoMode = false;
      _autoCreating = false;
    });
  }

  AuthProvider? get _authOrNull {
    try {
      return context.read<AuthProvider>();
    } catch (_) {
      return null;
    }
  }

  /// [귀인지도 통합 사주 프로필 — 재입력 부담 완화] 로그인 재진입 draft가
  /// 없는(=처음 들어온) 경우, 이미 저장된 공용 프로필([UserModel])이
  /// 있으면 그 값으로 폼의 "초기값"만 채운다 — 강제 아님, 그대로 고쳐
  /// 제출할 수 있다.
  void _seedFromProfileIfNeeded() {
    if (widget.initialDraft != null) return;
    final user = _currentUserOrNull;
    if (user == null) return;

    final birthDate = user.birthDate;
    if (birthDate != null && birthDate.length == 10) {
      final parts = birthDate.split('-');
      if (parts.length == 3) {
        final y = int.tryParse(parts[0]);
        final m = int.tryParse(parts[1]);
        final d = int.tryParse(parts[2]);
        if (y != null && m != null && d != null) {
          BirthdayPickerTimeValue? time;
          if (user.birthTime != null && !user.birthTimeUnknown) {
            final t = user.birthTime!.split(':');
            final hour = int.tryParse(t.isNotEmpty ? t[0] : '');
            if (hour != null) time = _zhiTimeForHour(hour);
          }
          _birthValue = BirthdayPickerValue(
            year: y,
            month: m,
            day: d,
            weekday: DateTime(y, m, d).weekday % 7,
            time: time,
          );
        }
      }
    }
    if (user.nickname.isNotEmpty) {
      _nicknameController.text = user.nickname;
    }
    if (user.gender == 'male' || user.gender == 'female') {
      _gender = user.gender!;
    }
    _isLunar = user.isLunar;
    _isLeapMonth = user.isLunar ? user.isLeapMonth : false;
    // [현실정보 입력 확장] 서버에 이전에 저장해 둔 현실정보가 있으면
    // (정통사주/정통종합사주 어느 화면에서 저장했든) 그대로 불러와
    // 미리 채운다 — premium_saju의 Stage 2 자동 불러오기와 동일한 UX.
    if (user.hasSavedReality) {
      _reality = SajuRealityInput(
        marriage: user.realityMarriage,
        kids: user.realityKids,
        job: user.realityJob,
        love: user.realityLove,
        interest: user.realityInterest,
      );
      _saveReality = true;
    }
  }

  UserModel? get _currentUserOrNull {
    try {
      return context.read<AuthProvider>().currentUser;
    } catch (_) {
      return null;
    }
  }

  BirthdayPickerTimeValue? _zhiTimeForHour(int hour) {
    for (final z in kBirthdayZhiTimes) {
      if (z.rangeStart == hour) {
        return BirthdayPickerTimeValue(
          zhi: z.zhi,
          hanja: z.hanja,
          rangeStart: z.rangeStart,
          rangeEnd: z.rangeEnd,
          label: '${z.label} (${z.hint})',
        );
      }
    }
    return null;
  }

  Future<void> _openPicker() async {
    final result = await showBirthdayPicker(
      context,
      palette: BirthdayPickerPalette.midnight,
      requireTime: false,
      initialValue: _birthValue,
      title: '태어난 날을 알려주세요',
    );
    if (result == null) return;
    setState(() {
      _birthValue = result;
      _formError = null;
    });
    unawaited(_recomputePreview());
  }

  /// [시간 필드 직행 진입 — 2026-12] "태어난 시간" 박스/"모름" 버튼
  /// 전용 — 날짜가 이미 유효하면 STEP1을 건너뛰고 바로 12지신 그리드부터
  /// 보여준다(사용자 지적: "태어난시간을 누르면 [그리드가] 떠야 정상").
  Future<void> _openTimePicker() async {
    final result = await showBirthdayPicker(
      context,
      palette: BirthdayPickerPalette.midnight,
      requireTime: false,
      initialValue: _birthValue,
      title: '태어난 날을 알려주세요',
      initialStep: 2,
    );
    if (result == null) return;
    setState(() {
      _birthValue = result;
      _formError = null;
    });
    unawaited(_recomputePreview());
  }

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
      debugPrint('[GuinjiInputScreen] [_recomputePreview] 실패 -> $e');
      computed = null;
    }
    if (!mounted || _previewRequestToken != token) return;
    setState(() => _preview = computed);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _nicknameController.dispose();
    super.dispose();
  }

  /// 캐릭터 자동 지정용 — 입력된 출생연도(없으면 1996)로 임시 [DateTime]을
  /// 만들어 [GuinjiCharacter.of]에 전달한다. 화면에는 더 이상 카드로
  /// 표시하지 않지만, `createMapWithInput`의 `ownerFacePath` 파라미터는
  /// 기존과 동일하게 채워 보낸다(기능 변경 없음).
  GuinjiCharacter get _ownerCharacter {
    final year = _birthValue?.year ?? 1996;
    final birth = DateTime(year.clamp(1900, DateTime.now().year), 6, 1);
    final stableKey = _nicknameController.text.trim().isEmpty
        ? 'preview'
        : _nicknameController.text.trim();
    return GuinjiCharacter.of(
      birth: birth,
      gender: _gender == 'male' ? GuinjiGender.male : GuinjiGender.female,
      stableKey: stableKey,
    );
  }

  Future<void> _highlightMissingNickname() async {
    final ctx = _nicknameFieldKey.currentContext;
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
      _nicknameBlinking = true;
      _formError = '이름을 입력해주세요';
    });
    await Future.delayed(const Duration(milliseconds: 1000));
    if (!mounted) return;
    setState(() => _nicknameBlinking = false);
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
      _formError = '이 정보가 있어야 사주를 세울 수 있어요';
    });
    await Future.delayed(const Duration(milliseconds: 1000));
    if (!mounted) return;
    setState(() => _birthDateBlinking = false);
  }

  Future<void> _handleSubmit() async {
    final name = _nicknameController.text.trim();
    if (name.isEmpty) {
      await _highlightMissingNickname();
      return;
    }
    final value = _birthValue;
    if (value == null) {
      await _highlightMissingBirthDate();
      return;
    }

    final auth = context.read<AuthProvider>();
    if (!auth.isLoggedIn) {
      await requireLogin(
        context,
        beforeNavigate: () => PendingGuinjiMapEntryStore.save(
          GuinjiMapEntryDraft(
            nickname: name,
            year: value.year,
            month: value.month,
            day: value.day,
            timeRangeStart: value.time?.rangeStart,
            isLunar: _isLunar,
            isLeapMonth: _isLunar ? _isLeapMonth : false,
            gender: _gender,
          ),
        ),
      );
      return;
    }

    DateTime birthDate;
    try {
      birthDate = DateTime(value.year, value.month, value.day);
    } catch (_) {
      setState(() => _formError = '생년월일을 정확히 입력해주세요.');
      return;
    }

    final birthTime = value.time != null
        ? '${value.time!.rangeStart.toString().padLeft(2, '0')}:00'
        : null;

    setState(() {
      _submitting = true;
      _formError = null;
    });

    // [현실정보 입력 확장] createMapWithInput과는 완전히 별개 경로로
    // [AuthProvider.updateProfile]을 호출해 현실정보 저장/삭제만
    // 처리한다 — "모두 선택 사항"이므로 이 호출의 성공/실패는 귀인지도
    // 생성 흐름에 전혀 영향을 주지 않는다(결과를 기다리지 않고 바로
    // 다음 단계로 진행, premium_saju의 "저장 실패는 조용히 넘어간다"와
    // 동일 원칙).
    final needsRealityClear =
        !_saveReality && (auth.currentUser?.hasSavedReality ?? false);
    if (_saveReality || needsRealityClear) {
      unawaited(
        auth.updateProfile(
          realitySave: _saveReality,
          realityMarriage: _reality.marriage,
          realityKids: _reality.kids,
          realityJob: _reality.job,
          realityLove: _reality.love,
          realityInterest: _reality.interest,
        ),
      );
    }

    // [백지 화면 버그수정] createMapWithInput 내부의 전통사주 엔진(Phase
    // 1→4)은 수 초간 동기로 도는 무거운 작업이라, 웹(CanvasKit)에서는
    // 로딩 상태가 그려지기도 전에 메인 스레드가 봉쇄돼 아이보리 백지
    // 화면이 노출됐다. 로딩 프레임을 먼저 제출한 뒤 계산에 들어간다.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;

    final provider = context.read<GuinjiProvider>();
    final ok = await provider.createMapWithInput(
      name: name,
      isLunar: _isLunar,
      birthDate: birthDate,
      birthTime: birthTime,
      gender: _gender,
      ownerFacePath: _ownerCharacter.face,
    );

    if (!mounted) return;
    setState(() => _submitting = false);

    if (!ok) {
      setState(
        () => _formError = provider.error ?? '지도 생성에 실패했습니다. 다시 시도해주세요.',
      );
      return;
    }

    Navigator.of(context).pushNamed('/guinji-map/calc');
  }

  /// [재입력 방지] 프로필이 완전한 회원에게 보여줄 "자동 생성 중" 화면 —
  /// 입력 폼 대신 저장된 정보 요약과 진행 상태만 보여주고, 언제든 아래
  /// 링크로 기존 폼(값이 채워진 상태)으로 전환할 수 있다.
  Widget _buildAutoModeScaffold() {
    final user = _currentUserOrNull;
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
                title: '내 정보 입력',
              ),
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(
                          width: 36,
                          height: 36,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.6,
                            color: SajuGold.g100,
                          ),
                        ),
                        const SizedBox(height: 22),
                        Text(
                          '${user?.nickname.isNotEmpty == true ? user!.nickname : "회원"}님의 저장된 정보로\n귀인지도를 만들고 있어요',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: SajuType.serif,
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                            height: 1.4,
                            color: SajuGold.g100,
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          '정통사주/궁합지도에서 입력한 정보를 그대로 사용합니다.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: SajuType.body,
                            fontSize: 13,
                            height: 1.6,
                            color: SajuText.muted,
                          ),
                        ),
                        const SizedBox(height: 28),
                        InkWell(
                          onTap: _autoCreating ? null : _switchToManualInput,
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                            child: Text(
                              '정보가 다른가요? 직접 입력하기',
                              style: TextStyle(
                                fontFamily: SajuType.ui,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: _autoCreating
                                    ? SajuText.faint
                                    : SajuGold.g300,
                                decoration: TextDecoration.underline,
                                decorationColor: SajuGold.g300,
                              ),
                            ),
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
      bottomNavigationBar: const MainBottomNavBar(currentIndex: 0),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_autoMode) {
      return _buildAutoModeScaffold();
    }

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
                title: '내 정보 입력',
              ),
              Expanded(
                child: SingleChildScrollView(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '나의 사주 정보를\n입력해주세요',
                        style: TextStyle(
                          fontFamily: SajuType.serif,
                          fontWeight: FontWeight.w700,
                          fontSize: 24,
                          height: 1.35,
                          letterSpacing: -0.02 * 24,
                          color: SajuGold.g100,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        '시간이 정밀할수록 귀인지도가 선명해집니다.',
                        style: TextStyle(
                          fontFamily: SajuType.body,
                          fontSize: 14,
                          height: 1.6,
                          color: SajuText.muted,
                        ),
                      ),
                      const SizedBox(height: 20),

                      KeyedSubtree(
                        key: _nicknameFieldKey,
                        child: SajuFieldLabel(
                          label: '이름',
                          done: _nicknameController.text.trim().isNotEmpty,
                          blinking: _nicknameBlinking,
                        ),
                      ),
                      TextField(
                        controller: _nicknameController,
                        maxLength: 12,
                        style: const TextStyle(
                          fontFamily: SajuType.ui,
                          fontSize: 15,
                          color: SajuGold.g100,
                        ),
                        decoration: InputDecoration(
                          isDense: true,
                          counterText: '',
                          hintText: '지도에 표시될 이름을 입력해주세요',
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
                            // [생년월일 박스 배경 투명화 — 2026-12] 배경을
                            // 화면 배경색과 동일하게(투명) 바꾸고 안의
                            // 텍스트(날짜 값/플레이스홀더)는 모두 비운다.
                            // 선택된 값은 위쪽 실시간 미리보기 카드로
                            // 확인한다.
                            child: SajuInputBoxTap(
                              onTap: _openPicker,
                              blank: true,
                              child: const SizedBox.shrink(),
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
                            // [태어난시간 박스 배경 투명화 + 시간 필드
                            // 직행 진입 — 2026-12] 배경 투명화는 생년월일
                            // 박스와 동일. onTap은 _openTimePicker로
                            // 바꿔서, 날짜가 이미 있으면 12지신 그리드부터
                            // 바로 연다.
                            child: SajuInputBoxTap(
                              onTap: _openTimePicker,
                              blank: true,
                              child: const SizedBox.shrink(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SajuTimeUnknownButton(
                            active: timeUnknown,
                            onTap: _openTimePicker,
                          ),
                        ],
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
                      const SizedBox(height: 14),

                      // [현실정보 입력 확장 — "정통사주 입력창 하고
                      // 귀인지도 궁합지도에도 넣기로 햇잔아"]
                      // [BirthInputScreen]과 동일한 섹션을 그대로 이식.
                      SajuRealityInfoSection(
                        value: _reality,
                        onChanged: (next) => setState(() => _reality = next),
                        saveReality: _saveReality,
                        onSaveRealityChanged: (v) =>
                            setState(() => _saveReality = v),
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
                  label: '내 귀인지도 만들기',
                  loading: _submitting,
                  onTap: _submitting ? null : _handleSubmit,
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
