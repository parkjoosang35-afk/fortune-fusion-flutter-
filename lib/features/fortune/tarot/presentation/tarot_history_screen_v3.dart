import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/web_ads/web_ad_config.dart';
import '../../../../core/web_ads/widgets/web_ad_in_page.dart';
import '../../../mypage/presentation/theme/mypage_archive_widgets_v3.dart';
import '../application/tarot_provider.dart';

/// [마이페이지 v3 리뉴얼 — S06/S08] design_handoff_mypage_v3.zip README
/// "S06 보관함 목록"/"S08 빈 화면" 스펙에 따라 v3 공용 위젯
/// ([MpV3ArchiveScaffold]/[MpV3ArchiveRow]/[MpV3ArchiveEmptyState])으로
/// 리스킨한다. 직전 "미니멀(한지 크림)" 버전(`tarot_history_screen.dart`)을
/// 대체하며, 기존 파일은 프로젝트 관례에 따라 삭제하지 않고 유지한다.
/// [TarotProvider.loadHistory] 데이터 조회 로직 및 하단 광고([WebAdInPage])
/// 배치는 그대로 유지한다 — "로직은 그대로, 스킨만 교체" 원칙.
class TarotHistoryScreenV3 extends StatefulWidget {
  const TarotHistoryScreenV3({super.key});

  @override
  State<TarotHistoryScreenV3> createState() => _TarotHistoryScreenV3State();
}

class _TarotHistoryScreenV3State extends State<TarotHistoryScreenV3> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => context.read<TarotProvider>().loadHistory(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final history = context.watch<TarotProvider>().history;

    return MpV3ArchiveScaffold(
      title: '타로 히스토리',
      itemCount: history.length,
      isLoading: false,
      body: history.isEmpty
          ? MpV3ArchiveEmptyState(
              icon: 'tarot',
              title: '아직 타로 기록이 없어요',
              subtitle: '타로를 뽑아보면 이곳에 차곡차곡 쌓여요',
              ctaLabel: '타로 보러 가기 ›',
              onCta: () => Navigator.of(context).pushNamed('/tarot/home'),
            )
          : Column(
              children: [
                for (final item in history)
                  MpV3ArchiveRow(
                    icon: 'tarot',
                    dateLabel:
                        '${item.createdAt.year} · ${item.createdAt.month.toString().padLeft(2, '0')} · ${item.createdAt.day.toString().padLeft(2, '0')}',
                    title: item.question,
                    summary: item.summary,
                    onTap: () => Navigator.of(context).pushNamed(
                      '/ai-fortune/tarot/result',
                      arguments: item.id,
                    ),
                  ),
                // [웹 광고 STEP G] 히스토리 리스트 끝에 광고 1개를
                // 그대로 유지한다(기록 탭 CTA와 분리된 별도 아이템).
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: WebAdInPage(surface: WebAdSurface.tarot, adSlot: ''),
                ),
              ],
            ),
    );
  }
}
