// [F17/P20 총결과 — 부위별 풀이 아코디언 전용] `reading_timeline_screen.dart`의
// "근거 · 엔진 측정" 장식적 슬라이더 스펙을 공개(public) 버전으로 재구성한
// 파일. 타임라인 화면(F10~F16/P12~P19)의 private `_MeasureSpec` 테이블과
// **값까지 동일**하게 유지한다 — 같은 부위(key)·같은 title/body 해시이므로
// 같은 결과를 타임라인에서 보든 총결과 아코디언에서 보든 항상 같은 슬라이더
// 값이 나온다(세션마다 바뀌지 않는 결정적 값, 파일 상단 설계 원칙 동일).
//
// [v7.2 원칙 재확인] 이 값들은 엔진이 실제로 계산한 분포 통계가 **아니다**.
// `ReadingStep.measures`(엔진 실측)가 있으면 그 값을 최우선으로 쓰고, 없을
// 때만 이 장식적 스펙으로 대체한다 — Phase 3 사용자 명시 승인(시각적 디자인
// 재현 목적의 장식 수치는 "장식"임을 명확히 표기하는 조건으로 허용).
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../guinji/theme/guinji_colors.dart';
import '../../guinji/theme/guinji_typography.dart';
import '../domain/reading_artifact.dart';

class MeasureSpec {
  const MeasureSpec({
    required this.label,
    required this.min,
    required this.max,
    this.unit = '',
    this.decimals = 2,
    this.ratio = false,
    required this.tags,
  });

  final String label;
  final double min;
  final double max;
  final String unit;
  final int decimals;
  final bool ratio;
  final List<String> tags;

  String format(double v) {
    if (ratio) return '${v.toStringAsFixed(1)}:1';
    final s = v.toStringAsFixed(decimals);
    return unit == '%' || unit == '°'
        ? '$s$unit'
        : (unit.isEmpty ? s : '$s$unit');
  }

  String tagFor(double frac) {
    final i = (frac * tags.length).floor().clamp(0, tags.length - 1);
    return tags[i];
  }
}

const Map<String, MeasureSpec> faceMeasureSpecs = {
  '얼굴형': MeasureSpec(
    label: '얼굴 가로 / 세로 비',
    min: 0.60,
    max: 0.90,
    tags: ['갸름한 인상', '조화로운 비율', '둥근 인상'],
  ),
  '이마': MeasureSpec(
    label: '이마 비율 (상정)',
    min: 28,
    max: 36,
    unit: '%',
    decimals: 1,
    tags: ['낮고 아담함', '단정한 비율', '넓고 시원함'],
  ),
  '눈썹': MeasureSpec(
    label: '눈썹 기울기',
    min: -6,
    max: 10,
    unit: '°',
    decimals: 1,
    tags: ['차분히 처짐', '가지런함', '시원히 올라감'],
  ),
  '눈': MeasureSpec(
    label: '눈 가로 / 세로 비',
    min: 2.2,
    max: 3.8,
    ratio: true,
    tags: ['또렷하고 큼', '장방(長方)', '길고 그윽함'],
  ),
  '코': MeasureSpec(
    label: '콧대 높이 비율',
    min: 0.42,
    max: 0.58,
    decimals: 2,
    tags: ['낮고 아담함', '반듯함', '높고 우뚝함'],
  ),
  '입': MeasureSpec(
    label: '입 가로 비율',
    min: 0.38,
    max: 0.52,
    decimals: 2,
    tags: ['아담하고 야무짐', '단정한 크기', '넉넉하고 큼'],
  ),
  '턱': MeasureSpec(
    label: '하정 비율 (코끝~턱끝)',
    min: 26,
    max: 40,
    unit: '%',
    decimals: 1,
    tags: ['짧고 야무짐', '단정한 길이', '길고 두터움'],
  ),
};

