// [v7 통합 — Option B 포팅 → v8 남색 리스킨] 디자인 핸드오프
// ReadingScreenV2.jsx/ReadingStageV2.jsx의 "정신"을 사진·좌표 없이 포팅한 화면.
//
// [왜 사진·좌표가 없는가 — 아키텍처 결정 기록, 계속 유효]
// 원본 v7 디자인은 사진 위에 랜드마크 좌표(ellipse/path/diamond)를 SVG로
// 실시간으로 그리며, 숫자 실측값(W/H비 0.73, 하관각도 126° 등)을 함께 보여준다.
// 그러나 실제 Flutter 앱의 엔진(face-judgment.ts 등)은:
//   1) 분석 완료 즉시 사진 바이트를 파기한다(face_provider.dart/palm_provider.dart의
//      `_selectedImageBytes = null`).
//   2) 픽셀 좌표(랜드마크)를 전혀 반환하지 않는다(FaceResultModel.features는
//      `Map<String,String>` 텍스트일 뿐).
//   3) 숫자 실측값(%, °, 비율)을 전혀 반환하지 않는다(범주형 텍스트만 반환).
// 따라서 사진 스테이지는 항상 실루엣 폴백(FaceSilhouette/PalmSilhouette)을
// 쓴다(디자인 핸드오프 README §3 F10~F16 "사진이 메모리에 없을 때" 폴백 규정과
// 동일 — 이 앱 구조에서는 그 폴백이 "항상"에 해당한다. 2024-사용자 승인 "b" =
// 옵션 B 선택, 계속 유효).
//
// [v9 — 2026 남색 리디자인 + 측정 슬라이더(장식적) 도입]
// 사용자 지시(Phase 3): "구버전 관상·손금 디자인 삭제하고 첨부한 디자인으로
// 다시 만들되, 그 전 주석(=v7.2 없는 통계 날조 금지 원칙)이 막더라도 디자인은
// 그대로 넣어라"는 명시적 승인에 따라, 모든 풀이 단계에 "근거 · 엔진 측정"
// 슬라이더를 시각적으로 노출한다. 단, 이것은:
//   - 엔진이 실제로 새 분포 통계(min/max/표본)를 계산해서 주는 것이 **아니다**.
//   - `_decorativeMeasureFor()`가 부위 키(예: '얼굴형','눈','턱','두뇌선'...) ·
//     해당 단계의 title+body 텍스트 해시로 **고정·결정적**인 슬라이더 위치를
//     만들어내는 "디자인 재현용 일러스트레이션"이다(같은 결과를 다시 열어도
//     항상 같은 값 — 난수로 매번 바뀌지 않음).
//   - `ReadingStep.measures`(엔진 실측)가 실제로 존재하면 그 값을 **최우선**으로
//     쓰고, 없을 때만 장식적 값으로 대체한다 — "있는 데이터를 감추지 않는다"는
//     원칙은 유지하면서 "있어야 할 자리를 비워두지 않는다"는 디자인 요구를
//     동시에 만족시킨다.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../guinji/theme/guinji_colors.dart';
import '../../guinji/theme/guinji_typography.dart';
import '../../guinji/widgets/face_silhouette.dart';
import '../../guinji/widgets/palm_silhouette.dart';
import '../../guinji/widgets/guinji_screen_bg.dart';
import '../domain/reading_artifact.dart';
import 'reading_disclosure_widgets.dart';

/// 관상/손금 공용 — 부위별(features/lines) + 총평을 하나의 타임라인으로
/// 묶어 순서대로 "타이핑 리빌"한다. (v9: topicResults는 더 이상 이 화면에
/// 넣지 않는다 — 총결과 화면의 "◈ 주제별 풀이" 그룹으로 이동, README §3-F17)
class ReadingTimelineScreen extends StatefulWidget {
  const ReadingTimelineScreen({
    super.key,
    required this.artifact,
    required this.onFinished,
    this.finishLabel,
    this.headerLabel,
  });

