import 'package:flutter/material.dart';

import '../../intro/presentation/intro_palette.dart';
import '../theme/saju_dark_tokens.dart';
import 'saju_base_widgets.dart';

/// [사주 입력창 통일 — 2026-12, 현실정보 확장] "정통종합사주에 잇는 건
/// 알아 근데 요걸 정통사주 입력창 하고 귀인지도 궁합지도에도 넣기로
/// 햇잔아" — 지금까지 [PremiumSajuRealityScreen](정통종합사주 04 화면)
/// 에만 있던 "현실정보"(결혼 상태/자녀 여부/직업 상태/연애 상태/관심
/// 분야) 입력 UI를 정통사주 입력창([BirthInputScreen])과
/// 귀인지도([GuinjiInputScreen])에도 동일하게 이식하기 위한 공용
/// 모델/위젯 모음이다.
///
/// [데이터 계약 재사용 — 새 저장소를 만들지 않음] 값은 전부
/// `UserProfile.reality*`(5개 컬럼, premium_saju가 이미 쓰고 있는 것과
/// 완전히 동일한 컬럼)를 그대로 읽고 쓴다.
/// [AuthProvider.updateProfile]의 `realitySave`/`realityMarriage`/
/// `realityKids`/`realityJob`/`realityLove`/`realityInterest` 파라미터
/// 계약도 100% 동일하게 그대로 재사용한다 — 새 API/새 백엔드 로직이
/// 전혀 필요 없다(admin_web의 topic-reality-fields.ts/
/// gunghap-reality-fields.ts는 이미 이 컬럼을 직접 읽으므로, Flutter
/// 쪽에 입력 UI만 추가하면 자동으로 saju-renewal/gunghap 양쪽 해석에도
/// 반영된다).
///
/// [절대 원칙] 이 파일은 UI만 책임진다 — 사주 계산 엔진, 서버 제출 로직,
/// 각 화면 고유의 비즈니스 규칙(로그인 게이트/수정 모드 등)은 전혀
/// 건드리지 않는다. 호출부(각 화면의 `State`)가 이 위젯이 들고 있는
/// 값을 자신의 로컬 state(`_gender`/`_isLunar`와 동일한 패턴)로 보관하고,
/// 기존 `AuthProvider.updateProfile(...)` 호출에 그대로 얹어 보낸다.
class SajuRealityInput {
  const SajuRealityInput({
    this.marriage,
    this.kids,
    this.job,
    this.love,
    this.interest = const [],
  });

  /// 결혼 상태(미혼 · 기혼 · 별거 중 · 이혼 · 사별 · 재혼 · 비공개).
  final String? marriage;

  /// 자녀 여부(있음 · 없음 · 비공개).
  final String? kids;

  /// 직업 상태(직장인 · 사업자 · 프리랜서 · 무직 · 은퇴 · 기타).
  final String? job;

  /// 연애 상태(솔로 · 연애 중 · 결혼생활 중 · 비공개).
  final String? love;

  /// 관심 분야 — 여러 개 선택 가능.
  final List<String> interest;

  bool get isEmpty =>
      (marriage == null || marriage!.isEmpty) &&
      (kids == null || kids!.isEmpty) &&
      (job == null || job!.isEmpty) &&
      (love == null || love!.isEmpty) &&
      interest.isEmpty;

  SajuRealityInput copyWith({
    String? marriage,
    String? kids,
    String? job,
    String? love,
    List<String>? interest,
  }) {
    return SajuRealityInput(
      marriage: marriage ?? this.marriage,
      kids: kids ?? this.kids,
      job: job ?? this.job,
      love: love ?? this.love,
      interest: interest ?? this.interest,
    );
  }
}

const List<String> kSajuRealityMarriageOptions = [
  '미혼',
  '기혼',
  '별거 중',
  '이혼',
  '사별',
  '재혼',
  '비공개',
];
const List<String> kSajuRealityKidsOptions = ['있음', '없음', '비공개'];
const List<String> kSajuRealityJobOptions = [
  '직장인',
  '사업자',
  '프리랜서',
  '무직',
  '은퇴',
  '기타',
];
const List<String> kSajuRealityLoveOptions = ['솔로', '연애 중', '결혼생활 중', '비공개'];
const List<String> kSajuRealityInterestOptions = [
  '재물',
  '사업',
  '직업',
  '결혼',
  '가족',
  '건강',
  '평생운',
];

