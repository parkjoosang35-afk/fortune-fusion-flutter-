import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/lunar_calendar_util.dart';
import '../../../core/widgets/birthday_picker/birthday_picker_modal.dart';
import '../../auth/application/auth_provider.dart';
import '../../home/domain/manseryeok/jeontong_python_engine_gateway.dart';
import '../../saju_renewal/data/saju_visual_adapter.dart';
import '../../saju_renewal/theme/saju_dark_tokens.dart';
import '../../saju_renewal/widgets/saju_base_widgets.dart';
import '../../saju_renewal/widgets/saju_visual_widgets.dart';
import 'theme/mypage_v3_widgets.dart';

/// [마이페이지 v3 리뉴얼 — S13 출생정보 수정]
///
/// [사주 입력창 통일 — "통째로 교체", 2026-12] 사용자 지시(원문: "정통사주
/// 입력창을 다른데 하는데 똑같이 통째로 넣으라고 ... 있는 기능은 그대로
/// 두고")에 따라, 이 화면의 입력 UI를 `birth_input_screen.dart`(정통사주
/// 02 화면)와 동일한 공용 Saju 위젯(`SajuFieldLabel`/`SajuInputBoxTap`/
/// `SajuSegToggle`/`SajuTimeUnknownButton`)으로 교체한다. 기존에는 날짜는
/// [showBirthdayPicker]를 쓰면서도 그 모달이 함께 주는 시간값은 일부러
/// 버리고 이 화면 전용 12지신 그리드([_ZhiTimeGrid])를 "시간의 유일한
/// 소스"로 따로 쓰고 있었다 — 이제 다른 모든 통일 화면과 동일하게 피커가
/// 돌려주는 시간을 그대로 쓰도록 바꾼다(더 이상 "모달의 시간은 무시한다"는
/// 예외를 두지 않는다). 저장 로직(`AuthProvider.updateProfile`)·D2 확인
/// 다이얼로그·음력 검증(`LunarCalendarUtil`)·실시간 미리보기 계산
/// ([SajuVisualAdapter.buildViaPythonEngine])은 전혀 바뀌지 않았다 — 이
/// 화면의 "출생정보 수정" 역할과 저장 데이터 포맷은 100% 동일하다.
///
/// [범위 제외] "태어난 곳"(진태양시 보정용 출생지)은 README S13 스펙에
/// 없어 다루지 않는다(기존과 동일).
class BirthInfoScreenV3 extends StatefulWidget {
  const BirthInfoScreenV3({super.key});

  @override
  State<BirthInfoScreenV3> createState() => _BirthInfoScreenV3State();
}

class _BirthInfoScreenV3State extends State<BirthInfoScreenV3> {
  final TextEditingController _nicknameController = TextEditingController();
  final GlobalKey _nicknameFieldKey = GlobalKey();
  bool _nicknameBlinking = false;

  final GlobalKey _birthDateFieldKey = GlobalKey();
  bool _birthDateBlinking = false;

  final ScrollController _scrollController = ScrollController();

  String _gender = 'female';
  bool _isLunar = false;
  bool _isLeapMonth = false;

  /// [사주 입력창 통일] 날짜+시간을 공용 [showBirthdayPicker]가 돌려주는
  /// 값 하나로 통합 관리한다 — 더 이상 시간만 별도의 12지신 그리드로
  /// 관리하지 않는다.
  BirthdayPickerValue? _birthValue;

  bool _submitting = false;
  String? _error;

  SajuVisualProfile? _preview;
  Timer? _previewDebounce;

