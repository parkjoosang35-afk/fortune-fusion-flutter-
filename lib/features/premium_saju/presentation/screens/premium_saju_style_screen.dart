import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../application/premium_saju_state.dart';
import '../premium_saju_flow.dart';
import '../premium_saju_theme.dart';
import '../widgets/mini_cover.dart';
import '../widgets/premium_saju_screen_scaffold.dart';
import '../widgets/premium_saju_widgets.dart';
import 'premium_saju_progress_screen.dart';
import 'premium_saju_restyle_wait_screen.dart';

/// README §5 "06h 리포트 꾸미기 (색상 선택)" — 13c "다른 색으로 다시 받기"도
/// 동일 화면을 재사용한다([isRestyle]로 안내 문구만 달리한다).
class PremiumSajuStyleScreen extends StatelessWidget {
  const PremiumSajuStyleScreen({super.key, this.isRestyle = false});

  final bool isRestyle;

  @override
  Widget build(BuildContext context) {
    return PremiumSajuScreenScaffold(
      screenId: isRestyle
          ? PremiumSajuScreenId.restyle
          : PremiumSajuScreenId.style,
      child: Builder(
        builder: (context) {
          final colors = PremiumSajuTheme.of(context);
          final premiumState = context.watch<PremiumSajuState>();
          final selected = premiumState.reportTheme;

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: SajuHeaderBar(
                  title: isRestyle ? '다른 색으로 다시 받기' : '리포트 꾸미기',
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SajuScreenTitle(
                        isRestyle
                            ? '다른 색으로\n다시 받아 볼까요'
                            : '나의 풀이서를\n어떤 색으로 엮을까요',
                      ),
                      const SizedBox(height: 8),
                      SajuBodyText(
                        isRestyle
                            ? '내용은 그대로, 색만 바꿔 새로 엮어 드려요. '
                                  '추가 결제는 없어요.'
                            : '고른 색은 앱 화면과 내려받는 PDF에 똑같이 적용돼요.',
                      ),
                      const SizedBox(height: 16),
                      Center(
                        child: Theme(
                          data: PremiumSajuTheme.build(selected),
                          child: MiniCover(
                            name: '',
                            width: 140,
                          ),
                        ),
                      ),
                      const SajuSectionLabel(text: '풀이서 색상'),
                      _ThemeGrid(
                        selected: selected,
                        onSelect: (id) => premiumState.setReportTheme(id),
                      ),
                      const SizedBox(height: 12),
                      _AppThemeToggle(),
                      const SizedBox(height: 16),
                      SajuBodyText(
                        '나중에 보관함에서 언제든 다른 색으로 다시 받을 수 있어요.',
                        fontSize: 12.5,
                        color: colors.ivory2,
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: Column(
                  children: [
                    GoldButton(
                      label: isRestyle ? '이 색으로 다시 엮기' : '이 색으로 만들기 시작',
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => isRestyle
                                ? const PremiumSajuRestyleWaitScreen()
                                : const PremiumSajuProgressScreen(),
                          ),
                        );
                      },
                    ),
                    if (!isRestyle) ...[
                      const SizedBox(height: 8),
                      GhostButton(
                        label: '기본 색으로 바로 받기',
                        onPressed: () {
                          premiumState.setReportTheme(
                            PremiumSajuThemeId.sintong,
                          );
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const PremiumSajuProgressScreen(),
                            ),
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ThemeGrid extends StatelessWidget {
  const _ThemeGrid({required this.selected, required this.onSelect});

  final PremiumSajuThemeId selected;
  final ValueChanged<PremiumSajuThemeId> onSelect;

  @override
  Widget build(BuildContext context) {
    // README "2칸씩 배열, 마지막 '먹과 금'은 넓은 칸".
    const ids = PremiumSajuThemeId.values;
    final pairs = <List<PremiumSajuThemeId>>[];
    for (var i = 0; i < ids.length - 1; i += 2) {
      pairs.add([ids[i], if (i + 1 < ids.length - 1) ids[i + 1]]);
    }
    return Column(
      children: [
        for (final pair in pairs) ...[
          Row(
            children: [
              Expanded(
                child: _ThemeCard(
                  id: pair[0],
                  selected: pair[0] == selected,
                  onTap: () => onSelect(pair[0]),
                ),
              ),
              if (pair.length > 1) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: _ThemeCard(
                    id: pair[1],
                    selected: pair[1] == selected,
                    onTap: () => onSelect(pair[1]),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
        ],
        _ThemeCard(
          id: PremiumSajuThemeId.ink,
          selected: PremiumSajuThemeId.ink == selected,
          onTap: () => onSelect(PremiumSajuThemeId.ink),
          wide: true,
        ),
      ],
    );
  }
}

class _ThemeCard extends StatelessWidget {
  const _ThemeCard({
    required this.id,
    required this.selected,
    required this.onTap,
    this.wide = false,
  });

  final PremiumSajuThemeId id;
  final bool selected;
  final VoidCallback onTap;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final palette = kPremiumSajuPalettes[id]!;
    final colors = PremiumSajuTheme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(PremiumSajuTokens.radiusCard),
      child: Container(
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: palette.navy,
          borderRadius: BorderRadius.circular(PremiumSajuTokens.radiusCard),
          border: Border.all(
            color: selected ? colors.btn : colors.cardBorder,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: wide
              ? MainAxisAlignment.center
              : MainAxisAlignment.start,
          children: [
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: palette.gold,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              id.label,
              style: TextStyle(
                fontFamily: PremiumSajuTokens.fontUi,
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: palette.ivory,
              ),
            ),
            if (selected) ...[
              const SizedBox(width: 8),
              Icon(Icons.check_circle_rounded, size: 16, color: colors.btn),
            ],
          ],
        ),
      ),
    );
  }
}

class _AppThemeToggle extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = PremiumSajuTheme.of(context);
    final state = context.watch<PremiumSajuState>();
    final linked = state.appTheme == state.reportTheme;
    return InkWell(
      onTap: () {
        state.setAppTheme(linked ? PremiumSajuThemeId.sintong : state.reportTheme);
      },
      borderRadius: BorderRadius.circular(PremiumSajuTokens.radiusCard),
      child: Row(
        children: [
          Icon(
            linked ? Icons.check_box_rounded : Icons.check_box_outline_blank,
            size: 20,
            color: linked ? colors.btn : colors.ivory2,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '앱 화면도 같은 색으로 바꾸기',
              style: TextStyle(
                fontFamily: PremiumSajuTokens.fontUi,
                fontSize: 13,
                color: colors.ivory,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
