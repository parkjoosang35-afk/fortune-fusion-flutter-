import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/widgets/sized_asset_image.dart';
import '../../../auth/application/auth_provider.dart';
import '../../application/shrine_v3_provider.dart';
import '../../domain/shrine_categories.dart';
import '../../domain/talisman_item.dart';
import '../theme/shrine_v3_theme.dart';
import '../widgets/dowannyeo_intro_sheet.dart';
import '../widgets/shrine_asset_path.dart';
import '../widgets/shrine_v3_bottom_nav_bar.dart';
import '../widgets/shrine_v3_top_bar.dart';
import '../widgets/talisman_thumb.dart';
import 'shrine_v3_detail_screen.dart';
import 'shrine_v3_pick_screen.dart';

/// 도완녀의 부적 — S1 메인 화면.
///
/// [v5 디자인 교체 — 전면 재구성] README §3 S1 스펙대로 새로 작성한다:
/// 1) 히어로(가운데 정렬, 도완녀 사진 330 + 마스크, 제목/설명/2버튼)
/// 2) 분류 칩 바(고정)
/// 3) 수능·합격 대표 카드(금색 테두리, 배지+사진 윗칸 / 설명+가로넘김
///    아랫칸 — 사진과 부적은 서로 다른 칸)
/// 4) 학업·목표 레일
/// 5) 선생님 소개 칸(110×130 사진 + 약력 + 소개 보기 → M1)
/// 6) 나머지 7개 분류 레일
/// 7) 하단 고지
///
/// 추천받기 · 사주 연동 · 민세레나 캐릭터는 개발팀_전달문.md의 명시적
/// 삭제 목록에 따라 완전히 제거되어 있다(이전 세션에서 이미 처리).
class ShrineV3MainScreen extends StatefulWidget {
  const ShrineV3MainScreen({super.key});

  @override
  State<ShrineV3MainScreen> createState() => _ShrineV3MainScreenState();
}

