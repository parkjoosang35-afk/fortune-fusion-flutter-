/// [오늘의 운세 — Flutter 클라이언트] 서버 API
/// `GET /api/public/fortune-period/today` 응답을 그대로 반영하는 DTO.
///
/// [2026-11 1차 개편] 기존 "오늘·주간·월간" 3종 체계를 폐기하고 "오늘의 운세"만
/// 남겨, 사주 FACT 엔진 + AI 해석("무당체" — 반말/단정체)으로 매일 하나의
/// 이어지는 글(text)을 내려받았다.
///
/// [2026-12 2차 개편 — 도완녀체] 사용자 피드백: 무당체는 어투가 강하고
/// 한자가 섞여 이해하기 어렵다. 계산 엔진/데이터는 전혀 바뀌지 않고,
/// "해석 기준"만 도완녀(dowanyeo_v2) 스타일로 교체한다(`saju_engine`
/// `POST /fortune/today/dowanyeo`, `admin_web`
/// `GET /api/public/fortune-period/{kind}` → `okResponse()`). 응답 형태도
/// "한 문단 text" → "말풍선 여러 개(talks[]) + headlineEmphasis + quote"로
/// 확장되었다(한자 완전 제거). 가입 시추 전 무당체로 저장된 과거 DB 결과는
/// talks 없이 text만 있을 수 있으므로 두 필드 모두 nullable로 두고 화면이
/// "talks가 있으면 talks를, 없으면 text 한 줄을 말풍선 1개로" 취급한다.
///
/// [절대 원칙] 이 파일은 서버 응답 JSON 구조를 1:1로 옮긴 것이며, 클라이언트
/// 쪽에서 문장 생성/가공 로직을 재구현하지 않는다.
library;

/// 운세 종류 — 이제 `today` 하나만 유효하다. 과거에는 `week`/`month`도
/// 있었으나 전면 삭제되었다(서버도 해당 kind를 410 Gone으로 응답한다).
/// enum 자체는 API 호출 시그니처 호환을 위해 유지한다.
enum FortuneKind { today }

extension FortuneKindX on FortuneKind {
  String get apiValue => 'today';

  static FortuneKind fromApiValue(String v) {
    if (v == 'today') return FortuneKind.today;
    throw ArgumentError('알 수 없는 fortune kind: $v');
  }
}

/// `period: { label, main, sub, until }` — 기간 표시 정보.
class FortunePeriodInfo {
  final String label; // "TODAY" (mono 라벨)
  final String main; // "11월 4일 화요일" 등 큰 타이틀
  final String sub; // "오늘 자정까지 같은 풀이가 유지돼요" 등 보조 설명
  final String? until; // 이 기간이 유지되는 종료 시각(ISO), 과거 조회 시 null일 수 있음

  const FortunePeriodInfo({
    required this.label,
    required this.main,
    required this.sub,
    this.until,
  });

  factory FortunePeriodInfo.fromJson(Map<String, dynamic> json) =>
      FortunePeriodInfo(
        label: json['label'] as String? ?? '',
        main: json['main'] as String? ?? '',
        sub: json['sub'] as String? ?? '',
        until: json['until'] as String?,
      );
}

/// 말풍선 1개 — 도완녀 선생님의 짧은 이야기 한 토막. [emphasis]는 본문 중
/// 강조 표시할 부분 문자열 목록(없으면 강조 없이 평문 렌더링).
class DowanyeoTalkBubble {
  final String text;
  final List<String> emphasis;

  const DowanyeoTalkBubble({required this.text, this.emphasis = const []});

  factory DowanyeoTalkBubble.fromJson(Map<String, dynamic> json) =>
      DowanyeoTalkBubble(
        text: json['text'] as String? ?? '',
        emphasis: (json['emphasis'] as List<dynamic>? ?? const [])
            .map((e) => e as String)
            .toList(),
      );
}

