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
//
// [F19 보관함 개편 — README §3-F19] 변경 사항:
//   - 제목 "보관한 풀이" → "나의 풀이 보관함"(README 명시 문구)
//   - 빈 상태 서브 문구를 README 톤("사진 없이 풀이 글과 수치만…")으로 교체
//   - 필터 `전체 n · 관상 n · 손금 n` 신규 추가(README §3-F19 "필터" 행).
//     전적으로 클라이언트 측 리스트 필터링이며 [ReadingArtifactStore]
//     조회/저장 로직은 전혀 건드리지 않는다 — 이미 불러온 전체 목록을
//     `artifact.kind`로 나눠 보여주기만 한다.
//   - 하단 안내 "찍은 사진은 어디에도 남아 있지 않아요…" + "최근 12개까지
//     보관돼요" 1줄 추가(README §3-F19, §10 "보관함 12개 초과").
//   - [서버 히스토리 통합 — F19 확장, 2026-12] README §3-F19 "서버
//     히스토리(`/fortune/face|palm/history`)도 보관함 목록에 함께 표시
//     (로컬 아티팩트와 sourceResultId로 중복 제거). 서버 항목은
//     ReadingArtifactBuilder.fromFace로 변환해 같은 행 UI 사용" 요구사항을
//     구현한다. FaceProvider/PalmProvider.loadHistory() 조회 로직과
//     ReadingArtifactStore(로컬 저장) 로직은 전혀 건드리지 않고, 화면이
//     양쪽에서 이미 불러온 결과를 sourceResultId 기준으로 중복 제거해 한
//     목록으로 합쳐 보여주기만 한다(§15 작업순서 7단계가 가리키는 것은
//     "엔진 응답 자체"의 확장(측정치/좌표 등 새 필드)이며, 이번 작업은
//     그 확장을 전제하지 않고 기존 응답 shape만으로 구현 가능하다 — 범위
//     밖이라 유보했던 "화면 표시 병합"만 이번에 처리한다).
//     - 서버 히스토리 항목은 로컬에 저장된 적이 없으므로(ReadingArtifactStore
//       에 없음) "삭제" 버튼이 의미가 없다 — 서버 전용 항목에는 삭제
//       버튼을 숨긴다. "지금 내 소원에 봉인하기"를 누르면 그 시점에
//       ReadingArtifactStore.save()로 로컬에도 저장되어(sealReadingToWishRoom
//       로직 그대로) 자연스럽게 로컬 보관함 항목으로 승격된다.
//     - 손금 서버 히스토리는 PalmResultModel에 손 구분 정보가 없으므로
//       (palm_model.dart) handsLabel이 항상 null로 남는다 — 라벨 없이
//       "손금 · 제목"만 표시된다(기존 구버전 로컬 아티팩트와 동일한 표시).
//     - 서버 조회 실패 시에도(FaceRepository/PalmRepository의 오프라인
//       폴백) 로컬 목록은 그대로 보이며 화면이 깨지지 않는다.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../mypage/presentation/theme/mypage_archive_widgets_v3.dart';
import '../../../mypage/presentation/theme/mypage_v3_icons.dart';
import '../../../mypage/presentation/theme/mypage_v3_theme.dart';
import '../../face/application/face_provider.dart';
import '../../palm/application/palm_provider.dart';
import '../data/reading_artifact_store.dart';
import '../domain/reading_artifact.dart';
import '../domain/reading_artifact_builder.dart';
import 'reading_disclosure_widgets.dart';
import 'seal_reading_flow.dart';

/// F19 필터 상태 — 전체/관상/손금.
enum _ArchiveFilter { all, face, palm }

class ReadingArchiveScreenV3 extends StatefulWidget {
  const ReadingArchiveScreenV3({super.key});

  @override
  State<ReadingArchiveScreenV3> createState() => _ReadingArchiveScreenV3State();
}

class _ReadingArchiveScreenV3State extends State<ReadingArchiveScreenV3> {
  List<ReadingArtifact>? _localItems;
  _ArchiveFilter _filter = _ArchiveFilter.all;