class _ShrineV3MainScreenState extends State<ShrineV3MainScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<ShrineV3Provider>();
      if (provider.catalog.isEmpty) provider.loadCatalog();
    });
  }

  void _openDetail(TalismanItem k) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ShrineV3DetailScreen(talismanId: k.id)),
    );
  }

  void _openPick({String? category}) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ShrineV3PickScreen(initialCategory: category),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ShrineV3Provider>();
    final catalog = provider.catalog;

    final suneung = catalog.where((k) => k.category == 'suneung').toList();
    final exam = catalog.where((k) => k.category == 'exam').toList();
    final restCats = kShrineCategoryOrder
        .where((c) => c != 'suneung' && c != 'exam')
        .toList();

    return Scaffold(
      backgroundColor: ShrineV3Colors.paper,
      extendBodyBehindAppBar: true,
      // QA 1차 §1: "상단바 — 없음 ❌" — app.jsx `App()`은 `<Top/>`을
      // 모든 라우트(Home 포함) 공통 Shell에서 렌더링하는데, 메인
      // 화면만 ShrineV3TopBar가 빠져 있었다. extendBodyBehindAppBar가
      // true이므로 body(히어로 사진)는 화면 맨 위부터 그대로 시작하고,
      // 그 위에 반투명+블러 상단바가 sticky하게 떠 있는 v5.css `.tb`
      // 구조를 그대로 재현한다.
      appBar: const ShrineV3TopBar(),
      // [v5 디자인 교체] README §1/§2 전용 4탭 하단바(홈/도완녀의 부적/
      // 부적함/선생님) — "선생님" 탭은 화면 전환이 아니라 M1 바텀시트를
      // 연다(전역 MainBottomNavBar에는 이 개념이 없어 재사용할 수 없었다).
      bottomNavigationBar: const ShrineV3BottomNavBar(currentIndex: 1),
      body: provider.isLoading && catalog.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : DecoratedBox(
              // README §2: "배경은 남색 한 가지 + 위쪽 은은한 빛".
              decoration: const BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -0.9),
                  radius: 1.1,
                  colors: [Color(0xFF1C2C5E), ShrineV3Colors.paper],
                  stops: [0.0, 0.7],
                ),
              ),
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  _HeroSection(
                    onPick: () => _openPick(),
                    onIntro: () => showDowannyeoIntroSheet(context),
                  ),
                  const SizedBox(height: 4),
                  _CategoryChipBar(onSelect: (c) => _openPick(category: c)),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // README S1-3: 수능·합격 대표 카드.
                        if (suneung.isNotEmpty)
                          _SuneungFeatureCard(
                            items: suneung,
                            onOpen: _openDetail,
                            onSeeAll: () => _openPick(category: 'suneung'),
                          ),
                        const SizedBox(height: 30),
                        // README S1-4: 학업·목표 레일.
                        if (exam.isNotEmpty)
                          _CategoryRail(
                            title: '학업 · 목표 부적',
                            subtitle: '시험 · 집중 · 결심을 돕는 부적',
                            items: exam,
                            onOpen: _openDetail,
                            onSeeAll: () => _openPick(category: 'exam'),
                          ),
                        const SizedBox(height: 22),
                        // README S1-5: 선생님 소개 칸.
                        _TeacherIntroBand(
                          onTap: () => showDowannyeoIntroSheet(context),
                        ),
                        const SizedBox(height: 22),
                        // README S1-6: 나머지 7개 분류.
                        for (final c in restCats) ...[
                          _CategoryRail(
                            title: kShrineCategoryLabels[c] ?? c,
                            items: catalog
                                .where((k) => k.category == c)
                                .toList(),
                            onOpen: _openDetail,
                            onSeeAll: () => _openPick(category: c),
                          ),
                          const SizedBox(height: 22),
                        ],
                        // README S1-7: 하단 고지.
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            '부적은 창작 연출물이며 효험을 보증하지 않아요.',
                            textAlign: TextAlign.center,
                            style: ShrineV3TextStyles.ui.copyWith(
                              fontSize: 11,
                              color: ShrineV3Colors.ink3,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

/// README S1-1 히어로 — 상단 가운데 도완녀 사진(330, 아래로 흐려지는
/// 마스크) + 알약 + 제목 + 설명 2줄 + 버튼 2개.
class _HeroSection extends StatelessWidget {
  const _HeroSection({required this.onPick, required this.onIntro});

  final VoidCallback onPick;
  final VoidCallback onIntro;

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;
    // 01_부탁하기 지시서(2026-12-11) §1: "「○○님」은 로그인한 회원
    // 이름" — 고정값 "서연님" 대신 현재 로그인 사용자의 닉네임/실명을
    // 쓴다(비로그인 상태에서는 README의 "탐색 자유" 원칙에 따라 중립
    // 문구로 대체한다).
    final user = context.watch<AuthProvider>().currentUser;
    final heroName = user?.realName?.isNotEmpty == true
        ? user!.realName!
        : (user?.nickname ?? '당신');
    return Stack(
      children: [
        // 도완녀 사진 — 상단 정렬, 높이 330, 아래쪽으로 갈수록 투명해지는
        // 마스크(README: "아래로 흐려지는 마스크").
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 330 + topPad,
          child: ShaderMask(
            // [버그 수정 2026-12-08] QA 1차 §2: v5.css `.hero .ph{
            // mask-image:linear-gradient(180deg,#000 70%,transparent)}`
            // — 사진이 70% 지점까지는 완전 불투명으로 유지되다가
            // 그 아래부터 급격히 투명해져야 한다. 기존 0.62는 기준보다
            // 일찍 흐려지기 시작해 사진이 더 짧아 보이는 오차였다.
            shaderCallback: (rect) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.black, Colors.black, Colors.transparent],
              stops: [0.0, 0.70, 1.0],
            ).createShader(rect),
            blendMode: BlendMode.dstIn,
            // [버그 수정 2026-12-08] 사용자 추가 요청: "메인 선생님 이미지
            // 많이 줄여서 넣어줘" — fitWidth로 폭 가득 채우면 사진이
            // 너무 크게 보였다. 상단 정렬 + 폭 56%로 축소해 작게
            // 보여주고, AspectRatio로 원본 비율(845:1024)을 유지해
            // 얼굴 전체가 찌그러지지 않고 온전히 보이게 한다.
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: EdgeInsets.only(top: topPad + 10),
                child: FractionallySizedBox(
                  widthFactor: 0.56,
                  child: AspectRatio(
                    aspectRatio: 845 / 1024,
                    // [이미지 로딩 버그 수정] 레이아웃 크기 기준
                    // cacheWidth/cacheHeight 제한(LayoutBuilder 기반).
                    child: SizedAssetImage(
                      path: shrineSceneImage('dowannyeo'),
                      fit: BoxFit.contain,
                      alignment: Alignment.topCenter,
                      errorBuilder: (_, __, ___) =>
                          Container(color: ShrineV3Colors.paperDark),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(20, 230 + topPad, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // [버그 수정 — 사용자 리포트: "신당 이미지에 있는 도완녀의부적
              // 박스및 글씨 삭제"] 사진 아래 끝(70~100% 페이드 구간)과 겹쳐
              // 떠 있던 「도완녀의 부적」 알약 배지를 완전히 제거한다. 같은
              // 문구는 바로 아래 S1-2 분류 칩 바("전체"/"재물"/… 칩들)와
              // 하단 탭의 "도완녀의 부적" 탭에 이미 표시되고 있어 중복이기도
              // 했다.
              Text(
                '$heroName님의 소망을\n정성껏 써 올립니다',
                textAlign: TextAlign.center,
                style: ShrineV3TextStyles.title.copyWith(fontSize: 28),
              ),
              const SizedBox(height: 12),
              Text(
                '첼리스트에서 무속인이 된 도완녀 선생님이\n고르신 부적을 직접 써서 태워 올려 드려요.',
                textAlign: TextAlign.center,
                style: ShrineV3TextStyles.body.copyWith(
                  fontSize: 13.5,
                  color: ShrineV3Colors.ink2,
                ),
              ),
              const SizedBox(height: 20),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                runSpacing: 10,
                children: [
                  // [버그 수정 2026-12-08] QA 1차 §2: v5.css `.btn{
                  // background:linear-gradient(180deg,var(--gold2),
                  // #b8903f)}` — flat gold가 아니라 위(연한 금색
                  // gold2)→아래(진한 금색 b8903f) 세로 그라데이션이다.
                  // ElevatedButton.styleFrom은 그라데이션 배경을 직접
                  // 지원하지 않으므로, Ink를 이용해 그라데이션 위에
                  // 투명 버튼을 얹는 패턴으로 구현한다.
                  Container(
                    height: 52,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          ShrineV3Colors.gold2,
                          ShrineV3Colors.goldBtnEnd,
                        ],
                      ),
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: onPick,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 22),
                          child: Center(
                            child: Text(
                              '부적 고르기 ›',
                              style: const TextStyle(
                                fontFamily: 'GowunBatang',
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                                color: Color(0xFF1A1408),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  OutlinedButton(
                    onPressed: onIntro,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: ShrineV3Colors.ink,
                      side: const BorderSide(color: ShrineV3Colors.line),
                      minimumSize: const Size(0, 52),
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text('선생님 소개'),
                  ),
                ],
              ),
              const SizedBox(height: 18),
            ],
          ),
        ),
      ],
    );
  }
}

