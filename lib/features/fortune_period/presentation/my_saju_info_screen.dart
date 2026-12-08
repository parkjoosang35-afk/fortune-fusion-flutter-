/// [기간별 운세 — 화면 A'] 마이 › 사주정보 확인/수정 진입점.
///
/// `design_handoff_fortune_v4/design_files/saju-my.jsx`의 `MySajuScreen` +
/// `ConfirmEditSheet`를 백자 팔레트로 재현한다. 사주정보가 있으면
/// 정의목록(dl) 형태로 보여주고 "사주정보 고치기" 버튼, 없으면 빈 상태
/// CTA("사주정보 담기")를 보여준다.
///
/// [기존 메뉴 보존 원칙] 이 화면은 마이페이지의 새 진입점(메뉴 1개 추가)
/// 으로만 연결되며, 기존 마이페이지의 다른 항목/레이아웃은 변경하지
/// 않는다.
///
/// [사주 정보창 통일 — 2026-12] "오늘의 운세가 이 사주로 풀려요"라는
/// 안내 문구 아래 실제 8자(년/월/일/시)가 보이지 않던 것을, 정통사주와
/// 동일한 공용 정보창([SajuPillarGrid], 한글 표기)으로 보강한다. 계산은
/// [SajuVisualAdapter.buildViaPythonEngine](정통사주 리뉴얼이 쓰는 동일
/// Python 엔진 경유)을 그대로 재사용하며, 이 화면이 새 계산 로직을 추가
/// 하지 않는다 — [BirthInfoScreenV3]/[SajuInputScreen]과 동일한 패턴.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../auth/application/auth_provider.dart';
import '../../home/domain/manseryeok/jeontong_python_engine_gateway.dart';
import '../../home/domain/user_profile_to_jeontong_adapter.dart';
import '../../saju_renewal/data/saju_visual_adapter.dart';
import '../../saju_renewal/widgets/saju_visual_widgets.dart';
import '../domain/fortune_saju_profile.dart';
import '../theme/fortune_period_theme.dart';
import '../widgets/fortune_common_widgets.dart';
import '../widgets/fortune_seal.dart';
import 'saju_input_screen.dart';
import '../../../theme/app_background.dart';

class MySajuInfoScreen extends StatefulWidget {
  const MySajuInfoScreen({super.key});

  @override
  State<MySajuInfoScreen> createState() => _MySajuInfoScreenState();
}

class _MySajuInfoScreenState extends State<MySajuInfoScreen> {
  SajuVisualProfile? _preview;
  String? _previewForUserKey;

  /// 사용자의 생년월일시가 바뀌었을 때만 재계산하도록 쓰는 캐시 키.
  String _userKeyOf(dynamic user) =>
      '${user?.birthDate}|${user?.birthTime}|${user?.isLunar}|'
      '${user?.isLeapMonth}|${user?.birthTimeUnknown}|${user?.gender}';