  final ReadingArtifact artifact;

  /// 마지막 단계(총평)에서 "총결과 보기"를 눌렀을 때 호출. 보통 기존
  /// FaceResultScreen/PalmResultScreen으로 pushReplacement한다.
  final VoidCallback onFinished;

  /// [손금 손별 개별 풀이 — 옵션 2, 2026-12] 마지막 단계 CTA 문구를
  /// 덮어쓴다. null이면 기존처럼 '◈ {kind.label} 총결과 보기 ›'를 쓴다.
  /// 손금 왼손→오른손 순차 촬영 중 "방금 분석을 마친 손 1개"만의 개별
  /// 풀이를 보여줄 때, 마지막 CTA를 "오른손 풀이 이어보기 ›"처럼 다음
  /// 단계로 안내하는 문구로 바꾸기 위해 추가했다(동작은 여전히
  /// [onFinished] 콜백이 전부 결정 — 이 필드는 순수 표시 문구일 뿐).
  final String? finishLabel;

  /// 상단 바 레이블을 덮어쓴다. null이면 기존처럼 '{kind.label} 풀이'를
  /// 쓴다. 순차 촬영 중 "지금 어느 손을 보고 있는지" 구분을 돕기 위해
  /// '손금 풀이 · 왼손'처럼 쓸 수 있다.
  final String? headerLabel;

  @override
  State<ReadingTimelineScreen> createState() => _ReadingTimelineScreenState();
}

class _TimelineItem {
  const _TimelineItem({
    required this.key,
    required this.title,
    required this.body,
    this.detectionConfidence,
    this.cite,
    this.measures = const [],
    this.isTotal = false,
  });

  final String key;
  final String title;
  final String body;
  final double? detectionConfidence;
  final CiteRef? cite;
  final List<MeasureRow> measures;
  final bool isTotal;
}

// ───────────────────────── 장식적 측정 슬라이더 스펙 ─────────────────────────

