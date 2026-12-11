import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/router/main_bottom_nav_bar.dart';
import '../data/models/topic_card.dart';
import '../data/question_topic_catalog.dart';
import '../state/saju_renewal_provider.dart';
import '../theme/saju_dark_tokens.dart';
import '../widgets/saju_base_widgets.dart';
import 'calculating_screen.dart';

/// [귀인지도 정통사주 — 질문 입구(직접 물어보기) 2026-12]
///
/// [목적] 기존 추천형("내 사주 분석하기" → 엔진이 고른 이야기) 흐름은
/// 그대로 두고, 사용자가 지금 가장 궁금한 질문을 "직접 골라서" 보는
/// 입구를 추가한다. 큰 변화 없이, 이미 완성된 파이프라인(근거 판정·
/// 중복 방지·결제 게이트·캐시는 전부 서버가 topic_id 기준으로 처리)을
/// 그대로 재사용한다 — 이 화면은 "어떤 topic_id로 interpret을 부를지"를
/// 사용자가 직접 고르는 문 하나만 연다.
///
/// [25개 고정] [kQuestionTopicCatalog] 참고 — 1차 출시(releasePhase=1) +
/// scene 확정된 주제만. 운영 데이터를 보고 추가하는 건 별도 과제.
///
/// [같은 질문 = 같은 답] 서버가 (userId, topicId, birthKey) 조합으로
/// 해석을 영구 캐시하므로, 같은 사람이 같은 질문을 다시 선택해도 내용이
/// 바뀌지 않는다(사주가 바뀌지 않으므로 당연함) — 이 화면 상단 안내
/// 문구가 그 점을 분명히 설명한다("일주일 뒤 재오픈" 같은 추천 흐름
/// 전용 문구는 여기서 쓰지 않는다 — 그건 노출 쿨다운일 뿐 해석 내용과
/// 무관해 혼동을 줄 수 있다).
class QuestionPickerScreen extends StatefulWidget {
  const QuestionPickerScreen({super.key});

  @override
  State<QuestionPickerScreen> createState() => _QuestionPickerScreenState();
}

class _QuestionPickerScreenState extends State<QuestionPickerScreen> {
  bool _selecting = false;

