import 'package:flutter/material.dart';

import '../../saju_renewal/widgets/saju_reality_info_section.dart'
    show
        SajuRealityInput,
        kSajuRealityInterestOptions,
        kSajuRealityJobOptions,
        kSajuRealityKidsOptions,
        kSajuRealityLoveOptions,
        kSajuRealityMarriageOptions;
import '../theme/gh_tokens.dart';
import '../theme/gh_typography.dart';
import 'gh_screen.dart' show GHChip;

/// [현실정보 입력 확장 — "정통사주 입력창 하고 귀인지도 궁합지도에도
/// 넣기로 햇잔아"] 궁합지도([GunghapInviteScreen], "보내는 사람 · 나"
/// 카드 화면)에 추가하는 현실정보 입력 섹션. 데이터 모델
/// ([SajuRealityInput], 옵션 상수)은 `saju_renewal` 피처의 것을 그대로
/// 재사용하고(중복 모델 금지), 비주얼만 궁합지도 전용 네이비 톤
/// ([GHColors]/[GHText])으로 새로 그린다 — 궁합지도는 `saju_dark_tokens`
/// (골드/잉크 톤)가 아니라 v4 네이비 디자인 핸드오프를 쓰는 별도 피처이기
/// 때문이다([GHChip] 등 기존 공용 위젯을 그대로 재사용).
///
/// [위치 — "소유자(owner) 본인 정보" 원칙] admin_web
/// `gunghap-reality-fields.ts`의 `buildOwnerRealitySnapshotJson`은
/// 초대장/다이렉트 궁합을 "생성하는 바로 그 시점"에 로그인 회원(=계정
/// 소유자, 파트너가 아님) 본인의 `UserProfile.reality*`를 1회
/// 스냅샷해 둔다. 상대방(게스트) 생년월일을 입력받는
/// [GunghapDirectInputScreen]이 아니라, 소유자 본인의 저장된 프로필을
/// 보여주는 [GunghapInviteScreen]의 "보내는 사람 · 나" 카드 영역에 이
/// 섹션을 둔다.
///
/// [절대 원칙] 이 파일은 UI만 책임진다 — 저장/삭제는 호출부가 기존
/// `AuthProvider.updateProfile(realitySave:, realityMarriage:, ...)`를
/// 그대로 호출해 처리한다(새 API/새 저장소 없음).
class GhRealityInfoSection extends StatelessWidget {
  const GhRealityInfoSection({
    super.key,
    required this.value,
    required this.onChanged,
    required this.saveReality,
    required this.onSaveRealityChanged,
  });

  final SajuRealityInput value;
  final ValueChanged<SajuRealityInput> onChanged;
  final bool saveReality;
  final ValueChanged<bool> onSaveRealityChanged;

  Widget _chipGroup(
    List<String> options,
    String? selected,
    ValueChanged<String?> onSelect,
  ) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((opt) {
        final isSelected = selected == opt;
        return GHChip(
          label: opt,
          active: isSelected,
          onTap: () => onSelect(isSelected ? null : opt),
        );
      }).toList(),
    );
  }

  Widget _multiChipGroup(
    List<String> options,
    List<String> selected,
    ValueChanged<String> onToggle,
  ) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((opt) {
        return GHChip(
          label: opt,
          active: selected.contains(opt),
          onTap: () => onToggle(opt),
        );
      }).toList(),
    );
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8, top: 4),
    child: Text(
      text,
      style: GHText.ui(
        size: 12,
        weight: FontWeight.w700,
        color: GHColors.muted,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: GHColors.card,
        borderRadius: BorderRadius.circular(GHRadius.cardSm),
        border: Border.all(color: GHColors.lineSoft),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('지금의 상황을 알려주시면 더 정확해요', style: GHText.cardTitle(size: 14.5)),
          const SizedBox(height: 4),
          Text(
            '입력하지 않아도 전체 풀이가 모두 만들어져요. 모두 선택 사항이에요.',
            style: GHText.ui(size: 11.5, color: GHColors.gray),
          ),
          _label('결혼 상태'),
          _chipGroup(
            kSajuRealityMarriageOptions,
            value.marriage,
            (v) => onChanged(value.copyWith(marriage: v ?? '')),
          ),
          _label('자녀 여부'),
          _chipGroup(
            kSajuRealityKidsOptions,
            value.kids,
            (v) => onChanged(value.copyWith(kids: v ?? '')),
          ),
          _label('직업 상태'),
          _chipGroup(
            kSajuRealityJobOptions,
            value.job,
            (v) => onChanged(value.copyWith(job: v ?? '')),
          ),
          _label('연애 상태'),
          _chipGroup(
            kSajuRealityLoveOptions,
            value.love,
            (v) => onChanged(value.copyWith(love: v ?? '')),
          ),
          _label('관심 분야 (여러 개 선택 가능)'),
          _multiChipGroup(kSajuRealityInterestOptions, value.interest, (v) {
            final next = List<String>.from(value.interest);
            if (next.contains(v)) {
              next.remove(v);
            } else {
              next.add(v);
            }
            onChanged(value.copyWith(interest: next));
          }),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: GHColors.fieldBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '다음에도 이 정보로 시작하기',
                    style: GHText.ui(
                      size: 12.5,
                      weight: FontWeight.w600,
                      color: GHColors.fg,
                    ),
                  ),
                ),
                Switch(
                  value: saveReality,
                  onChanged: onSaveRealityChanged,
                  activeThumbColor: GHColors.accent,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