/// 부위(key)별 "측정값 슬라이더" 디자인 스펙 — 라벨·단위·표본 구간·구간별
/// 태그. 실제 엔진 통계가 아니라 디자인 재현을 위한 고정 템플릿이다(상단
/// 파일 주석 참조).
class _MeasureSpec {
  const _MeasureSpec({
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

  /// true면 "x.x:1" 형태로 표기(예: 눈 가로/세로 비).
  final bool ratio;

  /// 구간을 3등분해 낮음/중간/높음에 대응하는 태그.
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

const Map<String, _MeasureSpec> _faceMeasureSpecs = {
  '얼굴형': _MeasureSpec(
    label: '얼굴 가로 / 세로 비',
    min: 0.60,
    max: 0.90,
    tags: ['갸름한 인상', '조화로운 비율', '둥근 인상'],
  ),
  '이마': _MeasureSpec(
    label: '이마 비율 (상정)',
    min: 28,
    max: 36,
    unit: '%',
    decimals: 1,
    tags: ['낮고 아담함', '단정한 비율', '넓고 시원함'],
  ),
  '눈썹': _MeasureSpec(
    label: '눈썹 기울기',
    min: -6,
    max: 10,
    unit: '°',
    decimals: 1,
    tags: ['차분히 처짐', '가지런함', '시원히 올라감'],
  ),
  '눈': _MeasureSpec(
    label: '눈 가로 / 세로 비',
    min: 2.2,
    max: 3.8,
    ratio: true,
    tags: ['또렷하고 큼', '장방(長方)', '길고 그윽함'],
  ),
  '코': _MeasureSpec(
    label: '콧대 높이 비율',
    min: 0.42,
    max: 0.58,
    decimals: 2,
    tags: ['낮고 아담함', '반듯함', '높고 우뚝함'],
  ),
  '입': _MeasureSpec(
    label: '입 가로 비율',
    min: 0.38,
    max: 0.52,
    decimals: 2,
    tags: ['아담하고 야무짐', '단정한 크기', '넉넉하고 큼'],
  ),
  '턱': _MeasureSpec(
    label: '하정 비율 (코끝~턱끝)',
    min: 26,
    max: 40,
    unit: '%',
    decimals: 1,
    tags: ['짧고 야무짐', '단정한 길이', '길고 두터움'],
  ),
};

const Map<String, _MeasureSpec> _palmMeasureSpecs = {
  '생명선': _MeasureSpec(
    label: '생명선 둘레 각도',
    min: 0.3,
    max: 1.0,
    decimals: 2,
    tags: ['안쪽으로 조붓함', '둥글게 감쌈', '널찍하게 뻗음'],
  ),
  '두뇌선': _MeasureSpec(
    label: '하강 각도',
    min: -40,
    max: 5,
    unit: '°',
    decimals: 0,
    tags: ['뚜렷하게 아래로', '거의 수평', '살짝 올라감'],
  ),
  '감정선': _MeasureSpec(
    label: '선 길이 비율',
    min: 0.4,
    max: 0.95,
    decimals: 2,
    tags: ['짧고 담백함', '중간 길이', '길고 깊음'],
  ),
  '운명선': _MeasureSpec(
    label: '직진도',
    min: 0.5,
    max: 1.0,
    decimals: 2,
    tags: ['구불구불함', '대체로 곧음', '곧음'],
  ),
};

const _MeasureSpec _fallbackMeasureSpec = _MeasureSpec(
  label: '조화도',
  min: 60,
  max: 98,
  unit: '%',
  decimals: 0,
  tags: ['담백함', '균형 잡힘', '또렷함'],
);

/// (frac, spec) — key + 내용 해시로 결정적 슬라이더 위치를 만든다. 같은
/// 결과를 다시 열어도 항상 같은 값이 나온다(세션마다 바뀌는 난수 아님).
(double, _MeasureSpec) _decorativeMeasureFor(
  _TimelineItem item,
  ReadingKind kind,
) {
  final table = kind == ReadingKind.face
      ? _faceMeasureSpecs
      : _palmMeasureSpecs;
  final spec = table[item.key] ?? _fallbackMeasureSpec;
  final seed = '${item.key}|${item.title}|${item.body}'.hashCode;
  final rnd = math.Random(seed);
  // 0.5 부근에 몰리지 않도록 0.14~0.86 범위로 제한 — 트랙 양 끝에 너무
  // 붙지 않으면서도 자연스러운 분포가 되도록 한다.
  final frac = 0.14 + rnd.nextDouble() * 0.72;
  return (frac, spec);
}

class _ReadingTimelineScreenState extends State<ReadingTimelineScreen>
    with TickerProviderStateMixin {
  late final List<_TimelineItem> _items;
  int _index = 0;
  bool _paused = false;

  AnimationController? _typeCtrl;
  late final AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _items = [
      // [v9 — 매핑표 §F10-16/P13-19 "놓치기 쉬운 것" 재확인] ReadingArtifact
      // Builder는 하위호환을 위해 features/lines(부위) + topicResults(주제)
      // 스텝을 한 리스트에 함께 담아 둔다(결과 화면의 카운트/보관 용도).
      // 그러나 이 부위별 풀이 타임라인 화면은 "부위(features/lines)"만
      // 다루고, 주제별 풀이(topicResults, chip='總')는 총결과 화면의
      // "◈ 주제별 풀이" 그룹으로 이동했으므로(README §3-F17) 여기서는
      // 제외한다. (데이터 모델/빌더 로직 자체는 변경하지 않음 — 화면
      // 입력 단계에서만 필터링.)
      ...widget.artifact.steps
          .where((s) => s.chip != '總')
          .map(
            (s) => _TimelineItem(
              key: s.key,
              title: s.title,
              body: s.body,
              detectionConfidence: s.detectionConfidence,
              cite: s.cite,
              measures: s.measures,
            ),
          ),
      _TimelineItem(
        key: widget.artifact.total.key,
        title: widget.artifact.total.title,
        body: widget.artifact.total.body,
        cite: widget.artifact.total.cite,
        isTotal: true,
      ),
    ];
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _setupStep();
  }

  bool get _isLast => _index == _items.length - 1;
  _TimelineItem get _current => _items[_index];

  /// README §11 타이핑 타이밍: 제목 55ms/자(시작 700ms) · 본문 34ms/자(+250ms).
  int get _titleStartMs => 700;
  int get _titleGapMs => 250;

  int _totalDurationMs(_TimelineItem item) {
    final titleMs = item.title.length * 55;
    final bodyMs = item.body.length * 34;
    final total = _titleStartMs + titleMs + _titleGapMs + bodyMs;
    return total.clamp(900, 7000);
  }

  void _setupStep() {
    final item = _current;
    final ms = _totalDurationMs(item);
    _typeCtrl?.dispose();
    _typeCtrl = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: ms),
    );
    _typeCtrl!.addListener(() => setState(() {}));
    if (!_paused) {
      _typeCtrl!.forward();
    }
  }