  @override
  void initState() {
    super.initState();
    _load();
    // [서버 히스토리 통합 — F19 확장] face_history_screen_v3.dart/
    // palm_history_screen_v3.dart와 동일한 PostFrameCallback 패턴으로
    // 서버 영속 이력을 불러온다. 조회 로직 자체는 그대로이며, 이 화면은
    // 결과를 로컬 목록과 합쳐서만 보여준다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<FaceProvider>().loadHistory();
      context.read<PalmProvider>().loadHistory();
    });
  }

  Future<void> _load() async {
    final items = await ReadingArtifactStore.list();
    if (mounted) setState(() => _localItems = items);
  }

  Future<void> _remove(String id) async {
    await ReadingArtifactStore.remove(id);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final local = _localItems;
    final isLoading = local == null;

    // [서버 히스토리 통합 — F19 확장] 로컬 보관함(사용자가 직접 "풀이만
    // 보관"을 눌러 저장한 것, 최대 12개)과 서버 히스토리(분석할 때마다
    // 서버에 자동 기록되는 전체 이력)를 sourceResultId로 중복 제거해 한
    // 목록으로 합친다. 둘 중 하나만 바뀌어도 build가 다시 불리도록
    // context.watch로 두 Provider의 history를 구독한다.
    final faceHistory = context.watch<FaceProvider>().history;
    final palmHistory = context.watch<PalmProvider>().history;

    List<ReadingArtifact>? all;
    Set<String> serverOnlyIds = const {};
    if (!isLoading) {
      final localSourceIds = local.map((a) => a.sourceResultId).toSet();
      final serverItems = <ReadingArtifact>[
        for (final item in faceHistory)
          if (!localSourceIds.contains(item.id))
            ReadingArtifactBuilder.fromFace(item, createdAt: item.createdAt),
        for (final item in palmHistory)
          if (!localSourceIds.contains(item.id))
            ReadingArtifactBuilder.fromPalm(item, createdAt: item.createdAt),
      ];
      serverOnlyIds = serverItems.map((a) => a.id).toSet();
      all = [...local, ...serverItems]
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }

    final faceCount = all?.where((a) => a.kind == ReadingKind.face).length ?? 0;
    final palmCount = all?.where((a) => a.kind == ReadingKind.palm).length ?? 0;
    final filtered = switch (_filter) {
      _ArchiveFilter.all => all,
      _ArchiveFilter.face =>
        all?.where((a) => a.kind == ReadingKind.face).toList(),
      _ArchiveFilter.palm =>
        all?.where((a) => a.kind == ReadingKind.palm).toList(),
    };

    return MpV3ArchiveScaffold(
      title: '나의 풀이 보관함',
      itemCount: isLoading ? null : filtered!.length,
      isLoading: isLoading,
      body: isLoading
          ? const MpV3ArchiveLoadingPlaceholder()
          : all!.isEmpty
          ? MpV3ArchiveEmptyState(
              icon: 'bookmark',
              title: '아직 담긴 풀이가 없어요',
              subtitle: '사진 없이 풀이 글과 수치만 담겨 있어요.\n이 보관함은 나만 열어볼 수 있어요.',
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
                _ArchiveFilterBar(
                  filter: _filter,
                  allCount: all.length,
                  faceCount: faceCount,
                  palmCount: palmCount,
                  onChanged: (f) => setState(() => _filter = f),
                ),
                const SizedBox(height: 14),
                if (filtered!.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Text(
                      _filter == _ArchiveFilter.face
                          ? '아직 보관한 관상 풀이가 없어요'
                          : '아직 보관한 손금 풀이가 없어요',
                      textAlign: TextAlign.center,
                      style: MpV3TextStyles.caption,
                    ),
                  )
                else
                  for (final artifact in filtered)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _ArchiveTileV3(
                        artifact: artifact,
                        onRemove: _remove,
                        // [서버 히스토리 통합 — F19 확장] 서버에서 가져와
                        // 합친 항목은 로컬 저장소에 없으므로 삭제 버튼을
                        // 숨긴다(ReadingArtifactStore.remove가 먹히지 않음).
                        isServerOnly: serverOnlyIds.contains(artifact.id),
                      ),
                    ),
                const SizedBox(height: 4),
                // [README §3-F19 하단 고지 + §10 "보관함 12개 초과" 안내]
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.lock_outline_rounded,
                      size: 14,
                      color: MpV3Colors.ink3,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '찍은 사진은 어디에도 남아 있지 않아요. 최근 12개까지 보관돼요.',
                        style: MpV3TextStyles.caption,
                      ),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}

/// README §3-F19 "필터 `전체 n · 관상 n · 손금 n` (노랑 선택)".
class _ArchiveFilterBar extends StatelessWidget {
  const _ArchiveFilterBar({
    required this.filter,
    required this.allCount,
    required this.faceCount,
    required this.palmCount,
    required this.onChanged,
  });

