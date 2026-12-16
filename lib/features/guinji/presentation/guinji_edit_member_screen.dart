import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/app_toast.dart';
import '../application/guinji_provider.dart';
import '../theme/guinji_map_theme.dart';
import '../widgets/guinji_map_widgets.dart';
import '../../../theme/app_background.dart';

/// [멤버 수정 — "삭제 후 재등록 없이 그 자리에서 고치기"] 지도 소유자가
/// 잘못 입력한 멤버의 이름/성별/생년월일/태어난 시간을 그 자리에서
/// 고친다. [GuinjiDirectInputScreen]("직접 입력해서 추가")과 동일한
/// `Gm*` 다크 테마 바텀시트 UI를 재사용하되, 필드가 기존 멤버 값으로
/// 미리 채워져 있고 제출 시 `PATCH .../members/{memberId}`
/// ([GuinjiProvider.editMember])를 호출한다는 점이 다르다.
///
/// [생년월일/성별이 바뀌면] 서버가 관계(관계유형/궁합점수)를 재판정하고,
/// 이미 캐시돼 있던 LLM 스페셜 해설을 무효화한다(이미 지불한 해금 기록은
/// 그대로 유지 — 재해금 비용 없음). 이 화면은 그 사실을 안내 문구로
/// 미리 알려준다.
class GuinjiEditMemberScreen extends StatefulWidget {
  const GuinjiEditMemberScreen({
    super.key,
    required this.memberId,
    required this.initialName,
    this.initialGender,
    this.initialIsLunar = false,
    this.initialBirthDate,
    this.initialBirthTime,
    this.initialTimeUnknown = false,
  });

  static const routeName = '/guinji-map/m/edit';

  final String memberId;
  final String initialName;

  /// 'male' | 'female' | null(레거시 멤버라 저장된 성별이 없는 경우).
  final String? initialGender;
  final bool initialIsLunar;

  /// 서버 `birthDate`('YYYY-MM-DD')를 파싱한 값. null이면 입력칸을 비워둔다
  /// (이론상 발생하지 않지만 방어적으로 처리).
  final DateTime? initialBirthDate;

  /// 서버 `birthTime`('HH:mm' | null).
  final String? initialBirthTime;
  final bool initialTimeUnknown;

  @override
  State<GuinjiEditMemberScreen> createState() =>
      _GuinjiEditMemberScreenState();
}

class _GuinjiEditMemberScreenState extends State<GuinjiEditMemberScreen> {
  late final _nameController = TextEditingController(text: widget.initialName);
  late final _yearController = TextEditingController(
    text: widget.initialBirthDate?.year.toString() ?? '',
  );
  late final _monthController = TextEditingController(
    text: widget.initialBirthDate?.month.toString() ?? '',
  );
  late final _dayController = TextEditingController(
    text: widget.initialBirthDate?.day.toString() ?? '',
  );
  late final _hourController = TextEditingController(
    text: _hourOf(widget.initialBirthTime),
  );
  late final _minuteController = TextEditingController(
    text: _minuteOf(widget.initialBirthTime),
  );

  static const _calendarChips = ['양력', '음력', '음력(윤달)'];
  late int _calendarIndex = widget.initialIsLunar ? 1 : 0;
  late bool _timeUnknown = widget.initialTimeUnknown;
  late String? _gender = widget.initialGender;
  bool _submitting = false;
  String? _formError;

  static String _hourOf(String? hhmm) {
    if (hhmm == null || !hhmm.contains(':')) return '';
    return hhmm.split(':').first;
  }

  static String _minuteOf(String? hhmm) {
    if (hhmm == null || !hhmm.contains(':')) return '';
    final parts = hhmm.split(':');
    return parts.length > 1 ? parts[1] : '';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _yearController.dispose();
    _monthController.dispose();
    _dayController.dispose();
    _hourController.dispose();
    _minuteController.dispose();
    super.dispose();
  }

  bool get _canSubmit => _nameController.text.trim().isNotEmpty;

