/// [오늘의 운세 — 도완녀체 말풍선 화면]
///
/// [2026-11 전면 개편] 기존 "오늘/주간/월간" 3탭 + 총평·흐름·분야별·주의사항
/// 다중 섹션 구조를 폐기했다. 사용자 피드백("주간/월간은 거의 쓰레기 수준")에
/// 따라 주간/월간을 삭제하고, 오늘의 운세 하나만 남겼다.
///
/// [2026-12 2차 개편 — 도완녀체 네이비+금색 리스킨] 기존 "무당체 단일 서사
/// + 백자/보라 팔레트"를 폐기하고, `design_handoff_today_fortune/README.md`
/// 핸드오프에 따라 "도완녀체 말풍선 여러 개 + 네이비/금색 팔레트"로
/// 전면 교체한다. 계산 엔진/데이터는 전혀 바뀌지 않았다 — 오직 해석
/// 문체(서버)와 표시 방식(이 화면)만 바뀐다.
///
/// [범위 제외] 총운 게이지(0-100 점수)·등급 도장·기운이 좋은 때(12시진
/// 타임라인)·오늘을 위한 조언(좋아요/삼가요)은 엔진이 계산/제공하지 않는
/// 값이라 디자인 핸드오프에 있어도 이번 구현에서 제외한다(서버 응답
/// 그대로 반영 원칙 — 클라이언트가 임의로 값을 만들어내지 않는다).
///
/// [서버 연동] `FortunePeriodRepository.fetchCurrent(FortuneKind.today)`가
/// `GET /api/public/fortune-period/today`(get-or-create, 서버가 KST
/// 기준 period_key로 중복 생성을 막고, 신규 생성 시 saju_engine의 AI
/// 도완녀체 해석까지 호출한다)를 호출한다. 화면 진입 시 1회만 호출한
/// 결과를 메모리에 캐시해 재사용한다.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/util/original_result_capture.dart';
import '../../../core/util/save_filename.dart';
import '../../share/application/share_service.dart';
import '../../share/domain/share_result_model.dart';
import '../data/fortune_period_repository.dart';
import '../domain/fortune_period_model.dart';
import '../theme/dowanyeo_today_theme.dart';
import '../widgets/fortune_sigil.dart';
import 'dowanyeo_loading_view.dart';
import 'saju_input_screen.dart';

const String _kHeroAsset = 'assets/images/dowanyeo_today/dowanyeo_hero.png';

class FortunePeriodScreen extends StatefulWidget {
  const FortunePeriodScreen({super.key});

  @override
  State<FortunePeriodScreen> createState() => _FortunePeriodScreenState();
}

class _FortunePeriodScreenState extends State<FortunePeriodScreen> {
  final _repo = FortunePeriodRepository();
  static const _kind = FortuneKind.today;

  // [저장/공유 실제 구현 — 2026-12] 다른 결과 화면과 동일한 패턴으로
  // RepaintBoundary 캡처 키를 둔다. 이 화면은 헤더가 AppBar로 고정되어
  // 있고(스크롤 본문에 포함되지 않음) 본문 자체가 이미 SingleChildScrollView
  // 안에서 전부 레이아웃되는 일반 Column이라, leadingKeys 없이 캡처 대상
  // 영역(헤드라인+말풍선+행운 아이템)만 감싸는 하나의 키로 충분하다.
  final _originalResultKey = GlobalKey();

  bool _loaded = false;
  FortunePeriodResult? _result;
  String? _errorCode;
  String? _errorMessage;
  List<FortuneArchiveItem> _history = const [];

  // 지난 운세 열람 중 상태(ArchiveList → PastBanner).
  bool _viewingPast = false;
  bool _loadingPast = false;
  FortunePeriodResult? _pastResult;

