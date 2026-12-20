import 'package:flutter/material.dart';

import '../../../../core/router/main_bottom_nav_bar.dart';
import '../../../../core/widgets/sized_asset_image.dart';
import '../../domain/premium_saju_story.dart';
import '../premium_saju_flow.dart';
import '../premium_saju_theme.dart';
import '../widgets/premium_saju_screen_scaffold.dart';
import '../widgets/premium_saju_widgets.dart';
import '../widgets/story_card.dart';
import 'premium_saju_basic_screen.dart';
import 'premium_saju_library_screen.dart';
import 'premium_saju_reality_screen.dart';

/// README §5 "01 정통종합사주 소개" — `app3-screens.jsx`의 `A3Intro` 1:1 포팅.
///
/// 00 메인 배너를 누르면 이 화면으로 들어온다.
///
/// [2026-12 UX 보완 — 사용자 리포트]
/// "기본정보 추가질문 pdf소장이 잇는데 크릭하면 3가지 아무것도 안눌러져
/// ... 클릭시 내용이 나오게 ... 그리고 뒤로가기가 없어 뒤로가기 넣어주고
/// 밑에 하단바가 없어 전체 하단바 다 넣어주고 그리고 반응형 스크롤
/// 레이아웃으로 만들어줘" 4가지를 모두 반영한다.
/// 1) 안내 카드 3개(`_InfoCardsRow`)를 탭하면 각 카드의 상세 설명을
///    바텀시트로 보여준다(README §5 "02/04/13" 등 실제 해당 단계의
///    설명을 요약해 미리 안내).
///
/// [2026-12 2차 UX 보완 — 사용자 리포트]
/// "기존정보 클릭시 기존정보로 넘어가야하고 내정보 추가하기하면 내정보
/// 추가하기로 넘어가야하고 pdf저장하먄 pdf저장하기로 가야하는것 아니야?"
/// — 카드 3개가 설명 바텀시트만 띄우고 실제로는 아무 단계로도 이동하지
/// 않던 문제를 수정한다. 이제 카드를 탭하면 해당 단계로 직접 이동하고,
/// 우측 상단 "ⓘ" 아이콘을 탭하면 기존 설명 바텀시트를 볼 수 있다.
/// - "기존 정보 · 자동 연결" → `PremiumSajuBasicScreen`(02 기본정보 확인)
/// - "내 정보 · 추가하기" → `PremiumSajuRealityScreen`(04 현실정보 입력,
///   순수 안내만 하는 03 미리보기는 건너뛴다)
/// - "PDF · 평생 소장" → `PremiumSajuLibraryScreen`(13 보관함 — 과거에
///   생성한 풀이를 전체 결제 흐름을 다시 거치지 않고 열람/저장)
/// 2) 기존에는 `showBack: false`로 X(닫기) 아이콘만 있었는데, 시스템
///    뒤로가기/제스처는 이미 `PremiumSajuScreenScaffold`가 막지 않아
///    동작은 했지만 화면 안에 명시적인 "←" 버튼이 없어 사용자가 찾지
///    못했다 — 헤더를 `showBack: true`(기본 ← 아이콘)로 바꾸고, 기존 X
///    닫기 기능은 오른쪽 trailing 아이콘으로 그대로 유지한다(둘 다 같은
///    동작 — `Navigator.maybePop`).
/// 3) 이 화면은 `Navigator.push`로 전역 하단바 셸 밖에서 열리므로
///    `bottomNavigationBar: MainBottomNavBar(currentIndex: 0)`를 직접
///    달아준다(다른 정통사주/타로 push 화면과 동일한 패턴).
/// 4) 본문은 이미 `SingleChildScrollView`로 감싸여 있어 작은 화면에서도
///    넘치지 않지만, 하단바가 추가되며 생기는 여백을 `SafeArea`가 자동
///    보정하도록 구조는 그대로 두고 패딩만 보정한다(반응형 스크롤 유지).
class PremiumSajuIntroScreen extends StatelessWidget {
  const PremiumSajuIntroScreen({super.key});

  static const String _heroAsset = 'assets/premium_saju/art/hero.png';

