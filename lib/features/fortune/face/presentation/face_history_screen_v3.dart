import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/web_ads/web_ad_config.dart';
import '../../../../core/web_ads/widgets/web_ad_in_page.dart';
import '../../../mypage/presentation/theme/mypage_archive_widgets_v3.dart';
import '../application/face_provider.dart';

/// [마이페이지 v3 리뉴얼 — S06/S08] design_handoff_mypage_v3.zip README
/// "S06 보관함 목록"/"S08 빈 화면" 스펙에 따라 v3 공용 위젯
/// ([MpV3ArchiveScaffold]/[MpV3ArchiveRow]/[MpV3ArchiveEmptyState])으로
/// 리스킨한다. 직전 "미니멀(한지 크림)" 버전(`face_history_screen.dart`)을
/// 대체하며, 기존 파일은 프로젝트 관례에 따라 삭제하지 않고 유지한다.
/// [FaceProvider.loadHistory] 데이터 조회 로직 및 하단 광고([WebAdInPage])
/// 배치는 그대로 유지한다 — "로직은 그대로, 스킨만 교체" 원칙.
class FaceHistoryScreenV3 extends StatefulWidget {
  const FaceHistoryScreenV3({super.key});

  @override
  State<FaceHistoryScreenV3> createState() => _FaceHistoryScreenV3State();
}

class _FaceHistoryScreenV3State extends State<FaceHistoryScreenV3> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => context.read<FaceProvider>().loadHistory(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final history = context.watch<FaceProvider>().history;

    return MpV3ArchiveScaffold(
      title: '관상 히스토리',
      itemCount: history.length,
      isLoading: false,
      body: history.isEmpty
          ? MpV3ArchiveEmptyState(
              icon: 'face',
              title: '아직 분석 기록이 없어요',
              subtitle: '관상을 분석하면 이곳에 차곡차곡 쌓여요',
              ctaLabel: '관상 보러 가기 ›',
              onCta: () =>
                  Navigator.of(context).pushNamed('/ai-fortune/face/capture'),
            )
          : Column(
              children: [
                for (final item in history)
                  MpV3ArchiveRow(
                    icon: 'face',
                    dateLabel:
                        '${item.createdAt.year} · ${item.createdAt.month.toString().padLeft(2, '0')} · ${item.createdAt.day.toString().padLeft(2, '0')}',
                    title: '관상 분석',
                    summary: item.summary,
                    onTap: () => Navigator.of(context).pushNamed(
                      '/ai-fortune/face/result',
                      arguments: item.id,
                    ),
                  ),
                // [웹 일반 AdSense 전체 확장 — 관상] 기록이 있을 때만
                // 광고 1개를 그대로 유지한다.
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: WebAdInPage(surface: WebAdSurface.face, adSlot: ''),
                ),
              ],
            ),
    );
  }
}
