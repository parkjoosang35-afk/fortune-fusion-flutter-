import 'models/topic_card.dart';

/// [귀인지도 정통사주 — 질문 입구(직접 물어보기) 2026-12]
///
/// [배경] 기존 흐름(01→03→04→05)은 "엔진이 찾아서 던져주는" 추천형
/// 하나뿐이었다. 사용자가 "지금 가장 궁금한 걸 직접 골라서" 볼 수 있는
/// 입구를 추가한다 — 단, 아래 원칙을 지킨다(큰 변화 금지):
///   1) 근거 판정(topic-engine.ts validateTopicForInterpret)·중복 방지
///      (TopicExposureHistory)·결제 게이트·캐시(TopicInterpretResult)는
///      서버가 topic_id 기준으로 이미 전부 처리한다 — 이 화면은 그 중
///      어떤 topic_id를 interpret에 넘길지 "사용자가 직접 고르는" 문만
///      하나 더 연다. 서버 재검증을 Flutter가 대신하거나 흉내내지 않는다.
///   2) 새 주제를 만들지 않는다 — admin_web `topic-catalog-data.ts`
///      (29종)에 이미 등록된 것 중 `releasePhase: 1`(1차 출시)인 것만
///      그대로 옮긴다. 서버가 최종적으로 release phase/scene 확정 여부를
///      다시 검증하므로(interpret/route.ts), 이 목록이 설령 서버 쪽
///      운영 변경과 아주 잠깐 어긋나더라도 사용자에게 보이는 최종 결과는
///      항상 안전하다(요청이 거부되고 안내만 바뀜, 데이터 오염 없음).
///
/// [25개인 이유] admin_web 29종 중 2025 진행 승인 지시 기준으로
///   - releasePhase=2(2차 출시 예정, 아직 비활성): MONEY_006·LOVE_006 → 제외
///   - scene 미확정(PERSONALITY_001, topic-contract-adapter.ts
///     `SCENE_UNRESOLVED_TOPIC_IDS`) → 서버 interpret이 TOPIC_SCENE_UNRESOLVED
///     로 거부하므로 애초에 메뉴에 노출하지 않음 → 제외
/// 를 뺀 25개만 "지금 바로 선택 가능한" 질문 메뉴로 노출한다.
///
/// [LIFE_000(평생 총론)을 제외하는 이유] 폴백 전용 주제라 "질문"의 성격이
/// 아니다(어떤 질문인지 특정되지 않는 범용 해석) — 추천 흐름에서만 쓰인다.
class QuestionTopicEntry {
  const QuestionTopicEntry({
    required this.topicId,
    required this.questionTitle,
    required this.scene,
    required this.sceneToken,
    this.isTiming = false,
  });

  /// admin_web topic_catalog_data.ts의 topicId와 동일(서버 재검증 키).
  final String topicId;

  /// [질문 문장으로 변환] topic-catalog-data.ts의 topicName(평서문 카피,
  /// 예: "당신에게 돈이 들어오는 방식")을 그대로 쓰지 않고, 소비자가
  /// "내가 지금 고르는 질문"임을 체감하도록 의문형 문구로 다듬었다
  /// (해석 로직/근거 판정에는 전혀 영향 없음 — 순수 화면 카피 변환).
  final String questionTitle;

  final SajuRenewalScene scene;
  final String sceneToken;
  final bool isTiming;
}

