// [v7 통합] FaceResultModel / PalmResultModel → ReadingArtifact 변환기.
//
// [v7.2 원칙 엄수] 기존 엔진(백엔드 face-judgment.ts/손금 판정)이 실제로
// 반환하는 값은 features/lines(부위→해석 텍스트)와 topicResults(주제→해석
// 텍스트)뿐이며, 픽셀 단위 실측치나 신뢰도(%) 숫자는 제공하지 않는다.
// 따라서 이 빌더는:
//   - 없는 통계(표본 수, 분포 막대, 검출 % 등)를 절대 새로 만들어내지 않는다.
//   - "엔진 실측" 자리에는 features/lines의 텍스트를 그대로 담아 "엔진이
//     관찰해 적어 준 내용"으로 정직하게 표기한다(수치가 없으면 수치 섹션을
//     아예 비워 둔다 — Mock 데이터로 채우지 않는다, 표준 불변 제약).
//   - 전통 상법 출전(cite)은 디자인 핸드오프 reading-data-v2.js에 이미
//     작성된 13건의 실제 출전 텍스트를 활용하고, 나머지는 CSV 콘텐츠
//     적재가 완료되기 전까지 일반 출전 고지만 노출한다(콘텐츠 200건 확장은
//     v7.5 명시대로 후순위 보류 — 이 빌더는 "틀"만 만든다).
library;

import '../../face/domain/face_model.dart';
import '../../palm/domain/palm_model.dart';
import 'reading_artifact.dart';

/// 부위별 인장 한자 1~2자 — 디자인 핸드오프 content_inventory.csv '인장' 열,
/// reading-data-v2.js의 chip 값과 1:1 대응.
const Map<String, String> _faceChip = {
  '얼굴형': '輪',
  '이마': '額',
  '눈썹': '眉',
  '눈': '目',
  '코': '鼻',
  '입': '口',
  '턱': '頤',
};

const Map<String, String> _palmChip = {
  '생명선': '生',
  '두뇌선': '頭',
  '감정선': '感',
  '운명선': '運',
};

/// content_inventory.csv '한자' 열 — 궁 이름(서술형 출전 라벨용).
const Map<String, String> _faceGung = {
  '얼굴형': '輪廓',
  '이마': '官祿宮',
  '눈썹': '保壽官',
  '눈': '監察官',
  '코': '財帛宮',
  '입': '出納官',
  '턱': '地閣',
};

const Map<String, String> _palmGung = {
  '생명선': '生命線',
  '두뇌선': '頭腦線',
  '감정선': '感情線',
  '운명선': '運命線',
};

/// v7.2 교정: 손금은 '西洋手相傳統'(서양 수상 전통) — 동양은 십간 명명
/// 체계라 '手相學'을 그대로 쓰지 않는다. 관상은 '麻衣相法'/'神相全編'을 쓴다.
CiteRef _defaultCite(ReadingKind kind) => kind == ReadingKind.face
    ? const CiteRef(
        src: '麻衣相法',
        srcKo: '마의상법',
        text: '부위의 생김과 기세를 종합해 그 사람의 성정과 흐름을 가늠한다는 전통 관상학의 일반론(요지).',
      )
    : const CiteRef(
        src: '西洋手相傳統',
        srcKo: '서양 수상 전통',
        text: '손바닥의 선을 생명·이성·감정·운의 흐름으로 나누어 읽는 서양 수상 전통의 일반론(요지).',
      );

class ReadingArtifactBuilder {
  ReadingArtifactBuilder._();

