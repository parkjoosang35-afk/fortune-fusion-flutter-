import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../auth/application/auth_provider.dart';
import '../../application/premium_saju_state.dart';
import '../premium_saju_flow.dart';
import '../premium_saju_theme.dart';
import '../widgets/premium_saju_screen_scaffold.dart';
import '../widgets/premium_saju_widgets.dart';
import 'premium_saju_confirm_screen.dart';

/// README §5 "04 현실정보 입력 (모두 선택 사항)" — `app3-screens.jsx` 대응
/// 화면 1:1 포팅.
///
/// 모든 입력은 선택 사항이며, [PremiumSajuState.reality]에 저장된다(앱을
/// 벗어나지 않는 한 화면을 오가도 값이 유지된다). 단일 선택 칩은 "한 번 더
/// 누르면 해제"(같은 값을 다시 누르면 null로 토글), 관심 분야만 다중 선택.
///
/// [QA 수정] 상단 바 제목이 'STEP 2 / 3 · 현실정보'로 영문 모노 라벨을
/// 포함하고 있었다 — README §3-1이 명시적으로 금지한 'STEP 1 / 3' 형식의
/// 라벨과 동일한 위반이었다. 02/05와 같은 패턴으로 한글 제목만 남겼다.
///
/// [정통종합사주 04 현실정보 "저장" 토글 — Stage 2] 서버(UserProfile)에
/// 이전에 저장해 둔 현실정보가 있으면 최초 진입 시 자동으로 불러와 입력값을
/// 미리 채우고(세션당 1회만) "이전에 저장한 정보를 불러왔어요" 안내를
/// 보여준다. 하단에는 "다음에도 이 정보로 시작하기" 스위치를 추가해
/// 다음 신청부터 자동으로 불러올지 회원이 직접 정할 수 있게 한다 — 켜져
/// 있으면 "다음"을 누를 때 현재 입력값을 서버에 저장하고, 꺼져 있는데
/// 서버에 이미 저장된 값이 있으면 그 값을 지운다(저장 안 함으로 전환).
class PremiumSajuRealityScreen extends StatefulWidget {
  const PremiumSajuRealityScreen({super.key});

  @override
  State<PremiumSajuRealityScreen> createState() =>
      _PremiumSajuRealityScreenState();
}

class _PremiumSajuRealityScreenState extends State<PremiumSajuRealityScreen> {
  late TextEditingController _questionController;
  bool _savingReality = false;

  static const _marriageOptions = ['미혼', '기혼', '별거 중', '이혼', '사별', '재혼', '비공개'];
  static const _kidsOptions = ['있음', '없음', '비공개'];
  static const _jobOptions = ['직장인', '사업자', '프리랜서', '무직', '은퇴', '기타'];
  static const _loveOptions = ['솔로', '연애 중', '결혼생활 중', '비공개'];
  static const _interestOptions = ['재물', '사업', '직업', '결혼', '가족', '건강', '평생운'];