const Map<String, MeasureSpec> palmMeasureSpecs = {
  '생명선': MeasureSpec(
    label: '생명선 둘레 각도',
    min: 0.3,
    max: 1.0,
    decimals: 2,
    tags: ['안쪽으로 조붓함', '둥글게 감쌈', '널찍하게 뻗음'],
  ),
  '두뇌선': MeasureSpec(
    label: '하강 각도',
    min: -40,
    max: 5,
    unit: '°',
    decimals: 0,
    tags: ['뚜렷하게 아래로', '거의 수평', '살짝 올라감'],
  ),
  '감정선': MeasureSpec(
    label: '선 길이 비율',
    min: 0.4,
    max: 0.95,
    decimals: 2,
    tags: ['짧고 담백함', '중간 길이', '길고 깊음'],
  ),
  '운명선': MeasureSpec(
    label: '직진도',
    min: 0.5,
    max: 1.0,
    decimals: 2,
    tags: ['구불구불함', '대체로 곧음', '곧음'],
  ),
};

const MeasureSpec fallbackMeasureSpec = MeasureSpec(
  label: '조화도',
  min: 60,
  max: 98,
  unit: '%',
  decimals: 0,
  tags: ['담백함', '균형 잡힘', '또렷함'],
);

/// (frac, spec) — `reading_timeline_screen.dart`의 `_decorativeMeasureFor`와
/// 동일한 시드(key|title|body 해시)로 같은 부위는 항상 같은 값을 낸다.
(double, MeasureSpec) decorativeMeasureFor(ReadingStep step, ReadingKind kind) {
  final table = kind == ReadingKind.face ? faceMeasureSpecs : palmMeasureSpecs;
  final spec = table[step.key] ?? fallbackMeasureSpec;
  final seed = '${step.key}|${step.title}|${step.body}'.hashCode;
  final rnd = math.Random(seed);
  final frac = 0.14 + rnd.nextDouble() * 0.72;
  return (frac, spec);
}

/// 아코디언 카드 안에 들어가는 "근거 · 엔진 측정" 슬라이더. 엔진 실측
/// (`step.measures`)이 있으면 그 값을, 없으면 장식적 값을 쓴다.
class ReadingMeasureSliderBox extends StatelessWidget {
  const ReadingMeasureSliderBox({
    super.key,
    required this.step,
    required this.kind,
  });
  final ReadingStep step;
  final ReadingKind kind;

  @override
  Widget build(BuildContext context) {
    final hasRealMeasure = step.measures.isNotEmpty;
    final (frac, spec) = decorativeMeasureFor(step, kind);
    final label = hasRealMeasure ? step.measures.first.label : spec.label;
    final valueText = hasRealMeasure
        ? (step.measures.first.unit != null
              ? '${step.measures.first.value}${step.measures.first.unit}'
              : step.measures.first.value)
        : spec.format(spec.min + (spec.max - spec.min) * frac);
    final tagText = hasRealMeasure ? null : spec.tagFor(frac);

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: GuinjiColors.line),
        color: GuinjiColors.cardAccent,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: GuinjiType.caption)),
              Text(
                valueText,
                style: GuinjiType.cardTitle.copyWith(
                  color: GuinjiColors.cta,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _MeasureTrack(frac: hasRealMeasure ? 0.5 : frac),
          if (tagText != null) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                tagText,
                style: GuinjiType.monoSm.copyWith(
                  color: GuinjiColors.glow,
                  fontSize: 9.5,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MeasureTrack extends StatelessWidget {
  const _MeasureTrack({required this.frac});
  final double frac;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 14,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final dotX = (w * frac.clamp(0.0, 1.0)) - 4;
          return Stack(
            alignment: Alignment.centerLeft,
            children: [
              Container(
                height: 2,
                width: w,
                decoration: BoxDecoration(
                  color: GuinjiColors.line,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Positioned(
                left: dotX.clamp(0.0, w - 8),
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: GuinjiColors.accent,
                    boxShadow: [
                      BoxShadow(
                        color: GuinjiColors.accentGlowShadow,
                        blurRadius: 6,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
