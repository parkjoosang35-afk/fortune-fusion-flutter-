import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../auth/application/auth_provider.dart';
import '../../../home/domain/manseryeok/manseryeok_core_engine.dart';
import '../../../home/domain/manseryeok/manseryeok_policy.dart';
import '../../../home/domain/manseryeok/saju_profile.dart';
import '../../application/premium_saju_state.dart';
import '../premium_saju_flow.dart';
import '../premium_saju_theme.dart';
import '../widgets/premium_saju_screen_scaffold.dart';
import '../widgets/premium_saju_widgets.dart';
import 'premium_saju_reality_screen.dart';

/// README §5 "03 무료 미리보기" — `app3-screens.jsx` 대응 화면 1:1 포팅.
///
/// [계산 경로에 대한 메모] Step 3(서버 연동, `/premium-saju/preview`)이
/// 아직 붙지 않았으므로, 이 화면은 기존에 이미 검증되어 있는 로컬 Dart
/// 엔진 [ManseryeokCoreEngine]을 직접 호출해 4기둥을 계산한다. 계산
/// 로직 자체는 전혀 건드리지 않고(절대 원칙), 그 출력([SajuProfile])을
/// 읽어 화면에 표시만 한다. Step 3에서 서버 쪽 `saju_engine_v3.3` 결과로
/// 교체해야 한다면, 이 화면의 `_profile` 계산 지점만 네트워크 호출로
/// 바꾸면 되도록 구조를 분리해 두었다.
class PremiumSajuPreviewScreen extends StatelessWidget {
  const PremiumSajuPreviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;
    final premiumState = context.watch<PremiumSajuState>();
    final timeKnown = premiumState.timeKnown;

    SajuProfile? profile;
    if (user?.birthDate != null) {
      final parts = user!.birthDate!.split('-');
      if (parts.length == 3) {
        final y = int.tryParse(parts[0]);
        final m = int.tryParse(parts[1]);
        final d = int.tryParse(parts[2]);
        int hh = 12, mm = 0;
        if (timeKnown && (user.birthTime?.isNotEmpty ?? false)) {
          final tp = user.birthTime!.split(':');
          if (tp.length == 2) {
            hh = int.tryParse(tp[0]) ?? 12;
            mm = int.tryParse(tp[1]) ?? 0;
          }
        }
        if (y != null && m != null && d != null) {
          try {
            profile = ManseryeokCoreEngine.buildProfile(
              year: y,
              month: m,
              day: d,
              hour: hh,
              minute: mm,
              gender: user.gender ?? 'unknown',
              calendarType: user.isLunar
                  ? CalendarInputType.lunar
                  : CalendarInputType.solar,
              isLeapMonth: user.isLeapMonth,
            );
          } catch (_) {
            profile = null;
          }
        }
      }
    }

    final name = user?.realName?.trim().isNotEmpty == true
        ? user!.realName!
        : (user?.nickname ?? '회원');

    return PremiumSajuScreenScaffold(
      screenId: PremiumSajuScreenId.preview,
      child: Builder(
        builder: (context) {
          final colors = PremiumSajuTheme.of(context);
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: SajuHeaderBar(title: '무료 미리보기'),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SajuScreenTitle('$name 님의\n여덟 글자'),
                      const SizedBox(height: 16),
                      if (profile != null)
                        _EightCharCard(profile: profile, timeKnown: timeKnown)
                      else
                        SajuCard(
                          child: SajuBodyText(
                            '사주정보를 불러오지 못했어요. 이전 화면에서 '
                            '정보를 다시 확인해 주세요.',
                          ),
                        ),
                      const SizedBox(height: 20),
                      const SajuSectionLabel(text: '운명 종합 총평'),
                      SajuBodyText(
                        '${profile?.dayPillar.stemKr ?? ''}일간으로 태어난 '
                        '분은 자신만의 중심을 지키며 묵묵히 길을 걸어가는 '
                        '힘을 지니고 있어요. 타고난 기질이 삶의 중요한 '
                        '고비마다 든든한 버팀목이 되어 줄 거예요.',
                      ),
                      const SizedBox(height: 12),
                      _BlurredTeaser(colors: colors),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: Column(
                  children: [
                    GoldButton(
                      label: '전체 풀이 받기',
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const PremiumSajuRealityScreen(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: SajuCaptionLabel(
                        '복주머니 1개 = 10원 · 9,900원 상당 · 평생 소장',
                      ),
                    ),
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

class _EightCharCard extends StatelessWidget {
  const _EightCharCard({required this.profile, required this.timeKnown});

  final SajuProfile profile;
  final bool timeKnown;

  @override
  Widget build(BuildContext context) {
    final colors = PremiumSajuTheme.of(context);
    final cols = <(String, Pillar?, bool)>[
      ('시', timeKnown ? profile.hourPillar : null, false),
      ('일', profile.dayPillar, true),
      ('월', profile.monthPillar, false),
      ('년', profile.yearPillar, false),
    ];
    return SajuCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: cols.map((c) {
          final (label, pillar, isDayMaster) = c;
          return Column(
            children: [
              Text(
                label,
                style: TextStyle(
                  fontFamily: PremiumSajuTokens.fontUi,
                  fontSize: 11,
                  color: colors.ivory2,
                ),
              ),
              const SizedBox(height: 8),
              _ElementCell(
                text: pillar?.stemKr ?? '?',
                element: pillar?.stemElement,
                highlighted: isDayMaster,
                colors: colors,
                dashed: pillar == null,
              ),
              const SizedBox(height: 6),
              _ElementCell(
                text: pillar?.branchKr ?? '?',
                element: pillar?.branchElement,
                highlighted: isDayMaster,
                colors: colors,
                dashed: pillar == null,
              ),
            ],
          );
        }).toList(),
      ),
    );
  }
}

class _ElementCell extends StatelessWidget {
  const _ElementCell({
    required this.text,
    required this.element,
    required this.highlighted,
    required this.colors,
    required this.dashed,
  });

  final String text;
  final String? element;
  final bool highlighted;
  final PremiumSajuColors colors;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    final elementColor = kPremiumSajuFiveElements[element];
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: elementColor?.withValues(alpha: 0.16) ?? colors.card,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: highlighted ? colors.gold : colors.cardBorder,
          width: highlighted ? 1.6 : 1,
          style: dashed ? BorderStyle.none : BorderStyle.solid,
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: PremiumSajuTokens.fontDisplay,
          fontWeight: FontWeight.w800,
          fontSize: 16,
          color: colors.ivory,
        ),
      ),
    );
  }
}

class _BlurredTeaser extends StatelessWidget {
  const _BlurredTeaser({required this.colors});
  final PremiumSajuColors colors;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(PremiumSajuTokens.radiusCard),
      child: Stack(
        children: [
          Opacity(
            opacity: 0.35,
            child: SajuBodyText(
              '나머지 풀이에서는 타고난 성격과 재능, 직업과 재물의 흐름, '
              '사랑과 결혼의 방향, 평생 운의 큰 흐름까지 이어서 담아 '
              '드려요. 도완녀의 아홉 개 이야기가 하나의 인생풀이로 완성됩니다.',
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [colors.navy.withValues(alpha: 0), colors.navy],
                  stops: const [0.2, 1.0],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
