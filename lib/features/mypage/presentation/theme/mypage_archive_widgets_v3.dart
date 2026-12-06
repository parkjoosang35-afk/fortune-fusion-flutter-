/// [마이페이지 v3 리뉴얼 — S06/S08] "운세 보관함" 히스토리 5종
/// (사주/타로/관상/손금/보관한 풀이)의 v3 공용 화면 틀.
///
/// `design_handoff_mypage_v3.zip` README §4 "S06 보관함 목록"/"S08 빈 화면"
/// 스펙을 Flutter 공용 위젯으로 포팅한다. 직전 "미니멀(한지 크림)" 버전
/// (`mypage_archive_widgets.dart`의 [MyPageArchiveScaffold]/
/// [MyPageArchiveRow]/[MyPageArchiveEmptyState])을 대체하는 v3 신규
/// 공용 위젯이며, 기존 Minimal 위젯 파일은 프로젝트 관례에 따라 삭제하지
/// 않고 유지한다(이 파일과 공존).
///
/// [범위 결정 — Minimal 리스킨 때와 동일] README는 히스토리 7종(사주·타로·
/// 관상·손금·운세 기록·보관한 풀이·궁합)을 "S06 하나로 공유"한다고
/// 설명하지만, 실제 코드베이스에서 Minimal 리스킨 당시에도 궁합
/// (`gunghap_story_screen.dart`)은 서버 전용 편집/삭제 기능과 완전히
/// 다른 전용 디자인 토큰(GHColors/GHText)을 쓰는 독립 화면이라 이 공용
/// 위젯 계열에 포함되지 않았다 — v3도 동일한 선례를 따라 궁합은 제외
/// 범위를 유지한다(§S07 풀이 상세가 "기존 전용 상세 화면 유지"로 제외된
/// 것과 같은 성격의 결정).
///
/// [로직은 그대로, 시각 틀만 v3로 교체] 각 화면의 데이터 조회 로직
/// (Provider.loadHistory(), 로컬 스토어 읽기 등)은 전혀 건드리지 않고,
/// 그 결과를 아래 v3 공용 위젯에 꽂아 렌더링만 교체한다.
library;

import 'package:flutter/material.dart';
import 'mypage_v3_icons.dart';
import 'mypage_v3_theme.dart';
import 'mypage_v3_widgets.dart';

/// README §4 S06 "보관함 목록" 화면 틀.
/// `MpV3AppHeader`(스크롤 반응) + 리드 문구 "{n}개의 풀이가 담겨 있어요" +
/// 본문(슬롯)을 조합한다. 알림/지갑 등 다른 v3 서브 화면과 동일하게
/// `ScrollController`로 `stuck` 상태를 자체 계산한다.
class MpV3ArchiveScaffold extends StatefulWidget {
  const MpV3ArchiveScaffold({
    super.key,
    required this.title,
    required this.itemCount,
    required this.isLoading,
    required this.body,
    this.onRefresh,
    this.trailing,
  });

  final String title;

  /// null이면 리드 문구를 숨긴다(로딩 중 또는 빈 상태일 때).
  final int? itemCount;
  final bool isLoading;
  final Widget body;
  final Future<void> Function()? onRefresh;

  /// 상단바 우측 옵션 액션. 공용 리스트 화면은 기본적으로 비워둔다.
  final Widget? trailing;

  @override
  State<MpV3ArchiveScaffold> createState() => _MpV3ArchiveScaffoldState();
}

