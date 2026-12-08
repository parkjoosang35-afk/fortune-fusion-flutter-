/// [기간별 운세 — 화면 A] 사주정보 등록/수정 화면.
///
/// [사주 입력창 통일 — "통째로 교체", 2026-12] 사용자 지시(원문: "정통사주
/// 입력창을 다른데 하는데 똑같이 통째로 넣으라고 ... 있는 기능은 그대로
/// 두고")에 따라, 이 화면의 입력 UI 전체를 `birth_input_screen.dart`(정통사주
/// 02 화면)와 동일한 디자인(`SajuDarkBase`/`SajuTopBar`/공용 Saju 위젯 +
/// `showBirthdayPicker`)으로 완전히 교체한다. 기존에는 이 화면만 자체 제작
/// 년/월/일 드롭다운 + 12지신 그리드(흰 바탕 FortunePeriod 팔레트)를 썼으나,
/// 모든 사주 엔진이 동일하므로 입력 UI도 전부 같아야 한다는 원칙에 따라
/// 드롭다운/그리드 입력 방식 자체를 버리고 앱 전역 공용 피커로 바꾼다.
///
/// [절대 금지] 생년월일시/성별은 saju_engine에 직접 보내지 않는다 — 기존
/// `AuthProvider.updateProfile()`을 통해 서버 `User.profile`에 저장하고,
/// 운세 API(`FortunePeriodRepository`)는 그 저장된 값을 서버가 조회해
/// 계산한다(기획 원칙 그대로 재사용, 신규 계산 경로 추가 없음).
///
/// mode:
/// - first: 운세 최초 진입 시 사주정보가 없을 때(이름 필드 숨김, 정책
///   안내 노출, 저장 후 호출부가 넘긴 콜백으로 바로 운세 화면 진행).
/// - edit: 마이 › 사주정보에서 진입(이름 필드 숨김, "그대로 두기" 버튼,
///   값이 실제로 바뀐 경우에만 저장 버튼 활성화).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/lunar_calendar_util.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/birthday_picker/birthday_picker_modal.dart';
import '../../auth/application/auth_provider.dart';
import '../../home/domain/manseryeok/jeontong_python_engine_gateway.dart';
import '../../saju_renewal/data/saju_visual_adapter.dart';
import '../domain/fortune_saju_profile.dart';
import '../../saju_renewal/theme/saju_dark_tokens.dart';
import '../../saju_renewal/widgets/saju_base_widgets.dart';
import '../../saju_renewal/widgets/saju_visual_widgets.dart';

enum SajuInputMode { first, edit }

class SajuInputScreen extends StatefulWidget {
  const SajuInputScreen({
    super.key,
    this.mode = SajuInputMode.first,
    this.onSaved,
  });

  final SajuInputMode mode;

  /// 저장 성공 후 호출(예: 운세 화면으로 이동). edit 모드에서는 보통
  /// null(저장 후 그냥 이전 화면으로 pop).
  final VoidCallback? onSaved;

  @override
  State<SajuInputScreen> createState() => _SajuInputScreenState();
}

class _SajuInputScreenState extends State<SajuInputScreen> {
  /// [사주 입력창 통일 — 2026-12] 다른 모든 통일 화면(귀인지도·궁합 등)과
  /// 동일하게 기본값 'female'로 둔다(제출 시 별도 null 체크 불필요).
  String _gender = 'female';
  String _cal = 'solar'; // solar | lunar
  bool _leap = false;

  /// [사주 입력창 통일] 년/월/일 드롭다운 + 12지신 그리드를 버리고, 앱
  /// 전역 공용 [showBirthdayPicker]로 날짜+시간을 한 번에 입력받는다.
  BirthdayPickerValue? _birthValue;
  final GlobalKey _birthDateFieldKey = GlobalKey();
  bool _birthDateBlinking = false;
  final ScrollController _scrollController = ScrollController();

  bool _submitting = false;
  String? _error;

  // edit 모드 "변경됨" 판정용 원본값.
  String? _origGender;
  String? _origCal;
  bool _origLeap = false;
  int? _origY, _origM, _origD;
  String? _origTimeCode; // zhi 코드(예: '자') | 'unknown' | null(미선택)

  /// [사주엔진 통일 — 3단계, Task 12d] 입력값 기반 실시간 원국 프리뷰.
  SajuVisualProfile? _preview;

  /// [경쟁 상태 방지] 입력값이 빠르게 여러 번 바뀌면 먼저 보낸 요청이
  /// 나중 요청보다 늦게 도착할 수 있다 — 매 호출마다 새 토큰을 발급하고,
  /// 응답이 왔을 때 그 사이 더 최신 토큰이 발급됐으면(=이 응답은 구식)
  /// 무시한다.
  Object? _previewRequestToken;

