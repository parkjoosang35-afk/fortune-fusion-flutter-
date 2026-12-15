// [v7.2 원칙] "재미와 자기성찰을 위한 풀이"라는 고지문과, 전통 상법/서양
// 수상 전통 출전을 "(요지)" 배지 + "원문 인용이 아닙니다" 설명과 함께 보여주는
// 공용 위젯 2종. 디자인 핸드오프 CiteCard.jsx(빨간 점선 테두리 + "(요지)" 배지)
// 1:1 포팅. ResultCardStack 등 기존 공용 컴포넌트는 건드리지 않고, 이 위젯들은
// 그 "바깥"(섹션 리스트에 끼워 넣거나 보관함 화면 등)에서 독립적으로 쓴다.
library;

import 'package:flutter/material.dart';
import '../../guinji/theme/guinji_colors.dart';
import '../../guinji/theme/guinji_typography.dart';
import '../domain/reading_artifact.dart';

/// 화면 상단/하단에 붙이는 공용 고지문. v7.2: 모든 관상/손금 관련 화면에
/// 반드시 표시해야 한다("정통 사주처럼 결정론적 계산이 아니라 전통 상법에
/// 기반한 해석적 콘텐츠"임을 분명히 함 — 오인 방지).
class ReadingFunDisclaimer extends StatelessWidget {
  const ReadingFunDisclaimer({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: GuinjiColors.card,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: GuinjiColors.line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, size: 15, color: GuinjiColors.muted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '재미와 자기성찰을 위한 풀이예요. 전통 상법의 일반론을 바탕으로 한 해석적 콘텐츠이며, 의학적·과학적 사실 판정이 아니에요.',
              style: TextStyle(
                fontSize: 11.5,
                height: 1.5,
                color: GuinjiColors.muted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 출전(CiteRef)을 "(요지)" 배지와 함께 보여주는 카드. v7.2: 빨간 점선
/// 테두리 + "원문을 그대로 인용한 것이 아니라 요지를 정리한 것"이라는
/// 고지를 항상 동반한다 — 전통 문헌의 권위를 빌리되 오인용 책임을 지지
/// 않도록 하는 핵심 안전장치.
class ReadingCiteCard extends StatelessWidget {
  const ReadingCiteCard({super.key, required this.cite});
  final CiteRef cite;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: const Color(0x99C94A3B),
          style: BorderStyle.solid,
          width: 1,
        ),
        color: const Color(0x08C94A3B),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // [반응형 화면 규격 통일 — 잘림 현상 수정] 출전명(cite.src/srcKo)이
              // 여러 문헌을 이어붙여 길어지면(예: 통합 출전 표기), 고정폭
              // "(요지)" 뱃지와 나란한 이 Row에서 가로로 최대 600px 이상
              // 오버플로되던 버그 수정(실측: 390px 화면에서 606px 초과).
              // Expanded+ellipsis로 넘치면 줄여 보이게 한다(디자인·색상·문구
              // 변경 없음, 레이아웃 제약만 추가).
              Expanded(
                child: Text(
                  cite.srcKo != null ? '${cite.src} · ${cite.srcKo}' : cite.src,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFC94A3B),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: const Color(0x1FC94A3B),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  '(요지)',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFC94A3B),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            cite.text,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.5,
              color: GuinjiColors.fg2,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '원문을 그대로 인용한 것이 아니라 요지를 정리한 것입니다.',
            style: TextStyle(fontSize: 10, color: GuinjiColors.muted),
          ),
        ],
      ),
    );
  }
}

/// [v7 통합 — TotalScreens.jsx 포팅] 총결과 화면 히어로 카드 하단에 붙이는
/// "KeySeal(총평 인장) + ProofStrip(근거 요약) + 출전" 블록. 사진/좌표 없이
/// 텍스트 집계값(검출 부위 수·관찰 건수·문헌 수)만 사용한다(Option B 원칙).
/// face_result_screen.dart/palm_result_screen.dart의 heroExtra에 쓰인다.
class ReadingTotalHeroExtra extends StatelessWidget {
  const ReadingTotalHeroExtra({
    super.key,
    required this.artifact,
    this.sealSize = 44,
  });
  final ReadingArtifact artifact;