  // [로딩 연출 최소 5.6초 — README §6] API가 빨리 응답해도 최소 5.6초는
  // 로딩 화면을 유지하고, 느리면 응답이 올 때까지 로딩 화면을 유지한다.
  bool _minLoadElapsed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    Future<void>.delayed(const Duration(milliseconds: 5600), () {
      if (!mounted) return;
      setState(() => _minLoadElapsed = true);
    });
  }

  Future<void> _load({bool force = false}) async {
    if (_loaded && !force) return; // 이미 이번 화면 진입에서 가져온 결과 재사용
    setState(() {
      _errorCode = null;
      _errorMessage = null;
    });

    final result = await _repo.fetchCurrent(_kind);
    if (!mounted) return;

    setState(() {
      if (result.success && result.data != null) {
        _result = result.data;
        _loaded = true;
      } else {
        _errorCode = result.errorCode;
        _errorMessage = result.errorMessage;
      }
    });

    if (result.success && result.data != null) {
      _loadHistory();
    } else if (result.errorCode == 'SAJU_REQUIRED') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _goRegister();
      });
    }
  }

  Future<void> _loadHistory() async {
    final res = await _repo.fetchHistory(_kind, limit: 6);
    if (!mounted) return;
    if (res.success && res.data != null) {
      setState(() => _history = res.data!);
    }
  }

  Future<void> _goRegister() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const SajuInputScreen(mode: SajuInputMode.first),
      ),
    );
    if (!mounted) return;
    // 등록 후 상태를 초기화하고 다시 조회한다.
    setState(() {
      _loaded = false;
      _result = null;
      _history = const [];
      _viewingPast = false;
      _pastResult = null;
    });
    _load(force: true);
  }

  Future<void> _openPast(String periodKey) async {
    if (periodKey == _result?.periodKey) return; // 현재 기간이면 그대로 둔다
    setState(() => _loadingPast = true);
    final res = await _repo.fetchPast(_kind, periodKey);
    if (!mounted) return;
    setState(() {
      _loadingPast = false;
      if (res.success && res.data != null) {
        _pastResult = res.data;
        _viewingPast = true;
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res.errorMessage ?? '지난 운세를 불러오지 못했습니다.')),
        );
      }
    });
  }

  void _backToCurrent() {
    setState(() {
      _viewingPast = false;
      _pastResult = null;
    });
  }

  // [하단 내비게이션 — 2026-12 버그 수정] 이 화면은 `/fortune-period`라는
  // 이름 있는 라우트로 등록되어 있고, 전역 라우터(`app_router.dart`의
  // `_pageNamed` → `wrapWithGlobalBottomNav`)가 이미 바깥쪽 Scaffold에
  // `MainBottomNavBar`를 자동으로 씌워준다. 이 화면 자체 Scaffold에도
  // `bottomNavigationBar`를 중복으로 넣으면 하단바가 두 줄로 겹쳐 보이는
  // 버그가 생긴다(실기기 리포트 확인) — 그래서 여기서는 절대 추가하지
  // 않는다. 로딩 화면이든 결과 화면이든 동일하게 전역 바 하나만 뜬다.
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DowanyeoColors.bg2,
      extendBodyBehindAppBar: true,
      appBar: _buildAppBar(context),
      body: _buildBody(),
    );
  }

  /// [README §6 로딩 시간] "연출 최소 5.6초. API 응답이 늦으면 응답 올
  /// 때까지 마지막 문구를 유지하고, 빠르면 5.6초를 채워요." — 즉 API가
  /// 먼저 끝나도(`_loaded==true`) 5.6초 타이머(`_minLoadElapsed`)가 끝나기
  /// 전까지는 로딩 화면을 계속 보여준다.
  bool get _showLoadingScreen {
    if (_errorCode == 'SAJU_REQUIRED') return true;
    if (!_loaded) return true;
    return !_minLoadElapsed;
  }

  PreferredSizeWidget? _buildAppBar(BuildContext context) {
    // 로딩 중에는 로딩 화면 자체가 전체 화면(뒤로가기 포함)을 그리므로
    // 상단바를 중복으로 띄우지 않는다.
    if (_showLoadingScreen) return null;
    // [README §5-2-①] 대표 사진이 상단바 뒤로 들어가므로(sticky, 처음엔
    // 투명) 상단바 배경을 투명하게 두고 아이콘 버튼에 반투명 원형 배경을
    // 둬 사진 위에서도 눈에 띄게 한다.
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: DowanyeoColors.glow,
      iconTheme: const IconThemeData(color: Colors.white),
      leading: Padding(
        padding: const EdgeInsets.only(left: 4),
        child: _CircleIconButton(
          icon: Icons.arrow_back,
          onTap: () => Navigator.of(context).maybePop(),
        ),
      ),
      title: const Text('오늘의 운세', style: DowanyeoType.appBarTitle),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: _CircleIconButton(icon: Icons.menu, onTap: () {}),
        ),
      ],
    );
  }

  Widget _buildBody() {
    // 오류가 이미 확정됐어도(`_errorCode != null`) 5.6초 최소 연출 시간이
    // 끝나기 전까지는 로딩 화면을 유지한다(짧은 깜빡임 방지, README §6).
    if (_showLoadingScreen) {
      return DowanyeoLoadingView(
        onBack: () => Navigator.of(context).maybePop(),
      );
    }
    if (!_loaded || _result == null) {
      return DecoratedBox(
        decoration: DowanyeoColors.screenBackground,
        child: SafeArea(
          child: _ErrorState(
            message: _errorMessage ?? '기운이 잠시 흐려졌어요',
            onRetry: () => _load(force: true),
          ),
        ),
      );
    }

    final showPast = _viewingPast && _pastResult != null;
    final data = showPast ? _pastResult! : _result!;

    return DecoratedBox(
      decoration: DowanyeoColors.screenBackground,
      child: RefreshIndicator(
        onRefresh: () => _load(force: true),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _HeroSection(),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (showPast) _PastBanner(onCurrent: _backToCurrent),
                    if (showPast) const SizedBox(height: 14),
                    OriginalResultScene(
                      captureKey: _originalResultKey,
                      background: DowanyeoColors.bg2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _HeadlineSection(result: data),
                          const SizedBox(height: 20),
                          _TalksCard(result: data),
                          if (data.luckyColor.isNotEmpty ||
                              data.luckyDirection.isNotEmpty ||
                              data.luckyNumber.isNotEmpty) ...[
                            const SizedBox(height: 20),
                            _LuckyItemsSection(result: data),
                          ],
                        ],
                      ),
                    ),
                    if (!showPast && _history.isNotEmpty) ...[
                      const SizedBox(height: 28),
                      _ArchiveSection(
                        items: _history,
                        currentKey: _result!.periodKey,
                        loading: _loadingPast,
                        onOpen: _openPast,
                      ),
                    ],
                    const SizedBox(height: 28),
                    _ClosingSection(
                      result: data,
                      captureKey: _originalResultKey,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 상단바 아이콘 버튼 — 36×36 원, 배경 `--card`, 테두리 `--line`
/// (README §5-2-①).
class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: DowanyeoColors.card,
          shape: BoxShape.circle,
          border: Border.all(color: DowanyeoColors.line),
        ),
        child: Icon(icon, size: 18, color: Colors.white),
      ),
    );
  }
}