  bool get _isEdit => widget.mode == SajuInputMode.edit;

  int? get _y => _birthValue?.year;
  int? get _m => _birthValue?.month;
  int? get _d => _birthValue?.day;

  /// null=아직 날짜 자체를 고르지 않음, 'unknown'=시간 모름으로 확정,
  /// 그 외=선택된 zhi 코드(예: '자').
  String? get _currentTimeCode {
    final v = _birthValue;
    if (v == null) return null;
    return v.time?.zhi ?? 'unknown';
  }

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().currentUser;
    if (user != null) {
      if (user.gender == 'male' || user.gender == 'female') {
        _gender = user.gender!;
      }
      _cal = user.isLunar ? 'lunar' : 'solar';
      _leap = user.isLunar ? user.isLeapMonth : false;
      int? y, m, d;
      final bd = user.birthDate;
      if (bd != null && bd.isNotEmpty) {
        final parts = bd.split('-');
        if (parts.length == 3) {
          y = int.tryParse(parts[0]);
          m = int.tryParse(parts[1]);
          d = int.tryParse(parts[2]);
        }
      }
      String? timeCode;
      BirthdayPickerTimeValue? timeValue;
      if (user.birthTimeUnknown) {
        timeCode = 'unknown';
      } else {
        final zhi = zhiTimeForBirthTime(user.birthTime);
        if (zhi != null) {
          timeCode = zhi.zhi;
          timeValue = BirthdayPickerTimeValue(
            zhi: zhi.zhi,
            hanja: zhi.hanja,
            rangeStart: zhi.rangeStart,
            rangeEnd: zhi.rangeEnd,
            label: '${zhi.label} (${zhi.hint})',
          );
        }
      }
      if (y != null && m != null && d != null) {
        _birthValue = BirthdayPickerValue(
          year: y,
          month: m,
          day: d,
          weekday: DateTime(y, m, d).weekday % 7,
          time: timeValue,
        );
      }
      _origGender = _gender.isEmpty ? null : _gender;
      _origCal = _cal;
      _origLeap = _leap;
      _origY = y;
      _origM = m;
      _origD = d;
      _origTimeCode = y != null && m != null && d != null ? timeCode : null;
    }
    // [사주엔진 통일 — 3단계, Task 12d] initState()는 async로 선언할 수
    // 없으므로 결과 도착 후 setState로 반영한다(아래
    // _recomputePreview() 내부에서 mounted 체크 후 반영).
    unawaited(_recomputePreview());
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  bool get _formOk => _gender.isNotEmpty && _birthValue != null;

  bool get _changed {
    if (!_isEdit) return true;
    return _gender != (_origGender ?? '') ||
        _cal != _origCal ||
        _leap != _origLeap ||
        _y != _origY ||
        _m != _origM ||
        _d != _origD ||
        _currentTimeCode != _origTimeCode;
  }

  /// [B2 — 음력 날짜 검증] `birth_input_screen.dart`의
  /// `_lunarPickerValidator`와 동일한 로직 — 기존 `_maxDay`/`_leapMonthValid`
  /// 드롭다운 제약을 [showBirthdayPicker]용 `dateValidator`로 그대로
  /// 옮긴다(검증 규칙 자체는 1도 바뀌지 않음).
  BirthdayDateValidation _lunarPickerValidator(int? y, int? m, int? d) {
    if (m != null && (m < 1 || m > 12)) {
      return const BirthdayDateValidation(
        ok: false,
        field: 'month',
        msg: '1월부터 12월까지 있어요',
      );
    }
    if (y != null) {
      final now = DateTime.now().year;
      if (y < 1900) {
        return const BirthdayDateValidation(
          ok: false,
          field: 'year',
          msg: '1900년 이후로 입력해주세요',
        );
      }
      if (y > now) {
        return BirthdayDateValidation(
          ok: false,
          field: 'year',
          msg: '$now년까지 입력할 수 있어요',
        );
      }
    }
    if (y != null &&
        m != null &&
        _leap &&
        !LunarCalendarUtil.hasLeapMonth(y, m)) {
      final actual = LunarCalendarUtil.leapMonthOf(y);
      return BirthdayDateValidation(
        ok: false,
        field: 'month',
        msg: actual == 0
            ? '$y년(음력)에는 윤달이 없어요'
            : '$y년(음력)은 윤$actual월만 윤달이에요',
      );
    }
    if (d != null && m != null && y != null) {
      final maxD =
          LunarCalendarUtil.daysInLunarMonth(y, m, isLeap: _leap) ?? 29;
      if (d < 1 || d > maxD) {
        return BirthdayDateValidation(
          ok: false,
          field: 'day',
          msg: '${_leap ? '윤$m월' : '$m월'}은 $maxD일까지 있어요',
        );
      }
    } else if (d != null) {
      if (d < 1 || d > 30) {
        return const BirthdayDateValidation(
          ok: false,
          field: 'day',
          msg: '1일부터 30일까지 있어요',
        );
      }
    }
    return BirthdayDateValidation.valid;
  }