/// 단일 칩(다크골드 톤) — premium_saju의 `SajuChoiceChip`과 동일한
/// 역할이지만, 이 화면군의 `saju_dark_tokens.dart` 톤(SajuGold/SajuText)
/// 으로 새로 그린다(PremiumSajuTheme는 premium_saju 피처 전용이라 여기서
/// 재사용할 수 없음).
class SajuRealityChip extends StatelessWidget {
  const SajuRealityChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.moon = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool moon;

  @override
  Widget build(BuildContext context) {
    final goldColor = moon ? IntroPalette.primary : SajuGold.g300;
    final borderColor = moon ? IntroPalette.cardBorder : SajuText.line;
    final idleBg = moon
        ? IntroPalette.primaryLight
        : SajuText.fg.withValues(alpha: 0.02);
    final selectedBg = moon
        ? IntroPalette.primary.withValues(alpha: 0.18)
        : SajuText.fg.withValues(alpha: 0.12);
    final mutedColor = moon ? IntroPalette.textSecondary : SajuText.muted;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          color: selected ? selectedBg : idleBg,
          border: Border.all(color: selected ? goldColor : borderColor),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: moon ? 'Pretendard' : SajuType.ui,
            fontSize: 13,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? goldColor : mutedColor,
          ),
        ),
      ),
    );
  }
}

/// 단일 선택 칩 그룹 — 선택된 값을 다시 누르면 해제(null)된다
/// (premium_saju `_ChipGroup`과 동일한 상호작용).
class SajuRealityChipGroup extends StatelessWidget {
  const SajuRealityChipGroup({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelect,
    this.moon = false,
  });

  final List<String> options;
  final String? selected;
  final ValueChanged<String?> onSelect;
  final bool moon;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((opt) {
        final isSelected = selected == opt;
        return SajuRealityChip(
          label: opt,
          selected: isSelected,
          moon: moon,
          onTap: () => onSelect(isSelected ? null : opt),
        );
      }).toList(),
    );
  }
}

/// 다중 선택 칩 그룹(관심 분야 전용).
class SajuRealityMultiChipGroup extends StatelessWidget {
  const SajuRealityMultiChipGroup({
    super.key,
    required this.options,
    required this.selected,
    required this.onToggle,
    this.moon = false,
  });

  final List<String> options;
  final List<String> selected;
  final ValueChanged<String> onToggle;
  final bool moon;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((opt) {
        return SajuRealityChip(
          label: opt,
          selected: selected.contains(opt),
          moon: moon,
          onTap: () => onToggle(opt),
        );
      }).toList(),
    );
  }
}

/// "다음에도 이 정보로 시작하기" 저장 토글 — premium_saju
/// `_SaveRealityRow`와 동일한 의미, 다크골드 톤으로 재구성.
class SajuRealitySaveToggleRow extends StatelessWidget {
  const SajuRealitySaveToggleRow({
    super.key,
    required this.value,
    required this.onChanged,
    this.moon = false,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final bool moon;

  @override
  Widget build(BuildContext context) {
    final borderColor = moon ? IntroPalette.cardBorder : SajuText.line;
    final textColor = moon ? IntroPalette.textPrimary : SajuText.fg2;
    final activeColor = moon ? IntroPalette.primary : SajuGold.g300;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
        color: moon
            ? IntroPalette.primaryLight
            : SajuText.fg.withValues(alpha: 0.02),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '다음에도 이 정보로 시작하기',
              style: TextStyle(
                fontFamily: moon ? 'Pretendard' : SajuType.ui,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: activeColor,
          ),
        ],
      ),
    );
  }
}