/// ② 대표 사진 — 전체 폭 사진(README §5-2-②).
class _HeroSection extends StatelessWidget {
  const _HeroSection();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.zero,
      child: Transform.translate(
        offset: Offset.zero,
        child: AspectRatio(
          aspectRatio: 578 / 560,
          child: ClipRect(
            child: Stack(
              fit: StackFit.expand,
              children: [
                Transform.translate(
                  offset: const Offset(0, -0.06 * 560),
                  child: Image.asset(_kHeroAsset, fit: BoxFit.cover),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        DowanyeoColors.bg1,
                        Color(0x8C162036),
                        Colors.transparent,
                        Colors.transparent,
                        Color(0xBF162036),
                        DowanyeoColors.bg1,
                      ],
                      stops: [0.0, 0.14, 0.30, 0.52, 0.78, 1.0],
                    ),
                  ),
                ),
                ..._fireflies(context),
                Positioned(
                  left: 20,
                  bottom: 22,
                  right: 20,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0x800D172E),
                          borderRadius: BorderRadius.circular(
                            DowanyeoRadius.pill,
                          ),
                        ),
                        child: const Text(
                          '오늘의 운세 · 무료',
                          style: DowanyeoType.heroBadge,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text('도완녀 선생님', style: DowanyeoType.heroName),
                      const SizedBox(height: 4),
                      const Text(
                        '서울대 음대 출신 무당 · 민속학 문학박사',
                        style: DowanyeoType.heroBio,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _fireflies(BuildContext context) {
    const seeds = [
      [0.15, 0.20, 6.2],
      [0.35, 0.35, 5.6],
      [0.60, 0.15, 7.0],
      [0.80, 0.30, 6.5],
      [0.25, 0.55, 5.9],
      [0.70, 0.50, 7.3],
    ];
    final size = MediaQuery.of(context).size;
    final h = size.width * (560 / 578);
    return List.generate(seeds.length, (i) {
      final s = seeds[i];
      return Positioned(
        left: size.width * s[0],
        top: h * s[1],
        child: DowanyeoFirefly(durationSeconds: s[2], phase: i / seeds.length),
      );
    });
  }
}

/// ③ 헤드라인 — 날짜/간지 라벨 + 두 줄 헤드라인(강조어 금색).
class _HeadlineSection extends StatelessWidget {
  const _HeadlineSection({required this.result});
  final FortunePeriodResult result;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          result.period.label.isNotEmpty
              ? result.period.label
              : result.period.main,
          textAlign: TextAlign.center,
          style: DowanyeoType.dateLabel,
        ),
        const SizedBox(height: 14),
        _buildHeadline(),
        if (result.period.sub.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            result.period.sub,
            textAlign: TextAlign.center,
            style: DowanyeoType.bio,
          ),
        ],
      ],
    );
  }

  Widget _buildHeadline() {
    final headline = result.headline;
    final emphasis = result.headlineEmphasis;
    if (emphasis == null || emphasis.isEmpty || !headline.contains(emphasis)) {
      return Text(
        headline,
        textAlign: TextAlign.center,
        style: DowanyeoType.headline,
      );
    }
    final idx = headline.indexOf(emphasis);
    final before = headline.substring(0, idx);
    final after = headline.substring(idx + emphasis.length);
    return RichText(
      textAlign: TextAlign.center,
      text: TextSpan(
        children: [
          if (before.isNotEmpty)
            TextSpan(text: before, style: DowanyeoType.headline),
          TextSpan(text: emphasis, style: DowanyeoType.headlineEmphasis),
          if (after.isNotEmpty)
            TextSpan(text: after, style: DowanyeoType.headline),
        ],
      ),
    );
  }
}