  /// 음력/윤달 토글이 바뀌어 이미 고른 날짜가 더 이상 유효하지 않으면
  /// 비우고 다시 고르게 한다(`birth_input_screen.dart`의
  /// `_recheckBirthValueAfterLunarToggle`과 동일 원칙).
  void _recheckBirthValueAfterLunarToggle() {
    final v = _birthValue;
    if (v == null || _cal != 'lunar') return;
    final validation = LunarCalendarUtil.validateLunarDate(
      year: v.year,
      month: v.month,
      day: v.day,
      isLeap: _leap,
    );
    if (!validation.ok) {
      setState(() {
        _birthValue = null;
        _error = validation.message;
      });
    }
  }

  Future<void> _openPicker() async {
    final result = await showBirthdayPicker(
      context,
      palette: BirthdayPickerPalette.midnight,
      requireTime: false,
      initialValue: _birthValue,
      title: '태어난 날을 알려주세요',
      dateValidator: _cal == 'lunar' ? _lunarPickerValidator : null,
    );
    if (result == null) return;
    setState(() {
      _birthValue = result;
      _error = null;
    });
    unawaited(_recomputePreview());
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
      _error = '생년월일을 입력해주세요.';
    });
    await Future.delayed(const Duration(milliseconds: 1000));
    if (!mounted) return;
    setState(() => _birthDateBlinking = false);
  }

  /// [사주엔진 통일 — 3단계, Task 12d] 입력값(생년월일시/성별/음력·윤달)이
  /// 바뀔 때마다 호출해 [_preview]를 다시 계산한다(아직 날짜를 고르지
  /// 않았으면 null로 전부 빈 칸(—) 표시). 계산 로직 자체([SajuVisualAdapter])는
  /// 전혀 바뀌지 않았다.
  Future<void> _recomputePreview() async {
    final v = _birthValue;
    if (v == null) {
      _previewRequestToken = null;
      if (mounted) setState(() => _preview = null);
      return;
    }
    final token = Object();
    _previewRequestToken = token;
    final timeUnknown = v.time == null;
    final hour = v.time?.rangeStart ?? 0;
    SajuVisualProfile? computed;
    try {
      computed = await SajuVisualAdapter.buildViaPythonEngine(
        gateway: const DefaultJeontongPythonEngineGateway(),
        kst: DateTime(v.year, v.month, v.day, hour, 0),
        gender: _gender.isEmpty ? 'female' : _gender,
        isLunar: _cal == 'lunar',
        isLeapMonth: _cal == 'lunar' ? _leap : false,
        timeUnknown: timeUnknown,
        referenceDate: DateTime.now(),
      );
    } catch (e) {
      debugPrint('[SajuInputScreen] [_recomputePreview] 실패 -> $e');
      computed = null;
    }
    // [경쟁 상태 방지] 이 응답을 기다리는 동안 더 최신 입력으로 재계산이
    // 시작됐으면(토큰 불일치) 이 구식 응답은 버린다.
    if (!mounted || _previewRequestToken != token) return;
    setState(() => _preview = computed);
  }

  Future<void> _submit() async {
    if (_gender.isEmpty) return;
    final value = _birthValue;
    if (value == null) {
      await _highlightMissingBirthDate();
      return;
    }
    final auth = context.read<AuthProvider>();
    final birthDateStr = value.iso;
    final birthTimeUnknown = value.time == null;
    final birthTimeStr = value.time != null
        ? '${value.time!.rangeStart.toString().padLeft(2, '0')}:00'
        : null;

    setState(() {
      _submitting = true;
      _error = null;
    });

    final ok = await auth.updateProfile(
      birthDate: birthDateStr,
      birthTime: birthTimeStr,
      isLunar: _cal == 'lunar',
      isLeapMonth: _cal == 'lunar' ? _leap : false,
      birthTimeUnknown: birthTimeUnknown,
      gender: _gender,
    );

    if (!mounted) return;
    setState(() => _submitting = false);

    if (!ok) {
      setState(() {
        _error = auth.lastProfileUpdateError ?? '사주정보를 저장하지 못했습니다. 다시 시도해주세요.';
      });
      return;
    }

    if (_isEdit) {
      AppToast.show(context, '사주정보를 고쳐 담았습니다.');
      Navigator.of(context).pop(true);
      return;
    }

    if (widget.onSaved != null) {
      widget.onSaved!();
    } else {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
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
                title: _isEdit ? '사주정보 수정' : '사주정보 입력',
              ),
              Expanded(
                child: SingleChildScrollView(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isEdit ? '사주정보를\n고쳐 담을게요' : '그대의 사주를\n알려주세요',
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
                        _isEdit
                            ? '바뀐 사주로 오늘의 운세를\n새로 풀어드려요'
                            : '처음 한 번만 담아두시면\n다음부터는 바로 운세가 열려요',
                        style: const TextStyle(
                          fontFamily: SajuType.body,
                          fontSize: 14,
                          height: 1.6,
                          color: SajuText.muted,
                        ),
                      ),
                      const SizedBox(height: 20),

                      // 원국 프리뷰 카드 — 정통사주 02 화면과 동일한 위치.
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

                      if (!_isEdit)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          margin: const EdgeInsets.only(bottom: 18),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: SajuText.line),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: const [
                              _SajuPolicyLine(
                                text: '한 번 담은 사주로 언제든 오늘의 운세를 바로 풀어요',
                              ),
                              SizedBox(height: 6),
                              _SajuPolicyLine(
                                text: '운세는 모두 무료예요 · 복주머니 차감도, 광고 시청 조건도 없어요',
                              ),
                              SizedBox(height: 6),
                              _SajuPolicyLine(
                                text: '사주정보는 언제든 마이 › 사주정보에서 고칠 수 있어요',
                              ),
                            ],
                          ),
                        ),

                      SajuFieldLabel(label: '성별', done: true),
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
                              value: _cal == 'lunar' ? '음력' : '양력',
                              onChange: (v) {
                                setState(() {
                                  _cal = v == '음력' ? 'lunar' : 'solar';
                                  if (_cal == 'solar') _leap = false;
                                  _recheckBirthValueAfterLunarToggle();
                                });
                                unawaited(_recomputePreview());
                              },
                            ),
                          ),
                        ],
                      ),
                      if (_cal == 'lunar')
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: InkWell(
                            onTap: () {
                              setState(() {
                                _leap = !_leap;
                                _recheckBirthValueAfterLunarToggle();
                              });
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
                                    color: _leap
                                        ? SajuGold.g300
                                        : Colors.transparent,
                                    border: Border.all(
                                      color: _leap
                                          ? SajuGold.g300
                                          : SajuText.line,
                                    ),
                                  ),
                                  child: _leap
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
                      if (_error != null && _birthValue == null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            _error!,
                            style: const TextStyle(
                              fontFamily: SajuType.ui,
                              fontSize: 12,
                              color: Color(0xFFE08A7E),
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
                            '시주를 제외한 여섯 글자로 풀어드려요. 나중에 언제든 고칠 수 있어요.',
                            style: TextStyle(
                              fontFamily: SajuType.ui,
                              fontSize: 12,
                              height: 1.6,
                              color: SajuText.muted,
                            ),
                          ),
                        ),

                      if (_error != null && _birthValue != null) ...[
                        const SizedBox(height: 16),
                        Text(
                          _error!,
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
                child: _isEdit
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SajuButton(
                            label: '🕯 사주정보 고쳐 담기',
                            loading: _submitting,
                            onTap: (_formOk && _changed && !_submitting)
                                ? _submit
                                : null,
                          ),
                          const SizedBox(height: 10),
                          SajuButton(
                            label: '그대로 두기',
                            variant: SajuButtonVariant.ghost,
                            height: 48,
                            onTap: _submitting
                                ? null
                                : () => Navigator.of(context).pop(false),
                          ),
                        ],
                      )
                    : SajuButton(
                        label: '🕯 사주 담고 운세 펼치기',
                        loading: _submitting,
                        onTap: (_formOk && !_submitting) ? _submit : null,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 정책 안내 1줄(`FortunePolicyNote` 백자 버전을 다크 톤으로 재구성) —
/// 내용(기능)은 전혀 바뀌지 않았고, 시각 스타일만 Saju 다크 토큰에 맞췄다.
class _SajuPolicyLine extends StatelessWidget {
  const _SajuPolicyLine({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 3, right: 8),
          child: Text('◈', style: TextStyle(fontSize: 9, color: SajuGold.g300)),
        ),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontFamily: SajuType.ui,
              fontSize: 12,
              height: 1.6,
              color: SajuText.muted,
            ),
          ),
        ),
      ],
    );
  }
}
