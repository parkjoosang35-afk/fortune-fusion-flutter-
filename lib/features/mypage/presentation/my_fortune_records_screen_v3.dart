import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/data/my_fortune_record_store.dart';
import '../../saju_renewal/data/models/topic_card.dart';
import '../../saju_renewal/navigation/saju_dimension_transition.dart';
import '../../saju_renewal/screens/story_preview_screen.dart';
import '../../saju_renewal/state/saju_renewal_provider.dart';
import 'theme/mypage_archive_widgets_v3.dart';

/// [마이페이지 v3 리뉴얼 — S06/S08] design_handoff_mypage_v3.zip README
/// "S06 보관함 목록"/"S08 빈 화면" 스펙에 따라 v3 공용 위젯
/// ([MpV3ArchiveScaffold]/[MpV3ArchiveRow]/[MpV3ArchiveEmptyState])으로
/// 리스킨한다. 직전 "미니멀(한지 크림)" 버전
/// (`my_fortune_records_screen.dart`)을 대체하며, 기존 파일은 프로젝트
/// 관례에 따라 삭제하지 않고 유지한다. 데이터 조회 로직
/// ([MyFortuneRecordStore], [_load]) 자체는 전혀 변경하지 않는다 — "로직은
/// 그대로, 스킨만 교체" 원칙(§S02~S05와 동일).
///
/// [categoryFilter] null이면 전체 기록("내 운세 기록"), 값이 있으면
/// 해당 카테고리만 필터링해 보여준다(예: '사주' → "사주 히스토리").
class MyFortuneRecordsScreenV3 extends StatefulWidget {
  const MyFortuneRecordsScreenV3({super.key, this.categoryFilter});

  final String? categoryFilter;

  @override
  State<MyFortuneRecordsScreenV3> createState() =>
      _MyFortuneRecordsScreenV3State();
}

class _MyFortuneRecordsScreenV3State extends State<MyFortuneRecordsScreenV3> {
  List<SavedFortuneRecord> _records = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final filter = widget.categoryFilter;
    final list = filter != null
        ? await MyFortuneRecordStore.listByCategory(filter)
        : await MyFortuneRecordStore.list();
    if (!mounted) return;
    setState(() {
      _records = list;
      _loading = false;
    });
  }

  /// [마이페이지 리뉴얼 시안 "빈 화면 시안"] 사주 히스토리가 비어있을 때는
  /// 공용 문구 대신 "정통사주 보러가기" CTA가 있는 사주 전용 빈 상태를
  /// 보여준다. 기존 saju_renewal 진입 로직(탭 지점 Offset 전달)은 그대로
  /// 유지한다.
  Widget _buildEmptyState(BuildContext context) {
    final isSaju = widget.categoryFilter == '사주';
    if (!isSaju) {
      return MpV3ArchiveEmptyState(
        icon: 'book',
        ctaLabel: '오늘의 운세 보러 가기 ›',
        onCta: () =>
            Navigator.of(context).pushNamed('/home/daily-fortune-detail'),
      );
    }
    return MpV3ArchiveEmptyState(
      icon: 'saju',
      title: '아직 저장된 사주 기록이 없어요',
      subtitle: '정통사주를 보면 결과가 이곳에 쌓여요',
      ctaLabel: '사주 보러 가기 ›',
      onCta: () => Navigator.of(context).pushNamed(
        '/saju-renewal',
        arguments: sajuCardCenterOf(context),
      ),
    );
  }

  /// 서버가 내려주는 값과 동일한 문자열 이름 — [SajuRecentStoryStore]의
  /// `_sceneFromName`과 동일한 패턴(알 수 없는 값은 life로 안전 폴백).
  SajuRenewalScene _sceneFromName(String? raw) {
    for (final s in SajuRenewalScene.values) {
      if (s.name == raw) return s;
    }
    return SajuRenewalScene.life;
  }

  /// [버그 수정 — 2026-12 "보관만 하고 안 열려" 결함] 사주 기록을 탭하면
  /// 저장된 topic 정보로 [TopicCard]를 복원해 "최근 본 이야기" 재방문
  /// 카드와 완전히 동일한 경로로 그 이야기를 다시 연다. 결제 게이트를
  /// 다시 거치게 하지 않는다("게이트 재통과 요구 금지" 원칙 유지).
  void _openSajuRecord(BuildContext context, SavedFortuneRecord r) {
    final topicId = r.sajuTopicId;
    if (topicId == null || topicId.isEmpty) return;
    final topic = TopicCard(
      topicId: topicId,
      scene: _sceneFromName(r.sajuScene),
      title: r.title,
      isTiming: false,
      evidenceFactKeys: r.sajuEvidenceFactKeys ?? const [],
    );
    context.read<SajuRenewalProvider>().loadPreview(topic);
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const StoryPreviewScreen()));
  }

  /// [버그 수정 — 2026-12] "내 운세 기록"(사주 외 카테고리 운세) 탭 —
  /// 저장된 [genericCategoryId]로 공용 결과 화면(`/fortune/category`)을
  /// 다시 연다.
  void _openGenericRecord(BuildContext context, SavedFortuneRecord r) {
    final categoryId = r.genericCategoryId;
    if (categoryId == null || categoryId.isEmpty) return;
    Navigator.of(
      context,
    ).pushNamed('/fortune/category', arguments: categoryId);
  }

  @override
  Widget build(BuildContext context) {
    final isSaju = widget.categoryFilter == '사주';
    final title = isSaju ? '사주 히스토리' : '내 운세 기록';

    return MpV3ArchiveScaffold(
      title: title,
      itemCount: _loading ? null : _records.length,
      isLoading: _loading,
      onRefresh: _load,
      body: _loading
          ? const MpV3ArchiveLoadingPlaceholder()
          : _records.isEmpty
          ? _buildEmptyState(context)
          : Column(
              children: [
                for (final r in _records)
                  MpV3ArchiveRow(
                    icon: isSaju ? 'saju' : 'book',
                    dateLabel:
                        '${r.date.year} · ${r.date.month.toString().padLeft(2, '0')} · ${r.date.day.toString().padLeft(2, '0')}',
                    title: r.title,
                    summary: r.summary,
                    onTap: isSaju
                        ? () => _openSajuRecord(context, r)
                        : () => _openGenericRecord(context, r),
                  ),
              ],
            ),
    );
  }
}