/// ④ 도완녀 선생님의 이야기 — 말풍선 카드(README §5-2-④).
/// 과거 무당체 결과(talks 없음)는 [FortunePeriodResult.displayTalks]가
/// text 한 줄을 말풍선 1개로 포장해주므로 이 위젯은 talks 유무를 신경 쓸
/// 필요 없이 항상 displayTalks만 그대로 렌더링한다.
class _TalksCard extends StatelessWidget {
  const _TalksCard({required this.result});
  final FortunePeriodResult result;

  @override
  Widget build(BuildContext context) {
    final talks = result.displayTalks;
    return Container(
      padding: const EdgeInsets.all(18),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: DowanyeoColors.card,
        borderRadius: BorderRadius.circular(DowanyeoRadius.card),
        border: Border.all(color: DowanyeoColors.line),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -60,
            top: -60,
            child: FortuneSigil(
              size: 200,
              color: DowanyeoColors.glow,
              opacity: 0.18,
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('도완녀 선생님의 이야기', style: DowanyeoType.talksTitle),
              const SizedBox(height: 14),
              for (var i = 0; i < talks.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                _TalkBubble(talk: talks[i]),
              ],
              if (talks.isEmpty)
                const Text(
                  '오늘 하루도 평소의 흐름을 지키면 좋은 날이에요.',
                  style: DowanyeoType.talkBody,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TalkBubble extends StatelessWidget {
  const _TalkBubble({required this.talk});
  final DowanyeoTalkBubble talk;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: DowanyeoColors.bubbleBg,
        border: Border.all(color: DowanyeoColors.bubbleBorder),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(4),
          topRight: Radius.circular(18),
          bottomLeft: Radius.circular(18),
          bottomRight: Radius.circular(18),
        ),
      ),
      child: _buildText(),
    );
  }

  Widget _buildText() {
    if (talk.emphasis.isEmpty) {
      return Text(talk.text, style: DowanyeoType.talkBody);
    }
    final spans = <TextSpan>[];
    var remaining = talk.text;
    while (remaining.isNotEmpty) {
      int? hitIdx;
      String? hitWord;
      for (final word in talk.emphasis) {
        if (word.isEmpty) continue;
        final idx = remaining.indexOf(word);
        if (idx != -1 && (hitIdx == null || idx < hitIdx)) {
          hitIdx = idx;
          hitWord = word;
        }
      }
      if (hitIdx == null || hitWord == null) {
        spans.add(TextSpan(text: remaining, style: DowanyeoType.talkBody));
        break;
      }
      if (hitIdx > 0) {
        spans.add(
          TextSpan(
            text: remaining.substring(0, hitIdx),
            style: DowanyeoType.talkBody,
          ),
        );
      }
      spans.add(TextSpan(text: hitWord, style: DowanyeoType.talkEmphasis));
      remaining = remaining.substring(hitIdx + hitWord.length);
    }
    return RichText(text: TextSpan(children: spans));
  }
}

/// ⑤ 오늘의 행운 — 색/방향/숫자 3종(엔진이 계산한 고정 속성, 생년월일
/// 기준 부족한 오행 보완용. 날짜가 바뀌어도 변하지 않는다).
class _LuckyItemsSection extends StatelessWidget {
  const _LuckyItemsSection({required this.result});
  final FortunePeriodResult result;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text('오늘의 행운', style: DowanyeoType.sectionTitle),
            const SizedBox(width: 8),
            const Text(
              '✧',
              style: TextStyle(color: DowanyeoColors.glow, fontSize: 14),
            ),
          ],
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final items = <Widget>[
              if (result.luckyColor.isNotEmpty)
                _LuckyCell(label: '색', value: result.luckyColor.join(' · ')),
              if (result.luckyDirection.isNotEmpty)
                _LuckyCell(
                  label: '방향',
                  value: result.luckyDirection.join(' · '),
                ),
              if (result.luckyNumber.isNotEmpty)
                _LuckyCell(
                  label: '숫자',
                  value: result.luckyNumber.map((n) => '$n').join(' · '),
                ),
            ];
            final columns = constraints.maxWidth <= 340 ? 2 : items.length;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: items.map((item) {
                final w = (constraints.maxWidth - (columns - 1) * 8) / columns;
                return SizedBox(width: w, child: item);
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}

class _LuckyCell extends StatelessWidget {
  const _LuckyCell({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      decoration: BoxDecoration(
        color: const Color(0x0DFFFFFF),
        border: Border.all(color: DowanyeoColors.line),
        borderRadius: BorderRadius.circular(DowanyeoRadius.luckyCell),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('✦', style: DowanyeoType.luckyBig),
          const SizedBox(height: 6),
          Text(label, style: DowanyeoType.luckyLabel),
          const SizedBox(height: 2),
          Text(value, style: DowanyeoType.luckyValue),
        ],
      ),
    );
  }
}

/// `ArchiveList` — 지난 결과 목록(최대 6건, 최신순). 조회 전용.
class _ArchiveSection extends StatelessWidget {
  const _ArchiveSection({
    required this.items,
    required this.currentKey,
    required this.loading,
    required this.onOpen,
  });

