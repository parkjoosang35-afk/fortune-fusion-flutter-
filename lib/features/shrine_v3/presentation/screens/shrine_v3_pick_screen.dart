import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../application/shrine_v3_provider.dart';
import '../../domain/shrine_categories.dart';
import '../theme/shrine_v3_theme.dart';
import '../widgets/shrine_v3_bottom_nav_bar.dart';
import '../widgets/shrine_v3_top_bar.dart';
import '../widgets/talisman_thumb.dart';
import 'shrine_v3_detail_screen.dart';
import '../../../../theme/app_background.dart';

/// 도완녀의 부적 — S2 부적 고르기. 카테고리 필터 + README 스펙의
/// 3열 그리드(카드 비율 1:2.2).
/// [v5 디자인 교체] 기존 2열 그리드를 README §3 S2 스펙("3열 그리드")에
/// 맞게 교체한다.
class ShrineV3PickScreen extends StatefulWidget {
  const ShrineV3PickScreen({super.key, this.initialCategory});

  /// S1 메인의 각 섹션 "모두 보기 ›"에서 넘어올 때 처음부터 선택돼
  /// 있을 카테고리(kShrineCategoryOrder의 값). null이면 "전체".
  final String? initialCategory;

  @override
  State<ShrineV3PickScreen> createState() => _ShrineV3PickScreenState();
}

class _ShrineV3PickScreenState extends State<ShrineV3PickScreen> {
  late int _filter = widget.initialCategory == null
      ? -1
      : kShrineCategoryOrder.indexOf(widget.initialCategory!);

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ShrineV3Provider>();
    final catalog = provider.catalog;
    final list = _filter < 0
        ? catalog
        : catalog
              .where((k) => k.category == kShrineCategoryOrder[_filter])
              .toList();

    return Scaffold(
      backgroundColor: AppBackground.base,
      appBar: const ShrineV3TopBar(),
      // [v5 디자인 교체] S2는 README §1/§2 전용 4탭 하단바를 쓴다(S1과
      // 동일 탭 인덱스 1 = "도완녀의 부적").
      bottomNavigationBar: const ShrineV3BottomNavBar(currentIndex: 1),
      body: provider.isLoading && catalog.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '어떤 부적을\n써 드릴까요',
                        style: ShrineV3TextStyles.title.copyWith(fontSize: 22),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${catalog.length}가지 부적 · 누르면 뜻과 쓰임을 먼저 보여 드려요.',
                        style: ShrineV3TextStyles.ui.copyWith(fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 36,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    itemCount: kShrineCategoryOrder.length + 1,
                    separatorBuilder: (_, __) => const SizedBox(width: 6),
                    itemBuilder: (context, i) {
                      final isAll = i == 0;
                      final idx = i - 1;
                      final cat = isAll ? null : kShrineCategoryOrder[idx];
                      final count = isAll
                          ? catalog.length
                          : catalog.where((k) => k.category == cat).length;
                      final on = isAll ? _filter < 0 : _filter == idx;
                      final hot = !isAll && (cat == 'suneung' || cat == 'exam');
                      // [버그 수정 2026-12-08] 사용자 리포트 1번 "글씨가 안
                      // 보임" — 전역 ChipTheme(흰색 계열 hcCream 배경 +
                      // 보라색 hcGoldDark 텍스트, app_theme.dart)이 이
                      // Material의 ChoiceChip에 그대로 적용되어, 남색
                      // 테마인 도완녀의 부적 화면에서 거의 흰 배경 위에
                      // 거의 흰 글자가 겹쳐 보이는 문제였다. v5.css
                      // `.cats button{...} .cats .on{background:var(--gold)
                      // ;color:#1a1408}`를 직접 재현한 커스텀 Container로
                      // 바꿔 전역 ChipTheme의 영향을 완전히 배제한다.
                      return GestureDetector(
                        onTap: () => setState(() => _filter = isAll ? -1 : idx),
                        child: Container(
                          height: 34,
                          padding: const EdgeInsets.symmetric(horizontal: 13),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: on ? ShrineV3Colors.gold : ShrineV3Colors.card,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: on
                                  ? ShrineV3Colors.gold
                                  : (hot
                                      ? ShrineV3Colors.gold
                                      : ShrineV3Colors.line),
                            ),
                          ),
                          child: Text.rich(
                            TextSpan(
                              text: isAll
                                  ? '전체'
                                  : kShrineCategoryLabels[cat] ?? cat,
                              style: TextStyle(
                                fontFamily: 'Pretendard',
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: on
                                    ? const Color(0xFF1A1408)
                                    : (hot
                                        ? ShrineV3Colors.gold2
                                        : ShrineV3Colors.ink2),
                              ),
                              children: [
                                TextSpan(
                                  text: ' $count',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: on
                                        ? const Color(0xFF1A1408)
                                        : ShrineV3Colors.gold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  // README S2: "3열 그리드 카드. 카드: 그림 비율 1:2.2
                  // (cover) + 이름 + 한 줄 설명(2줄 말줄임), radius 16."
                  child: GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 0.56,
                    ),
                    itemCount: list.length,
                    itemBuilder: (context, i) {
                      final k = list[i];
                      return GestureDetector(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ShrineV3DetailScreen(talismanId: k.id),
                          ),
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: ShrineV3Colors.card,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: ShrineV3Colors.line),
                          ),
                          child: Column(
                            children: [
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: AspectRatio(
                                    aspectRatio: 1 / 2.2,
                                    child: TalismanThumb(
                                      talisman: k,
                                      width: double.infinity,
                                      height: double.infinity,
                                      borderRadius: 0,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                k.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: ShrineV3TextStyles.body.copyWith(fontSize: 12),
                              ),
                              Text(
                                k.aim,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: ShrineV3TextStyles.ui.copyWith(
                                  fontSize: 9.5,
                                  color: ShrineV3Colors.ink3,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}
