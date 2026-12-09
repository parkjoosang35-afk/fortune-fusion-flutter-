import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../auth/application/auth_provider.dart';
import '../../domain/premium_saju_part.dart';
import '../premium_saju_flow.dart';
import '../premium_saju_theme.dart';
import '../widgets/premium_saju_screen_scaffold.dart';
import '../widgets/premium_saju_widgets.dart';

/// README §5 "11 풀이 열람 — 반응형 스크롤".
///
/// [DEV_PROMPT.md 4단계 반영] 웹의 IntersectionObserver와 동일한 효과를
/// Flutter에서는 "스크롤할 때마다 각 PART 섹션의 화면상 위치(전역 좌표)를
/// 직접 측정해 상단 고정 칩 바로 아래(활성 기준선)를 이미 지난 섹션 중
/// 가장 아래쪽 것을 '현재 읽는 중'으로 판정"하는 방식으로 구현한다
/// (`_updateActivePart`). 활성 PART가 바뀌면 ① 해당 칩을 금색으로 강조하고
/// ② 칩 바를 가로로 자동 스크롤해 그 칩이 항상 보이게 한다
/// (`_scrollChipIntoView`) — 탭으로 섹션 이동(기존 동작)과 스크롤에 따른
/// 자동 하이라이트(이번 추가)가 함께 동작한다.
///
/// **확대 충돌 방지:** 이 화면은 앱 전역 핀치 확대 동작을 바꾸지 않는다
/// (DEV_PROMPT.md 금지사항) — 별도의 핀치 제스처 핸들러를 추가하지 않고
/// 기본 스크롤만 사용한다. 활성 PART 판정도 스크롤 리스너에서 기존
/// RenderBox 좌표를 읽기만 할 뿐, 제스처나 스크롤 물리를 바꾸지 않는다.
class PremiumSajuReadingScreen extends StatefulWidget {
  const PremiumSajuReadingScreen({super.key, this.initialPart});

  final PremiumSajuPart? initialPart;

  @override
  State<PremiumSajuReadingScreen> createState() =>
      _PremiumSajuReadingScreenState();
}

class _PremiumSajuReadingScreenState extends State<PremiumSajuReadingScreen> {
  final ScrollController _scrollController = ScrollController();
  final Map<int, GlobalKey> _sectionKeys = {
    for (final p in kPremiumSajuParts) p.no: GlobalKey(),
  };
  final Map<int, GlobalKey> _chipKeys = {
    for (final p in kPremiumSajuParts) p.no: GlobalKey(),
  };
  bool _showToTop = false;

  /// 지금 화면에서 "읽는 중"으로 판정된 PART 번호. 상단 고정 칩 바에서
  /// 이 번호에 해당하는 칩만 금색으로 강조된다.
  int _activePartNo = kPremiumSajuParts.first.no;

  /// 상단 고정 칩 바(SliverPersistentHeader, 높이 54)의 바로 아래를
  /// "활성 기준선"으로 삼는다 — 이 선을 이미 지난(화면 위쪽으로 올라간)
  /// PART 섹션 중 가장 아래쪽 것이 "지금 읽는 중"인 섹션이다.
  /// IntersectionObserver의 rootMargin을 상단 고정 바 높이만큼 준 것과
  /// 동일한 효과.
  static const double _activeLineOffset = 54 + 16;