class _MpV3ArchiveScaffoldState extends State<MpV3ArchiveScaffold> {
  final ScrollController _scrollController = ScrollController();
  bool _stuck = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    final stuck = _scrollController.offset > 8;
    if (stuck != _stuck) setState(() => _stuck = stuck);
  }

  @override
  Widget build(BuildContext context) {
    final itemCount = widget.itemCount;
    final content = CustomScrollView(
      controller: _scrollController,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            MpV3Spacing.subX,
            6,
            MpV3Spacing.subX,
            40,
          ),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              if (!widget.isLoading && itemCount != null && itemCount > 0) ...[
                Text(
                  '$itemCount개의 풀이가 담겨 있어요',
                  style: MpV3TextStyles.body,
                ),
                const SizedBox(height: 12),
              ],
              widget.body,
            ]),
          ),
        ),
      ],
    );

    return Scaffold(
      backgroundColor: MpV3Colors.bgBottom,
      body: MpV3Background(
        child: SafeArea(
          child: Column(
            children: [
              MpV3AppHeader(
                title: widget.title,
                stuck: _stuck,
                onBack: () => Navigator.of(context).pop(),
                trailing: widget.trailing,
              ),
              Expanded(
                child: widget.onRefresh == null
                    ? content
                    : RefreshIndicator(
                        color: MpV3Colors.gold,
                        backgroundColor: MpV3Colors.bgMid,
                        onRefresh: widget.onRefresh!,
                        child: content,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// README §4 S06 공용 리스트 행: 48px 썸네일(모서리 15, 남색 그라데이션 +
/// 금색 테두리 + 종류별 라인 아이콘) + 날짜(Mono 10px) + 제목(16px/800) +
/// 요약(1줄 말줄임) + 우측 chevR.
class MpV3ArchiveRow extends StatelessWidget {
  const MpV3ArchiveRow({
    super.key,
    required this.icon,
    required this.dateLabel,
    required this.title,
    required this.summary,
    required this.onTap,
    this.trailing,
  });

  /// 종류별 아이콘 키(saju/tarot/face/palm/book/bookmark 등).
  final String icon;
  final String dateLabel;
  final String title;
  final String summary;
  final VoidCallback? onTap;

  /// 우측 chevR 자리를 대체할 위젯(예: 삭제 버튼). null이면 기본 chevR.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(MpV3Radius.tile),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: MpV3Colors.cardGrad,
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: MpV3Colors.gold, width: 1),
                  ),
                  alignment: Alignment.center,
                  child: MpV3Icon(icon, size: 22, color: MpV3Colors.gold2),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        dateLabel,
                        style: const TextStyle(
                          fontFamily: MpV3Fonts.mono,
                          fontWeight: FontWeight.w500,
                          fontSize: 10,
                          letterSpacing: 1.5,
                          color: MpV3Colors.ink3,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        title,
                        style: const TextStyle(
                          fontFamily: MpV3Fonts.ui,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          color: MpV3Colors.ink,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (summary.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          summary,
                          style: const TextStyle(
                            fontFamily: MpV3Fonts.ui,
                            fontWeight: FontWeight.w500,
                            fontSize: 12,
                            color: MpV3Colors.ink3,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                trailing ??
                    const MpV3Icon('chevR', size: 18, color: MpV3Colors.ink3),
              ],
            ),
            const SizedBox(height: 2),
            Container(height: 1, color: MpV3Colors.hair2),
          ],
        ),
      ),
    );
  }
}

/// README §4 S08 빈 화면: 120px 점선 원 안에 종류별 아이콘 40px(투명도
/// 60%) + "아직 담긴 풀이가 없어요" + 금색 알약 버튼 "{종류} 보러 가기 ›".
class MpV3ArchiveEmptyState extends StatelessWidget {
  const MpV3ArchiveEmptyState({
    super.key,
    required this.icon,
    required this.ctaLabel,
    required this.onCta,
    this.title = '아직 담긴 풀이가 없어요',
    this.subtitle = '첫 풀이를 받으면 이곳에 차곡차곡 쌓여요',
  });

  final String icon;
  final String title;
  final String subtitle;
  final String ctaLabel;
  final VoidCallback onCta;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Column(
        children: [
          CustomPaint(
            painter: _DashedCirclePainter(),
            child: SizedBox(
              width: 120,
              height: 120,
              child: Center(
                child: Opacity(
                  opacity: 0.6,
                  child: MpV3Icon(icon, size: 40, color: MpV3Colors.gold),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            title,
            style: MpV3TextStyles.cardTitle,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: MpV3TextStyles.caption,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          GestureDetector(
            onTap: onCta,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 11,
              ),
              decoration: BoxDecoration(
                gradient: MpV3Colors.goldGrad,
                borderRadius: BorderRadius.circular(MpV3Radius.pill),
                boxShadow: MpV3Shadows.gold,
              ),
              child: Text(
                ctaLabel,
                style: const TextStyle(
                  fontFamily: MpV3Fonts.ui,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                  color: MpV3Colors.onGold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// S08 "120px 점선 원" 렌더링.
class _DashedCirclePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = MpV3Colors.gold.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final path = Path()
      ..addOval(Offset.zero & size);
    const dashWidth = 5.0;
    const dashGap = 4.0;
    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final next = distance + dashWidth;
        canvas.drawPath(
          metric.extractPath(distance, next.clamp(0, metric.length)),
          paint,
        );
        distance = next + dashGap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 로딩 중 공용 자리표시자. README §6 "로딩/오류" — "목록 자리에 S08의
/// 점선 원을 투명도 .4로 보여줌. 스켈레톤 UI는 쓰지 않음".
class MpV3ArchiveLoadingPlaceholder extends StatelessWidget {
  const MpV3ArchiveLoadingPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: 0.4,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Center(
          child: CustomPaint(
            painter: _DashedCirclePainter(),
            child: const SizedBox(width: 120, height: 120),
          ),
        ),
      ),
    );
  }
}
