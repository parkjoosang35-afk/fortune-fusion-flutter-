import 'dart:convert';

import '../../home/domain/saju_engine.dart';
import '../../home/domain/saju_interpreter.dart';
import '../../saju_renewal/data/saju_visual_adapter.dart' show SajuVisualPillar;

/// [흐름 정합성 — M화면 "나는 어떤 사람인지"] 호스트가 I(입력) 화면에서
/// 제출한 자신의 생년월일로 이미 실제 계산된 [SajuResult]를 그대로
/// 사용해(재계산 없음, [SajuInterpreter.interpretDayMaster] 순수 재사용)
/// M(결과) 화면에 노출할 "나는 이런 사람" 요약을 만든다.
///
/// [절대 원칙] 이 모델은 랜딩 화면의 "예시)" 마케팅 카드(`GmPreviewCard`
/// 등, 고정 텍스트)와 다르다 — 여기 담기는 값은 사용자가 실제로 입력한
/// 생년월일로 계산된 실데이터다.
///
/// [사주 정보창 통일 — 2026-12] 이 클래스는 [GuinjiProvider]와
/// [GunghapProvider] 양쪽이 동일한 `_cacheOwnerSajuSummary(SajuResult)`
/// 패턴으로 공유해서 쓴다. 기존엔 일간 한 글자 요약만 담았는데, 호출부
/// (`SajuResult.pillars`)에는 이미 4주(년/월/일/시) 전체가 계산되어 있으므로,
/// [pillars] 필드를 추가해 양쪽 화면 모두 공용 [SajuPillarGrid] 정보창을
/// 그릴 수 있게 한다 — 계산 로직은 전혀 추가하지 않고, 이미 계산된
/// [SajuResult.pillars]를 화면 표시 순서(0=時 1=日 2=月 3=年)로 옮겨 담을
/// 뿐이다.
class GuinjiOwnerSajuSummary {
  const GuinjiOwnerSajuSummary({
    required this.dayMasterKr,
    required this.dayMasterImage,
    required this.strengthLevelKr,
    required this.nature,
    required this.personality,
    this.strengths = const [],
    this.weaknesses = const [],
    this.pillars = const [null, null, null, null],
  });

  /// 일간 한글 표기(예: "갑목").
  final String dayMasterKr;

  /// 일간 이미지 표현(예: "큰 나무").
  final String dayMasterImage;

  /// 신강/중화/신약.
  final String strengthLevelKr;

  /// 일간 본성 한 줄 설명.
  final String nature;

  /// 신강/중화/신약 단계별 성격 해설(가장 핵심 문구).
  final String personality;

  /// [100자 요약 확장 — 사용자 피드백] 룰 DB의 강점/유의 키워드(일간별 고정
  /// 문구) — "나는 어떤 사람인지" 본문을 근거 포함 100자 내외로 구성할 때 쓴다.
  final List<String> strengths;
  final List<String> weaknesses;

  /// [사주 정보창 통일 — 2026-12] 4주 원국, 화면 표시 순서(0=時 1=日 2=月
  /// 3=年). 시간 모름이면 [0]=null(정통사주/마이페이지와 동일한 숨김 규칙).
  /// `SajuPillarGrid(pillars: summary.pillars, useHangul: true)`로 그대로
  /// 전달해 쓴다.
  final List<SajuVisualPillar?> pillars;

  /// 근거 요약 한 줄(일간 + 신강약) — 본문 하단에 그대로 노출한다.
  String get basisLabel =>
      '근거 · 일간 $dayMasterKr($dayMasterImage) · $strengthLevelKr';

  /// [SajuResult] + 룰 DB로부터 실계산 요약을 만든다. 이미 검증된
  /// [SajuInterpreter.interpretDayMaster]를 그대로 재호출할 뿐, 새로운
  /// 명리 판정 로직을 추가하지 않는다.
  ///
  /// [timeUnknown]이 true면 시주(時柱)를 화면에서 숨긴다(계산 자체는 호출부가
  /// 이미 관례값 12:00으로 해 둔 상태 그대로 두되, 표시만 null 처리 —
  /// [SajuVisualAdapter.fromProfile]의 기존 숨김 규칙과 동일).
  factory GuinjiOwnerSajuSummary.fromSajuResult(
    SajuResult saju,
    SajuRules rules, {
    bool timeUnknown = false,
  }) {
    final interp = SajuInterpreter.interpretDayMaster(saju, rules);
    final strength = saju.dayMasterStrength;
    final levelKr = strength.contains('强')
        ? '신강'
        : strength.contains('中')
        ? '중화'
        : '신약';
    SajuVisualPillar? pillarOf(String key) {
      final p = saju.pillars[key];
      if (p == null) return null;
      return SajuVisualPillar(stemHanja: p.gan, branchHanja: p.zhi);
    }

    return GuinjiOwnerSajuSummary(
      dayMasterKr: saju.dayMaster.kr,
      dayMasterImage: saju.dayMaster.image,
      strengthLevelKr: levelKr,
      nature: interp.nature,
      personality: interp.personality,
      strengths: List<String>.from(interp.strengths),
      weaknesses: List<String>.from(interp.weaknesses),
      pillars: [
        timeUnknown ? null : pillarOf('hour'),
        pillarOf('day'),
        pillarOf('month'),
        pillarOf('year'),
      ],
    );
  }

  Map<String, dynamic> toJson() => {
    'dayMasterKr': dayMasterKr,
    'dayMasterImage': dayMasterImage,
    'strengthLevelKr': strengthLevelKr,
    'nature': nature,
    'personality': personality,
    'strengths': strengths,
    'weaknesses': weaknesses,
    'pillars': pillars
        .map((p) => p == null ? null : {'s': p.stemHanja, 'b': p.branchHanja})
        .toList(),
  };

  factory GuinjiOwnerSajuSummary.fromJson(Map<String, dynamic> json) {
    final rawPillars = json['pillars'] as List?;
    return GuinjiOwnerSajuSummary(
      dayMasterKr: json['dayMasterKr'] as String? ?? '',
      dayMasterImage: json['dayMasterImage'] as String? ?? '',
      strengthLevelKr: json['strengthLevelKr'] as String? ?? '',
      nature: json['nature'] as String? ?? '',
      personality: json['personality'] as String? ?? '',
      strengths: (json['strengths'] as List?)?.cast<String>() ?? const [],
      weaknesses: (json['weaknesses'] as List?)?.cast<String>() ?? const [],
      pillars: rawPillars == null
          ? const [null, null, null, null]
          : rawPillars.map((raw) {
              if (raw is! Map) return null;
              final s = raw['s'] as String?;
              final b = raw['b'] as String?;
              if (s == null || b == null) return null;
              return SajuVisualPillar(stemHanja: s, branchHanja: b);
            }).toList(),
    );
  }

  String encode() => jsonEncode(toJson());

  static GuinjiOwnerSajuSummary? decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      return GuinjiOwnerSajuSummary.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (_) {
      return null;
    }
  }
}