/// README S1-2 분류 칩 바 — 10개(전체 + 9개) 모두 보이도록 줄바꿈
/// (가로 스크롤로 숨기지 않음). "수능·합격"/"학업·목표"는 금색 테두리로
/// 강조한다.
class _CategoryChipBar extends StatelessWidget {
  const _CategoryChipBar({required this.onSelect});

  /// null이면 "전체".
  final ValueChanged<String?> onSelect;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ShrineV3Provider>();
    final total = provider.catalog.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          _chip(
            label: '전체',
            count: total,
            hot: false,
            onTap: () => onSelect(null),
          ),
          for (final c in kShrineCategoryOrder)
            _chip(
              label: kShrineCategoryLabels[c] ?? c,
              count: provider.catalog.where((k) => k.category == c).length,
              hot: c == 'suneung' || c == 'exam',
              onTap: () => onSelect(c),
            ),
        ],
      ),
    );
  }

  Widget _chip({
    required String label,
    required int count,
    required bool hot,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        // [버그 수정 2026-12-07] Container에 width 없이 alignment만 주면
        // Flutter가 내부적으로 Align으로 감싸는데, Align은 widthFactor가
        // 없고 들어오는 constraints의 maxWidth가 유한(Wrap이 한 줄 최대
        // 너비를 느슨하게 넘겨줌)하면 "가능한 한 커지려는" 기본 동작 때문에
        // 그 최대 너비까지 꽉 차게 늘어난다. 그 결과 알약 모양 칩이 한
        // 줄에 여러 개 줄바꿈(README/v5.css .cats 스펙)되지 못하고 풀폭
        // 바 하나씩 세로로 쌓이는 치명적 레이아웃 버그였다. alignment를
        // 제거하면 Container가 다시 Text.rich(패딩 포함) 크기에 맞춰
        // intrinsic하게 줄어들어, Wrap이 의도대로 여러 칩을 한 줄에
        // 배치한다(텍스트는 Container 내부에서 이미 자연스럽게 중앙에
        // 위치하므로 별도 alignment가 필요 없다).
        decoration: BoxDecoration(
          color: ShrineV3Colors.card,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: hot ? ShrineV3Colors.gold : ShrineV3Colors.line,
          ),
        ),
        child: Text.rich(
          TextSpan(
            text: label,
            style: ShrineV3TextStyles.ui.copyWith(
              fontSize: 12.5,
              color: hot ? ShrineV3Colors.gold2 : ShrineV3Colors.ink2,
            ),
            children: [
              TextSpan(
                text: ' $count',
                style: const TextStyle(
                  color: ShrineV3Colors.gold,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// README S1-3 수능·합격 대표 카드. "사진과 부적은 서로 다른 칸에 있어
/// 겹치지 않습니다" — 윗칸(150px, 배지+제목+선생님사진), 아랫칸(설명+
/// 가로 넘김+모두 보기)으로 분리한다.
class _SuneungFeatureCard extends StatelessWidget {
  const _SuneungFeatureCard({
    required this.items,
    required this.onOpen,
    required this.onSeeAll,
  });

  final List<TalismanItem> items;
  final ValueChanged<TalismanItem> onOpen;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: ShrineV3Colors.gold, width: 1.2),
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF17255A), Color(0xFF0F1838)],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(18, 18, 0, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 윗칸: 배지 + 제목(왼쪽) / 선생님 사진(오른쪽) — 가로 배치.
          // [버그 수정 2026-12-08] QA 1차 §3: v5.css `.feat-top{display:
          // flex;align-items:flex-end;justify-content:space-between;
          // height:150px;overflow:hidden}`는 왼쪽 "배지+제목" 칼럼과
          // 오른쪽 "선생님 사진"이 같은 가로줄에 나란히(flex row) 놓이는
          // 구조다. 이전 Stack 구현은 Column(배지+제목)이 폭 제약 없이
          // Stack의 느슨한 제약을 그대로 받아 카드 전체 폭까지 늘어나
          // 버려서, 제목 "수능 · 합격 부적" 글자가 오른쪽 사진 위에
          // 겹쳐 보이는 레이아웃 버그였다. Row + Expanded(왼쪽 텍스트) +
          // 고정폭 사진(오른쪽)으로 바꿔 서로 겹치지 않게 한다.
          SizedBox(
            height: 150,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // [버그 수정 2026-12 — 배지 가로 길이 축소] 사용자
                        // 리포트: "빨간박스가 가로로 너무 길어 박스 길이을
                        // 줄이고". 기존에는 `Container`에 `alignment:
                        // Alignment.center`만 주고 `width`를 지정하지
                        // 않아, `Align`이 부모(Column, 화면 가로폭 기준)의
                        // bounded 제약을 그대로 받아 텍스트 내용과 무관하게
                        // 가로로 끝까지 늘어나 있었다(오른쪽에 불필요한
                        // 여백이 선생님 사진 쪽까지 이어짐). `IntrinsicWidth`
                        // 로 감싸 텍스트+패딩 크기에 딱 맞게 줄인다(높이·
                        // 좌우 패딩·글자 크기는 2026-12-08 요청대로 유지).
                        IntrinsicWidth(
                          child: Container(
                            height: 32,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: ShrineV3Colors.seal,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text(
                              '2027 수능 시즌',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '수능 · 합격 부적',
                          style: ShrineV3TextStyles.title.copyWith(
                            fontSize: 26,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                ClipRRect(
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(24),
                  ),
                  child: ShaderMask(
                    shaderCallback: (rect) => const LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [Colors.transparent, Colors.black],
                      stops: [0.0, 0.45],
                    ).createShader(rect),
                    blendMode: BlendMode.dstIn,
                    child: SizedAssetImage(
                      path: shrineSceneImage('dowannyeo'),
                      height: 150,
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                      errorBuilder: (_, __, ___) => const SizedBox(),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // 아랫칸: 설명 + 부적 가로 넘김 + 모두 보기.
          Padding(
            padding: const EdgeInsets.only(right: 18),
            child: Text(
              '수험생의 집중과 실력 발휘를 비는 부적 10종. 도완녀 선생님이 한 장 한 장 써 올려 드려요.',
              style: ShrineV3TextStyles.body.copyWith(
                fontSize: 13.5,
                color: ShrineV3Colors.ink2,
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            // [버그 수정 — 사용자 리포트: "메인에 부적들 크기가 다잘림"]
            // v5.css `.rail`은 높이를 고정하지 않고 카드 내용(이미지+이름+
            // 설명)만큼 자연스럽게 늘어나는데, 이 SizedBox는 196px로
            // 고정돼 있었다. 카드 폭 132(패딩 16 제외 이미지 폭 116)에
            // 1:2.4 비율을 적용하면 이미지만으로도 278px(116×2.4)가
            // 필요해, 196px 안에서는 Column이 강제로 짜부라지며 이미지
            // 아래쪽(한지 배경의 강 그림·팔괘 도장 부분)이 통째로 잘려
            // 보이는 레이아웃 버그였다. _talismanCardHeight로 카드 폭·
            // 비율에 맞는 실제 필요 높이를 계산해 정확히 맞춘다.
            height: _talismanCardHeight(132, 1 / 2.4),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(right: 18),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, i) => _TalismanCard(
                talisman: items[i],
                width: 132,
                // QA 1차: 수능 대표 카드(.tc.big) 안의 부적 그림은
                // 1:2.4(그 외 목록·레일은 1:2.2) — app.jsx `<Card big />`
                // 는 수능 레일에만 적용된다.
                aspectRatio: 1 / 2.4,
                onTap: () => onOpen(items[i]),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(right: 18, bottom: 2),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: onSeeAll,
                style: ElevatedButton.styleFrom(
                  backgroundColor: ShrineV3Colors.gold,
                  foregroundColor: const Color(0xFF1A1408),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text('수능 부적 모두 보기 ›'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// README S1-4/6 일반 분류 레일 — 제목(+부제) + 모두 보기 + 가로 넘김.
class _CategoryRail extends StatelessWidget {
  const _CategoryRail({
    required this.title,
    this.subtitle,
    required this.items,
    required this.onOpen,
    required this.onSeeAll,
  });

  final String title;
  final String? subtitle;
  final List<TalismanItem> items;
  final ValueChanged<TalismanItem> onOpen;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: ShrineV3TextStyles.title.copyWith(fontSize: 20),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      subtitle!,
                      style: ShrineV3TextStyles.ui.copyWith(
                        fontSize: 12.5,
                        color: ShrineV3Colors.ink3,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            TextButton(
              onPressed: onSeeAll,
              child: Text(
                '모두 보기 ›',
                style: ShrineV3TextStyles.ui.copyWith(
                  fontSize: 12.5,
                  color: ShrineV3Colors.ink2,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          // [버그 수정 — 사용자 리포트: "메인에 부적들 크기가 다잘림"]
          // 아래 _talismanCardHeight 참고 — 고정 196px이 카드가 실제로
          // 필요로 하는 높이보다 작아 이미지 아래쪽이 잘려 보였다.
          height: _talismanCardHeight(132, 1 / 2.2),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, i) => _TalismanCard(
              talisman: items[i],
              width: 132,
              onTap: () => onOpen(items[i]),
            ),
          ),
        ),
      ],
    );
  }
}

/// [버그 수정 — 사용자 리포트: "메인에 부적들 크기가 다잘림"] 가로 넘김
/// 레일/수능 대표 카드의 부적 썸네일이 고정 높이(196px) 안에 들어가지
/// 못해, 그림 아래쪽(강 그림·팔괘 도장 부분 등)이 ListView 뷰포트
/// 경계에 의해 그대로 잘려 보이던 버그를 고친다. [_TalismanCard]가 실제로
/// 그리는 요소(이미지 + 8px 간격 + 이름 1줄 + 설명 최대 2줄 + 상하 패딩
/// 8/10)를 그대로 합산해 "잘리지 않는" 정확한 카드 높이를 계산한다.
double _talismanCardHeight(double cardWidth, double aspectRatio) {
  final imageWidth = cardWidth - 16; // Container 좌우 패딩 8+8
  final imageHeight = imageWidth / aspectRatio;
  const nameLineHeight = 19.0; // 13.5px, w700 — 한 줄
  const descTwoLinesHeight = 32.0; // 11px, 최대 2줄
  const topPadding = 8.0;
  const imageToTextGap = 8.0;
  const bottomPadding = 10.0;
  return topPadding +
      imageHeight +
      imageToTextGap +
      nameLineHeight +
      descTwoLinesHeight +
      bottomPadding;
}

/// README/HTML `Card` 컴포넌트 — 부적 이미지(기본 1:2.2, 수능 대표
/// 카드에서는 [aspectRatio]로 1:2.4 전달) + 이름 + 한 줄 설명.
class _TalismanCard extends StatelessWidget {
  const _TalismanCard({
    required this.talisman,
    required this.width,
    required this.onTap,
    this.aspectRatio = 1 / 2.2,
  });

  final TalismanItem talisman;
  final double width;
  final VoidCallback onTap;
  final double aspectRatio;

  @override
  Widget build(BuildContext context) {
    final k = talisman;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
        decoration: BoxDecoration(
          color: ShrineV3Colors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: ShrineV3Colors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: AspectRatio(
                aspectRatio: aspectRatio,
                child: TalismanThumb(
                  talisman: k,
                  width: width - 16,
                  height: double.infinity,
                  borderRadius: 0,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              k.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ShrineV3TextStyles.body.copyWith(fontSize: 13.5),
            ),
            Text(
              k.sub?.isNotEmpty == true ? k.sub! : k.aim,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: ShrineV3TextStyles.ui.copyWith(
                fontSize: 11,
                color: ShrineV3Colors.ink3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// README S1-5 선생님 소개 칸 — 사진 110×130 + 약력 한 줄 + "소개 보기 ›".
class _TeacherIntroBand extends StatelessWidget {
  const _TeacherIntroBand({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: ShrineV3Colors.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: ShrineV3Colors.line),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SizedAssetImage(
                path: shrineSceneImage('dowannyeo'),
                width: 110,
                height: 130,
                fit: BoxFit.cover,
                alignment: const Alignment(0, -0.85),
                errorBuilder: (_, __, ___) => Container(
                  width: 110,
                  height: 130,
                  color: ShrineV3Colors.paperDark,
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '선생님 소개',
                    style: ShrineV3TextStyles.mono.copyWith(fontSize: 11),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '도완녀 선생님',
                    style: ShrineV3TextStyles.title.copyWith(fontSize: 18),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '서울대 음대 첼리스트 · 「메주와 첼리스트」 대표 · 2010년 신내림 · 서울굿 연구 문학박사',
                    style: ShrineV3TextStyles.body.copyWith(
                      fontSize: 12.5,
                      color: ShrineV3Colors.ink2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '소개 보기 ›',
                    style: ShrineV3TextStyles.ui.copyWith(
                      fontSize: 12.5,
                      color: ShrineV3Colors.gold2,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
