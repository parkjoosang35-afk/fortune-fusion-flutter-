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
/// [범위 메모] DEV_PROMPT.md 6단계 구현 순서의 4번 "Screen 11 scroll-reading"
/// 자체가 별도 세부 작업으로 예정돼 있어, 이 턴에서는 전체 스크롤 구조
/// (히어로 → 상단 고정 바로가기 칩 → 편지 카드 → 한눈에 보기 → 9개 이야기
/// → 마무리 → 맨 위로 버튼)를 1:1로 갖추되, IntersectionObserver 기반
/// "읽는 위치에 따라 칩이 노랑으로 바뀌는" 상호작용은 다음 단계에서
/// 정교화한다(지금은 탭하면 해당 섹션으로 스크롤만 이동).
///
/// **확대 충돌 방지:** 이 화면은 앱 전역 핀치 확대 동작을 바꾸지 않는다
/// (DEV_PROMPT.md 금지사항) — 별도의 핀치 제스처 핸들러를 추가하지 않고
/// 기본 스크롤만 사용한다.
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
  bool _showToTop = false;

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
    });
    if (widget.initialPart != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollTo(widget.initialPart!.no);
      });
    }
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
  _PartChipsHeaderDelegate({required this.colors, required this.onTap});

  final PremiumSajuColors colors;
  final ValueChanged<int> onTap;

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
          return InkWell(
            onTap: () => onTap(part.no),
            borderRadius: BorderRadius.circular(999),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: colors.line2),
              ),
              alignment: Alignment.center,
              child: Text(
                part.title,
                style: TextStyle(
                  fontFamily: PremiumSajuTokens.fontUi,
                  fontWeight: FontWeight.w600,
                  fontSize: 11.5,
                  color: colors.ivory,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _PartChipsHeaderDelegate oldDelegate) => false;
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