  final _ArchiveFilter filter;
  final int allCount;
  final int faceCount;
  final int palmCount;
  final ValueChanged<_ArchiveFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _FilterPill(
          label: '전체',
          count: allCount,
          selected: filter == _ArchiveFilter.all,
          onTap: () => onChanged(_ArchiveFilter.all),
        ),
        const SizedBox(width: 8),
        _FilterPill(
          label: '관상',
          count: faceCount,
          selected: filter == _ArchiveFilter.face,
          onTap: () => onChanged(_ArchiveFilter.face),
        ),
        const SizedBox(width: 8),
        _FilterPill(
          label: '손금',
          count: palmCount,
          selected: filter == _ArchiveFilter.palm,
          onTap: () => onChanged(_ArchiveFilter.palm),
        ),
      ],
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(MpV3Radius.pill),
      child: AnimatedContainer(
        duration: MpV3Motion.durUi,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          gradient: selected ? MpV3Colors.goldGrad : null,
          color: selected ? null : MpV3Colors.surface,
          borderRadius: BorderRadius.circular(MpV3Radius.pill),
          border: Border.all(
            color: selected ? Colors.transparent : MpV3Colors.surfaceBd,
          ),
        ),
        child: Text(
          '$label $count',
          style: TextStyle(
            fontFamily: MpV3Fonts.ui,
            fontWeight: FontWeight.w700,
            fontSize: 12.5,
            color: selected ? MpV3Colors.onGold : MpV3Colors.ink2,
          ),
        ),
      ),
    );
  }
}

class _ArchiveTileV3 extends StatefulWidget {
  const _ArchiveTileV3({
    required this.artifact,
    required this.onRemove,
    this.isServerOnly = false,
  });
  final ReadingArtifact artifact;
  final ValueChanged<String> onRemove;

  /// [서버 히스토리 통합 — F19 확장] true면 이 항목이 로컬에
  /// 저장된 적 없이 서버 히스토리에서만 온 것임을 뜻한다. 삭제
  /// 버튼은 ReadingArtifactStore.remove(id)를 호출하는데, 이 id는
  /// 로컬 저장소에 없는 값이라 지워지는 것이 없으므로(무의미한
  /// 호출), 이 플래그가 true일 때는 버튼을 숨기고 "서버 기록" 배지를
  /// 대신 보여준다.
  final bool isServerOnly;

  @override
  State<_ArchiveTileV3> createState() => _ArchiveTileV3State();
}

class _ArchiveTileV3State extends State<_ArchiveTileV3> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final artifact = widget.artifact;
    final onRemove = widget.onRemove;
    final isToday = _isToday(artifact.createdAt);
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
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            // [보관함 라벨 구분 — 손금 왼손/오른손/양손,
                            // 2026-12 추가] artifact.handsLabel이 있으면
                            // (손금만 해당) 기존 "손금 · {총평제목}" 사이에
                            // 끼워 "손금 · 양손 · {총평제목}"처럼 보여준다.
                            // null이면(관상 전체 + 구버전 손금 아티팩트)
                            // 기존과 완전히 동일한 문구 — 회귀 없음.
                            artifact.handsLabel != null
                                ? '${artifact.kind.label} · ${artifact.handsLabel} · ${artifact.total.title}'
                                : '${artifact.kind.label} · ${artifact.total.title}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: MpV3Fonts.ui,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: MpV3Colors.ink,
                            ),
                          ),
                        ),
                        if (isToday) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: MpV3Colors.gold.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text(
                              '오늘',
                              style: TextStyle(
                                fontFamily: MpV3Fonts.ui,
                                fontWeight: FontWeight.w800,
                                fontSize: 10,
                                color: MpV3Colors.gold2,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    Text(
                      '${artifact.createdAt.year}.${artifact.createdAt.month}.${artifact.createdAt.day} · 해석 ${artifact.interpretedCount}건 · 사진 없이 보관',
                      style: MpV3TextStyles.caption,
                    ),
                  ],
                ),
              ),
              if (widget.isServerOnly)
                // [서버 히스토리 통합 — F19 확장] 로컬에 저장된 적이
                // 없어 삭제가 불가능한 서버 전용 항목임을 표시한다.
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Tooltip(
                    message:
                        '서버에 기록된 분석 이력이에요. 보관함에 따로 저장하려면\n'
                        '"지금 내 소원에 봉인하기"를 눌러주세요.',
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: MpV3Colors.surfaceBd,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '기록',
                        style: MpV3TextStyles.caption.copyWith(
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),
                )
              else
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
                            step.title,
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
            // [v7.2 원칙 ⑤ — README §1] 보관함 상세에도 재미·자기성찰
            // 고지가 빠짐없이 나오도록 세부 풀이 펼침 영역 하단에 추가.
            const SizedBox(height: 8),
            const ReadingFunDisclaimer(),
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
                  Text('지금 내 소원에 봉인하기', style: MpV3TextStyles.btnPrimary),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  bool _isToday(DateTime d) {
    final now = DateTime.now();
    return d.year == now.year && d.month == now.month && d.day == now.day;
  }
}