  static const List<String> _storyOrdinals = [
    '첫째',
    '둘째',
    '셋째',
    '넷째',
    '다섯째',
    '여섯째',
    '일곱째',
    '마지막',
  ];

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(() {
      final show = _scrollController.offset > 400;
      if (show != _showToTop) setState(() => _showToTop = show);
      _updateActivePart();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.initialPart != null) {
        _scrollTo(widget.initialPart!.no);
      }
      // 최초 레이아웃 직후에도 한 번 판정해 둔다(스크롤 이벤트가 아직
      // 발생하지 않은 첫 화면에서도 올바른 칩이 강조되도록).
      _updateActivePart();
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollTo(int partNo) {
    final ctx = _sectionKeys[partNo]?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOut,
      );
    }
  }

  /// 각 PART 섹션의 현재 화면상 y좌표(전역 좌표)를 읽어 "지금 읽는 중"인
  /// PART를 판정한다. 활성 기준선([_activeLineOffset])보다 위에 있는(이미
  /// 지나간) 섹션 중 가장 아래쪽 것을 고른다 — 아직 아무 섹션도 기준선을
  /// 지나지 않았으면(맨 위) 첫 PART를 기본값으로 둔다.
  void _updateActivePart() {
    int newActive = kPremiumSajuParts.first.no;
    for (final part in kPremiumSajuParts) {
      final ctx = _sectionKeys[part.no]?.currentContext;
      final box = ctx?.findRenderObject() as RenderBox?;
      if (box == null || !box.attached) continue;
      final dy = box.localToGlobal(Offset.zero).dy;
      if (dy <= _activeLineOffset) {
        newActive = part.no;
      }
    }
    if (newActive != _activePartNo) {
      setState(() => _activePartNo = newActive);
      _scrollChipIntoView(newActive);
    }
  }

  void _scrollChipIntoView(int partNo) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _chipKeys[partNo]?.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
          alignment: 0.5,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;
    final name = user?.realName?.trim().isNotEmpty == true
        ? user!.realName!
        : (user?.nickname ?? '회원');

    return PremiumSajuScreenScaffold(
      screenId: PremiumSajuScreenId.reading,
      resizeToAvoidBottomInset: false,
      child: Builder(
        builder: (context) {
          final colors = PremiumSajuTheme.of(context);
          return Stack(
            children: [
              CustomScrollView(
                controller: _scrollController,
                slivers: [
                  SliverAppBar(
                    pinned: false,
                    backgroundColor: Colors.transparent,
                    elevation: 0,
                    expandedHeight: 320,
                    leading: IconCircleButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      child: Icon(
                        Icons.arrow_back,
                        size: 18,
                        color: colors.ivory,
                      ),
                    ),
                    flexibleSpace: FlexibleSpaceBar(
                      background: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.asset(
                            'assets/premium_saju/art/hero.png',
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stack) =>
                                ColoredBox(color: colors.navy),
                          ),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  colors.navy.withValues(alpha: 0.3),
                                  colors.navy,
                                ],
                              ),
                            ),
                          ),
                          Positioned(
                            left: 24,
                            right: 24,
                            bottom: 20,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Text(
                                  '귀인지도 정통종합사주',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: PremiumSajuTokens.fontUi,
                                    fontSize: 12,
                                    color: colors.gold,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  '$name 님의 인생풀이',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: PremiumSajuTokens.fontDisplay,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 24,
                                    color: colors.ivory,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  '도완녀 선생님이 한 분 한 분의 사주를\n'
                                  '찬찬히 풀어 드립니다',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: PremiumSajuTokens.fontUi,
                                    fontSize: 13,
                                    color: colors.ivory2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: _PartChipsHeaderDelegate(
                      colors: colors,
                      onTap: _scrollTo,
                      activePartNo: _activePartNo,
                      chipKeys: _chipKeys,
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        const SizedBox(height: 20),
                        _LetterCard(colors: colors),
                        const SizedBox(height: 20),
                        const SajuSectionLabel(text: '한눈에 보기'),
                        const _OverviewGrid(),
                        const SizedBox(height: 10),
                        ...List.generate(kPremiumSajuParts.length, (i) {
                          final part = kPremiumSajuParts[i];
                          return Container(
                            key: _sectionKeys[part.no],
                            padding: const EdgeInsets.only(top: 28),
                            child: _StorySection(
                              ordinal: _storyOrdinals[i],
                              part: part,
                              colors: colors,
                            ),
                          );
                        }),
                        const SizedBox(height: 32),
                        _ClosingCard(colors: colors),
                        const SizedBox(height: 40),
                      ]),
                    ),
                  ),
                ],
              ),
              if (_showToTop)
                Positioned(
                  right: 16,
                  bottom: 16,
                  child: IconCircleButton(
                    onPressed: () => _scrollController.animateTo(
                      0,
                      duration: const Duration(milliseconds: 500),
                      curve: Curves.easeOut,
                    ),
                    child: Icon(
                      Icons.arrow_upward_rounded,
                      size: 18,
                      color: colors.ivory,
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

class _PartChipsHeaderDelegate extends SliverPersistentHeaderDelegate {
  _PartChipsHeaderDelegate({
    required this.colors,
    required this.onTap,
    required this.activePartNo,
    required this.chipKeys,
  });

  final PremiumSajuColors colors;
  final ValueChanged<int> onTap;

  /// 지금 "읽는 중"으로 판정된 PART 번호 — 이 번호의 칩만 금색으로 강조된다
  /// (IntersectionObserver 기반 자동 하이라이트, README §5 "11" 요구사항).
  final int activePartNo;

  /// 각 칩의 [GlobalKey] — 활성 칩이 바뀔 때 `Scrollable.ensureVisible`로
  /// 가로 칩 바를 자동 스크롤하기 위해 상위(`_PremiumSajuReadingScreenState`)
  /// 와 공유한다.
  final Map<int, GlobalKey> chipKeys;

  @override
  double get minExtent => 54;

  @override
  double get maxExtent => 54;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      color: colors.navy,
      alignment: Alignment.center,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: kPremiumSajuParts.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final part = kPremiumSajuParts[i];
          final active = part.no == activePartNo;
          return InkWell(
            key: chipKeys[part.no],
            onTap: () => onTap(part.no),
            borderRadius: BorderRadius.circular(999),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: active ? colors.gold : colors.card,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: active ? colors.gold : colors.line2,
                ),
                boxShadow: active
                    ? [
                        BoxShadow(
                          color: colors.gold.withValues(alpha: 0.35),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ]
                    : null,
              ),
              alignment: Alignment.center,
              child: Text(
                part.title,
                style: TextStyle(
                  fontFamily: PremiumSajuTokens.fontUi,
                  fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                  fontSize: 11.5,
                  color: active ? colors.navy : colors.ivory,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _PartChipsHeaderDelegate oldDelegate) =>
      oldDelegate.activePartNo != activePartNo;
}

class _LetterCard extends StatelessWidget {
  const _LetterCard({required this.colors});
  final PremiumSajuColors colors;

  @override
  Widget build(BuildContext context) {
    return SajuCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '도완녀 선생님의 편지',
            style: TextStyle(
              fontFamily: PremiumSajuTokens.fontUi,
              fontWeight: FontWeight.w800,
              fontSize: 13.5,
              color: colors.gold,
            ),
          ),
          const SizedBox(height: 8),
          SajuBodyText(
            '오랜 시간 당신의 여덟 글자를 들여다보았어요. 숫자와 기호 너머에는 '
            '한 사람이 걸어온 길과 앞으로 걸어갈 길이 함께 담겨 있었습니다. '
            '이 풀이가 그 길을 조금 더 또렷하게 비춰 드리기를 바랍니다.',
          ),
        ],
      ),
    );
  }
}