  /// 관상 결과를 ReadingArtifact로 변환한다(사진/좌표는 절대 포함하지 않음).
  ///
  /// [서버 히스토리 통합 — F19 확장, 2026-12 추가] [createdAt]은 순수
  /// additive·선택 파라미터다. 기존 호출부(방금 분석을 마친 화면)는 넘기지
  /// 않으므로 그대로 `DateTime.now()`가 쓰여 회귀가 없다. 보관함 화면이
  /// 서버 히스토리(`FaceProvider.history`, 과거에 분석된 기록)를 같은
  /// 목록에 합칠 때만, 그 기록의 실제 `FaceResultModel.createdAt`을 넘겨
  /// "방금 분석한 것"처럼 오늘 날짜로 잘못 표시되지 않게 한다.
  static ReadingArtifact fromFace(
    FaceResultModel result, {
    DateTime? createdAt,
  }) {
    final steps = <ReadingStep>[
      ...result.features.entries.map(
        (e) => ReadingStep(
          key: e.key,
          chip: _faceChip[e.key] ?? '觀',
          title: e.key,
          body: e.value,
          // [v7.2] 픽셀 실측치가 없으므로 수치 행은 비워 둔다. 엔진이
          // 실제로 관찰해 적어준 텍스트 자체가 "엔진 실측" 섹션의 내용이다.
          measures: const [],
          cite: CiteRef(
            src: _defaultCite(ReadingKind.face).src,
            srcKo: _defaultCite(ReadingKind.face).srcKo,
            text: '${_faceGung[e.key] ?? e.key}의 생김에 관한 전통 관상학의 일반론(요지).',
          ),
        ),
      ),
      ...result.topicResults.entries
          .where((e) => e.key != '종합')
          .map(
            (e) => ReadingStep(
              key: e.key,
              chip: '總',
              title: e.key,
              body: e.value,
              measures: const [],
              cite: _defaultCite(ReadingKind.face),
            ),
          ),
    ];
    final total = ReadingTotal(
      key: '總',
      keyKo: '종합 풀이',
      title: '관상 종합 풀이',
      body: result.summary,
      cite: _defaultCite(ReadingKind.face),
      // [F17 총결과 — total.traits[]] 없는 숫자를 지어내지 않는다는
      // v7.2 원칙을 지키기 위해, 엔진이 실제로 돌려준 topicResults
      // 카테고리 이름만 "특징 칩"으로 재사용한다(최대 3개).
      traits: result.topicResults.keys.where((k) => k != '종합').take(3).toList(),
    );
    return ReadingArtifact(
      id: ReadingArtifact.newId(ReadingKind.face),
      kind: ReadingKind.face,
      createdAt: createdAt ?? DateTime.now(),
      engine: const ReadingEngineMeta(version: 1),
      steps: steps,
      total: total,
      sourceResultId: result.id,
    );
  }

  /// 손금 결과를 ReadingArtifact로 변환한다.
  ///
  /// [보관함 라벨 구분 — 2026-12 추가] [handsLabel]은 순수 additive·선택
  /// 파라미터다. `PalmResultModel` 자체에는 "이게 왼손인지 오른손인지"
  /// 정보가 없으므로(palm_model.dart 참고), 호출부(화면)가 당시
  /// `PalmProvider.handSide`를 보고 '왼손'/'오른손' 중 하나를 넘겨주면
  /// 그대로 [ReadingArtifact.handsLabel]에 실어 보관함에 표시한다.
  /// 넘기지 않으면(null) 기존과 동일하게 라벨 없이 저장된다 — 회귀 없음.
  ///
  /// [서버 히스토리 통합 — F19 확장, 2026-12 추가] [createdAt]도 [handsLabel]과
  /// 동일한 이유의 순수 additive·선택 파라미터다 — fromFace의 주석 참고.
  /// 서버 히스토리 항목은 손 구분 정보가 없으므로(palm_model.dart) 이
  /// 경로로 변환될 때 [handsLabel]은 항상 null로 남는다.
  static ReadingArtifact fromPalm(
    PalmResultModel result, {
    String? handsLabel,
    DateTime? createdAt,
  }) {
    final steps = <ReadingStep>[
      ...result.lines.entries.map(
        (e) => ReadingStep(
          key: e.key,
          chip: _palmChip[e.key] ?? '手',
          title: e.key,
          body: e.value,
          measures: const [],
          cite: CiteRef(
            src: _defaultCite(ReadingKind.palm).src,
            srcKo: _defaultCite(ReadingKind.palm).srcKo,
            text: '${_palmGung[e.key] ?? e.key}의 모양에 관한 서양 수상 전통의 일반론(요지).',
          ),
        ),
      ),
      ...result.topicResults.entries
          .where((e) => e.key != '종합')
          .map(
            (e) => ReadingStep(
              key: e.key,
              chip: '總',
              title: e.key,
              body: e.value,
              measures: const [],
              cite: _defaultCite(ReadingKind.palm),
            ),
          ),
    ];
    final total = ReadingTotal(
      key: '自',
      keyKo: '종합 풀이',
      title: '손금 종합 풀이',
      body: result.summary,
      cite: _defaultCite(ReadingKind.palm),
      traits: result.topicResults.keys.where((k) => k != '종합').take(3).toList(),
    );
    return ReadingArtifact(
      id: ReadingArtifact.newId(ReadingKind.palm),
      kind: ReadingKind.palm,
      createdAt: createdAt ?? DateTime.now(),
      engine: const ReadingEngineMeta(version: 1),
      steps: steps,
      total: total,
      sourceResultId: result.id,
      handsLabel: handsLabel,
    );
  }

