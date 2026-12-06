import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/lunar_calendar_util.dart';
import '../../../core/widgets/birthday_picker/birthday_picker_modal.dart';
import '../../auth/application/auth_provider.dart';
import '../../home/domain/manseryeok/jeontong_python_engine_gateway.dart';
import '../../home/domain/saju_engine.dart' show ganKr, zhiKr;
import '../../saju_renewal/data/saju_visual_adapter.dart';
import 'theme/mypage_v3_icons.dart';
import 'theme/mypage_v3_theme.dart';
import 'theme/mypage_v3_widgets.dart';

/// [마이페이지 v3 리뉴얼 — S13 출생정보 수정]
///
/// `design_handoff_mypage_v3.zip` README §4 S13 스펙(상단 "사주 미리보기
/// 띠" — 좌우 끝까지, 금색 투명 그라데이션, 시주·일주·월주·년주 각
/// 20px/800 `--mp-gold-2`, **한글** 표기 / 이름 · 성별 · 생년월일+양력음력 ·
/// 태어난 시간 4×3칸(자시~해시) / D2 확인 다이얼로그)에 따른 신규 화면이다.
/// 직전 "미니멀(한지 크림)" 버전(`birth_info_minimal_screen.dart`)을
/// 대체하며, 기존 파일은 프로젝트 관례에 따라 삭제하지 않고 유지한다.
/// `/my/settings`의 "출생정보 수정" 진입점만 이 화면을 가리키도록 교체한다
/// (S01/S03/S09/S12와 동일한 "신규 파일 + 호출부만 교체" 패턴).
///
/// [로직 재사용, 스킨만 교체 — 미니멀 버전과 완전히 동일]
/// - 실제 사주 계산: [SajuVisualAdapter.buildViaPythonEngine]
///   (정통사주 Python 엔진, ManseryeokCoreEngine 경유) 그대로 호출한다 —
///   가짜 데모 사주를 보여주지 않는다. 정통사주 엔진/야자시 정책은 이
///   화면에서 절대 건드리지 않는다.
/// - **한자→한글 변환**: README가 v3에서는 "한자를 모두 한글로" 바꾸라고
///   명시한 유일한 화면이다. [SajuVisualAdapter]가 돌려주는
///   `stemHanja`/`branchHanja`(甲/子 등)를 이미 검증된 매핑 테이블
///   `saju_engine.dart`의 `ganKr`/`zhiKr`(정통사주 80종 로컬 엔진의 한자→
///   한글 상수, 1:1 이식 검증 완료)로 변환해 표시한다 — 새로운 매핑을
///   만들지 않고 기존 상수를 재사용한다.
/// - 생년월일 입력: 앱 전역 공용 위젯 [showBirthdayPicker] 재사용(날짜만
///   반영, 모달이 함께 주는 시간은 무시 — 시간의 단일 소스는 이 화면
///   자체의 [_selectedZhi] 12지신 그리드).
/// - 음력 검증: [LunarCalendarUtil] 그대로 사용.
/// - 저장: [AuthProvider.updateProfile] 동일 시그니처. 출생 관련 값이 실제로
///   바뀐 경우에만 README "D2" 확인 다이얼로그를 띄운 뒤 저장한다.
/// - [범위 제외] "태어난 곳"(진태양시 보정용 출생지)은 README S13 스펙에
///   없어 다루지 않는다(미니멀 버전과 동일).
class BirthInfoScreenV3 extends StatefulWidget {
  const BirthInfoScreenV3({super.key});

  @override
  State<BirthInfoScreenV3> createState() => _BirthInfoScreenV3State();
}

class _BirthInfoScreenV3State extends State<BirthInfoScreenV3> {
  final TextEditingController _nicknameController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _stuck = false;

  String _gender = 'female';
  bool _isLunar = false;
  bool _isLeapMonth = false;

  int? _year;
  int? _month;
  int? _day;

  /// null이면 "시간 모름"과 동일하게 취급한다(아래 [_timeUnknown] 참고).
  BirthdayZhiTime? _selectedZhi;
  bool _timeUnknown = false;

  bool _submitting = false;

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

      final birthDate = user.birthDate;
      if (birthDate != null) {
        final parts = birthDate.split('-');
        if (parts.length == 3) {
          _year = int.tryParse(parts[0]);
          _month = int.tryParse(parts[1]);
          _day = int.tryParse(parts[2]);
        }
      }
      _timeUnknown = user.birthTimeUnknown;
      if (user.birthTime != null && !user.birthTimeUnknown) {
        final hour = int.tryParse(user.birthTime!.split(':').first);
        if (hour != null) {
          for (final z in kBirthdayZhiTimes) {
            if (z.rangeStart == hour) {
              _selectedZhi = z;
              break;
            }
          }
        }
      }