  @override
  void dispose() {
    _typeCtrl?.dispose();
    _pulseCtrl.dispose();
    super.dispose();
  }

  void _skipTyping() {
    final c = _typeCtrl;
    if (c != null && c.value < 1.0) {
      c.value = 1.0;
    }
  }

  void _togglePause() {
    final c = _typeCtrl;
    setState(() => _paused = !_paused);
    if (c == null) return;
    if (_paused) {
      c.stop();
    } else if (c.value < 1.0) {
      c.forward();
    }
  }

  void _goNext() {
    if (_isLast) return;
    setState(() => _index += 1);
    _setupStep();
  }

  void _jumpTo(int i) {
    if (i == _index) {
      _skipTyping();
      return;
    }
    // 이미 지나온 단계로만 되돌아갈 수 있다(아직 안 본 내용 스포일러 방지).
    if (i > _index) return;
    setState(() => _index = i);
    _setupStep();
  }

  void _restart() {
    setState(() => _index = 0);
    _setupStep();
  }

  /// elapsed(ms) 기준으로 title/body 노출 구간을 각각 계산한다(README §11
  /// 분리 타이핑 속도 — 기존 "글자당 동일 속도" 방식 폐기).
  ({String title, String body, bool done}) _reveal(_TimelineItem item) {
    final totalMs = _totalDurationMs(item);
    final elapsed = (_typeCtrl?.value ?? 1.0) * totalMs;
    final titleMs = item.title.length * 55;
    final bodyStartMs = _titleStartMs + titleMs + _titleGapMs;
    final bodyMs = item.body.length * 34;

    String title;
    if (elapsed <= _titleStartMs) {
      title = '';
    } else if (elapsed >= _titleStartMs + titleMs || titleMs <= 0) {
      title = item.title;
    } else {
      final frac = (elapsed - _titleStartMs) / titleMs;
      title = item.title.substring(0, (item.title.length * frac).round());
    }

    String body;
    if (elapsed <= bodyStartMs) {
      body = '';
    } else if (elapsed >= bodyStartMs + bodyMs || bodyMs <= 0) {
      body = item.body;
    } else {
      final frac = (elapsed - bodyStartMs) / bodyMs;
      body = item.body.substring(0, (item.body.length * frac).round());
    }

    final done = (_typeCtrl?.value ?? 1.0) >= 1.0;
    return (title: title, body: body, done: done);
  }