/// `GET /api/public/fortune-period/today` 성공 응답의 `data` 전체.
///
/// [스키마 변경 — 2026-11 1차] 기존 `seal/title/summary/flow/fields/caution`
/// (카드·섹션 분할 구조)을 전부 폐기하고, `headline`(한 줄 제목) +
/// `text`(두세 문단으로 이어지는 하나의 글)로 단순화했다.
///
/// [스키마 변경 — 2026-12 2차 도완녀체] `text` 대신 `talks`(말풍선 여러 개),
/// `headlineEmphasis`, `quote`를 추가로 내려받는다. 계산 엔진/데이터는 전혀
/// 바뀐 것 없으며, 오직 해석 문체만 변경되었다. `dayGanZhi`는 신규 결과에서
/// 항상 null이다(한자 노출 제거가 이 기능의 목적 자체). text/dayGanZhi는
/// 가입 시추 전(무당체) 저장된 과거 결과를 그대로 보여주기 위해 nullable로
/// 남겨둔다(마이그레이션/재생성 없음).
///
/// 화면 쪽에서는 [talks]가 비어있지 않으면 그대로 렌더링하고, 비어있으면
/// [text] 한 줄을 말풍선 1개로 간주해 렌더링하면 된다(과거 무당체 자료 호환).
class FortunePeriodResult {
  final FortuneKind kind;
  final String periodKey;
  final FortunePeriodInfo period;
  final String headline; // 4~12자 강렬한 한 줄 제목 (예: "내 힘을 믿고 도움도 받아요")
  final String? headlineEmphasis; // 헤드라인 중 강조할 부분 문자열(신규)
  final List<DowanyeoTalkBubble> talks; // 도완녀 선생님의 이야기(신규, 3~4개)
  final String? quote; // 마무리 한 줄 글귀(신규)
  final String? text; // @deprecated 무당체 시절 필드 — 과거 저장 결과 호환용
  final String? dayGanZhi; // @deprecated 한자 포함 원본 일진 — 신규 결과는 항상 null
  final List<String> luckyColor;
  final List<String> luckyDirection;
  final List<int> luckyNumber;
  final String source; // "llm" | "rule_fallback" | "cache"
  final bool isNew;
  final bool hasPrevious;

  /// 과거 결과 열람 API(`/{kind}/{periodKey}`) 응답에만 있는 플래그.
  final bool isPast;

  const FortunePeriodResult({
    required this.kind,
    required this.periodKey,
    required this.period,
    required this.headline,
    this.headlineEmphasis,
    this.talks = const [],
    this.quote,
    this.text,
    this.dayGanZhi,
    required this.luckyColor,
    required this.luckyDirection,
    required this.luckyNumber,
    required this.source,
    required this.isNew,
    required this.hasPrevious,
    this.isPast = false,
  });

  /// 화면 렌더링용 통합 말풍선 목록 — talks가 있으면 그대로, 없고 과거
  /// text만 있으면 한 줄짜리 text를 말풍선 1개로 간주한다.
  List<DowanyeoTalkBubble> get displayTalks {
    if (talks.isNotEmpty) return talks;
    final legacyText = text;
    if (legacyText != null && legacyText.trim().isNotEmpty) {
      return [DowanyeoTalkBubble(text: legacyText.trim())];
    }
    return const [];
  }

  factory FortunePeriodResult.fromJson(Map<String, dynamic> json) {
    final periodJson = json['period'] as Map<String, dynamic>?;
    return FortunePeriodResult(
      kind: FortuneKindX.fromApiValue(json['kind'] as String? ?? 'today'),
      periodKey: json['periodKey'] as String? ?? '',
      // [과거 결과 열람] `/{kind}/{periodKey}`는 `period` 필드를 내려주지
      // 않으므로(조회 전용, 기간 메타는 재계산하지 않음), 비어있는 기본값으로
      // 대체한다 — 화면은 이 경우 PastBanner로 과거임을 안내한다.
      period: periodJson != null
          ? FortunePeriodInfo.fromJson(periodJson)
          : const FortunePeriodInfo(label: '', main: '', sub: ''),
      headline: json['headline'] as String? ?? '',
      headlineEmphasis: json['headlineEmphasis'] as String?,
      talks: (json['talks'] as List<dynamic>? ?? const [])
          .map((e) => DowanyeoTalkBubble.fromJson(e as Map<String, dynamic>))
          .toList(),
      quote: json['quote'] as String?,
      text: json['text'] as String?,
      dayGanZhi: json['dayGanZhi'] as String?,
      luckyColor: (json['luckyColor'] as List<dynamic>? ?? const [])
          .map((e) => e as String)
          .toList(),
      luckyDirection: (json['luckyDirection'] as List<dynamic>? ?? const [])
          .map((e) => e as String)
          .toList(),
      luckyNumber: (json['luckyNumber'] as List<dynamic>? ?? const [])
          .map((e) => (e as num).toInt())
          .toList(),
      source: json['source'] as String? ?? 'rule_fallback',
      isNew: json['isNew'] as bool? ?? false,
      hasPrevious: json['hasPrevious'] as bool? ?? false,
      isPast: json['isPast'] as bool? ?? false,
    );
  }
}

/// `GET /today/history?limit=6` 응답의 `items[]` 1건 — `ArchiveList`용.
class FortuneArchiveItem {
  final String periodKey;
  final String headline;
  final String createdAt; // ISO

  const FortuneArchiveItem({
    required this.periodKey,
    required this.headline,
    required this.createdAt,
  });

  factory FortuneArchiveItem.fromJson(Map<String, dynamic> json) =>
      FortuneArchiveItem(
        periodKey: json['periodKey'] as String? ?? '',
        headline: json['headline'] as String? ?? '',
        createdAt: json['createdAt'] as String? ?? '',
      );
}