  /// F17/P20 총결과 히어로는 64px 인장을 쓴다(README §3-F17) — 결과 화면
  /// 내부 heroExtra에서는 기존 44px 그대로 유지.
  final double sealSize;

  @override
  Widget build(BuildContext context) {
    final total = artifact.total;
    final citeCount = artifact.steps.where((s) => s.cite != null).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: sealSize,
              height: sealSize,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFFC94A3B),
                borderRadius: BorderRadius.circular(sealSize * 0.2),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x40C94A3B),
                    blurRadius: 14,
                    spreadRadius: 1,
                  ),
                ],
              ),
              // [★v3 최종 변경 §3 — 한자 전면 삭제] 과거 total.key(觀/自 등
              // 한자 1자)를 그대로 찍던 인장을 아이콘으로 교체한다. 모델의
              // total.key 필드 자체는 하위호환을 위해 유지한다.
              child: Icon(
                Icons.auto_awesome_rounded,
                size: sealSize * 0.46,
                color: GuinjiColors.ctaInk,
              ),
            ),
            SizedBox(width: sealSize > 48 ? 14 : 10),
            Expanded(
              child: Text(
                total.keyKo,
                style: sealSize > 48
                    ? GuinjiType.h1
                    : TextStyle(fontSize: 12.5, color: GuinjiColors.fg2),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          '◈ 근거 · 엔진 측정으로 풀이해요',
          style: TextStyle(
            fontSize: 9.5,
            letterSpacing: 1.2,
            fontWeight: FontWeight.w700,
            color: GuinjiColors.crystal,
          ),
        ),
        const SizedBox(height: 8),
        ReadingProofStrip(
          items: [
            ('검출 부위', '${artifact.interpretedCount}'),
            ('관찰 항목', '${artifact.measuredCount}'),
            ('출전', '$citeCount건'),
          ],
        ),
        if (total.cite != null) ...[
          const SizedBox(height: 10),
          ReadingCiteCard(cite: total.cite!),
        ],
      ],
    );
  }
}

/// [F17/P20 총결과 재사용] 원래 `ReadingTotalHeroExtra` 내부 전용이던
/// 3칸 통계 스트립을 공개 위젯으로 승격 — F17 전용 히어로(`ReadingTotalHero`)
/// 에서도 같은 스타일을 그대로 재사용한다.
class ReadingProofStrip extends StatelessWidget {
  const ReadingProofStrip({super.key, required this.items});
  final List<(String, String)> items;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: GuinjiColors.line),
      ),
      child: Row(
        children: [
          for (int i = 0; i < items.length; i++)
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  border: Border(
                    left: i == 0
                        ? BorderSide.none
                        : BorderSide(color: GuinjiColors.line),
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      items[i].$2,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: GuinjiColors.fg,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      items[i].$1,
                      style: TextStyle(
                        fontSize: 9.5,
                        color: GuinjiColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 부위 검출(구 "일치도") 배지 — v7.2 라벨 교정: 랜드마크 검출 신뢰도라는
/// 가장 보수적인 의미로만 표시한다. null이면 아무것도 그리지 않는다(없는
/// 통계를 만들어내지 않는다는 원칙).
class ReadingDetectionBadge extends StatelessWidget {
  const ReadingDetectionBadge({super.key, required this.confidence});
  final double? confidence;

  @override
  Widget build(BuildContext context) {
    final c = confidence;
    if (c == null) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: GuinjiColors.card,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '부위 검출 ${(c * 100).round()}%',
        style: TextStyle(fontSize: 10, color: GuinjiColors.muted),
      ),
    );
  }
}