  Future<void> _handleSubmit() async {
    final name = _nameController.text.trim();
    final year = _yearController.text.trim();
    final month = _monthController.text.trim();
    final day = _dayController.text.trim();

    if (name.isEmpty) {
      setState(() => _formError = '이름(별칭)을 입력해주세요.');
      return;
    }
    if (name.length > 20) {
      setState(() => _formError = '이름은 20자 이내로 입력해주세요.');
      return;
    }
    final yearNum = int.tryParse(year);
    final monthNum = int.tryParse(month);
    final dayNum = int.tryParse(day);
    if (year.length != 4 ||
        yearNum == null ||
        monthNum == null ||
        dayNum == null) {
      setState(() => _formError = '생년월일을 정확히 입력해주세요.');
      return;
    }

    DateTime birthDate;
    try {
      birthDate = DateTime(yearNum, monthNum, dayNum);
      // [생년월일 유효성 — 양력만 엄밀 검증] 음력은 월 29/30일 체계가
      // 달라 양력 DateTime 보정 규칙으로 걸러낼 수 없으므로
      // [GuinjiDirectInputScreen]과 동일하게 양력일 때만 overflow 검사.
      if (_calendarIndex == 0 &&
          (birthDate.year != yearNum ||
              birthDate.month != monthNum ||
              birthDate.day != dayNum)) {
        setState(() => _formError = '존재하지 않는 날짜예요. 생년월일을 다시 확인해주세요.');
        return;
      }
      if (monthNum < 1 || monthNum > 12 || dayNum < 1 || dayNum > 30) {
        setState(() => _formError = '존재하지 않는 날짜예요. 생년월일을 다시 확인해주세요.');
        return;
      }
    } catch (_) {
      setState(() => _formError = '생년월일을 정확히 입력해주세요.');
      return;
    }
    if (_calendarIndex == 0 && birthDate.isAfter(DateTime.now())) {
      setState(() => _formError = '생년월일은 오늘 이전 날짜여야 해요.');
      return;
    }
    if (_gender == null) {
      setState(() => _formError = '성별을 선택해주세요.');
      return;
    }

    String? birthTime;
    if (!_timeUnknown && _hourController.text.trim().isNotEmpty) {
      final hh = _hourController.text.trim().padLeft(2, '0');
      final mmRaw = _minuteController.text.trim();
      final mm = mmRaw.isEmpty ? '00' : mmRaw.padLeft(2, '0');
      birthTime = '$hh:$mm';
    }

    if (_submitting) return;
    setState(() {
      _submitting = true;
      _formError = null;
    });

    final provider = context.read<GuinjiProvider>();
    final ok = await provider.editMember(
      memberId: widget.memberId,
      name: name,
      gender: _gender,
      isLunar: _calendarIndex != 0,
      birthDate: birthDate,
      includeBirthTime: true,
      birthTime: _timeUnknown ? null : birthTime,
      isLeapMonth: _calendarIndex == 2,
    );

    if (!mounted) return;
    setState(() => _submitting = false);

    if (!ok) {
      final message = provider.error ?? '수정하지 못했습니다. 잠시 후 다시 시도해주세요.';
      setState(() => _formError = message);
      AppToast.show(context, message, isError: true, onRetry: _handleSubmit);
      return;
    }

    if (!mounted) return;
    AppToast.show(context, '$name님의 정보를 수정했어요.');
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppBackground.base,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(context).maybePop(),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {},
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Container(
                width: double.infinity,
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.92,
                ),
                decoration: BoxDecoration(
                  color: GmColors.bg,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                  border: Border(
                    top: BorderSide(
                      color: GmColors.gold.withValues(alpha: 0.4),
                      width: 1.5,
                    ),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Center(
                                child: Container(
                                  width: 40,
                                  height: 4,
                                  margin: const EdgeInsets.only(bottom: 14),
                                  decoration: BoxDecoration(
                                    color: GmColors.line,
                                    borderRadius: BorderRadius.circular(9999),
                                  ),
                                ),
                              ),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Expanded(
                                    child: Text(
                                      '정보 수정',
                                      style: TextStyle(
                                        fontFamily: GmText.display,
                                        fontSize: 22,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: -0.4,
                                        color: GmColors.fg,
                                      ),
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: () =>
                                        Navigator.of(context).maybePop(),
                                    child: Container(
                                      width: 34,
                                      height: 34,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: GmColors.line,
                                        ),
                                        color: const Color(0x800A0716),
                                      ),
                                      alignment: Alignment.center,
                                      child: const Text(
                                        '✕',
                                        style: TextStyle(
                                          color: GmColors.fg,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                '이름·성별·생년월일을 그 자리에서 고칠 수 있어요. 생년월일이나 성별을 바꾸면 관계와 풀이를 새로 계산해요',
                                style: TextStyle(
                                  fontFamily: GmText.ui,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                  height: 1.5,
                                  color: GmColors.muted,
                                ),
                              ),
                              const SizedBox(height: 24),
                              _buildFormFields(),
                            ],
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                        decoration: const BoxDecoration(
                          border: Border(top: BorderSide(color: GmColors.hair)),
                        ),
                        child: GmPrimaryButton(
                          label: _submitting ? '수정하는 중…' : '수정 내용 저장하기',
                          loading: _submitting,
                          onPressed: (_canSubmit && !_submitting)
                              ? _handleSubmit
                              : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFormFields() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const GmFieldLabel('이름'),
        const SizedBox(height: 6),
        GmFieldShell(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: TextField(
            controller: _nameController,
            maxLength: 20,
            onChanged: (_) => setState(() {}),
            style: const TextStyle(
              fontFamily: GmText.ui,
              fontWeight: FontWeight.w600,
              fontSize: 14,
              color: GmColors.fg,
            ),
            decoration: const InputDecoration(
              isDense: true,
              counterText: '',
              hintText: '예) 엄마, 김지민',
              hintStyle: TextStyle(color: GmColors.dim),
              border: InputBorder.none,
            ),
          ),
        ),
        const SizedBox(height: 16),

        const GmFieldLabel('성별'),
        const SizedBox(height: 8),
        Row(
          children: [
            _GemGenderSegment(
              label: '여성',
              active: _gender == 'female',
              onTap: () => setState(() => _gender = 'female'),
            ),
            const SizedBox(width: 8),
            _GemGenderSegment(
              label: '남성',
              active: _gender == 'male',
              onTap: () => setState(() => _gender = 'male'),
            ),
          ],
        ),
        const SizedBox(height: 16),

        const GmFieldLabel('생년월일'),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              flex: 7,
              child: _GemNumberBox(
                controller: _yearController,
                placeholder: '1990',
                maxLength: 4,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              flex: 5,
              child: _GemNumberBox(
                controller: _monthController,
                placeholder: '월',
                maxLength: 2,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              flex: 5,
              child: _GemNumberBox(
                controller: _dayController,
                placeholder: '일',
                maxLength: 2,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        const GmFieldLabel('양력/음력'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < _calendarChips.length; i++)
              _GemCalendarChip(
                label: _calendarChips[i],
                active: _calendarIndex == i,
                onTap: () => setState(() => _calendarIndex = i),
              ),
          ],
        ),
        const SizedBox(height: 16),

        const GmFieldLabel('태어난 시간'),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: _GemNumberBox(
                controller: _hourController,
                placeholder: '09',
                maxLength: 2,
                enabled: !_timeUnknown,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _GemNumberBox(
                controller: _minuteController,
                placeholder: '20',
                maxLength: 2,
                enabled: !_timeUnknown,
              ),
            ),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: () => setState(() => _timeUnknown = !_timeUnknown),
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: _timeUnknown ? GmColors.fg : Colors.transparent,
                  border: Border.all(
                    color: _timeUnknown ? GmColors.fg : GmColors.line,
                  ),
                ),
                child: Text(
                  _timeUnknown ? '✓ 시간 모름' : '시간 모름',
                  style: TextStyle(
                    fontFamily: GmText.ui,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _timeUnknown ? GmColors.onFg : GmColors.muted,
                  ),
                ),
              ),
            ),
          ],
        ),
        if (_timeUnknown) ...[
          const SizedBox(height: 8),
          const Text(
            '시간을 몰라도 관계는 볼 수 있어요. 알면 조금 더 정확해져요.',
            style: TextStyle(
              fontFamily: GmText.ui,
              fontWeight: FontWeight.w600,
              fontSize: 11.5,
              color: GmColors.muted,
              height: 1.5,
            ),
          ),
        ],

        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: GmColors.line),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('✦', style: TextStyle(fontSize: 13, color: GmColors.gold)),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  '이미 열어본 풀이가 있어도 이름만 고치면 그대로 유지돼요. 생년월일·성별을 바꾸면 관계와 풀이를 새로 계산해요(이미 결제한 해금은 그대로 유지돼요).',
                  style: TextStyle(
                    fontFamily: GmText.ui,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                    height: 1.6,
                    color: GmColors.muted,
                  ),
                ),
              ),
            ],
          ),
        ),

        if (_formError != null) ...[
          const SizedBox(height: 12),
          Text(
            _formError!,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: GmColors.danger),
          ),
        ],
      ],
    );
  }
}