  final List<FortuneArchiveItem> items;
  final String currentKey;
  final bool loading;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('지난 오늘의 운세', style: DowanyeoType.sectionTitle),
        const SizedBox(height: 14),
        Container(
          decoration: BoxDecoration(
            color: DowanyeoColors.card,
            borderRadius: BorderRadius.circular(DowanyeoRadius.card),
            border: Border.all(color: DowanyeoColors.line),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: items.asMap().entries.map((e) {
              final it = e.value;
              final isCurrent = it.periodKey == currentKey;
              return InkWell(
                onTap: loading ? null : () => onOpen(it.periodKey),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: isCurrent
                        ? DowanyeoColors.glow.withValues(alpha: 0.08)
                        : null,
                    border: e.key == 0
                        ? null
                        : const Border(
                            top: BorderSide(color: DowanyeoColors.line),
                          ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _formatWhen(it.createdAt),
                              style: DowanyeoType.archiveWhen,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              it.headline,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: DowanyeoType.archiveTitle,
                            ),
                          ],
                        ),
                      ),
                      Text(
                        isCurrent ? '보는 중' : '다시 보기',
                        style: isCurrent
                            ? DowanyeoType.archiveGo.copyWith(
                                color: DowanyeoColors.dim,
                              )
                            : DowanyeoType.archiveGo,
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  String _formatWhen(String iso) {
    final d = DateTime.tryParse(iso);
    if (d == null) return iso;
    final local = d.toLocal();
    return '${local.month}.${local.day}';
  }
}

/// `PastBanner` — 지난 운세 열람 중 상단 배너.
class _PastBanner extends StatelessWidget {
  const _PastBanner({required this.onCurrent});
  final VoidCallback onCurrent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0x1AC94A3B),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x4DC94A3B)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text('지난 운세를 보고 있어요', style: DowanyeoType.pastBanner),
          GestureDetector(
            onTap: onCurrent,
            child: const Text(
              '오늘의 운세로 ›',
              style: TextStyle(
                fontFamily: DowanyeoType.body,
                fontWeight: FontWeight.w800,
                fontSize: 13,
                color: DowanyeoColors.glow,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// ⑧ 마무리 — 인용구 + 서명 + 공유 버튼 + 안내(README §5-2-⑧).
class _ClosingSection extends StatelessWidget {
  const _ClosingSection({required this.result, required this.captureKey});
  final FortunePeriodResult result;
  final GlobalKey captureKey;

  @override
  Widget build(BuildContext context) {
    final quote = result.quote;
    return Column(
      children: [
        if (quote != null && quote.trim().isNotEmpty) ...[
          Text(
            '"${quote.trim()}"',
            textAlign: TextAlign.center,
            style: DowanyeoType.quote,
          ),
          const SizedBox(height: 10),
          const Text('도완녀 · 귀인지도', style: DowanyeoType.signature),
          const SizedBox(height: 24),
        ],
        SizedBox(
          width: double.infinity,
          height: 52,
          child: Material(
            color: DowanyeoColors.glow,
            borderRadius: BorderRadius.circular(DowanyeoRadius.button),
            child: InkWell(
              borderRadius: BorderRadius.circular(DowanyeoRadius.button),
              onTap: () => _shareResult(context, result),
              child: const Center(
                child: Text('오늘의 운세 공유하기', style: DowanyeoType.shareButton),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          height: 44,
          child: OutlinedButton(
            onPressed: () => saveOriginalResult(
              context,
              captureKey,
              name: buildSaveFileName('fortune_period', result.periodKey),
            ),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: DowanyeoColors.line),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(DowanyeoRadius.button),
              ),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.download_rounded,
                  size: 18,
                  color: DowanyeoColors.glow,
                ),
                SizedBox(width: 8),
                Text(
                  '이미지로 저장',
                  style: TextStyle(
                    fontFamily: DowanyeoType.body,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          '오늘의 운세는 매일 자정에 새로 열려요 · 무료',
          textAlign: TextAlign.center,
          style: DowanyeoType.footnote,
        ),
      ],
    );
  }

  /// [ShareResultType 선택 근거] `ShareResultType`/admin_web
  /// `share-og-config.ts`의 6개 카테고리(wish/tarot/saju/relationship/
  /// face/palm) 중 "오늘의 운세" 전용 값은 없다 — `fortune` 값은
  /// `@Deprecated`(레거시 전용, 신규 호출부 사용 금지)로 못박혀 있고 코드
  /// 주석이 명시적으로 "신규 공유는 saju를 사용할 것"이라 지시한다.
  /// 이에 따라 saju를 사용한다. payload의 `kind: 'fortune_period'`로 원본
  /// 출처를 구분해 남긴다.
  ///
  /// [2026-12 도완녀체] 공유 설명/요약은 `data.text`(과거 무당체 전용
  /// 필드, 신규 결과는 null)가 아니라 [displayTalks]를 이어붙인 문장을
  /// 쓴다 — talks가 있으면 talks를, 없으면(과거 결과) text를 그대로
  /// 재사용하는 동일한 호환 로직을 공유 경로에도 적용한다. `dayGanZhi`는
  /// 한자가 섞인 과거 필드라 신규 공유 payload에는 포함하지 않는다.
  void _shareResult(BuildContext context, FortunePeriodResult data) {
    final summary = data.displayTalks.map((t) => t.text).join(' ');
    final highlights = <String>[
      data.headline,
      if (data.luckyColor.isNotEmpty) '행운의 색: ${data.luckyColor.join(" · ")}',
      if (data.luckyDirection.isNotEmpty)
        '행운의 방향: ${data.luckyDirection.join(" · ")}',
      if (data.luckyNumber.isNotEmpty)
        '행운의 숫자: ${data.luckyNumber.join(" · ")}',
    ];
    ShareService.shareResult(
      context,
      // ignore: deprecated_member_use_from_same_package
      resultType: ShareResultType.saju,
      title: data.headline,
      description: summary,
      payload: {
        'kind': 'fortune_period',
        'period': data.period.main,
        'summary': summary,
        'highlights': highlights,
      },
      sourceRefId: data.periodKey,
      originalResultKey: captureKey,
    );
  }
}

/// 오류 상태 — 엔진/네트워크 오류 상태(사주 미입력은 자동 리다이렉트).
/// README §6 오류 문구: "기운이 잠시 흐려졌어요" + "다시 읽기" 버튼.
class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Transform.rotate(
              angle: math.pi / 36,
              child: const Icon(
                Icons.auto_awesome,
                color: DowanyeoColors.glow,
                size: 36,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              '기운이 잠시\n흐려졌어요',
              textAlign: TextAlign.center,
              style: DowanyeoType.errorTitle,
            ),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: DowanyeoType.errorBody,
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: Material(
                color: DowanyeoColors.glow,
                borderRadius: BorderRadius.circular(DowanyeoRadius.button),
                child: InkWell(
                  borderRadius: BorderRadius.circular(DowanyeoRadius.button),
                  onTap: onRetry,
                  child: const Center(
                    child: Text('다시 읽기', style: DowanyeoType.shareButton),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