  @override
  void initState() {
    super.initState();
    final state = context.read<PremiumSajuState>();

    // [Stage 2 — 자동 불러오기] 이번 신청 세션에서 아직 입력값이 전혀
    // 없고(= 04 화면 최초 진입), 아직 "복원 안내"를 보여준 적이 없으며,
    // 서버에 저장된 현실정보가 있을 때만 1회 자동으로 채워 넣는다. 이미
    // 뭔가 입력된 상태(화면을 벗어났다 05에서 뒤로 돌아온 경우 등)에서는
    // 사용자가 직접 고친 값을 덮어쓰지 않는다.
    final user = context.read<AuthProvider>().currentUser;
    final isFirstVisit = state.reality.isEmpty && !state.realityRestorePrompted;
    if (isFirstVisit && user != null && user.hasSavedReality) {
      state.setReality(
        PremiumSajuRealityInfo(
          marriage: user.realityMarriage,
          kids: user.realityKids,
          job: user.realityJob,
          love: user.realityLove,
          interest: user.realityInterest,
        ),
      );
      state.setSaveReality(true);
      state.markRealityRestorePrompted();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('이전에 저장한 정보를 불러왔어요.')));
      });
    } else {
      state.markRealityRestorePrompted();
    }

    _questionController = TextEditingController(text: state.reality.question);
  }

  @override
  void dispose() {
    _questionController.dispose();
    super.dispose();
  }

  void _updateReality(
    PremiumSajuRealityInfo Function(PremiumSajuRealityInfo) update,
  ) {
    final state = context.read<PremiumSajuState>();
    state.setReality(update(state.reality));
  }

  /// [Stage 2] "다음" 탭 시 저장 토글 상태에 맞춰 서버 보관값을
  /// 갱신한다. 토글이 꺼져 있고 서버에도 저장된 값이 없으면 네트워크
  /// 호출 자체를 생략한다(불필요한 PATCH 방지).
  Future<void> _syncSavedRealityThenGoNext() async {
    final state = context.read<PremiumSajuState>();
    final authProvider = context.read<AuthProvider>();
    final user = authProvider.currentUser;
    final shouldSave = state.saveReality;
    final needsClear = !shouldSave && (user?.hasSavedReality ?? false);

    if (shouldSave || needsClear) {
      setState(() => _savingReality = true);
      final reality = state.reality;
      await authProvider.updateProfile(
        realitySave: shouldSave,
        realityMarriage: reality.marriage,
        realityKids: reality.kids,
        realityJob: reality.job,
        realityLove: reality.love,
        realityInterest: reality.interest,
      );
      if (!mounted) return;
      setState(() => _savingReality = false);
      // 저장 실패는 조용히 넘어간다(신청 자체는 서버 저장 성공 여부와
      // 무관하게 계속 진행 — README §5 04는 "모두 선택 사항"이므로 저장
      // 실패가 신청 흐름을 막아서는 안 된다).
    }
    if (!mounted) return;
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const PremiumSajuConfirmScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final premiumState = context.watch<PremiumSajuState>();
    final reality = premiumState.reality;
    final saveReality = premiumState.saveReality;

    return PremiumSajuScreenScaffold(
      screenId: PremiumSajuScreenId.reality,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: SajuHeaderBar(title: '현실정보'),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SajuScreenTitle('지금의 상황을\n알려 주시면 더 정확해요'),
                  const SizedBox(height: 8),
                  SajuBodyText(
                    '입력하지 않아도 전체 풀이가 모두 만들어져요. '
                    '정보가 없는 항목은 조건부로 해석해요.',
                  ),
                  const SajuSectionLabel(text: '결혼 상태'),
                  _ChipGroup(
                    options: _marriageOptions,
                    selected: reality.marriage,
                    onSelect: (v) =>
                        _updateReality((r) => r.copyWith(marriage: v ?? '')),
                  ),
                  const SajuSectionLabel(text: '자녀 여부'),
                  _ChipGroup(
                    options: _kidsOptions,
                    selected: reality.kids,
                    onSelect: (v) =>
                        _updateReality((r) => r.copyWith(kids: v ?? '')),
                  ),
                  const SajuSectionLabel(text: '직업 상태'),
                  _ChipGroup(
                    options: _jobOptions,
                    selected: reality.job,
                    onSelect: (v) =>
                        _updateReality((r) => r.copyWith(job: v ?? '')),
                  ),
                  const SajuSectionLabel(text: '연애 상태'),
                  _ChipGroup(
                    options: _loveOptions,
                    selected: reality.love,
                    onSelect: (v) =>
                        _updateReality((r) => r.copyWith(love: v ?? '')),
                  ),
                  const SajuSectionLabel(text: '관심 분야 (여러 개 선택 가능)'),
                  _MultiChipGroup(
                    options: _interestOptions,
                    selected: reality.interest,
                    onToggle: (v) => _updateReality((r) {
                      final next = List<String>.from(r.interest);
                      if (next.contains(v)) {
                        next.remove(v);
                      } else {
                        next.add(v);
                      }
                      return r.copyWith(interest: next);
                    }),
                  ),
                  const SajuSectionLabel(text: '지금 가장 궁금한 것'),
                  _QuestionField(
                    controller: _questionController,
                    onChanged: (v) =>
                        _updateReality((r) => r.copyWith(question: v)),
                  ),
                  const SizedBox(height: 14),
                  SajuBodyText(
                    '입력하신 정보는 해석의 방향을 맞추는 데만 쓰이며, '
                    '사주만으로 실제 결혼 · 자녀 여부를 판단하지 않아요.',
                    fontSize: 12.5,
                  ),
                  const SizedBox(height: 14),
                  _SaveRealityRow(
                    value: saveReality,
                    onChanged: (v) =>
                        context.read<PremiumSajuState>().setSaveReality(v),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: GoldButton(
              label: '다음',
              busy: _savingReality,
              onPressed: _savingReality ? null : _syncSavedRealityThenGoNext,
            ),
          ),
        ],
      ),
    );
  }
}

