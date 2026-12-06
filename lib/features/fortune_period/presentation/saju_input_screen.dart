/// [기간별 운세 — 화면 A] 사주정보 등록/수정 화면.
///
/// `design_handoff_fortune_v4/design_files/saju-input.jsx`의 `SajuInput`을
/// 백자 팔레트로 그대로 재현한다 — 성별 세그, 양/음력 세그 + 윤달 체크,
/// 년/월/일 드롭다운, 12지신 그리드 + "태어난 시를 몰라요", 실시간
/// 원국(년주/일주) 미리보기, 최초 입력 시 정책 안내(policy-note).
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
import '../../../core/widgets/birthday_picker/birthday_picker_types.dart';
import '../../auth/application/auth_provider.dart';
import '../../home/domain/manseryeok/jeontong_python_engine_gateway.dart';
import '../../saju_renewal/data/saju_visual_adapter.dart';
import '../domain/fortune_saju_profile.dart';
import '../theme/fortune_period_theme.dart';
import '../widgets/fortune_common_widgets.dart';
import '../widgets/fortune_pillar_preview.dart';
import '../../../theme/app_background.dart';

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
  String _gender = '';
  String _cal = 'solar'; // solar | lunar
  bool _leap = false;
  int? _y;
  int? _m;
  int? _d;
  String? _time; // zhi 한글(예: '자') | 'unknown' | null

  bool _submitting = false;
  String? _error;

  // edit 모드 "변경됨" 판정용 원본값.
  String? _origGender;
  String? _origCal;
  bool _origLeap = false;
  int? _origY, _origM, _origD;
  String? _origTime;

  /// [사주엔진 통일 — 3단계, Task 12d] 입력값 기반 실시간 원국 프리뷰.
  /// 기존에는 `build()`가 매번 동기 getter([_preview], 이제 제거됨)를
  /// 직접 호출해 PHASE1~4를 즉석 재계산했으나, 이제는 Python
  /// saju_engine을 경유하므로(네트워크 호출) `build()`에서 직접 계산할
  /// 수 없다 — [_recomputePreview]가 입력값이 바뀔 때마다 계산해 이
  /// 필드에 캐싱하고, `build()`는 이 필드만 읽는다.
  SajuVisualProfile? _preview;

  /// [경쟁 상태 방지] 입력값이 빠르게 여러 번 바뀌면 먼저 보낸 요청이
  /// 나중 요청보다 늦게 도착할 수 있다 — 매 호출마다 새 토큰을 발급하고,
  /// 응답이 왔을 때 그 사이 더 최신 토큰이 발급됐으면(=이 응답은 구식)
  /// 무시한다.
  Object? _previewRequestToken;

  bool get _isEdit => widget.mode == SajuInputMode.edit;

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
      final bd = user.birthDate;
      if (bd != null && bd.isNotEmpty) {
        final parts = bd.split('-');
        if (parts.length == 3) {
          _y = int.tryParse(parts[0]);
          _m = int.tryParse(parts[1]);
          _d = int.tryParse(parts[2]);
        }
      }
      if (user.birthTimeUnknown) {
        _time = 'unknown';
      } else {
        final zhi = zhiTimeForBirthTime(user.birthTime);
        _time = zhi?.zhi;
      }
      _origGender = _gender.isEmpty ? null : _gender;
      _origCal = _cal;
      _origLeap = _leap;
      _origY = _y;
      _origM = _m;
      _origD = _d;
      _origTime = _time;
    }
    // [사주엔진 통일 — 3단계, Task 12d] initState()는 async로 선언할 수
    // 없으므로 결과 도착 후 setState로 반영한다(아래
    // _recomputePreview() 내부에서 mounted 체크 후 반영).
    unawaited(_recomputePreview());
  }

  /// [음력 30일 고정 버그 수정 — 회원가입·본인 사주정보 통합 흐름 지시서]
  /// 과거에는 음력이면 무조건 30일을 반환해, 29일까지만 있는 음력
  /// "작은달"에도 30일을 선택할 수 있었다(존재하지 않는 날짜가 서버에
  /// 저장될 수 있는 버그). `lunar` 패키지(사주 계산 엔진과 동일 출처)의
  /// 실제 월별 일수를 사용한다 — 해당 연/월(+윤달 여부) 조합이 존재하지
  /// 않으면 보수적으로 29를 반환해 "일" 드롭다운이 비정상적으로 많은
  /// 항목을 보여주지 않게 한다.
  int get _maxDay {
    if (_y == null || _m == null) return 31;
    if (_cal == 'solar') return DateTime(_y!, _m! + 1, 0).day;
    return LunarCalendarUtil.daysInLunarMonth(_y!, _m!, isLeap: _leap) ?? 29;
  }

  /// 음력 + "윤달" 체크 시, 해당 연도에 그 달이 실제로 윤달인지 확인한다.
  /// (예: 2023년은 윤2월만 존재 — 2023년에 윤5월을 윤달로 체크하면 무효.)
  bool get _leapMonthValid {
    if (_cal != 'lunar' || !_leap) return true;
    if (_y == null || _m == null) return true;
    return LunarCalendarUtil.hasLeapMonth(_y!, _m!);
  }

  bool get _dateOk =>
      _y != null &&
      _m != null &&
      _d != null &&
      _d! >= 1 &&
      _d! <= _maxDay &&
      _leapMonthValid;

  /// 연/월/윤달 선택이 바뀌어 `_maxDay`가 줄어들면(예: 양력→음력, 또는
  /// 음력 "큰달"→"작은달"), 이미 선택된 `_d`가 더 이상 존재하지 않는
  /// 날짜가 될 수 있다. 이 경우 null로 되돌려 사용자가 다시 고르게 한다
  /// (잘못된 날짜가 조용히 유지된 채 저장되는 것을 방지).
  void _clampDay() {
    if (_d != null && _d! > _maxDay) {
      _d = null;
    }
  }

  bool get _formOk => _gender.isNotEmpty && _dateOk && _time != null;

  bool get _changed {
    if (!_isEdit) return true;
    return _gender != (_origGender ?? '') ||
        _cal != _origCal ||
        _leap != _origLeap ||
        _y != _origY ||
        _m != _origM ||
        _d != _origD ||
        _time != _origTime;
  }

  BirthdayZhiTime? get _selectedZhi {
    if (_time == null || _time == 'unknown') return null;
    for (final z in kBirthdayZhiTimes) {
      if (z.zhi == _time) return z;
    }
    return null;
  }

  /// [사주엔진 통일 — 3단계, Task 12d] 입력값(생년월일시/성별/음력·윤달)이
  /// 바뀔 때마다 호출해 [_preview]를 다시 계산한다(아직 날짜를 다 고르지
  /// 않았으면 null로 전부 빈 칸(—) 표시). 기존 동기 getter([_preview])를
  /// 대체한다 — 계산 로직 자체([SajuVisualAdapter])는 전혀 바뀌지 않았고,
  /// Python saju_engine을 경유하는 비동기 버전([buildViaPythonEngine])을
  /// 쓰도록 입력 공급처만 바뀌었다.
  Future<void> _recomputePreview() async {
    if (!_dateOk) {
      _previewRequestToken = null;
      if (mounted) setState(() => _preview = null);
      return;
    }
    final token = Object();
    _previewRequestToken = token;
    final zhi = _selectedZhi;
    final hour = zhi?.rangeStart ?? 0;
    SajuVisualProfile? computed;
    try {
      computed = await SajuVisualAdapter.buildViaPythonEngine(
        gateway: const DefaultJeontongPythonEngineGateway(),
        kst: DateTime(_y!, _m!, _d!, hour, 0),
        gender: _gender.isEmpty ? 'female' : _gender,
        isLunar: _cal == 'lunar',
        isLeapMonth: _leap,
        timeUnknown: zhi == null,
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
    if (!_formOk) return;
    final auth = context.read<AuthProvider>();
    final birthDateStr =
        '${_y!.toString().padLeft(4, '0')}-${_m!.toString().padLeft(2, '0')}-${_d!.toString().padLeft(2, '0')}';
    final zhi = _selectedZhi;
    final birthTimeUnknown = zhi == null;
    final birthTimeStr = zhi != null
        ? '${zhi.rangeStart.toString().padLeft(2, '0')}:00'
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
    return Scaffold(
      backgroundColor: AppBackground.base,
      appBar: AppBar(
        backgroundColor: FortunePeriodColors.bg1,
        elevation: 0,
        foregroundColor: FortunePeriodColors.fg,
        title: Text(
          _isEdit ? '사주정보 수정' : '사주정보 입력',
          style: const TextStyle(
            fontFamily: FortunePeriodType.serif,
            fontWeight: FontWeight.w700,
            fontSize: 17,
            color: FortunePeriodColors.fg,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _isEdit ? 'PROFILE · 修正' : 'FIRST VISIT · 命',
                style: FortunePeriodType.mono10,
              ),
              const SizedBox(height: 12),
              Text.rich(
                TextSpan(
                  children: _isEdit
                      ? [
                          const TextSpan(text: '사주정보를\n'),
                          TextSpan(
                            text: '고쳐 담을게요',
                            style: TextStyle(color: FortunePeriodColors.glow),
                          ),
                        ]
                      : [
                          const TextSpan(text: '그대의 사주를\n'),
                          TextSpan(
                            text: '알려주세요',
                            style: TextStyle(color: FortunePeriodColors.glow),
                          ),
                        ],
                ),
                style: const TextStyle(
                  fontFamily: FortunePeriodType.serif,
                  fontWeight: FontWeight.w900,
                  fontSize: 26,
                  height: 1.3,
                  color: FortunePeriodColors.fg,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                _isEdit
                    ? '바뀐 사주로 오늘의 운세를\n새로 풀어드려요'
                    : '처음 한 번만 담아두시면\n다음부터는 바로 운세가 열려요',
                style: const TextStyle(
                  fontFamily: FortunePeriodType.body,
                  fontSize: 13.5,
                  height: 1.7,
                  color: FortunePeriodColors.muted,
                ),
              ),
              const SizedBox(height: 24),

              // 사주 미리보기 (時/日/月/年)
              FortunePillarPreview(
                columns: [
                  FortunePillarColumn(
                    label: '時',
                    value: _preview != null && _preview!.pillars[0] != null
                        ? '${_preview!.pillars[0]!.stemHanja}${_preview!.pillars[0]!.branchHanja}'
                        : null,
                  ),
                  FortunePillarColumn(
                    label: '日',
                    value: _preview != null && _preview!.pillars[1] != null
                        ? '${_preview!.pillars[1]!.stemHanja}${_preview!.pillars[1]!.branchHanja}'
                        : null,
                  ),
                  FortunePillarColumn(
                    label: '月',
                    value: _preview != null && _preview!.pillars[2] != null
                        ? '${_preview!.pillars[2]!.stemHanja}${_preview!.pillars[2]!.branchHanja}'
                        : null,
                  ),
                  FortunePillarColumn(
                    label: '年',
                    value: _preview != null && _preview!.pillars[3] != null
                        ? '${_preview!.pillars[3]!.stemHanja}${_preview!.pillars[3]!.branchHanja}'
                        : null,
                  ),
                ],
              ),
              const SizedBox(height: 24),

              if (!_isEdit)
                FortunePolicyNote(
                  items: const [
                    '한 번 담은 사주로 언제든 오늘의 운세를 바로 풀어요',
                    '운세는 모두 무료예요 · 복주머니 차감도, 광고 시청 조건도 없어요',
                    '사주정보는 언제든 마이 › 사주정보에서 고칠 수 있어요',
                  ],
                ),
              if (!_isEdit) const SizedBox(height: 24),

              FortuneCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FortuneFieldLabel(no: '01', label: '성별'),
                    FortuneSeg(
                      value: _gender,
                      options: const [
                        MapEntry('female', '여성'),
                        MapEntry('male', '남성'),
                      ],
                      onChanged: (v) {
                        setState(() => _gender = v);
                        unawaited(_recomputePreview());
                      },
                    ),
                    const SizedBox(height: 22),

                    FortuneFieldLabel(no: '02', label: '생년월일'),
                    FortuneSeg(
                      value: _cal,
                      options: const [
                        MapEntry('solar', '양력'),
                        MapEntry('lunar', '음력'),
                      ],
                      onChanged: (v) {
                        setState(() {
                          _cal = v;
                          if (v == 'solar') _leap = false;
                          _clampDay();
                        });
                        unawaited(_recomputePreview());
                      },
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          flex: 14,
                          child: _DateDropdown<int>(
                            value: _y,
                            hint: '년',
                            items: List.generate(
                              2026 - 1930 + 1,
                              (i) => 2026 - i,
                            ),
                            labelOf: (v) => '$v년',
                            onChanged: (v) {
                              setState(() {
                                _y = v;
                                _clampDay();
                              });
                              unawaited(_recomputePreview());
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 10,
                          child: _DateDropdown<int>(
                            value: _m,
                            hint: '월',
                            items: List.generate(12, (i) => i + 1),
                            labelOf: (v) => '$v월',
                            onChanged: (v) {
                              setState(() {
                                _m = v;
                                _clampDay();
                              });
                              unawaited(_recomputePreview());
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 10,
                          child: _DateDropdown<int>(
                            value: _d,
                            hint: '일',
                            // [음력 30일 고정 버그 수정] 음력 "작은달"(29일)에는
                            // 더 이상 존재하지 않는 30일이 목록에 나타나지 않는다.
                            items: List.generate(_maxDay, (i) => i + 1),
                            labelOf: (v) => '$v일',
                            onChanged: (v) {
                              setState(() => _d = v);
                              unawaited(_recomputePreview());
                            },
                          ),
                        ),
                      ],
                    ),
                    if (_cal == 'lunar' && _leap && !_leapMonthValid)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          _y != null && _m != null
                              ? (LunarCalendarUtil.leapMonthOf(_y!) == 0
                                    ? '$_y년(음력)에는 윤달이 없어요'
                                    : '$_y년(음력)은 윤${LunarCalendarUtil.leapMonthOf(_y!)}월만 윤달이에요')
                              : '윤달 여부를 다시 확인해 주세요',
                          style: const TextStyle(
                            fontFamily: FortunePeriodType.body,
                            fontSize: 12,
                            color: FortunePeriodColors.accent,
                          ),
                        ),
                      ),
                    if (_cal == 'lunar')
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: InkWell(
                          onTap: () {
                            setState(() {
                              _leap = !_leap;
                              _clampDay();
                            });
                            unawaited(_recomputePreview());
                          },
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
                                      ? FortunePeriodColors.glow
                                      : Colors.transparent,
                                  border: Border.all(
                                    color: _leap
                                        ? FortunePeriodColors.glow
                                        : FortunePeriodColors.line,
                                  ),
                                ),
                                child: _leap
                                    ? const Icon(
                                        Icons.check,
                                        size: 13,
                                        color: Colors.white,
                                      )
                                    : null,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '윤달에 태어났어요',
                                style: TextStyle(
                                  fontFamily: FortunePeriodType.body,
                                  fontSize: 13.5,
                                  color: _leap
                                      ? FortunePeriodColors.fg
                                      : FortunePeriodColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: 22),

                    const FortuneFieldLabel(
                      no: '03',
                      label: '태어난 시',
                      hint: '열두 시진',
                    ),
                    GridView.count(
                      crossAxisCount: 4,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 6,
                      crossAxisSpacing: 6,
                      childAspectRatio: 0.95,
                      children: kBirthdayZhiTimes.map((z) {
                        final active = _time == z.zhi;
                        return _SijinCell(
                          zhi: z,
                          active: active,
                          onTap: () {
                            setState(() => _time = z.zhi);
                            unawaited(_recomputePreview());
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () {
                          setState(() => _time = 'unknown');
                          unawaited(_recomputePreview());
                        },
                        style: OutlinedButton.styleFrom(
                          backgroundColor: _time == 'unknown'
                              ? FortunePeriodColors.glow.withValues(alpha: 0.08)
                              : Colors.transparent,
                          side: BorderSide(
                            color: _time == 'unknown'
                                ? FortunePeriodColors.glow
                                : FortunePeriodColors.line,
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          '☾ 태어난 시를 몰라요',
                          style: TextStyle(
                            fontFamily: FortunePeriodType.body,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: _time == 'unknown'
                                ? FortunePeriodColors.glow
                                : FortunePeriodColors.muted,
                          ),
                        ),
                      ),
                    ),
                    if (_time == 'unknown')
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text(
                          '시주를 제외한 여섯 글자로 풀어드려요. 나중에 언제든 고칠 수 있어요.',
                          style: TextStyle(
                            fontFamily: FortunePeriodType.body,
                            fontSize: 12,
                            height: 1.6,
                            color: FortunePeriodColors.muted,
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              if (_error != null) ...[
                const SizedBox(height: 16),
                Text(
                  _error!,
                  style: const TextStyle(
                    fontFamily: FortunePeriodType.ui,
                    fontSize: 13,
                    color: FortunePeriodColors.accent,
                  ),
                ),
              ],

              const SizedBox(height: 24),
              if (_isEdit) ...[
                FortunePrimaryButton(
                  label: '🕯 사주정보 고쳐 담기',
                  loading: _submitting,
                  onPressed: (_formOk && _changed && !_submitting)
                      ? _submit
                      : null,
                ),
                const SizedBox(height: 10),
                FortuneGhostButton(
                  label: '그대로 두기',
                  onPressed: _submitting
                      ? null
                      : () => Navigator.of(context).pop(false),
                ),
              ] else
                FortunePrimaryButton(
                  label: '🕯 사주 담고 운세 펼치기',
                  loading: _submitting,
                  onPressed: (_formOk && !_submitting) ? _submit : null,
                ),
              const SizedBox(height: 12),
              const Text(
                '입력한 정보는 운세 풀이에만 쓰이고\n공유되지 않아요',
                textAlign: TextAlign.center,
                style: FortunePeriodType.noteMono,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DateDropdown<T> extends StatelessWidget {
  const _DateDropdown({
    required this.value,
    required this.hint,
    required this.items,
    required this.labelOf,
    required this.onChanged,
    // ignore: unused_element_parameter
    super.key,
  });

  final T? value;
  final String hint;
  final List<T> items;
  final String Function(T) labelOf;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: FortunePeriodColors.line),
        color: Colors.white,
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          hint: Text(
            hint,
            style: const TextStyle(
              fontFamily: FortunePeriodType.body,
              fontSize: 14,
              color: FortunePeriodColors.muted,
            ),
          ),
          icon: const Icon(
            Icons.keyboard_arrow_down,
            size: 18,
            color: FortunePeriodColors.muted,
          ),
          items: items
              .map(
                (e) => DropdownMenuItem<T>(
                  value: e,
                  child: Text(
                    labelOf(e),
                    style: const TextStyle(
                      fontFamily: FortunePeriodType.body,
                      fontSize: 14,
                      color: FortunePeriodColors.fg,
                    ),
                  ),
                ),
              )
              .toList(),
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      ),
    );
  }
}

class _SijinCell extends StatelessWidget {
  const _SijinCell({
    required this.zhi,
    required this.active,
    required this.onTap,
  });

  final BirthdayZhiTime zhi;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? FortunePeriodColors.glow : Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active ? Colors.transparent : FortunePeriodColors.line,
            ),
            boxShadow: active
                ? [
                    BoxShadow(
                      color: FortunePeriodColors.glow.withValues(alpha: 0.35),
                      blurRadius: 14,
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                zhi.hanja,
                style: TextStyle(
                  fontFamily: FortunePeriodType.serif,
                  fontWeight: FontWeight.w900,
                  fontSize: 17,
                  color: active ? Colors.white : FortunePeriodColors.fg,
                ),
              ),
              Text(
                zhi.label,
                style: TextStyle(
                  fontFamily: FortunePeriodType.body,
                  fontSize: 11,
                  color: active
                      ? Colors.white.withValues(alpha: 0.9)
                      : FortunePeriodColors.fg.withValues(alpha: 0.8),
                ),
              ),
              Text(
                zhi.hint,
                style: TextStyle(
                  fontFamily: FortunePeriodType.mono,
                  fontSize: 8,
                  color: active
                      ? Colors.white.withValues(alpha: 0.75)
                      : FortunePeriodColors.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