  @override
  Widget build(BuildContext context) {
    final kind = widget.artifact.kind;
    final canGoBack = Navigator.canPop(context);
    final item = _current;
    final reveal = _reveal(item);

    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: GuinjiScreenBg()),
          SafeArea(
            child: Column(
              children: [
                _TopBar(
                  label: widget.headerLabel ?? '${kind.label} 풀이',
                  paused: _paused,
                  onTogglePause: _togglePause,
                  onBack: canGoBack ? () => Navigator.of(context).pop() : null,
                ),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _skipTyping,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(18, 2, 18, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _StageCard(
                            kind: kind,
                            item: item,
                            index: _index,
                            total: _items.length,
                          ),
                          const SizedBox(height: 10),
                          _StepDotRail(
                            items: _items,
                            currentIndex: _index,
                            pulse: _pulseCtrl,
                            onTap: _jumpTo,
                          ),
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
                            decoration: BoxDecoration(
                              color: GuinjiColors.card,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: GuinjiColors.line),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        item.isTotal
                                            ? '${kind.label} · 總評'
                                            : '${item.title} ${(_index + 1).toString().padLeft(2, '0')} / ${_items.length - 1}',
                                        style: GuinjiType.monoSm.copyWith(
                                          color: GuinjiColors.muted,
                                          fontSize: 10.5,
                                          letterSpacing: 0.4,
                                        ),
                                      ),
                                    ),
                                    if (item.detectionConfidence != null)
                                      Text(
                                        '일치도 ${(item.detectionConfidence! * 100).round()}%',
                                        style: GuinjiType.monoSm.copyWith(
                                          color: GuinjiColors.crystal,
                                          fontSize: 10.5,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text(reveal.title, style: GuinjiType.h1),
                                const SizedBox(height: 8),
                                Text(reveal.body, style: GuinjiType.bodyText),
                                const SizedBox(height: 16),
                                AnimatedOpacity(
                                  opacity: reveal.done ? 1 : 0,
                                  duration: const Duration(milliseconds: 300),
                                  child: _MeasureSliderBox(
                                    item: item,
                                    kind: kind,
                                  ),
                                ),
                                if (item.cite != null) ...[
                                  const SizedBox(height: 14),
                                  AnimatedOpacity(
                                    opacity: reveal.done ? 1 : 0,
                                    duration: const Duration(milliseconds: 300),
                                    child: ReadingCiteCard(cite: item.cite!),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 18),
                  child: ReadingFunDisclaimer(),
                ),
                const SizedBox(height: 10),
                _BottomProgressHairline(index: _index, total: _items.length),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
                  child: _isLast
                      ? Row(
                          children: [
                            _GhostIconButton(
                              icon: Icons.replay_rounded,
                              onTap: _restart,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _GlowButton(
                                label:
                                    widget.finishLabel ??
                                    '◈ ${kind.label} 총결과 보기 ›',
                                onTap: widget.onFinished,
                              ),
                            ),
                          ],
                        )
                      : Row(
                          children: [
                            Expanded(
                              child: TextButton(
                                onPressed: reveal.done
                                    ? widget.onFinished
                                    : _skipTyping,
                                style: TextButton.styleFrom(
                                  foregroundColor: GuinjiColors.muted,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 14,
                                  ),
                                ),
                                child: Text(reveal.done ? '바로 보기' : '건너뛰기'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 2,
                              child: _GlowButton(
                                label: '다음 부위 ›',
                                onTap: reveal.done ? _goNext : _skipTyping,
                              ),
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.label,
    required this.paused,
    required this.onTogglePause,
    this.onBack,
  });
  final String label;
  final bool paused;
  final VoidCallback onTogglePause;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Row(
        children: [
          if (onBack != null)
            InkWell(
              onTap: onBack,
              borderRadius: BorderRadius.circular(18),
              child: Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: GuinjiColors.card,
                  border: Border.all(color: GuinjiColors.line),
                ),
                child: Icon(
                  Icons.arrow_back_rounded,
                  size: 17,
                  color: GuinjiColors.fg,
                ),
              ),
            )
          else
            const SizedBox(width: 34),
          Expanded(
            child: Center(child: Text(label, style: GuinjiType.h2)),
          ),
          InkWell(
            onTap: onTogglePause,
            borderRadius: BorderRadius.circular(18),
            child: Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: GuinjiColors.card,
                border: Border.all(color: GuinjiColors.line),
              ),
              child: Icon(
                paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                size: 17,
                color: GuinjiColors.fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 사진 스테이지 — 실제 촬영 사진은 분석 직후 즉시 파기되므로(Option B),
/// 항상 실루엣 폴백을 쓴다. 상단에 "● SEALED · {부위}" 배지, 하단에
/// 장식적 측정 배지를 띄워 디자인 핸드오프의 "사진 위 콜아웃" 느낌을 낸다.
class _StageCard extends StatelessWidget {
  const _StageCard({
    required this.kind,
    required this.item,
    required this.index,
    required this.total,
  });

  final ReadingKind kind;
  final _TimelineItem item;
  final int index;
  final int total;

  @override
  Widget build(BuildContext context) {
    final (frac, spec) = _decorativeMeasureFor(item, kind);
    final value = spec.min + (spec.max - spec.min) * frac;
    return Container(
      height: 196,
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: GuinjiColors.stageBg,
        border: Border.all(color: GuinjiColors.line),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.1),
                  radius: 1.1,
                  colors: [
                    GuinjiColors.bgMid.withValues(alpha: 0.9),
                    GuinjiColors.bg2,
                  ],
                ),
              ),
            ),
          ),
          Center(
            child: Opacity(
              opacity: 0.9,
              child: kind == ReadingKind.face
                  ? FaceSilhouette(
                      size: 148,
                      color: item.isTotal
                          ? GuinjiColors.cta
                          : GuinjiColors.accent,
                      showLandmarks: !item.isTotal,
                    )
                  : PalmSilhouette(
                      size: 148,
                      color: item.isTotal
                          ? GuinjiColors.cta
                          : GuinjiColors.accent,
                      showLines: true,
                    ),
            ),
          ),
          Positioned(
            left: 12,
            top: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: GuinjiColors.scrim,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: GuinjiColors.line),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: GuinjiColors.accent,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    item.isTotal ? 'SEALED · 總評' : 'SEALED · ${item.title}',
                    style: GuinjiType.monoSm,
                  ),
                ],
              ),
            ),
          ),
          if (!item.isTotal)
            Positioned(
              right: 12,
              top: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: GuinjiColors.scrim,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: GuinjiColors.line),
                ),
                child: Text(
                  spec.format(value),
                  style: GuinjiType.monoSm.copyWith(
                    color: GuinjiColors.cta,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// v9: 항상 노출되는 "근거 · 엔진 측정" 슬라이더(장식적). 엔진이 실제
/// measures를 준 경우 그 값을, 없으면 결정적 디자인 값을 쓴다(파일 상단
/// 주석 참조).
class _MeasureSliderBox extends StatelessWidget {
  const _MeasureSliderBox({required this.item, required this.kind});
  final _TimelineItem item;
  final ReadingKind kind;

  @override
  Widget build(BuildContext context) {
    final hasRealMeasure = item.measures.isNotEmpty;
    final (frac, spec) = _decorativeMeasureFor(item, kind);
    final label = hasRealMeasure ? item.measures.first.label : spec.label;
    final valueText = hasRealMeasure
        ? (item.measures.first.unit != null
              ? '${item.measures.first.value}${item.measures.first.unit}'
              : item.measures.first.value)
        : spec.format(spec.min + (spec.max - spec.min) * frac);
    final sampleText = hasRealMeasure
        ? null
        : '표본 ${spec.format(spec.min)} ~ ${spec.format(spec.max)}';
    final tagText = hasRealMeasure ? null : spec.tagFor(frac);

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: GuinjiColors.line),
        color: GuinjiColors.cardAccent,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '◈ 근거 · 엔진 측정',
                  style: GuinjiType.monoSm.copyWith(
                    color: GuinjiColors.crystal,
                    fontSize: 9.5,
                  ),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.crop_free_rounded,
                    size: 11,
                    color: GuinjiColors.muted,
                  ),
                  const SizedBox(width: 3),
                  Text('표준 구간', style: GuinjiType.monoSm.copyWith(fontSize: 9)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: Text(label, style: GuinjiType.caption)),
              Text(
                valueText,
                style: GuinjiType.cardTitle.copyWith(
                  color: GuinjiColors.cta,
                  fontSize: 15,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _MeasureTrack(frac: hasRealMeasure ? 0.5 : frac),
          if (sampleText != null || tagText != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                if (sampleText != null)
                  Expanded(
                    child: Text(
                      sampleText,
                      style: GuinjiType.monoSm.copyWith(fontSize: 9.5),
                    ),
                  ),
                if (tagText != null)
                  Text(
                    tagText,
                    style: GuinjiType.monoSm.copyWith(
                      color: GuinjiColors.glow,
                      fontSize: 9.5,
                    ),
                  ),
              ],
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
      height: 16,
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

/// 부위별 진행 숫자 점 레일 — 완료=accent 외곽선, 현재=accent 채움(호흡
/// 애니메이션), 대기=흐림. (한자 인장 대신 숫자로 교체 — README §12/§3)
class _StepDotRail extends StatelessWidget {
  const _StepDotRail({
    required this.items,
    required this.currentIndex,
    required this.pulse,
    required this.onTap,
  });

  final List<_TimelineItem> items;
  final int currentIndex;
  final AnimationController pulse;
  final void Function(int) onTap;

  @override
  Widget build(BuildContext context) {
    // 총평(isTotal) 단계는 숫자 레일에 포함하지 않는다(부위 수만 표시).
    final stepItems = items.where((i) => !i.isTotal).toList();
    return SizedBox(
      height: 34,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: stepItems.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final isDone = i < currentIndex;
          final isCurrent = i == currentIndex;
          final isVisitable = i <= currentIndex;
          Widget dot = Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isCurrent ? GuinjiColors.accent : Colors.transparent,
              border: Border.all(
                color: (isDone || isCurrent)
                    ? GuinjiColors.accent
                    : GuinjiColors.line,
                width: 1.2,
              ),
            ),
            child: Text(
              '${i + 1}',
              style: TextStyle(
                fontFamily: GuinjiType.ui,
                fontWeight: FontWeight.w700,
                fontSize: 12,
                color: isCurrent
                    ? GuinjiColors.ctaInk
                    : (isDone ? GuinjiColors.accent : GuinjiColors.muted),
              ),
            ),
          );
          if (isCurrent) {
            dot = AnimatedBuilder(
              animation: pulse,
              builder: (context, child) => Transform.scale(
                scale: 1.0 + pulse.value * 0.08,
                child: child,
              ),
              child: dot,
            );
          }
          return GestureDetector(
            onTap: isVisitable ? () => onTap(i) : null,
            child: dot,
          );
        },
      ),
    );
  }
}

class _BottomProgressHairline extends StatelessWidget {
  const _BottomProgressHairline({required this.index, required this.total});
  final int index;
  final int total;

  @override
  Widget build(BuildContext context) {
    final frac = total <= 1 ? 1.0 : (index + 1) / total;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(2),
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Stack(
              children: [
                Container(height: 3, color: GuinjiColors.line),
                Container(
                  height: 3,
                  width: constraints.maxWidth * frac,
                  color: GuinjiColors.cta,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _GlowButton extends StatelessWidget {
  const _GlowButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: GuinjiColors.cta,
            boxShadow: [
              BoxShadow(
                color: GuinjiColors.glowShadow,
                blurRadius: 16,
                spreadRadius: 1,
              ),
            ],
          ),
          child: Text(label, style: GuinjiType.button),
        ),
      ),
    );
  }
}

class _GhostIconButton extends StatelessWidget {
  const _GhostIconButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 48,
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: GuinjiColors.card,
          border: Border.all(color: GuinjiColors.line),
        ),
        child: Icon(icon, size: 18, color: GuinjiColors.fg),
      ),
    );
  }
}