  /// [로딩 연출 통일 2026-12] "내 사주 분석하기"(01의 [_start])를 눌렀을
  /// 때와 똑같은 체감을 주기 위해, 여기서도 바로 05(미리보기)로 넘어가지
  /// 않고 03(CalculatingScreen, 9단계 세레모니)을 거친다 —
  /// [SajuRenewalProvider.startCalculatingForTopic]이 상태를 calculating
  /// 으로 올려두면 CalculatingScreen이 그 상태를 보고 자체적으로 다음
  /// 화면(04 분석완료→05 미리보기)까지 안내한다(두 화면 모두 "어떻게 이
  /// 상태가 됐는지"는 신경 쓰지 않음 — 추천형이든 직접선택형이든 동일한
  /// 세레모니/화면 전환 로직을 그대로 재사용). 서버 호출·근거 재검증·
  /// 결제 게이트는 전혀 바뀌지 않는다(loadPreview를 그대로 내부에서 호출).
  void _selectQuestion(QuestionTopicEntry entry) {
    if (_selecting) return; // [중복클릭 방어]
    setState(() => _selecting = true);
    final provider = context.read<SajuRenewalProvider>();
    // [saju_renewal_home_screen.dart _start()와 동일 패턴] 상태 전환
    // 호출은 await하지 않고 바로 CalculatingScreen을 띄운다 — 그 화면이
    // Provider 상태를 watch하며 로딩/완료/오류를 스스로 처리한다.
    provider.startCalculatingForTopic(questionEntryToTopicCard(entry));
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const CalculatingScreen()));
  }

  void _goHome(BuildContext context) {
    Navigator.of(
      context,
    ).pushNamedAndRemoveUntil('/home', (route) => false, arguments: 0);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SajuRenewalProvider>();

    return Scaffold(
      body: SajuDarkBase(
        child: SafeArea(
          child: Column(
            children: [
              SajuTopBar(
                left: SajuIconButton(
                  icon: '←',
                  onTap: () => Navigator.of(context).maybePop(),
                ),
                title: '질문 고르기',
                right: SajuIconButton(icon: '⌂', onTap: () => _goHome(context)),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(bottom: 40),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(22, 18, 22, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '지금 가장 궁금한\n이야기를 골라보세요',
                              style: TextStyle(
                                fontFamily: SajuType.body,
                                fontWeight: FontWeight.w700,
                                fontSize: 24,
                                height: 1.4,
                                letterSpacing: -0.02 * 24,
                                color: SajuGold.g100,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              '${kQuestionTopicCatalog.length}개의 질문 중 하나를 선택하면 바로 이야기를 보여드려요.',
                              style: SajuType.body14,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      // [안내 띠 배너 — 08 "모두 보셨어요" 안내와 같은 패턴]
                      // "같은 질문=같은 답"을 분명히 해서, 다시 본 내용이
                      // 똑같을 때 "버그 아닌가?" 오해를 미리 막는다.
                      // [의도적으로 "일주일" 언급 없음] 그건 추천 흐름(08)의
                      // 노출 쿨다운일 뿐 해석 내용과 무관하므로, 사용자가
                      // 직접 고르는 이 화면에서는 혼동을 줄 수 있어 뺀다.
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            vertical: 12,
                            horizontal: 16,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: SajuText.lineGold),
                          ),
                          child: const Text(
                            '한 번 본 질문은 다시 봐도 내용이 같고, 또 무료예요.\n'
                            '사주는 변하지 않으니까요.',
                            style: SajuType.body14,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Column(
                          children: [
                            for (
                              int i = 0;
                              i < kQuestionTopicCatalog.length;
                              i++
                            ) ...[
                              _QuestionCard(
                                entry: kQuestionTopicCatalog[i],
                                viewed: provider.isTopicUnlocked(
                                  kQuestionTopicCatalog[i].topicId,
                                ),
                                enabled: !_selecting,
                                onTap: () => _selectQuestion(
                                  kQuestionTopicCatalog[i],
                                ),
                              ),
                              if (i != kQuestionTopicCatalog.length - 1)
                                const SizedBox(height: 12),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: const MainBottomNavBar(currentIndex: 0),
    );
  }
}

/// 질문 카드 — 08 `_CandidateCard`와 동일한 시각 언어(장면 조명 그라데이션
/// + 글리프 + "시기" 배지)를 재사용하되, "열어 보기 →" 대신 질문 문장
/// 자체가 카드의 메인 콘텐츠다(이미 "질문"이라는 걸 알고 고르는 화면이므로
/// 미리보기 타이틀을 감출 필요가 없다 — 08은 "발견되는" 연출이라 다름).
class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    required this.entry,
    required this.viewed,
    required this.enabled,
    required this.onTap,
  });

  final QuestionTopicEntry entry;

  /// [isTopicUnlocked 재사용] 이번 세션에서 이미 상세까지 연 질문이면
  /// true — "이미 봤어요 · 다시보기 무료" 배지를 보여준다. 서버 열람
  /// 이력 전체(과거 세션 포함) 조회는 이번 1차 범위 밖(topics/select가
  /// 이미 받는 exclude_topic_ids 참고용 세션 집합만 재사용).
  final bool viewed;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scene = entry.scene == SajuRenewalScene.money
        ? SajuScene.money
        : entry.scene == SajuRenewalScene.talent
        ? SajuScene.talent
        : entry.scene == SajuRenewalScene.love
        ? SajuScene.love
        : entry.scene == SajuRenewalScene.guin
        ? SajuScene.guin
        : SajuScene.life;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: SajuText.lineGold),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [SajuViolet.v800, SajuViolet.v900],
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                scene.glyph,
                style: TextStyle(
                  fontSize: 26,
                  color: scene.tint.withValues(alpha: 0.85),
                  shadows: [Shadow(color: scene.tint, blurRadius: 14)],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          scene.nameKo,
                          style: TextStyle(
                            fontFamily: SajuType.ui,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: scene.tint,
                          ),
                        ),
                        if (entry.isTiming) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: SajuText.lineGold),
                            ),
                            child: const Text(
                              '시기',
                              style: TextStyle(
                                fontFamily: SajuType.ui,
                                fontSize: 10,
                                color: SajuGold.g100,
                              ),
                            ),
                          ),
                        ],
                        if (viewed) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              color: SajuGold.g300.withValues(alpha: 0.15),
                            ),
                            child: Text(
                              '봤어요 · 무료',
                              style: TextStyle(
                                fontFamily: SajuType.ui,
                                fontSize: 10,
                                color: SajuGold.g300,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      entry.questionTitle,
                      style: const TextStyle(
                        fontFamily: SajuType.body,
                        fontWeight: FontWeight.w700,
                        fontSize: 16.5,
                        height: 1.35,
                        letterSpacing: -0.02 * 16.5,
                        color: SajuGold.g100,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '→',
                  style: TextStyle(fontSize: 16, color: SajuGold.g300),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
