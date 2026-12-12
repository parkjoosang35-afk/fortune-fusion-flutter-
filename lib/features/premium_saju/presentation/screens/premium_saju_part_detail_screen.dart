import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/widgets/sized_asset_image.dart';
import '../../application/premium_saju_state.dart';
import '../../domain/premium_saju_story.dart';
import '../premium_saju_flow.dart';
import '../premium_saju_theme.dart';
import '../widgets/premium_saju_screen_scaffold.dart';
import '../widgets/premium_saju_widgets.dart';
import 'premium_saju_reading_screen.dart';

/// README §5 "10b 이야기 상세" — 도완녀 9섹션 리포트의 이야기 하나를
/// 미리 소개하는 화면. **페이지 번호는 쓰지 않는다**(README 명시사항 —
/// DEV_PROMPT.md "페이지 수 언급 금지" 원칙과도 일치).
///
/// [2026-12 정리] 이 화면은 원래 [PremiumSajuPart](폐기된 premium_saju_v2의
/// 8-PART PDF 챕터 축)를 기준으로 했으나, 백엔드가 dowanyeo_v2(9섹션)
/// 단일 체계로 확정되며 [PremiumSajuStory](9개 이야기)를 바로 받도록
/// 바꿨다 — 더 이상 PART→Story 근사 매핑을 거치지 않는다.
class PremiumSajuPartDetailScreen extends StatelessWidget {
  const PremiumSajuPartDetailScreen({super.key, required this.story});

  final PremiumSajuStory story;

  @override
  Widget build(BuildContext context) {
    final index = kPremiumSajuStories.indexOf(story);
    final hasPrev = index > 0;
    final hasNext = index < kPremiumSajuStories.length - 1;
    // [reportResult 연동] 이미 발급된 리포트라면 실제 생성 본문의 앞부분을
    // 미리보기로 보여준다 — 없으면(미발급) 기존 정적 teaser를 그대로 쓴다.
    final result = context.watch<PremiumSajuState>().sectionByNo(story.no);
    final previewText = (result?.text.trim().isNotEmpty ?? false)
        ? _preview(result!.text.trim())
        : story.teaser;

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
                    // [이미지 로딩 버그 수정] 레이아웃 크기(180 높이) 기준
                    // cacheWidth/cacheHeight 제한.
                    SizedAssetImage(
                      path: story.artAsset,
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
                      child: SajuHeaderBar(title: story.ordinal),
                    ),
                    Positioned(
                      left: 20,
                      right: 20,
                      bottom: 14,
                      child: Text(
                        story.title,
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
                        child: SajuBodyText(previewText, fontSize: 13.5),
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
                                    story: kPremiumSajuStories[index - 1],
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
                            builder: (_) => PremiumSajuReadingScreen(
                              initialStoryNo: story.no,
                            ),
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
                                    story: kPremiumSajuStories[index + 1],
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

  /// 실제 생성 본문은 2500~5000자(섹션당)로 매우 길어 이 미리보기 카드에는
  /// 어울리지 않는다 — 문장 단위로 안전하게 잘라 요약 느낌만 보여주고,
  /// 전체 본문은 "풀이서에서 읽기" 버튼으로 11 화면에서 보도록 한다.
  static String _preview(String text) {
    const maxLen = 140;
    if (text.length <= maxLen) return text;
    final cut = text.substring(0, maxLen);
    final lastDot = cut.lastIndexOf('. ');
    final trimmed = lastDot > 40 ? cut.substring(0, lastDot + 1) : cut;
    return '$trimmed…';
  }
}