  @override
  Widget build(BuildContext context) {
    return PremiumSajuScreenScaffold(
      screenId: PremiumSajuScreenId.intro,
      bottomNavigationBar: const MainBottomNavBar(currentIndex: 0),
      child: Builder(
        builder: (context) {
          final colors = PremiumSajuTheme.of(context);
          return Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 위쪽 500px — hero.png 전체 화면 + 위아래 navy 막.
                      SizedBox(
                        height: 500,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            // [이미지 로딩 버그 수정] 레이아웃 크기(500
                            // 높이) 기준 cacheWidth/cacheHeight 제한.
                            SizedAssetImage(
                              path: _heroAsset,
                              fit: BoxFit.cover,
                              alignment: const Alignment(0, -0.76),
                              errorBuilder: (context, error, stack) =>
                                  ColoredBox(color: colors.navy),
                            ),
                            DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    colors.navy.withValues(alpha: 0.55),
                                    colors.navy.withValues(alpha: 0),
                                    colors.navy.withValues(alpha: 0),
                                    colors.navy,
                                  ],
                                  stops: const [0, 0.18, 0.58, 1.0],
                                ),
                              ),
                            ),
                            Positioned(
                              top: 8,
                              left: 4,
                              right: 4,
                              child: SajuHeaderBar(
                                title: '정통종합사주',
                                // [뒤로가기 추가] 기존 X(닫기) 전용에서
                                // 기본 ← 아이콘도 함께 보이도록 변경.
                                onBack: () => Navigator.of(context).maybePop(),
                                trailing: IconCircleButton(
                                  onPressed: () =>
                                      Navigator.of(context).maybePop(),
                                  child: Icon(
                                    Icons.close,
                                    size: 18,
                                    color: colors.ivory,
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              left: 20,
                              right: 20,
                              bottom: 10,
                              child: Column(
                                children: [
                                  // [QA 수정] 'PART'가 영문 단위로 노출되어
                                  // README §3-1 "영문 모노 라벨(`8 PARTS` 등)
                                  // 넣지 않음" 금지와 사실상 같은 위반이었다.
                                  // README §5 "01"의 안내 카드 셋째
                                  // "PDF · 평생 소장"(PDF는 §3-1 유일 예외
                                  // 단어) 문구로 교체.
                                  SajuCaptionLabel(
                                    'PDF · 평생 소장',
                                    color: colors.gold,
                                  ),
                                  const SizedBox(height: 8),
                                  SajuScreenTitle(
                                    '한 사람의 인생을\n전체 풀이에 담은 인생풀이',
                                    fontSize: 27,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: SajuBodyText(
                                '귀인지도 사주엔진이 계산하고,\n'
                                '도완녀 선생님의 시선으로 따뜻하게 풀어 드려요.',
                                textAlign: TextAlign.center,
                              ),
                            ),
                            const SajuSectionLabel(text: '도완녀의 아홉 개 이야기'),
                            SizedBox(
                              height: 150,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                padding: EdgeInsets.zero,
                                itemCount: kPremiumSajuStories.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(width: 10),
                                itemBuilder: (context, i) =>
                                    StoryCard(story: kPremiumSajuStories[i]),
                              ),
                            ),
                            const SizedBox(height: 12),
                            const _InfoCardsRow(),
                            const SizedBox(height: 16),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                child: GoldButton(
                  label: '정통종합사주 시작하기',
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const PremiumSajuBasicScreen(),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// README §5 01 "안내 카드" — 2칸 배열("기존 정보 · 자동 연결",
/// "추가 질문 · 선택 사항") + 2칸을 다 쓰는 넓은 카드("PDF · 평생 소장").
///
/// [2026-12 탭 가능하게 수정 — 사용자 리포트 "클릭하면 3가지 아무것도
/// 안눌러져"] 기존에는 단순 장식용 `Column`/`Text`라 탭 영역 자체가 없었다.
/// 각 카드에 `InkWell`을 씌우고, 탭하면 그 카드가 실제로 의미하는 단계를
/// 미리 설명하는 바텀시트를 띄운다(아직 해당 단계로 들어가지 않고도 무엇을
/// 하는 카드인지 확인할 수 있게 — README §5 02/04/13 요약).
class _InfoCardsRow extends StatelessWidget {
  const _InfoCardsRow();

  // [QA 수정 — 운세서비스 수정요청 서비스-4] 둘째 카드 라벨을 "추가
  // 질문 · 선택 사항"에서 "내 정보 추가하기"로 변경 — 무엇을 하는
  // 카드인지(탭하면 04 현실정보 입력 전 미리 설명을 보여줌) 더 직관적
  // 으로 전달한다. 다른 카드와 같은 "제목 두 줄" 구조는 유지한다.
  static const List<(String, String, String)> _rows = [
    (
      '기존 정보',
      '자동 연결',
      '회원가입 때 입력하신 생년월일 · 성별 · 태어난 시간 정보를 다시 묻지 '
          '않고 자동으로 불러와요. 정보가 없거나 틀리면 다음 단계(기본정보 '
          '확인 화면)에서 바로 수정할 수 있어요.',
    ),
    (
      '내 정보',
      '추가하기',
      '결혼 · 자녀 · 직업 · 연애 등 현재 상황을 몇 가지 더 알려주시면 '
          '풀이가 더 구체적이고 현실적으로 깊어져요. 모두 선택 사항이라 '
          '답하지 않고 넘어가도 괜찮아요.',
    ),
    (
      'PDF',
      '평생 소장',
      '완성된 정통종합사주 풀이는 PDF 파일로 제작돼 보관함에 평생 저장돼요. '
          '언제든 다시 열람하거나 다운로드해서 소장할 수 있어요.',
    ),
  ];

  void _showDetail(BuildContext context, (String, String, String) r) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      builder: (ctx) => BottomSheetScaffoldContent(
        child: _InfoCardDetailSheet(title: r.$1, subtitle: r.$2, body: r.$3),
      ),
    );
  }

  /// 카드 탭 시 실제로 이동할 단계. 인덱스는 [_rows]와 1:1 대응.
  void _navigate(BuildContext context, int index) {
    switch (index) {
      case 0: // 기존 정보 · 자동 연결 → 02 기본정보 확인
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const PremiumSajuBasicScreen()),
        );
        break;
      case 1: // 내 정보 · 추가하기 → 04 현실정보 입력(03 미리보기 건너뜀)
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const PremiumSajuRealityScreen()),
        );
        break;
      case 2: // PDF · 평생 소장 → 13 보관함
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const PremiumSajuLibraryScreen()),
        );
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = PremiumSajuTheme.of(context);
    Widget cell(int index) {
      final r = _rows[index];
      return InkWell(
        borderRadius: BorderRadius.circular(PremiumSajuTokens.radiusCard),
        onTap: () => _navigate(context, index),
        child: SajuCard(
          padding: const EdgeInsets.fromLTRB(8, 12, 4, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(width: 18),
                  Expanded(
                    child: Text(
                      r.$1,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: PremiumSajuTokens.fontUi,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: colors.ivory,
                      ),
                    ),
                  ),
                  // [설명 보기] 카드 전체는 이제 실제 이동용 — 기존
                  // 설명 바텀시트는 이 작은 "ⓘ" 아이콘으로 분리 보존.
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _showDetail(context, r),
                    child: Padding(
                      padding: const EdgeInsets.all(2),
                      child: Icon(
                        Icons.info_outline,
                        size: 14,
                        color: colors.ivory2,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(r.$2, style: TextStyle(fontSize: 12, color: colors.ivory2)),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        Row(
          children: [
            Expanded(child: cell(0)),
            const SizedBox(width: 8),
            Expanded(child: cell(1)),
          ],
        ),
        const SizedBox(height: 8),
        cell(2),
      ],
    );
  }
}

/// 안내 카드 탭 시 뜨는 상세 설명 바텀시트 — 제목 + 보조 라벨 + 본문.
class _InfoCardDetailSheet extends StatelessWidget {
  const _InfoCardDetailSheet({
    required this.title,
    required this.subtitle,
    required this.body,
  });

  final String title;
  final String subtitle;
  final String body;

  @override
  Widget build(BuildContext context) {
    final colors = PremiumSajuTheme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: colors.line,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        const SizedBox(height: 18),
        SajuCaptionLabel(subtitle, color: colors.gold),
        const SizedBox(height: 6),
        SajuScreenTitle(title, fontSize: 20),
        const SizedBox(height: 12),
        SajuBodyText(body),
        const SizedBox(height: 20),
        GoldButton(
          label: '확인했어요',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ],
    );
  }
}
