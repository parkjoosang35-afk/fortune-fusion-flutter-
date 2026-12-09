import 'package:flutter/material.dart';

import '../../domain/premium_saju_part.dart';
import '../premium_saju_flow.dart';
import '../premium_saju_theme.dart';
import '../widgets/premium_saju_screen_scaffold.dart';
import '../widgets/premium_saju_widgets.dart';
import 'premium_saju_reading_screen.dart';

/// README §5 "10b PART 상세" — 페이지(꼭지) 제목 목록 + "이 PART의 조언"
/// 카드. **페이지 번호는 쓰지 않는다**(README 명시사항 — DEV_PROMPT.md
/// "페이지 수 언급 금지" 원칙과도 일치).
class PremiumSajuPartDetailScreen extends StatelessWidget {
  const PremiumSajuPartDetailScreen({super.key, required this.part});

  final PremiumSajuPart part;

  @override
  Widget build(BuildContext context) {
    final index = kPremiumSajuParts.indexOf(part);
    final hasPrev = index > 0;
    final hasNext = index < kPremiumSajuParts.length - 1;

    return PremiumSajuScreenScaffold(
      screenId: PremiumSajuScreenId.partDetail,
      child: Builder(
        builder: (context) {
          final colors = PremiumSajuTheme.of(context);
          return Column(
            children: [
              SizedBox(
                height: 180,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      part.artAsset,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stack) =>
                          ColoredBox(color: colors.tint),
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            colors.navy.withValues(alpha: 0.2),
                            colors.navy,
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      top: 8,
                      left: 4,
                      right: 4,
                      child: SajuHeaderBar(title: '${part.no}번째 이야기'),
                    ),
                    Positioned(
                      left: 20,
                      right: 20,
                      bottom: 14,
                      child: Text(
                        part.title,
                        style: TextStyle(
                          fontFamily: PremiumSajuTokens.fontDisplay,
                          fontWeight: FontWeight.w800,
                          fontSize: 22,
                          color: colors.ivory,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SajuSectionLabel(text: '이 이야기에서 다루는 것'),
                      SajuCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: List.generate(
                            (part.to - part.from + 1).clamp(1, 6),
                            (i) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.circle,
                                    size: 5,
                                    color: colors.gold,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      '${part.title} · 이야기 ${i + 1}',
                                      style: TextStyle(
                                        fontFamily: PremiumSajuTokens.fontUi,
                                        fontSize: 13,
                                        color: colors.ivory,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: colors.btn.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(
                            PremiumSajuTokens.radiusCard,
                          ),
                          border: Border.all(
                            color: colors.btn.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '이 PART의 조언',
                              style: TextStyle(
                                fontFamily: PremiumSajuTokens.fontUi,
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                                color: colors.gold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            SajuBodyText(
                              '서두르지 않아도 괜찮아요. 지금의 흐름은 '
                              '앞으로의 큰 걸음을 위한 준비 과정이에요.',
                              fontSize: 13,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: GhostButton(
                        label: '← 이전',
                        onPressed: hasPrev
                            ? () => Navigator.of(context).pushReplacement(
                                MaterialPageRoute(
                                  builder: (_) => PremiumSajuPartDetailScreen(
                                    part: kPremiumSajuParts[index - 1],
                                  ),
                                ),
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: GoldButton(
                        label: '풀이서에서 읽기',
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                PremiumSajuReadingScreen(initialPart: part),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: GhostButton(
                        label: '다음 →',
                        onPressed: hasNext
                            ? () => Navigator.of(context).pushReplacement(
                                MaterialPageRoute(
                                  builder: (_) => PremiumSajuPartDetailScreen(
                                    part: kPremiumSajuParts[index + 1],
                                  ),
                                ),
                              )
                            : null,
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