  // "실제로 바뀌었는지" 판단용 원본값.
  String? _originalBirthDate;
  String? _originalBirthTime;
  bool _originalBirthTimeUnknown = false;
  bool _originalIsLunar = false;
  bool _originalIsLeapMonth = false;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().currentUser;
    if (user != null) {
      if (user.nickname.trim().isNotEmpty) {
        _nicknameController.text = user.nickname.trim();
      }
      if (user.gender == 'male' || user.gender == 'female') {
        _gender = user.gender!;
      }
      _isLunar = user.isLunar;
      _isLeapMonth = user.isLunar ? user.isLeapMonth : false;

      int? year, month, day;
      final birthDate = user.birthDate;
      if (birthDate != null) {
        final parts = birthDate.split('-');
        if (parts.length == 3) {
          year = int.tryParse(parts[0]);
          month = int.tryParse(parts[1]);
          day = int.tryParse(parts[2]);
        }
      }
      BirthdayPickerTimeValue? timeValue;
      if (user.birthTime != null && !user.birthTimeUnknown) {
        final hour = int.tryParse(user.birthTime!.split(':').first);
        if (hour != null) {
          for (final z in kBirthdayZhiTimes) {
            if (z.rangeStart == hour) {
              timeValue = BirthdayPickerTimeValue(
                zhi: z.zhi,
                hanja: z.hanja,
                rangeStart: z.rangeStart,
                rangeEnd: z.rangeEnd,
                label: '${z.label} (${z.hint})',
              );
              break;
            }
          }
        }
      }
      if (year != null && month != null && day != null) {
        _birthValue = BirthdayPickerValue(
          year: year,
          month: month,
          day: day,
          weekday: DateTime(year, month, day).weekday % 7,
          time: timeValue,
        );
      }

      _originalBirthDate = user.birthDate;
      _originalBirthTime = user.birthTime;
      _originalBirthTimeUnknown = user.birthTimeUnknown;
      _originalIsLunar = user.isLunar;
      _originalIsLeapMonth = _isLeapMonth;
    }
    unawaited(_recomputePreview());
  }

  @override
  void dispose() {
    _previewDebounce?.cancel();
    _nicknameController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // ---------- 음력 날짜 검증 (기존과 동일 로직) ----------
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
        _isLeapMonth &&
        !LunarCalendarUtil.hasLeapMonth(y, m)) {
      final actual = LunarCalendarUtil.leapMonthOf(y);
      return BirthdayDateValidation(
        ok: false,
        field: 'month',
        msg: actual == 0 ? '$y년(음력)에는 윤달이 없어요' : '$y년(음력)은 윤$actual월만 윤달이에요',
      );
    }
    if (d != null && m != null && y != null) {
      final maxD =
          LunarCalendarUtil.daysInLunarMonth(y, m, isLeap: _isLeapMonth) ??
          29;
      if (d < 1 || d > maxD) {
        return BirthdayDateValidation(
          ok: false,
          field: 'day',
          msg: '${_isLeapMonth ? '윤$m월' : '$m월'}은 $maxD일까지 있어요',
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

  void _recheckBirthValueAfterLunarToggle() {
    final v = _birthValue;
    if (v == null || !_isLunar) return;
    final validation = LunarCalendarUtil.validateLunarDate(
      year: v.year,
      month: v.month,
      day: v.day,
      isLeap: _isLeapMonth,
    );
    if (!validation.ok) {
      setState(() => _birthValue = null);
    }
  }

  Future<void> _openPicker() async {
    final result = await showBirthdayPicker(
      context,
      // v3 다크(남색) 배경과 어울리는 midnight 팔레트 사용.
      palette: BirthdayPickerPalette.midnight,
      requireTime: false,
      initialValue: _birthValue,
      title: '태어난 날을 알려주세요',
      dateValidator: _isLunar ? _lunarPickerValidator : null,
    );
    if (result == null) return;
    setState(() {
      _birthValue = result;
      _error = null;
    });
    _schedulePreviewUpdate();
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
    setState(() => _nicknameBlinking = true);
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
    setState(() => _birthDateBlinking = true);
    await Future.delayed(const Duration(milliseconds: 1000));
    if (!mounted) return;
    setState(() => _birthDateBlinking = false);
  }

  void _schedulePreviewUpdate() {
    _previewDebounce?.cancel();
    // README "값이 바뀔 때마다 미리보기를 갱신 (300ms 디바운스)".
    _previewDebounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      unawaited(_recomputePreview());
    });
  }

  Future<void> _recomputePreview() async {
    final v = _birthValue;
    if (v == null) {
      if (mounted) setState(() => _preview = null);
      return;
    }
    final timeUnknown = v.time == null;
    final hour = v.time?.rangeStart ?? 0;
    final dt = DateTime(v.year, v.month, v.day, timeUnknown ? 0 : hour, 0);
    SajuVisualProfile? computed;
    try {
      computed = await SajuVisualAdapter.buildViaPythonEngine(
        gateway: const DefaultJeontongPythonEngineGateway(),
        kst: dt,
        gender: _gender,
        isLunar: _isLunar,
        isLeapMonth: _isLunar ? _isLeapMonth : false,
        timeUnknown: timeUnknown,
        referenceDate: DateTime.now(),
      );
    } catch (e) {
      debugPrint('[BirthInfoScreenV3] [_recomputePreview] 실패 -> $e');
      computed = null;
    }
    if (!mounted) return;
    setState(() => _preview = computed);
  }

  Future<void> _submit(BuildContext context) async {
    final nickname = _nicknameController.text.trim();
    if (nickname.isEmpty) {
      await _highlightMissingNickname();
      showMpV3Toast(context, '이름을 입력해주세요');
      return;
    }
    final value = _birthValue;
    if (value == null) {
      await _highlightMissingBirthDate();
      showMpV3Toast(context, '생년월일을 선택해주세요');
      return;
    }

    final birthDateStr = value.iso;
    final birthTimeUnknown = value.time == null;
    final birthTimeStr = value.time != null
        ? '${value.time!.rangeStart.toString().padLeft(2, '0')}:00'
        : null;
    final isLeapMonth = _isLunar ? _isLeapMonth : false;

    final birthRelatedChanged =
        birthDateStr != _originalBirthDate ||
        birthTimeStr != _originalBirthTime ||
        birthTimeUnknown != _originalBirthTimeUnknown ||
        _isLunar != _originalIsLunar ||
        isLeapMonth != _originalIsLeapMonth;

    if (birthRelatedChanged) {
      // README §4 D2: "출생정보를 바꿀까요" — 아이콘 edit.
      final confirmed = await showMpV3ConfirmDialog(
        context,
        icon: 'edit',
        title: '출생정보를 바꿀까요',
        message: '저장하면 사주 풀이가\n새 정보로 다시 계산돼요',
        confirmLabel: '저장',
      );
      if (!confirmed || !context.mounted) return;
    }

    setState(() => _submitting = true);
    final auth = context.read<AuthProvider>();
    final ok = await auth.updateProfile(
      birthDate: birthDateStr,
      birthTime: birthTimeStr,
      isLunar: _isLunar,
      isLeapMonth: isLeapMonth,
      birthTimeUnknown: birthTimeUnknown,
      gender: _gender,
      nickname: nickname,
    );
    if (!context.mounted) return;
    setState(() => _submitting = false);
    if (!ok) {
      showMpV3Toast(
        context,
        auth.lastProfileUpdateError ?? '출생정보를 저장하지 못했습니다. 다시 시도해주세요.',
      );
      return;
    }
    showMpV3Toast(context, '출생정보를 저장했습니다.');
    Navigator.of(context).pop();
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
                title: '출생정보 수정',
              ),
              Expanded(
                child: SingleChildScrollView(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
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
                          hintText: '이름을 입력해주세요',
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
                      const SizedBox(height: 18),

                      SajuFieldLabel(label: '성별', done: true),
                      SajuSegToggle(
                        options: const ['여성', '남성'],
                        value: _gender == 'male' ? '남성' : '여성',
                        onChange: (v) {
                          setState(
                            () => _gender = v == '남성' ? 'male' : 'female',
                          );
                          _schedulePreviewUpdate();
                        },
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
                                  _recheckBirthValueAfterLunarToggle();
                                });
                                _schedulePreviewUpdate();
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
                              setState(() {
                                _isLeapMonth = !_isLeapMonth;
                                _recheckBirthValueAfterLunarToggle();
                              });
                              _schedulePreviewUpdate();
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
                              color: SajuText.muted,
                            ),
                          ),
                        ),

                      if (_error != null) ...[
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
                child: SajuButton(
                  label: _submitting ? '저장 중...' : '저장하기',
                  loading: _submitting,
                  onTap: _submitting ? null : () => _submit(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