/// [Stage 2] "다음에도 이 정보로 시작하기" 스위치 행 — 설정 화면의
/// `_NotificationPrefRow`와 동일한 레이아웃 관례(제목 + 우측 Switch)를
/// 따르되, 이 화면의 카드/보더 톤에 맞춘다.
class _SaveRealityRow extends StatelessWidget {
  const _SaveRealityRow({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = PremiumSajuTheme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(PremiumSajuTokens.radiusCard),
        border: Border.all(color: colors.cardBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '다음에도 이 정보로 시작하기',
              style: TextStyle(
                fontFamily: PremiumSajuTokens.fontUi,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: colors.ivory,
              ),
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: colors.gold,
          ),
        ],
      ),
    );
  }
}

/// 단일 선택 칩 그룹 — 선택된 값을 다시 누르면 해제(null)된다.
class _ChipGroup extends StatelessWidget {
  const _ChipGroup({
    required this.options,
    required this.selected,
    required this.onSelect,
  });

  final List<String> options;
  final String? selected;
  final ValueChanged<String?> onSelect;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((opt) {
        final isSelected = selected == opt;
        return SajuChoiceChip(
          label: opt,
          selected: isSelected,
          onTap: () => onSelect(isSelected ? null : opt),
        );
      }).toList(),
    );
  }
}

/// 다중 선택 칩 그룹(관심 분야 전용).
class _MultiChipGroup extends StatelessWidget {
  const _MultiChipGroup({
    required this.options,
    required this.selected,
    required this.onToggle,
  });

  final List<String> options;
  final List<String> selected;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((opt) {
        return SajuChoiceChip(
          label: opt,
          selected: selected.contains(opt),
          onTap: () => onToggle(opt),
        );
      }).toList(),
    );
  }
}

class _QuestionField extends StatelessWidget {
  const _QuestionField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = PremiumSajuTheme.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 92),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(PremiumSajuTokens.radiusCard),
        border: Border.all(color: colors.cardBorder),
      ),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        maxLength: 500,
        maxLines: null,
        minLines: 3,
        style: TextStyle(
          fontFamily: PremiumSajuTokens.fontUi,
          fontSize: 14,
          color: colors.ivory,
        ),
        decoration: InputDecoration(
          isDense: true,
          border: InputBorder.none,
          counterStyle: TextStyle(color: colors.ivory2, fontSize: 11),
          hintText: '예) 사업을 계속해야 할지 궁금합니다.',
          hintStyle: TextStyle(
            fontFamily: PremiumSajuTokens.fontUi,
            fontSize: 14,
            color: colors.ivory2,
          ),
        ),
      ),
    );
  }
}