  Future<void> _ensurePreview(dynamic user) async {
    final key = _userKeyOf(user);
    if (key == _previewForUserKey) return;
    _previewForUserKey = key;
    final jeontongInput = user == null ? null : userModelToJeontongInput(user);
    if (jeontongInput == null) {
      if (mounted) setState(() => _preview = null);
      return;
    }
    try {
      final kst = jeontongInput.birthDateTimeUtc.add(const Duration(hours: 9));
      final computed = await SajuVisualAdapter.buildViaPythonEngine(
        gateway: const DefaultJeontongPythonEngineGateway(),
        kst: kst,
        gender: jeontongInput.gender == 'F' ? 'female' : 'male',
        isLunar: jeontongInput.isLunar,
        isLeapMonth: jeontongInput.effectiveIsLeapMonth,
        timeUnknown: jeontongInput.birthTimeUnknown,
        referenceDate: DateTime.now(),
      );
      if (!mounted) return;
      setState(() => _preview = computed);
    } catch (e) {
      debugPrint('[MySajuInfoScreen] [_ensurePreview] 실패 -> $e');
      if (mounted) setState(() => _preview = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;
    final hasSaju = isFortuneSajuComplete(user);
    if (hasSaju && user != null) {
      unawaited(_ensurePreview(user));
    }

    return Scaffold(
      backgroundColor: AppBackground.base,
      appBar: AppBar(
        backgroundColor: FortunePeriodColors.bg1,
        elevation: 0,
        foregroundColor: FortunePeriodColors.fg,
        title: const Text(
          '나의 사주정보',
          style: TextStyle(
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
              const Text('MY · 命', style: FortunePeriodType.mono10),
              const SizedBox(height: 10),
              const Text(
                '나의 사주정보',
                style: TextStyle(
                  fontFamily: FortunePeriodType.serif,
                  fontWeight: FontWeight.w900,
                  fontSize: 24,
                  height: 1.3,
                  color: FortunePeriodColors.fg,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                '오늘의 운세가\n이 사주로 풀려요',
                style: TextStyle(
                  fontFamily: FortunePeriodType.body,
                  fontSize: 13.5,
                  height: 1.7,
                  color: FortunePeriodColors.muted,
                ),
              ),
              const SizedBox(height: 22),

              if (hasSaju && user != null)
                FortuneCard(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 18),
                  child: Column(
                    children: [
                      _dlRow('생년월일', _formatDate(user.birthDate)),
                      _dlRow(
                        '양력 · 음력',
                        user.isLunar
                            ? '음력${user.isLeapMonth ? ' · 윤달' : ' · 평달'}'
                            : '양력',
                      ),
                      _dlRow(
                        '태어난 시',
                        user.birthTimeUnknown
                            ? '모름'
                            : _timeDisplay(user.birthTime),
                        isLast: false,
                      ),
                      _dlRow(
                        '성별',
                        user.gender == 'female' ? '여성' : '남성',
                        isLast: true,
                      ),
                      // [사주 정보창 통일 — 2026-12] 정통사주 공용 정보창.
                      // _preview는 Python 엔진 비동기 호출 결과라 첫 프레임엔
                      // null일 수 있다 — 계산되는 즉시 자연스럽게 나타난다.
                      if (_preview != null) ...[
                        const SizedBox(height: 16),
                        Center(
                          child: SajuPillarGrid(
                            pillars: _preview!.pillars,
                            cell: 52,
                            gap: 8,
                            reveal: 8,
                            useHangul: true,
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      FortuneSecondaryButton(
                        label: '사주정보 고치기',
                        onPressed: () => _goEdit(context),
                      ),
                    ],
                  ),
                )
              else
                FortuneCard(
                  child: Column(
                    children: [
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          '아직 사주정보가 담기지 않았어요',
                          style: TextStyle(
                            fontFamily: FortunePeriodType.body,
                            fontSize: 14,
                            color: FortunePeriodColors.muted,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      FortunePrimaryButton(
                        label: '🕯 사주정보 담기',
                        onPressed: () => _goEdit(context),
                      ),
                    ],
                  ),
                ),

              const SizedBox(height: 18),
              const Text(
                '사주정보를 고치면 이전에 풀이된 운세는 지워지고\n새 사주 기준으로 다시 풀어드려요',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: FortunePeriodType.body,
                  fontSize: 12.5,
                  height: 1.7,
                  color: FortunePeriodColors.muted,
                ),
              ),

              if (hasSaju) ...[
                const SizedBox(height: 18),
                FortuneGhostButton(
                  label: '☾ 오늘의 운세 보러 가기',
                  onPressed: () =>
                      Navigator.of(context).pushNamed('/fortune-period'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _goEdit(BuildContext context) async {
    final user = context.read<AuthProvider>().currentUser;
    final hasSaju = isFortuneSajuComplete(user);
    if (hasSaju) {
      final confirmed = await showFortuneConfirmEditSheet(context);
      if (confirmed != true || !context.mounted) return;
    }
    if (!context.mounted) return;
    // [버그 수정 — 2026-11 Screen A 실동작 검증 중 발견] hasSaju가
    // false(최초 등록)일 때도 항상 mode: edit로 열려, SajuInputScreen의
    // "FIRST VISIT" 타이틀/policy-note 대신 edit 모드 UI(변경분만 활성화되는
    // 저장 버튼 등)가 떠버리는 결함이 있었다. hasSaju 여부에 따라
    // first/edit 모드를 정확히 분기한다.
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SajuInputScreen(
          mode: hasSaju ? SajuInputMode.edit : SajuInputMode.first,
        ),
      ),
    );
  }

  Widget _dlRow(String label, String value, {bool isLast = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 13),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: isLast ? Colors.transparent : FortunePeriodColors.line,
          ),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: FortunePeriodType.dt),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: FortunePeriodType.dd,
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(String? birthDate) {
    if (birthDate == null || birthDate.isEmpty) return '';
    final parts = birthDate.split('-');
    if (parts.length != 3) return birthDate;
    return '${parts[0]}. ${parts[1]}. ${parts[2]}';
  }

  String _timeDisplay(String? birthTime) {
    final zhi = zhiTimeForBirthTime(birthTime);
    if (zhi == null) return '모름';
    return '${zhi.hanja} ${zhi.label} (${zhi.hint})';
  }
}

/// `ConfirmEditSheet` — 사주정보를 고치면 기존 운세가 지워진다는 확인
/// 바텀시트. 확인 시 true, 취소 시 false/null을 반환한다.
Future<bool?> showFortuneConfirmEditSheet(BuildContext context) {
  return showModalBottomSheet<bool>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (sheetContext) {
      return SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 26),
          decoration: const BoxDecoration(
            color: FortunePeriodColors.bg1,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: FortunePeriodColors.line,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const FortuneSeal(text: '改', size: 40),
              const SizedBox(height: 16),
              const Text(
                '사주정보를\n고쳐 담을까요',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: FortunePeriodType.serif,
                  fontWeight: FontWeight.w700,
                  fontSize: 19,
                  height: 1.45,
                  color: FortunePeriodColors.fg,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                '지금까지 풀이된 운세는 지워지고\n새 사주로 오늘의 운세를 다시 풀어요',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: FortunePeriodType.body,
                  fontSize: 13.5,
                  height: 1.75,
                  color: FortunePeriodColors.muted,
                ),
              ),
              const SizedBox(height: 20),
              FortunePrimaryButton(
                label: '고쳐 담기',
                onPressed: () => Navigator.of(sheetContext).pop(true),
              ),
              const SizedBox(height: 10),
              FortuneGhostButton(
                label: '다시 살펴볼게요',
                onPressed: () => Navigator.of(sheetContext).pop(false),
              ),
            ],
          ),
        ),
      );
    },
  );
}