  /// [손금 왼손→오른손 순차 촬영 — C안] 왼손·오른손 두 번의 독립된
  /// `PalmProvider.analyze()` 호출 결과를 한 아티팩트로 병합한다.
  ///
  /// [v7.2 원칙 엄수] `PalmResultModel`에는 손별 구분이나 점수/신뢰도
  /// 숫자가 전혀 없으므로(§ palm_model.dart), README가 제안한 "선별 별점
  /// + 변화 ↑/=/↓" 비교 지표는 만들어내지 않는다. 대신 같은 선(생명·
  /// 두뇌·감정·운명)에 대해 엔진이 실제로 적어준 왼손 텍스트와 오른손
  /// 텍스트를 나란히 담아 "두 손의 풀이를 비교해 읽을 수 있게"만 한다 —
  /// 없는 수치를 지어내지 않는다는 표준 불변 제약을 그대로 지킨다.
  static ReadingArtifact fromPalmPair({
    required PalmResultModel left,
    required PalmResultModel right,
  }) {
    final lineKeys = <String>{...left.lines.keys, ...right.lines.keys};
    final steps = <ReadingStep>[
      for (final key in lineKeys)
        ReadingStep(
          key: key,
          chip: _palmChip[key] ?? '手',
          title: key,
          // 본문은 "왼손: ... / 오른손: ..."을 한 번에 읽을 수 있도록
          // 합쳐 담는다 — 화면(아코디언 카드)은 ReadingStep.body를 그대로
          // Text로 렌더링하므로, 별도 위젯 변경 없이도 양손 비교가
          // 노출된다.
          body: _pairedLineBody(left: left.lines[key], right: right.lines[key]),
          measures: const [],
          cite: CiteRef(
            src: _defaultCite(ReadingKind.palm).src,
            srcKo: _defaultCite(ReadingKind.palm).srcKo,
            text: '${_palmGung[key] ?? key}의 모양에 관한 서양 수상 전통의 일반론(요지).',
          ),
        ),
      for (final e in right.topicResults.entries.where((e) => e.key != '종합'))
        ReadingStep(
          key: e.key,
          chip: '總',
          title: e.key,
          // 주제별 풀이(재물/애정/직업/건강)는 엔진이 손 구분 없이 종합
          // 성향을 서술하는 영역이라, 가장 최근 분석인 오른손(현재·후천)
          // 결과를 대표로 쓴다 — 왼손 분석이 같은 주제에 대해 다른 문장을
          // 돌려줬다면 아래에 작게 덧붙여 정보 손실 없이 모두 보여준다.
          body: _pairedTopicBody(
            left: left.topicResults[e.key],
            right: e.value,
          ),
          measures: const [],
          cite: _defaultCite(ReadingKind.palm),
        ),
    ];
    final total = ReadingTotal(
      key: '自',
      keyKo: '종합 풀이',
      title: '손금 종합 풀이(양손)',
      // 총평도 양손 각각의 summary를 정직하게 모두 보여준다 — 하나를
      // 임의로 대표로 골라 다른 쪽 정보를 숨기지 않는다.
      body: '[왼손 · 선천] ${left.summary}\n\n[오른손 · 후천] ${right.summary}',
      cite: _defaultCite(ReadingKind.palm),
      traits: {
        ...left.topicResults.keys.where((k) => k != '종합'),
        ...right.topicResults.keys.where((k) => k != '종합'),
      }.take(3).toList(),
    );
    return ReadingArtifact(
      id: ReadingArtifact.newId(ReadingKind.palm),
      kind: ReadingKind.palm,
      createdAt: DateTime.now(),
      engine: const ReadingEngineMeta(version: 1),
      steps: steps,
      total: total,
      // [히스토리 연결점] 양손 병합 아티팩트는 서버 히스토리 엔트리
      // 1건이 아니라 2건(왼손 analyze 1회 + 오른손 analyze 1회)에서
      // 나왔으므로, 단일 sourceResultId로는 정확히 표현할 수 없다.
      // 오른손(마지막·최종 과금) 결과의 id를 대표값으로 남기고, 왼손
      // id는 비교/추적용으로 photo 대신 별도 노출하지 않는다(모델
      // 구조를 깨지 않기 위해 — sourceResultId 필드 자체는 단일
      // String으로 고정돼 있음, README §7 서버 히스토리 통합 작업이
      // 진행되면 이 지점을 함께 재검토한다).
      sourceResultId: right.id,
      // [보관함 라벨 구분] 양손을 모두 분석해 병합한 아티팩트이므로
      // 목업과 동일하게 '양손' 라벨을 붙인다.
      handsLabel: '양손',
    );
  }

  static String _pairedLineBody({String? left, String? right}) {
    if (left == null && right == null) return '';
    if (left == null) return right!;
    if (right == null) return left;
    return '[왼손 · 선천]\n$left\n\n[오른손 · 후천]\n$right';
  }

  static String _pairedTopicBody({String? left, required String right}) {
    if (left == null || left == right) return right;
    return '$right\n\n[왼손 풀이에서는] $left';
  }
}