class _GemGenderSegment extends StatelessWidget {
  const _GemGenderSegment({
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
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: active ? GmColors.fg : Colors.transparent,
          border: Border.all(color: active ? GmColors.fg : GmColors.line),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: GmText.ui,
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: active ? GmColors.onFg : GmColors.muted,
          ),
        ),
      ),
    );
  }
}

class _GemNumberBox extends StatelessWidget {
  const _GemNumberBox({
    required this.controller,
    required this.placeholder,
    required this.maxLength,
    this.enabled = true,
  });

  final TextEditingController controller;
  final String placeholder;
  final int maxLength;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.35,
      child: GmFieldShell(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: TextField(
          controller: controller,
          enabled: enabled,
          keyboardType: TextInputType.number,
          maxLength: maxLength,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: GmText.ui,
            fontWeight: FontWeight.w600,
            fontSize: 14,
            color: GmColors.fg,
          ),
          decoration: InputDecoration(
            isDense: true,
            counterText: '',
            hintText: placeholder,
            hintStyle: const TextStyle(color: GmColors.dim),
            border: InputBorder.none,
          ),
        ),
      ),
    );
  }
}

class _GemCalendarChip extends StatelessWidget {
  const _GemCalendarChip({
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
      child: GmChip(
        label: label,
        background: active ? GmColors.fg : Colors.transparent,
        foreground: active ? GmColors.onFg : GmColors.muted,
        borderColor: active ? GmColors.fg : GmColors.line,
      ),
    );
  }
}