      _originalBirthDate = user.birthDate;
      _originalBirthTime = user.birthTime;
      _originalBirthTimeUnknown = user.birthTimeUnknown;
      _originalIsLunar = user.isLunar;
      _originalIsLeapMonth = _isLeapMonth;
    }
    unawaited(_recomputePreview());
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _previewDebounce?.cancel();
    _nicknameController.dispose();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    final stuck = _scrollController.offset > 8;
    if (stuck != _stuck) setState(() => _stuck = stuck);
  }

  // ---------- 음력 날짜 검증 (미니멀 버전과 동일 로직) ----------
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

  void _recheckDateAfterLunarToggle() {
    if (_year == null || _month == null || _day == null || !_isLunar) return;
    final validation = LunarCalendarUtil.validateLunarDate(
      year: _year!,
      month: _month!,
      day: _day!,
      isLeap: _isLeapMonth,
    );
    if (!validation.ok) {
      setState(() {
        _year = null;
        _month = null;
        _day = null;
      });
    }
  }

  Future<void> _pickDate() async {
    final hasDate = _year != null && _month != null && _day != null;
    final result = await showBirthdayPicker(
      context,
      // v3 다크(남색) 배경과 어울리는 midnight 팔레트 사용.
      palette: BirthdayPickerPalette.midnight,
      requireTime: false,
      initialValue: hasDate
          ? BirthdayPickerValue(
              year: _year!,
              month: _month!,
              day: _day!,
              weekday: DateTime(_year!, _month!, _day!).weekday % 7,
            )
          : null,
      title: '태어난 날을 알려주세요',
      dateValidator: _isLunar ? _lunarPickerValidator : null,
    );
    if (result == null) return;
    setState(() {
      _year = result.year;
      _month = result.month;
      _day = result.day;
      // [의도적 무시] 시간은 이 화면 자체의 12지신 그리드가 유일한 소스.
    });
    _schedulePreviewUpdate();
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
    if (_year == null || _month == null || _day == null) {
      if (mounted) setState(() => _preview = null);
      return;
    }
    final timeUnknown = _timeUnknown || _selectedZhi == null;
    final hour = _selectedZhi?.rangeStart ?? 0;
    final dt = DateTime(_year!, _month!, _day!, timeUnknown ? 0 : hour, 0);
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
      showMpV3Toast(context, '이름을 입력해주세요');
      return;
    }
    if (_year == null || _month == null || _day == null) {
      showMpV3Toast(context, '생년월일을 선택해주세요');
      return;
    }

    final birthDateStr =
        '${_year!.toString().padLeft(4, '0')}-'
        '${_month!.toString().padLeft(2, '0')}-'
        '${_day!.toString().padLeft(2, '0')}';
    final birthTimeUnknown = _timeUnknown || _selectedZhi == null;
    final birthTimeStr = (!birthTimeUnknown && _selectedZhi != null)
        ? '${_selectedZhi!.rangeStart.toString().padLeft(2, '0')}:00'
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
    final dateLabel = (_year != null && _month != null && _day != null)
        ? '$_year. ${_month.toString().padLeft(2, '0')}. '
              '${_day.toString().padLeft(2, '0')}'
        : '생년월일을 선택해주세요';

    return Scaffold(
      backgroundColor: MpV3Colors.bgBottom,
      body: MpV3Background(
        child: SafeArea(
          child: Column(
            children: [
              MpV3AppHeader(
                title: '출생정보 수정',
                stuck: _stuck,
                onBack: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: CustomScrollView(
                  controller: _scrollController,
                  slivers: [
                    // README "좌우 끝까지 꽉 채움" 요구에 맞춰 subX 바깥.
                    SliverToBoxAdapter(child: _PreviewBand(profile: _preview)),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(
                        MpV3Spacing.subX,
                        0,
                        MpV3Spacing.subX,
                        140,
                      ),
                      sliver: SliverList(
                        delegate: SliverChildListDelegate([
                          const SizedBox(height: 24),
                          const _FieldLabel('이름'),
                          _UnderlineInput(
                            controller: _nicknameController,
                            hintText: '이름을 입력해주세요',
                          ),
                          const SizedBox(height: 28),
                          const _FieldLabel('성별'),
                          _MiniSeg(
                            options: const ['여', '남'],
                            value: _gender == 'male' ? '남' : '여',
                            onChanged: (v) {
                              setState(
                                () => _gender = v == '남' ? 'male' : 'female',
                              );
                              _schedulePreviewUpdate();
                            },
                          ),
                          const SizedBox(height: 28),
                          const _FieldLabel('생년월일'),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                child: _UnderlineTapField(
                                  label: dateLabel,
                                  isPlaceholder:
                                      _year == null ||
                                      _month == null ||
                                      _day == null,
                                  onTap: _pickDate,
                                ),
                              ),
                              const SizedBox(width: 10),
                              SizedBox(
                                width: 130,
                                child: _MiniSeg(
                                  options: const ['양력', '음력'],
                                  value: _isLunar ? '음력' : '양력',
                                  onChanged: (v) {
                                    setState(() {
                                      _isLunar = v == '음력';
                                      if (!_isLunar) _isLeapMonth = false;
                                      _recheckDateAfterLunarToggle();
                                    });
                                    _schedulePreviewUpdate();
                                  },
                                ),
                              ),
                            ],
                          ),
                          if (_isLunar)
                            Padding(
                              padding: const EdgeInsets.only(top: 14),
                              child: InkWell(
                                onTap: () {
                                  setState(() {
                                    _isLeapMonth = !_isLeapMonth;
                                    _recheckDateAfterLunarToggle();
                                  });
                                  _schedulePreviewUpdate();
                                },
                                borderRadius: BorderRadius.circular(8),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _CheckBox(checked: _isLeapMonth),
                                    const SizedBox(width: 10),
                                    const Text(
                                      '윤달에 태어났어요',
                                      style: TextStyle(
                                        fontFamily: MpV3Fonts.ui,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                        color: MpV3Colors.ink2,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          const SizedBox(height: 28),
                          const _FieldLabel('태어난 시간'),
                          Opacity(
                            opacity: _timeUnknown ? 0.4 : 1,
                            child: IgnorePointer(
                              ignoring: _timeUnknown,
                              child: _ZhiTimeGrid(
                                selected: _selectedZhi,
                                onSelect: (z) {
                                  setState(() => _selectedZhi = z);
                                  _schedulePreviewUpdate();
                                },
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(top: 14),
                            child: InkWell(
                              onTap: () {
                                setState(() => _timeUnknown = !_timeUnknown);
                                _schedulePreviewUpdate();
                              },
                              borderRadius: BorderRadius.circular(8),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _CheckBox(checked: _timeUnknown),
                                  const SizedBox(width: 10),
                                  const Text(
                                    '태어난 시간을 몰라요',
                                    style: TextStyle(
                                      fontFamily: MpV3Fonts.ui,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                      color: MpV3Colors.ink2,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ]),
                      ),
                    ),
                  ],
                ),
              ),
              MpV3Dock(
                label: _submitting ? '저장 중...' : '저장하기',
                enabled: !_submitting,
                onTap: _submitting ? null : () => _submit(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// README S13 "사주 미리보기 띠" — 전체 폭, 금색 투명 그라데이션,
/// 4열(시주/일주/월주/년주) **한글** 표기. 실제 계산은
/// [SajuVisualAdapter]가 담당하고, 이 위젯은 한자 결과를 `ganKr`/`zhiKr`
/// (saju_engine.dart, 정통사주 엔진 1:1 이식 상수)로 한글 변환해서 그린다.
class _PreviewBand extends StatelessWidget {
  const _PreviewBand({required this.profile});
  final SajuVisualProfile? profile;

  static const _labels = ['시주', '일주', '월주', '년주'];

  /// 한자 1글자를 한글로. 매핑에 없으면(이미 한글이거나 '?'/'—') 그대로.
  static String _toHangul(String hanja, Map<String, String> table) =>
      table[hanja] ?? hanja;

  @override
  Widget build(BuildContext context) {
    final pillars = profile?.pillars ?? const [null, null, null, null];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            MpV3Colors.gold.withValues(alpha: 0.16),
            Colors.transparent,
          ],
        ),
        border: const Border(
          bottom: BorderSide(color: MpV3Colors.hair, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '사주 미리보기',
            style: TextStyle(
              fontFamily: MpV3Fonts.mono,
              fontSize: 10,
              letterSpacing: 1.5,
              color: MpV3Colors.ink3,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: List.generate(4, (i) {
              final p = pillars[i];
              // 시주(index 0)는 시간을 모르면 null — "?"로 표시.
              final stem = p != null
                  ? _toHangul(p.stemHanja, ganKr)
                  : (i == 0 ? '?' : '—');
              final branch = p != null
                  ? _toHangul(p.branchHanja, zhiKr)
                  : (i == 0 ? '?' : '—');
              return Expanded(
                child: Container(
                  decoration: i > 0
                      ? const BoxDecoration(
                          border: Border(
                            left: BorderSide(color: MpV3Colors.hair2),
                          ),
                        )
                      : null,
                  child: Column(
                    children: [
                      Text(
                        _labels[i],
                        style: const TextStyle(
                          fontFamily: MpV3Fonts.ui,
                          fontSize: 10,
                          color: MpV3Colors.ink3,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        stem,
                        style: const TextStyle(
                          fontFamily: MpV3Fonts.ui,
                          fontWeight: FontWeight.w800,
                          fontSize: 20,
                          height: 1.25,
                          color: MpV3Colors.ink,
                        ),
                      ),
                      Text(
                        branch,
                        style: const TextStyle(
                          fontFamily: MpV3Fonts.ui,
                          fontWeight: FontWeight.w800,
                          fontSize: 20,
                          height: 1.25,
                          color: MpV3Colors.gold2,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(label, style: MpV3TextStyles.caption),
    );
  }
}

/// 밑줄 전용 입력란.
class _UnderlineInput extends StatelessWidget {
  const _UnderlineInput({required this.controller, required this.hintText});
  final TextEditingController controller;
  final String hintText;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      maxLength: 12,
      style: const TextStyle(
        fontFamily: MpV3Fonts.ui,
        fontSize: 18,
        color: MpV3Colors.ink,
      ),
      decoration: InputDecoration(
        isDense: true,
        counterText: '',
        hintText: hintText,
        hintStyle: const TextStyle(
          fontFamily: MpV3Fonts.ui,
          fontSize: 18,
          color: MpV3Colors.ink3,
        ),
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        enabledBorder: const UnderlineInputBorder(
          borderSide: BorderSide(color: MpV3Colors.hair, width: 1.5),
        ),
        focusedBorder: const UnderlineInputBorder(
          borderSide: BorderSide(color: MpV3Colors.gold, width: 1.5),
        ),
      ),
    );
  }
}

/// 탭하면 외부 피커를 여는 읽기 전용 밑줄 필드(생년월일용).
class _UnderlineTapField extends StatelessWidget {
  const _UnderlineTapField({
    required this.label,
    required this.isPlaceholder,
    required this.onTap,
  });
  final String label;
  final bool isPlaceholder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: MpV3Colors.hair, width: 1.5)),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: MpV3Fonts.ui,
            fontSize: 18,
            color: isPlaceholder ? MpV3Colors.ink3 : MpV3Colors.ink,
          ),
        ),
      ),
    );
  }
}

/// 공용 N옵션 세그먼트 컨트롤 — 선택 시 금색 텍스트 + surface 배경.
class _MiniSeg extends StatelessWidget {
  const _MiniSeg({
    required this.options,
    required this.value,
    required this.onChanged,
  });
  final List<String> options;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: MpV3Colors.btn2,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: options.map((opt) {
          final selected = opt == value;
          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(opt),
              child: AnimatedContainer(
                duration: MpV3Motion.durUi,
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: selected ? MpV3Colors.surface : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  border: selected
                      ? Border.all(color: MpV3Colors.gold, width: 1)
                      : null,
                ),
                alignment: Alignment.center,
                child: Text(
                  opt,
                  style: TextStyle(
                    fontFamily: MpV3Fonts.ui,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: selected ? MpV3Colors.gold2 : MpV3Colors.ink3,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// README ".sj" — 4열 × 3행(총 12칸) 12지신 시간 그리드. 선택 시 금색.
class _ZhiTimeGrid extends StatelessWidget {
  const _ZhiTimeGrid({required this.selected, required this.onSelect});
  final BirthdayZhiTime? selected;
  final ValueChanged<BirthdayZhiTime> onSelect;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 6,
      crossAxisSpacing: 6,
      childAspectRatio: 1.35,
      children: [
        for (final z in kBirthdayZhiTimes)
          _ZhiCell(
            z: z,
            active: selected?.zhi == z.zhi,
            onTap: () => onSelect(z),
          ),
      ],
    );
  }
}

class _ZhiCell extends StatelessWidget {
  const _ZhiCell({required this.z, required this.active, required this.onTap});
  final BirthdayZhiTime z;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        decoration: BoxDecoration(
          gradient: active ? MpV3Colors.goldGrad : null,
          color: active ? null : MpV3Colors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active ? Colors.transparent : MpV3Colors.surfaceBd,
          ),
        ),
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              // README "한자를 모두 한글로" — 지신 라벨도 한글(label)로.
              z.label,
              style: TextStyle(
                fontFamily: MpV3Fonts.ui,
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: active ? MpV3Colors.onGold : MpV3Colors.ink,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              z.hint.replaceAll(' ', ''),
              style: TextStyle(
                fontFamily: MpV3Fonts.mono,
                fontSize: 9,
                color: active
                    ? MpV3Colors.onGold.withValues(alpha: 0.72)
                    : MpV3Colors.ink3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 22px 체크박스(선택 시 금색 배경+남색 체크).
class _CheckBox extends StatelessWidget {
  const _CheckBox({required this.checked});
  final bool checked;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: MpV3Motion.durUi,
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: checked ? MpV3Colors.gold : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: checked ? MpV3Colors.gold : MpV3Colors.hair,
          width: 1.5,
        ),
      ),
      child: checked
          ? const MpV3Icon('check', size: 14, color: MpV3Colors.onGold)
          : null,
    );
  }
}