/// [25개 확정 목록] admin_web topic-catalog-data.ts 원본 순서를 그대로
/// 따른다(MONEY → TALENT → RELATION → LOVE → LIFE, PERSONALITY는
/// scene 미확정으로 전체 제외).
const List<QuestionTopicEntry> kQuestionTopicCatalog = [
  // ── 재물 ──
  QuestionTopicEntry(
    topicId: 'MONEY_001',
    questionTitle: '나에게 돈은 어떤 방식으로 들어올까?',
    scene: SajuRenewalScene.money,
    sceneToken: 'money',
  ),
  QuestionTopicEntry(
    topicId: 'MONEY_002',
    questionTitle: '나는 돈을 버는 사람일까, 모으는 사람일까?',
    scene: SajuRenewalScene.money,
    sceneToken: 'money',
  ),
  QuestionTopicEntry(
    topicId: 'MONEY_003',
    questionTitle: '왜 벌어도 남기기 어려울까?',
    scene: SajuRenewalScene.money,
    sceneToken: 'money',
  ),
  QuestionTopicEntry(
    topicId: 'MONEY_004',
    questionTitle: '재물 기회가 커지는 시기는 언제일까?',
    scene: SajuRenewalScene.money,
    sceneToken: 'money',
    isTiming: true,
  ),
  QuestionTopicEntry(
    topicId: 'MONEY_005',
    questionTitle: '사업과 직장, 어느 쪽이 재물에 유리할까?',
    scene: SajuRenewalScene.money,
    sceneToken: 'money',
  ),
  // ── 재능·직업 ──
  QuestionTopicEntry(
    topicId: 'TALENT_001',
    questionTitle: '남들보다 쉽게 해내는 일이 있을까?',
    scene: SajuRenewalScene.talent,
    sceneToken: 'talent',
  ),
  QuestionTopicEntry(
    topicId: 'TALENT_002',
    questionTitle: '나는 혼자 강한 사람일까, 함께할 때 강한 사람일까?',
    scene: SajuRenewalScene.talent,
    sceneToken: 'talent',
  ),
  QuestionTopicEntry(
    topicId: 'TALENT_003',
    questionTitle: '조직에서 내 강점이 발휘되는 순간은?',
    scene: SajuRenewalScene.talent,
    sceneToken: 'talent',
  ),
  QuestionTopicEntry(
    topicId: 'TALENT_004',
    questionTitle: '뒤늦게 발견하게 될 재능이 있을까?',
    scene: SajuRenewalScene.talent,
    sceneToken: 'talent',
    isTiming: true,
  ),
  QuestionTopicEntry(
    topicId: 'TALENT_005',
    questionTitle: '직업 방향이 바뀌는 흐름은 언제 올까?',
    scene: SajuRenewalScene.talent,
    sceneToken: 'talent',
    isTiming: true,
  ),
  // ── 관계·귀인 ──
  QuestionTopicEntry(
    topicId: 'RELATION_001',
    questionTitle: '나는 사람을 끌어당기는 사람일까?',
    scene: SajuRenewalScene.guin,
    sceneToken: 'guin',
  ),
  QuestionTopicEntry(
    topicId: 'RELATION_002',
    questionTitle: '나에게 귀인이 되어줄 사람의 특징은?',
    scene: SajuRenewalScene.guin,
    sceneToken: 'guin',
  ),
  QuestionTopicEntry(
    topicId: 'RELATION_003',
    questionTitle: '사람 때문에 손해 보기 쉬운 상황이 있을까?',
    scene: SajuRenewalScene.guin,
    sceneToken: 'guin',
  ),
  QuestionTopicEntry(
    topicId: 'RELATION_004',
    questionTitle: '나에게 필요한 인간관계의 거리는?',
    scene: SajuRenewalScene.guin,
    sceneToken: 'guin',
  ),
  QuestionTopicEntry(
    topicId: 'RELATION_005',
    questionTitle: '사람을 판단할 때 내가 놓치기 쉬운 부분은?',
    scene: SajuRenewalScene.guin,
    sceneToken: 'guin',
  ),
  // ── 연애·인연 ──
  QuestionTopicEntry(
    topicId: 'LOVE_001',
    questionTitle: '나는 먼저 좋아하는 쪽일까, 좋아하게 만드는 쪽일까?',
    scene: SajuRenewalScene.love,
    sceneToken: 'love',
  ),
  QuestionTopicEntry(
    topicId: 'LOVE_002',
    questionTitle: '연애에서 내가 반복하기 쉬운 패턴은?',
    scene: SajuRenewalScene.love,
    sceneToken: 'love',
  ),
  QuestionTopicEntry(
    topicId: 'LOVE_003',
    questionTitle: '나와 잘 맞는 인연의 특징은?',
    scene: SajuRenewalScene.love,
    sceneToken: 'love',
  ),
  QuestionTopicEntry(
    topicId: 'LOVE_004',
    questionTitle: '배우자와 함께할 때 좋아지는 운이 있을까?',
    scene: SajuRenewalScene.love,
    sceneToken: 'love',
  ),
  QuestionTopicEntry(
    topicId: 'LOVE_005',
    questionTitle: '늦게 만날수록 좋은 인연이 있을까?',
    scene: SajuRenewalScene.love,
    sceneToken: 'love',
    isTiming: true,
  ),
  // ── 인생 흐름 ──
  QuestionTopicEntry(
    topicId: 'LIFE_001',
    questionTitle: '인생의 방향이 크게 바뀌는 시기는 언제일까?',
    scene: SajuRenewalScene.life,
    sceneToken: 'life',
    isTiming: true,
  ),
  QuestionTopicEntry(
    topicId: 'LIFE_002',
    questionTitle: '늦게 시작할수록 강해지는 영역이 있을까?',
    scene: SajuRenewalScene.life,
    sceneToken: 'life',
    isTiming: true,
  ),
  QuestionTopicEntry(
    topicId: 'LIFE_003',
    questionTitle: '후반 인생에서 중요해지는 흐름은?',
    scene: SajuRenewalScene.life,
    sceneToken: 'life',
    isTiming: true,
  ),
  QuestionTopicEntry(
    topicId: 'LIFE_004',
    questionTitle: '지금 이 시기에 주목해야 할 흐름은?',
    scene: SajuRenewalScene.life,
    sceneToken: 'life',
    isTiming: true,
  ),
  QuestionTopicEntry(
    topicId: 'LIFE_006',
    questionTitle: '내 인생에서 가장 힘이 실리는 10년은 언제일까?',
    scene: SajuRenewalScene.life,
    sceneToken: 'life',
    isTiming: true,
  ),
];

/// [화면 재사용] 선택한 [QuestionTopicEntry]를 기존 파이프라인이 쓰는
/// [TopicCard]로 변환한다 — `evidenceFactKeys: []`인 이유는, 이 값이
/// interpret 서버가 "참고로만" 받는 값이고(topics/select가 이미 평가한
/// evidence를 다시 안 돌려 하는 최적화용) 실제 근거 판정은 서버가 topic_id
/// 하나만으로 [validateTopicForInterpret]에서 다시 전부 계산하기 때문이다
/// (interpret/route.ts 주석 "요청 본문의 evidence_fact_keys는 참고로만
/// 받고, 실제 판단은 항상 서버 재검증" 참고) — 빈 배열을 보내도 서버 판정
/// 정확도에 영향이 없다.
TopicCard questionEntryToTopicCard(QuestionTopicEntry entry) {
  return TopicCard(
    topicId: entry.topicId,
    scene: entry.scene,
    title: entry.questionTitle,
    isTiming: entry.isTiming,
    evidenceFactKeys: const [],
  );
}