/// [사주 입력창 통일 — 현실정보 섹션] [BirthInputScreen]/
/// [GuinjiInputScreen] 양쪽에서 동일하게 쓰는 "현실정보(모두 선택 사항)"
/// 블록. 호출부가 값/콜백을 전달하고, 이 위젯은 순수하게 UI만 그린다 —
/// 상태 보관은 호출부 `StatefulWidget`이 책임진다(`_gender`/`_isLunar`와
/// 동일한 로컬 state 패턴, 별도 Provider 없음).
class SajuRealityInfoSection extends StatelessWidget {
  const SajuRealityInfoSection({
    super.key,
    required this.value,
    required this.onChanged,
    required this.saveReality,
    required this.onSaveRealityChanged,
    this.moon = false,
  });

  final SajuRealityInput value;
  final ValueChanged<SajuRealityInput> onChanged;
  final bool saveReality;
  final ValueChanged<bool> onSaveRealityChanged;
  final bool moon;

  @override
  Widget build(BuildContext context) {
    final titleColor = moon ? IntroPalette.textPrimary : SajuGold.g100;
    final bodyColor = moon ? IntroPalette.textSecondary : SajuText.muted;
    final lineColor = moon ? IntroPalette.cardBorder : SajuText.line;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        Container(width: double.infinity, height: 1, color: lineColor),
        const SizedBox(height: 18),
        Text(
          '지금의 상황을 알려주시면 더 정확해요',
          style: TextStyle(
            fontFamily: moon ? 'Pretendard' : SajuType.ui,
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: titleColor,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '입력하지 않아도 전체 풀이가 모두 만들어져요. 모두 선택 사항이에요.',
          style: TextStyle(
            fontFamily: moon ? 'Pretendard' : SajuType.ui,
            fontSize: 12,
            color: bodyColor,
          ),
        ),
        const SizedBox(height: 14),
        SajuFieldLabel(
          label: '결혼 상태',
          done: value.marriage?.isNotEmpty ?? false,
          moon: moon,
        ),
        SajuRealityChipGroup(
          options: kSajuRealityMarriageOptions,
          selected: value.marriage,
          moon: moon,
          onSelect: (v) => onChanged(value.copyWith(marriage: v ?? '')),
        ),
        const SizedBox(height: 12),
        SajuFieldLabel(
          label: '자녀 여부',
          done: value.kids?.isNotEmpty ?? false,
          moon: moon,
        ),
        SajuRealityChipGroup(
          options: kSajuRealityKidsOptions,
          selected: value.kids,
          moon: moon,
          onSelect: (v) => onChanged(value.copyWith(kids: v ?? '')),
        ),
        const SizedBox(height: 12),
        SajuFieldLabel(
          label: '직업 상태',
          done: value.job?.isNotEmpty ?? false,
          moon: moon,
        ),
        SajuRealityChipGroup(
          options: kSajuRealityJobOptions,
          selected: value.job,
          moon: moon,
          onSelect: (v) => onChanged(value.copyWith(job: v ?? '')),
        ),
        const SizedBox(height: 12),
        SajuFieldLabel(
          label: '연애 상태',
          done: value.love?.isNotEmpty ?? false,
          moon: moon,
        ),
        SajuRealityChipGroup(
          options: kSajuRealityLoveOptions,
          selected: value.love,
          moon: moon,
          onSelect: (v) => onChanged(value.copyWith(love: v ?? '')),
        ),
        const SizedBox(height: 12),
        SajuFieldLabel(
          label: '관심 분야 (여러 개 선택 가능)',
          done: value.interest.isNotEmpty,
          moon: moon,
        ),
        SajuRealityMultiChipGroup(
          options: kSajuRealityInterestOptions,
          selected: value.interest,
          moon: moon,
          onToggle: (v) {
            final next = List<String>.from(value.interest);
            if (next.contains(v)) {
              next.remove(v);
            } else {
              next.add(v);
            }
            onChanged(value.copyWith(interest: next));
          },
        ),
        const SizedBox(height: 14),
        SajuRealitySaveToggleRow(
          value: saveReality,
          onChanged: onSaveRealityChanged,
          moon: moon,
        ),
      ],
    );
  }
}
