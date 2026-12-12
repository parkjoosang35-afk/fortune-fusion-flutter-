import 'package:flutter/material.dart';
import '../domain/tarot_model.dart';
import '../domain/tarot_reading_extras.dart';
import '../domain/tarot_text_engine.dart';
import '../../../../core/widgets/sized_asset_image.dart';
import 'theme/tarot_colors.dart';
import 'theme/tarot_perf_config.dart';
import 'theme/tarot_text_styles.dart';
import 'theme/tarot_theme_scope.dart';
import 'theme/tarot_tokens.dart';
import 'widgets/tarot_mystic_background.dart';
import '../../../../theme/app_background.dart';

/// [타로 섹션 전면 개편 §2 정보구조 §11 P4] 심화해석 화면.
///
/// 결과화면(⑦)의 히어로 카드 1장을 "마음의 관점 / 현실의 관점 / 흐름의
/// 관점" 3가지로 다시 풀어보는 화면. 신규 서버 API나 문장 풀을 추가하지
/// 않고, 이미 검증된 [TarotTextEngine.generateCardInterpretation]을 결과
/// id 기반의 다른 시드 3개로 호출한 [TarotReadingExtras.deepDivePerspectives]를
/// 그대로 사용한다(§1-3 신규 자산 최소화).
class TarotDeepDiveScreen extends StatelessWidget {
  final TarotResultModel result;
  const TarotDeepDiveScreen({super.key, required this.result});