class _OverviewGrid extends StatelessWidget {
  const _OverviewGrid();

  static const _items = [
    ('나를 뜻하는 기운', '중심을 지키는 힘'),
    ('사주의 힘', '꾸준함이 쌓이는 흐름'),
    ('가장 필요한 기운', '사람과의 연결'),
    ('지금의 큰 흐름', '새로운 시작의 문턱'),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = PremiumSajuTheme.of(context);
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 1.6,
      children: _items.map((item) {
        return SajuCard(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                item.$1,
                style: TextStyle(
                  fontFamily: PremiumSajuTokens.fontUi,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  color: colors.ivory2,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                item.$2,
                style: TextStyle(
                  fontFamily: PremiumSajuTokens.fontUi,
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                  color: colors.ivory,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _StorySection extends StatelessWidget {
  const _StorySection({
    required this.ordinal,
    required this.part,
    required this.colors,
  });

  final String ordinal;
  final PremiumSajuPart part;
  final PremiumSajuColors colors;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(PremiumSajuTokens.radiusCard),
          child: Image.asset(
            part.artAsset,
            height: 140,
            width: double.infinity,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stack) => Container(
              height: 140,
              color: colors.tint,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          width: 3,
          height: 16,
          color: colors.gold,
        ),
        const SizedBox(height: 6),
        Text(
          '$ordinal 이야기 · ${part.title}',
          style: TextStyle(
            fontFamily: PremiumSajuTokens.fontDisplay,
            fontWeight: FontWeight.w800,
            fontSize: 19,
            color: colors.ivory,
          ),
        ),
        const SizedBox(height: 10),
        SajuBodyText(
          '${part.title}에 대한 이야기가 이 자리에 이어집니다. 도완녀 '
          '선생님의 시선으로 풀어낸 문장들이 한 걸음씩 당신의 삶을 '
          '비춰 줄 거예요.',
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.btn.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
            border: Border(left: BorderSide(color: colors.btn, width: 3)),
          ),
          child: Text(
            '“지금의 흐름을 믿고 천천히 나아가셔도 괜찮습니다.”',
            style: TextStyle(
              fontFamily: PremiumSajuTokens.fontUi,
              fontStyle: FontStyle.italic,
              fontSize: 13,
              color: colors.gold,
            ),
          ),
        ),
      ],
    );
  }
}

class _ClosingCard extends StatelessWidget {
  const _ClosingCard({required this.colors});
  final PremiumSajuColors colors;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          '당신은 굉장히 훌륭하십니다',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: PremiumSajuTokens.fontDisplay,
            fontWeight: FontWeight.w800,
            fontSize: 20,
            color: colors.ivory,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '— 도완녀',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: PremiumSajuTokens.fontUi,
            fontSize: 13,
            color: colors.gold,
          ),
        ),
        const SizedBox(height: 10),
        SajuBodyText(
          '이 인생풀이는 귀인지도 사주엔진의 계산을 바탕으로 작성되었으며, '
          '의료 · 투자 판단을 대신하지 않아요.',
          textAlign: TextAlign.center,
          fontSize: 12,
          color: colors.ivory2,
        ),
      ],
    );
  }
}
