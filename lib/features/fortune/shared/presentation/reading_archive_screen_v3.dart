// [마이페이지 v3 리뉴얼 — S06/S08] "풀이만 보관하고 나가기"로 쌓인 로컬
// 보관함(최대 12개) 조회 화면의 v3 버전.
//
// design_handoff_mypage_v3.zip README "S06 보관함 목록"/"S08 빈 화면"
// 스펙에 따라 바깥 틀([MpV3ArchiveScaffold]/[MpV3ArchiveEmptyState])을
// v3(Midnight Navy + Gold) 테마로 리스킨한다. 직전 "미니멀(한지 크림)"
// 버전(`reading_archive_screen.dart`)을 대체하며, 기존 파일은 프로젝트
// 관례에 따라 삭제하지 않고 유지한다.
//
// 확장/삭제/소원 봉인 등 이 화면만의 고유 상호작용이 있는 카드
// (`_ArchiveTileV3`)는 구조를 유지한 채 v3 색상 토큰만 입힌다 — "로직은
// 그대로" 원칙. [ReadingArtifactStore.list/remove], [sealReadingToWishRoom]
// 로직은 전혀 건드리지 않는다.
library;

import 'package:flutter/material.dart';
import '../../../mypage/presentation/theme/mypage_archive_widgets_v3.dart';
import '../../../mypage/presentation/theme/mypage_v3_icons.dart';
import '../../../mypage/presentation/theme/mypage_v3_theme.dart';
import '../data/reading_artifact_store.dart';
import '../domain/reading_artifact.dart';
import 'reading_disclosure_widgets.dart';
import 'seal_reading_flow.dart';

class ReadingArchiveScreenV3 extends StatefulWidget {
  const ReadingArchiveScreenV3({super.key});

  @override
  State<ReadingArchiveScreenV3> createState() =>
      _ReadingArchiveScreenV3State();
}

class _ReadingArchiveScreenV3State extends State<ReadingArchiveScreenV3> {
  List<ReadingArtifact>? _items;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items = await ReadingArtifactStore.list();
    if (mounted) setState(() => _items = items);
  }

  Future<void> _remove(String id) async {
    await ReadingArtifactStore.remove(id);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final isLoading = items == null;

    return MpV3ArchiveScaffold(
      title: '보관한 풀이',
      itemCount: isLoading ? null : items.length,
      isLoading: isLoading,
      body: isLoading
          ? const MpV3ArchiveLoadingPlaceholder()
          : items.isEmpty
          ? MpV3ArchiveEmptyState(
              icon: 'bookmark',
              title: '아직 보관한 풀이가 없어요',
              subtitle: '관상·손금 결과 화면에서 "풀이만 보관하고 나가기"를\n누르면 여기에 모여요(최대 12개)',
              ctaLabel: '풀이 보러 가기 ›',
              onCta: () =>
                  Navigator.of(context).pushNamed('/ai-fortune/face/capture'),
            )
          : Column(
              children: [
                const Padding(
                  padding: EdgeInsets.only(bottom: 10),
                  child: ReadingFunDisclaimer(),
                ),
                for (final artifact in items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _ArchiveTileV3(artifact: artifact, onRemove: _remove),
                  ),
              ],
            ),
    );
  }
}

class _ArchiveTileV3 extends StatefulWidget {
  const _ArchiveTileV3({required this.artifact, required this.onRemove});
  final ReadingArtifact artifact;
  final ValueChanged<String> onRemove;

  @override
  State<_ArchiveTileV3> createState() => _ArchiveTileV3State();
}

class _ArchiveTileV3State extends State<_ArchiveTileV3> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final artifact = widget.artifact;
    final onRemove = widget.onRemove;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: MpV3Colors.surface,
        borderRadius: BorderRadius.circular(MpV3Radius.panel),
        border: Border.all(color: MpV3Colors.surfaceBd, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: MpV3Colors.cardGrad,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: MpV3Colors.gold, width: 1),
                ),
                child: MpV3Icon(
                  artifact.kind.label == '손금' ? 'palm' : 'face',
                  size: 18,
                  color: MpV3Colors.gold2,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${artifact.kind.label} · ${artifact.total.title}',
                      style: const TextStyle(
                        fontFamily: MpV3Fonts.ui,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: MpV3Colors.ink,
                      ),
                    ),
                    Text(
                      '${artifact.createdAt.year}.${artifact.createdAt.month}.${artifact.createdAt.day} · 해석 ${artifact.interpretedCount}건 · 사진 없이 보관',
                      style: MpV3TextStyles.caption,
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const MpV3Icon('x', size: 18, color: MpV3Colors.ink3),
                onPressed: () => onRemove(artifact.id),
                tooltip: '보관함에서 삭제',
              ),
            ],
          ),
          const SizedBox(height: 10),
          GestureDetector(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Row(
              children: [
                Text(
                  _expanded ? '세부 풀이 접기' : '세부 풀이 펼치기',
                  style: MpV3TextStyles.caption.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 4),
                MpV3Icon(
                  _expanded ? 'chevR' : 'chevR',
                  size: 14,
                  color: MpV3Colors.ink3,
                ),
              ],
            ),
          ),
          if (_expanded) ...[
            const SizedBox(height: 8),
            for (final step in artifact.steps)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${step.chip} ${step.title}',
                            style: const TextStyle(
                              fontFamily: MpV3Fonts.ui,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: MpV3Colors.ink,
                            ),
                          ),
                        ),
                        ReadingDetectionBadge(
                          confidence: step.detectionConfidence,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(step.body, style: MpV3TextStyles.body),
                    if (step.cite != null) ReadingCiteCard(cite: step.cite!),
                  ],
                ),
              ),
            if (artifact.total.cite != null)
              ReadingCiteCard(cite: artifact.total.cite!),
            const SizedBox(height: 4),
          ],
          const SizedBox(height: 10),
          InkWell(
            borderRadius: BorderRadius.circular(MpV3Radius.btn),
            onTap: () => sealReadingToWishRoom(context, artifact),
            child: Container(
              width: double.infinity,
              height: 44,
              decoration: BoxDecoration(
                gradient: MpV3Colors.goldGrad,
                borderRadius: BorderRadius.circular(MpV3Radius.btn),
                boxShadow: MpV3Shadows.gold,
              ),
              alignment: Alignment.center,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const MpV3Icon('candle', size: 16, color: MpV3Colors.onGold),
                  const SizedBox(width: 8),
                  Text(
                    '지금 내 소원에 봉인하기',
                    style: MpV3TextStyles.btnPrimary,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