  @override
  Widget build(BuildContext context) {
    final heroCard = result.positions.first.card;
    final perspectives = TarotReadingExtras.deepDivePerspectives(
      heroCard,
      result.topic,
      result.id,
    );
    final caution = TarotReadingExtras.caution(result.id, result.topic);

    return TarotThemeScope(
      child: Scaffold(
        backgroundColor: AppBackground.base,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: Text('심화해석', style: TarotTextStyles.screenTitle),
        ),
        body: Stack(
          children: [
            TarotMysticBackground(
              intensity: TarotPerfConfig.backgroundIntensity(0.5),
            ),
            SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  TarotTokens.spaceLg,
                  TarotTokens.spaceMd,
                  TarotTokens.spaceLg,
                  TarotTokens.spaceXxl,
                ),
                children: [
                  _HeroChip(card: heroCard),
                  const SizedBox(height: TarotTokens.spaceMd),
                  _CardMeaningLine(card: heroCard),
                  const SizedBox(height: TarotTokens.spaceXl),
                  Text('같은 카드, 세 가지 결', style: TarotTextStyles.sectionHeader),
                  const SizedBox(height: 4),
                  Text(
                    '하나의 카드를 서로 다른 시선으로 다시 풀어봤어요',
                    style: TarotTextStyles.caption,
                  ),
                  const SizedBox(height: TarotTokens.spaceLg),
                  for (final p in perspectives) ...[
                    _PerspectiveCard(label: p.label, text: p.text),
                    const SizedBox(height: TarotTokens.spaceMd),
                  ],
                  const SizedBox(height: TarotTokens.spaceSm),
                  _CautionCard(text: caution),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroChip extends StatelessWidget {
  final TarotCard card;
  const _HeroChip({required this.card});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(TarotTokens.spaceLg),
      decoration: BoxDecoration(
        gradient: TarotColors.nightGradient,
        borderRadius: BorderRadius.circular(TarotTokens.radiusMd),
        border: Border.all(color: TarotColors.borderGlow),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            // [이미지 로딩 버그 수정] 48×72 표시 크기 기준
            // cacheWidth/cacheHeight 제한.
            child: SizedAssetImage(
              path: card.thumbAssetPath,
              width: 48,
              height: 72,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) =>
                  Text(card.icon, style: const TextStyle(fontSize: 32)),
            ),
          ),
          const SizedBox(width: TarotTokens.spaceMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('심화해석 대상 카드', style: TarotTextStyles.caption),
                const SizedBox(height: 2),
                Text(
                  '${card.nameKr}${card.isReversed ? " (역방향)" : ""}',
                  style: TarotTextStyles.bodyStrong,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// [2026-11 버그수정 - 심화해석 3관점 문구 반복] 카드의 정/역방향 핵심
/// 의미 문장을 이 자리에서 딱 1회만 보여준다. 예전에는 이 문장이 마음/
/// 현실/흐름 3개 관점 문단 앞머리에 매번 반복해서 붙어 세 문단이 거의
/// 똑같아 보이는 원인이었다 — 이제 관점 문단([_PerspectiveCard])은 이
/// 문장 없이 관점 전용 조언만 담으므로, 카드 자체의 의미는 여기서
/// 한 번만 명확히 전달한다.
class _CardMeaningLine extends StatelessWidget {
  final TarotCard card;
  const _CardMeaningLine({required this.card});

  @override
  Widget build(BuildContext context) {
    final meta = TarotDeckData.metaForName(card.name);
    final meaning = meta == null
        ? (card.isReversed ? '지금은 신중함이 필요한 흐름이에요.' : '긍정적인 변화가 다가오고 있어요.')
        : (card.isReversed ? meta.down : meta.up);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: TarotTokens.spaceLg,
        vertical: TarotTokens.spaceMd,
      ),
      decoration: BoxDecoration(
        // [버그 수정 2026-11 — 심화해석 열쇠 박스 글씨 안 보임] 기존
        // `TarotColors.surfaceCard.withValues(alpha: 0.6)`는 surfaceCard가
        // 이미 저투명도 흰색(0x14FFFFFF, 약 8%)인데 `.withValues(alpha:)`가
        // 그 알파값을 "곱하기"가 아니라 "덮어쓰기"하는 API라서, 결과적으로
        // 60% 불투명한 흰 박스가 되어버렸다. 화면의 다른 카드들(마음의
        // 관점/현실의 관점 등)은 전부 `TarotColors.surfaceCard`를 그대로
        // 써서 어두운 유리질감 배경을 유지하는데 이 박스만 밝게 깨져,
        // 그 위의 밝은 글씨(TarotTextStyles.body, 연보라색)와 대비가
        // 거의 없어 글씨가 안 보이는 문제였다. alpha 오버라이드를 제거해
        // 다른 카드와 동일한 배경으로 통일한다(시각 디자인 추가 변경 없음).
        color: TarotColors.surfaceCard,
        borderRadius: BorderRadius.circular(TarotTokens.radiusMd),
        border: Border.all(color: TarotColors.borderSoft),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('🔑', style: TextStyle(fontSize: 14)),
          const SizedBox(width: TarotTokens.spaceSm),
          Expanded(
            child: Text(
              meaning,
              style: TarotTextStyles.body.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PerspectiveCard extends StatelessWidget {
  final String label;
  final String text;
  const _PerspectiveCard({required this.label, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(TarotTokens.spaceLg),
      decoration: BoxDecoration(
        color: TarotColors.surfaceCard,
        borderRadius: BorderRadius.circular(TarotTokens.radiusMd),
        border: Border.all(color: TarotColors.borderSoft),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('✨', style: TextStyle(fontSize: 14)),
              const SizedBox(width: 6),
              Text(
                label,
                style: TarotTextStyles.caption.copyWith(
                  color: TarotColors.moonSilver,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: TarotTokens.spaceSm),
          Text(text, style: TarotTextStyles.body),
        ],
      ),
    );
  }
}

class _CautionCard extends StatelessWidget {
  final String text;
  const _CautionCard({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(TarotTokens.spaceLg),
      decoration: BoxDecoration(
        color: TarotColors.surfaceCardStrong,
        borderRadius: BorderRadius.circular(TarotTokens.radiusMd),
        border: Border.all(
          color: TarotColors.starlightGold.withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('⚠️', style: TextStyle(fontSize: 16)),
          const SizedBox(width: TarotTokens.spaceSm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '주의할 점',
                  style: TarotTextStyles.caption.copyWith(
                    color: TarotColors.starlightGold,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(text, style: TarotTextStyles.body),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
