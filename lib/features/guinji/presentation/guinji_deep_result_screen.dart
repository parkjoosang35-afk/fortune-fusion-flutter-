import 'dart:typed_data';
import '../../../core/util/image_gallery_saver.dart';
import '../../../core/util/original_result_capture.dart';
import '../../../core/util/save_filename.dart';
import '../../../core/widgets/result_text_scale_overlay.dart';
import '../../../core/widgets/zoomable_content.dart';
import '../../share/application/share_service.dart';
import '../../share/domain/share_result_model.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../auth/application/auth_provider.dart';
import '../character/guinji_character.dart';
import '../deep/guinji_deep_text.dart';
import '../deep/guinji_reality_narrative.dart';
import '../domain/guinji_person.dart';
import '../domain/guinji_relation_meta.dart';
import '../theme/guinji_map_theme.dart';
import '../widgets/guinji_animated_graph.dart' show parseGuinjiBirthLabel;
import '../widgets/guinji_map_widgets.dart' show GmTempleBg;
import '../widgets/guinji_term_text.dart';
import 'guinji_deep_letter_card.dart';
import '../../../theme/app_background.dart';

/// 08 · 자세한 결과(Deep Result) — 핸드오프 `DeepResult`(1321~1436줄) 1:1
/// 이식. "더 자세한 관계 보기" CTA가 결제(프리패스/광고)·인트로 애니메이션을
/// 거쳐 최종적으로 도달하는 10장 장문 풀이 화면이다.
///
/// [귀인지도 기능 정리 — 죽은 코드 연결] `guinji_deep_text.dart`
/// (`guinjiDeepText`, 10개 장문 필드: summary/first/energy/bond/role/
/// together/caution/seasons/tips/letter)가 지금까지 `specialInsight`/
/// `tips` 2개 필드만 간접 사용되고 나머지는 완전히 미사용 상태였다. 이
/// 화면이 그 10개 필드를 핸드오프와 동일한 순서·구성으로 전부 사용한다.
class GuinjiDeepResultScreen extends StatelessWidget {
  GuinjiDeepResultScreen({
    super.key,
    required this.person,
    this.ownerName = '나',
    this.ownerFacePath,
    this.ownerGender,
  });

  final GuinjiPerson person;
  final String ownerName;

  /// [2026-12 버그수정 — "메인/초대장/풀이 성별 불일치"] 지도 소유자
  /// ("나")의 실제 얼굴/성별(`GuinjiProvider.ownerFacePath`/`ownerGender`).
  /// 둘 다 null이면(과거 동작과 동일하게) 여성 기본값으로 폴백한다 —
  /// [GuinjiCharacter.resolveOwnerFace] 참고. 이 편지 카드("귀인의
  /// 한마디")가 "나" 얼굴을 보여주는 유일한 지점이다.
  final String? ownerFacePath;
  final String? ownerGender;

  /// [P4-hotfix / 2026-10-13] 카드 스크린샷 캡처 대상을 가리키는 키.
  /// StatelessWidget이라도 이 위젯 인스턴스는 route마다 새로 생성되므로
  /// (호출부가 const 생성자를 쓰지 않음) 필드로 선언해도 키 중복 문제가
  /// 없다.
  final GlobalKey _captureKey = GlobalKey();

  /// `fillName(s, m, me)` 1:1 이식 — {n}=상대 이름, {me}=나(소유자) 이름.
  String _fill(String s) => fill(s, n: person.name, me: ownerName);

  /// 10장 풀이와 편지를 포함한 전체 본문을 공통 캡처기로 처리한다.
  /// 화면 일부만 캡처하는 폴백은 사용하지 않는다.
  Future<Uint8List?> _captureFullPagePng(BuildContext context) async {
    try {
      return await captureOriginalResult(_captureKey);
    } catch (_) {
      return null;
    }
  }

  Future<void> _savePageToGallery(BuildContext context) async {
    final bytes = await _captureFullPagePng(context);
    if (bytes == null) {
      if (context.mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('전체 결과 이미지를 준비하지 못했어요. 다시 시도해주세요.')),
        );
      return;
    }
    // [REQ-05] 원인별 안내로 교체.
    // [REQ-09] 파일명 규칙 통일: guinji_{서비스}_{결과ID}_{yyyyMMdd_HHmmss}.
    final result = await saveImageBytesToGalleryDetailed(
      bytes,
      name: buildSaveFileName('guinji', 'deep'),
    );
    if (!context.mounted) return;
    // [REQ-09] 성공 토스트 문구를 전 화면 공통 표준으로 통일.
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.isSuccess
              ? gallerySaveSuccessMessage()
              : (result.failureMessage ?? '저장에 실패했어요. 잠시 후 다시 시도해주세요.'),
        ),
      ),
    );
  }

  /// [공유 — 사용자 피드백] 초대가 아니라 상대방과의 관계 결과 페이지 공유.
  /// 앱은 전체 PNG를 직접 전달하고 웹은 공개 동의 후 결과페이지를 생성한다.
  Future<void> _shareDeep(BuildContext context) async {
    final meta = guinjiRelationMetaOf(person.relation);
    final message = '${person.name}님과의 관계는 "${meta.label}"예요 · 귀인지도';
    try {
      // [웹·앱 공유 캡처 경로 정상화 — 2026-12] `ShareService.shareResult`가
      // 이제 플랫폼 공통으로 `WebAdService.isCapturing` 가드를 거쳐 안전하게
      // 캡처하므로, 여기서 웹을 선제 차단할 필요가 없다 — 이 화면은 광고
      // 위젯이 없어 과거 LateInitializationError의 원인(광고 플랫폼뷰 합성
      // 경쟁)과도 무관하다. 10장 캡처는 무겁지만 "이미지로 저장" 버튼에서
      // 이미 동일하게 플랫폼 분기 없이 수행 중이다.
      final png = await _captureFullPagePng(context);
      if (!context.mounted) return;
      await ShareService.shareResult(
        context,
        resultType: ShareResultType.relationship,
        title: message,
        description: '${meta.label} · 귀인지도',
        // [웹 결과페이지 빈 화면 버그 수정 — 2026-11] 과거에는 0/1 플래그만
        // 보내 웹에서 빈 화면("관계 분석 내용이 준비되지 않았어요")만 떴다.
        // 10장 유료 풀이(guinji_deep_text.dart) 전문은 무단 공개가 되므로
        // payload에 넣지 않고, 관계 유형 자체의 공개 소개만 전달한다.
        // [웹 공유 personName 미반영 버그 수정 — 2027-02] 1:1 상세화면
        // (guinji_map_relation_detail_screen.dart)과 동일하게 person
        // 인스턴스 데이터(이름/생년/점수/오행 키/메모)를 함께 보내
        // 서버([r]/service-result-view.tsx RelationshipView)가 "나그네님의
        // 귀인지도" 일반 설명 대신 실제 이름·점수가 담긴 상세 카드를
        // 렌더링하게 한다. 10장 풀이 본문 자체는 여전히 제외.
        payload: {
          'kind': 'relationship',
          'relationType': meta.key,
          'relationLabel': meta.label,
          'summary': meta.long,
          'highlights': [meta.specialInsight, ...meta.tips],
          'personName': person.name,
          'personBirth': person.birth,
          'score': person.score,
          'ohaeng': person.ohaeng,
          'note': person.note,
        },
        subject: '귀인지도',
        preCapturedPng: png,
      );
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('결과 공유에 실패했어요. 다시 시도해주세요.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final meta = guinjiRelationMetaOf(person.relation);
    final deep =
        guinjiDeepText[person.relation] ??
        guinjiDeepText['BI_HWA']!; // 알 수 없는 키 폴백(크래시 방지).
    final birth = parseGuinjiBirthLabel(person.birth);
    final character = birth == null
        ? null
        : GuinjiCharacter.of(
            birth: birth,
            gender: GuinjiCharacter.fromKey(person.gender),
            stableKey: person.id,
          );
    final color = meta.color;

    // [2026-12 LLM 해석 연동] 서버가 LLM(claude-haiku-4-5)으로 생성해 준
    // person.llmDetail이 있으면 그 문장을 쓰고, 없으면(아직 미해금/구버전
    // 캐시) guinji_deep_text.dart의 결정론적 폴백 문구를 그대로 쓴다.
    // first/seasons/keywords/tips/title은 설계상 계속 정적 문구를 쓴다.
    final llmDetail = person.llmDetail;
    List<String> textsFor(String key, List<String> fallback) {
      final raw = llmDetail?[key];
      if (raw is String && raw.trim().isNotEmpty) {
        return [_fill(raw)];
      }
      return fallback.map(_fill).toList();
    }

    final summaryTexts = textsFor('summary', deep.summary);
    final energyTexts = textsFor('energy', deep.energy);
    final bondTexts = textsFor('bond', deep.bond);
    final roleTexts = textsFor('role', deep.role);
    final togetherTexts = textsFor('together', deep.together);
    final cautionTexts = textsFor('caution', deep.caution);
    final llmLetterRaw = llmDetail?['letter'];
    final letterDefault =
        (llmLetterRaw is String && llmLetterRaw.trim().isNotEmpty)
        ? llmLetterRaw
        : deep.letter;

    // [Stage 4 — 귀인지도 서사 레이어 현실정보 반영] 로그인 사용자가 이미
    // 저장해 둔 "현실정보"(premium_saju_reality_screen.dart에서 입력,
    // UserModel.realityJob/realityLove) 중 이 화면의 핵심 질문("이 귀인이
    // 지금 내 삶에 어떻게 도움이 되는가")과 직접 관련된 2개(직업·연애
    // 상태)만 화이트리스트로 골라 11번째 선택적 챕터를 만든다. 백엔드/LLM
    // 호출은 전혀 없다 — guinji_deep_text.dart와 동일하게 미리 작성된
    // 결정론적 한국어 문단을 값에 따라 고를 뿐이다. 값이 없거나("비공개"
    // 포함) 화이트리스트 밖이면 빈 리스트가 돌아와 챕터 자체가 그려지지
    // 않는다(추측성 문장 생성 금지).
    final currentUser = context.read<AuthProvider>().currentUser;
    final realityParagraphs = buildGuinjiRealityParagraphs(
      personName: person.name,
      job: currentUser?.realityJob,
      love: currentUser?.realityLove,
    );

    // [2026-12 "다섯 가지 힘" 실데이터화] person.relationBars가 있으면(=
    // ohaengEvidence.ruleTrace.S6_점수.breakdown으로부터 계산된 실제 S1~S5
    // 판정값) 그걸 그대로 쓴다. 레거시/목데이터 등으로 ruleTrace가 없을 때만
    // 기존 고정 베이스값 + score 보정 공식으로 폴백한다(완전 제거 시 과거
    // 저장된 관계 레코드에서 크래시/빈 그래프가 날 수 있어 안전망으로 유지).
    // [귀인지도 수정요청 1] 폴백 라벨도 실데이터 라벨(guinji_person.dart
    // _computeRelationBars)과 동일하게 `[[termKey|원문]]` 마크업을 맞춘다.
    const fallbackBaseBars = <(String, double)>[
      ('[[ilgan|일간]] 오행', 92),
      ('[[ilji|일지]] 관계', 88),
      ('오행 보완', 81),
      ('[[sipseong|십성]] 흐름', 74),
      ('[[hapchung|합충]] 균형', 69),
    ];
    final bars =
        person.relationBars ??
        fallbackBaseBars
            .map(
              (e) =>
                  (e.$1, (e.$2 - (100 - person.score) * 0.7).clamp(28.0, 98.0)),
            )
            .toList();

    return ResultTextScaleOverlay(
      child: Scaffold(
        backgroundColor: AppBackground.base,
        // [귀인지도 수정요청 1] "다섯 가지 힘" 막대 라벨(일간/일지/십성/
        // 합충)이 `GuinjiTermText`로 탭-설명 가능하게 렌더되므로 화면
        // 전체를 `GuinjiTermSheetHost`로 감싸 탭 콜백을 연결한다.
        body: GuinjiTermSheetHost(
          child: Stack(
            children: [
              // 본문 스크롤 영역. [P4-hotfix] RepaintBoundary로 감싸 '저장'
              // 버튼이 캡처할 대상을 명확히 지정한다.
              // [QA_CHECKLIST §1 "모든 화면 배경이 bgGlow + 별, 단색 0곳"]
              // guinji_map_relation_detail_screen.dart와 동일한 패턴 —
              // RepaintBoundary 캡처 대상 ColoredBox는 투명으로 바꾸고,
              // 그 안쪽 Stack 맨 밑에 [GmTempleBg]를 배경 레이어로 깐다
              // (바깥에서만 감싸면 불투명 ColoredBox가 가려 버린다).
              SingleChildScrollView(
                child: RepaintBoundary(
                  key: _captureKey,
                  child: Stack(
                    children: [
                      const Positioned.fill(child: GmTempleBg()),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _DeepHero(
                            character: character,
                            initial: person.name.isNotEmpty
                                ? person.name.substring(0, 1)
                                : '?',
                            color: color,
                            icon: meta.icon,
                            label: meta.label,
                            title: deep.title,
                            bandCaption:
                                '${person.name}님의 캐릭터 · ${character?.band ?? ''} · '
                                '케미 ${person.score}점',
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(24, 6, 24, 130),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 440),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // 키워드 칩.
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                    child: Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: [
                                        for (final k in deep.keywords)
                                          Container(
                                            height: 30,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                            ),
                                            alignment: Alignment.center,
                                            decoration: BoxDecoration(
                                              color: GmColors.fg.withValues(
                                                alpha: 0.05,
                                              ),
                                              border: Border.all(
                                                color: GmColors.hair,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(15),
                                            ),
                                            child: Text(
                                              '# $k',
                                              style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w500,
                                                color: GmColors.muted,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),

                                  _DeepChapter(
                                    no: 1,
                                    title: '한눈에 보는 두 사람',
                                    color: color,
                                    child: _ParaGroup(texts: summaryTexts),
                                  ),

                                  _DeepChapter(
                                    no: 2,
                                    title: '관계를 이루는 다섯 가지 힘',
                                    color: color,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Column(
                                          children: [
                                            for (final bar in bars)
                                              Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      vertical: 6,
                                                    ),
                                                child: Row(
                                                  children: [
                                                    SizedBox(
                                                      width: 78,
                                                      child: GuinjiTermText(
                                                        text: bar.$1,
                                                        style: const TextStyle(
                                                          fontSize: 13.5,
                                                          fontWeight:
                                                              FontWeight.w500,
                                                          color: GmColors.muted,
                                                        ),
                                                      ),
                                                    ),
                                                    Expanded(
                                                      child: ClipRRect(
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              2,
                                                            ),
                                                        child: LinearProgressIndicator(
                                                          value: bar.$2 / 100,
                                                          minHeight: 4,
                                                          backgroundColor:
                                                              GmColors.fg
                                                                  .withValues(
                                                                    alpha: 0.08,
                                                                  ),
                                                          valueColor:
                                                              AlwaysStoppedAnimation(
                                                                color,
                                                              ),
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 10),
                                                    SizedBox(
                                                      width: 24,
                                                      child: Text(
                                                        '${bar.$2.round()}',
                                                        textAlign:
                                                            TextAlign.right,
                                                        style: const TextStyle(
                                                          fontSize: 13,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color: GmColors.fg,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 14),
                                        const _Para(
                                          '다섯 가지 힘은 엔진이 판정에 사용한 S1~S5 단계를 '
                                          '쉽게 풀어 본 것이에요. 막대가 길수록 그 부분이 '
                                          '관계를 받쳐 주는 힘이 크다는 뜻이에요.',
                                        ),
                                      ],
                                    ),
                                  ),

                                  _DeepChapter(
                                    no: 3,
                                    title: '처음 만났을 때의 느낌',
                                    color: color,
                                    child: _ParaGroup(
                                      texts: deep.first.map(_fill).toList(),
                                    ),
                                  ),
                                  _DeepChapter(
                                    no: 4,
                                    title: '서로에게 흐르는 기운',
                                    color: color,
                                    child: _ParaGroup(texts: energyTexts),
                                  ),
                                  _DeepChapter(
                                    no: 5,
                                    title: '마음 깊은 곳의 결',
                                    color: color,
                                    child: _ParaGroup(texts: bondTexts),
                                  ),

                                  _DeepChapter(
                                    no: 6,
                                    title: '서로에게 어떤 사람인가',
                                    color: color,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                              child: _RoleCard(
                                                character: character,
                                                heading: '${person.name}님은 나에게',
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: _RoleCard(
                                                character: null,
                                                heading: '나는 ${person.name}님에게',
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 18),
                                        _ParaGroup(texts: roleTexts),
                                      ],
                                    ),
                                  ),

                                  _DeepChapter(
                                    no: 7,
                                    title: '함께하면 좋은 일',
                                    color: color,
                                    child: _ParaGroup(texts: togetherTexts),
                                  ),
                                  _DeepChapter(
                                    no: 8,
                                    title: '조심하면 좋은 것',
                                    color: color,
                                    child: _ParaGroup(texts: cautionTexts),
                                  ),

                                  _DeepChapter(
                                    no: 9,
                                    title: '계절마다 달라지는 관계의 흐름',
                                    color: color,
                                    child: Column(
                                      children: [
                                        for (
                                          var i = 0;
                                          i < deep.seasons.length;
                                          i++
                                        )
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 14,
                                            ),
                                            decoration: BoxDecoration(
                                              border: i == 0
                                                  ? null
                                                  : const Border(
                                                      top: BorderSide(
                                                        color: GmColors.hair,
                                                      ),
                                                    ),
                                            ),
                                            child: Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                SizedBox(
                                                  width: 34,
                                                  child: Text(
                                                    deep.seasons[i][0],
                                                    style: TextStyle(
                                                      fontFamily:
                                                          GmText.display,
                                                      fontSize: 15,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      height: 1.6,
                                                      color: color,
                                                    ),
                                                  ),
                                                ),
                                                Expanded(
                                                  child: Text(
                                                    _fill(deep.seasons[i][1]),
                                                    style: const TextStyle(
                                                      fontSize: 15,
                                                      height: 1.7,
                                                      color: Color(0xD6F2F0EC),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),

                                  _DeepChapter(
                                    no: 10,
                                    title: '관계를 이어가는 네 가지 방법',
                                    color: color,
                                    child: Column(
                                      children: [
                                        for (
                                          var i = 0;
                                          i < deep.tips.length;
                                          i++
                                        )
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 10,
                                            ),
                                            child: Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Container(
                                                  width: 26,
                                                  height: 26,
                                                  alignment: Alignment.center,
                                                  decoration: BoxDecoration(
                                                    shape: BoxShape.circle,
                                                    border: Border.all(
                                                      color: color,
                                                    ),
                                                  ),
                                                  child: Text(
                                                    '${i + 1}',
                                                    style: TextStyle(
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: color,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 14),
                                                Expanded(
                                                  child: Text(
                                                    _fill(deep.tips[i]),
                                                    style: const TextStyle(
                                                      fontSize: 15.5,
                                                      height: 1.7,
                                                      color: Color(0xE0F2F0EC),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),

                                  // [Stage 4] 11번째 선택적 챕터 — 사용자가
                                  // 직접 저장해 둔 현실정보(직업·연애 상태)가
                                  // 있을 때만 그려진다. 10장 보편적 풀이 뒤,
                                  // 편지 앞에 배치해 "지금 내 상황"으로의
                                  // 자연스러운 전환부 역할을 하게 한다.
                                  if (realityParagraphs.isNotEmpty)
                                    _DeepChapter(
                                      no: 11,
                                      title: '지금 당신의 상황에서',
                                      color: color,
                                      child: _ParaGroup(
                                        texts: realityParagraphs,
                                      ),
                                    ),

                                  // 귀인의 한마디(편지) — H8-a/H8-b: 직접쓰기
                                  // 300자·보내기·받는사람 미리보기 전체 구현.
                                  GuinjiDeepLetterCard(
                                    personId: person.id,
                                    personName: person.name,
                                    ownerName: ownerName,
                                    initialText: _fill(
                                      pickLetter(
                                        defaultLetter: letterDefault,
                                        seedKey: person.id.toString(),
                                      ),
                                    ),
                                    theirCharacter: character,
                                    myFacePath: GuinjiCharacter.resolveOwnerFace(
                                      facePath: ownerFacePath,
                                      gender: ownerGender,
                                    ),
                                    typeColor: color,
                                    typeIcon: meta.icon,
                                    typeLabel: meta.label,
                                    score: person.score,
                                  ),

                                  const Padding(
                                    padding: EdgeInsets.only(top: 26),
                                    child: Text(
                                      '이 풀이는 두 사람의 사주를 바탕으로 한 참고용 이야기예요.\n'
                                      '관계를 만드는 건 결국 두 사람의 마음이에요.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        height: 1.6,
                                        color: GmColors.dim,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              // 상단 고정 바(뒤로가기).
              Positioned(
                top: MediaQuery.of(context).padding.top + 8,
                left: 14,
                child: _RoundIconButton(
                  icon: Icons.arrow_back,
                  onTap: () => Navigator.of(context).maybePop(),
                ),
              ),

              // 하단 고정 CTA.
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    28,
                    20,
                    MediaQuery.of(context).padding.bottom + 20,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        GmColors.bg.withValues(alpha: 0),
                        GmColors.bg.withValues(alpha: 0.96),
                      ],
                      stops: const [0.0, 0.45],
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Row(
                      children: [
                        Expanded(
                          // [REQ-08 — 귀인지도_저장기능_정상화_개발지시서_v1.0]
                          // 기기 저장 버튼 문구/아이콘을 전 화면 공통
                          // "이미지로 저장" + download_rounded로 통일.
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              try {
                                await _savePageToGallery(context);
                              } catch (_) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('저장에 실패했어요. 다시 시도해 주세요.'),
                                    ),
                                  );
                                }
                              }
                            },
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: GmColors.line),
                              foregroundColor: GmColors.fg,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: const StadiumBorder(),
                            ),
                            icon: const Icon(Icons.download_rounded, size: 18),
                            label: const Text(
                              '이미지로 저장',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 3,
                          child: ElevatedButton(
                            onPressed: () => _shareDeep(context),
                            style: gmPrimary(),
                            child: const Text('결과 공유하기'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 히어로 영역 — 상반신 이미지 배경(없으면 색 그라디언트 폴백) + 타이틀.
class _DeepHero extends StatelessWidget {
  const _DeepHero({
    required this.character,
    required this.initial,
    required this.color,
    required this.icon,
    required this.label,
    required this.title,
    required this.bandCaption,
  });

  final GuinjiCharacter? character;
  final String initial;
  final Color color;
  final IconData icon;
  final String label;
  final String title;
  final String bandCaption;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 440,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (character != null)
            // [결과페이지 확대 기능] 캐릭터 상반신 이미지를 탭하면
            // 전체화면으로 크게 볼 수 있다.
            ZoomableAssetImage(
              assetPath: character!.body,
              heroTag: 'guinji_deep_hero_${character!.id}',
              child: Image.asset(
                character!.body,
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                errorBuilder: (_, __, ___) =>
                    _HeroFallback(color: color, initial: initial),
              ),
            )
          else
            _HeroFallback(color: color, initial: initial),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  GmColors.bg.withValues(alpha: 0.55),
                  GmColors.bg.withValues(alpha: 0),
                  GmColors.bg.withValues(alpha: 0),
                  GmColors.bg,
                ],
                stops: const [0.0, 0.2, 0.45, 0.96],
              ),
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: 18,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 28,
                  padding: const EdgeInsets.symmetric(horizontal: 11),
                  decoration: BoxDecoration(
                    color: GmColors.bg.withValues(alpha: 0.5),
                    border: Border.all(color: color),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 13, color: color),
                      const SizedBox(width: 4),
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: GmText.display,
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    height: 1.3,
                    letterSpacing: -0.7,
                    color: GmColors.fg,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  bandCaption,
                  style: const TextStyle(fontSize: 14, color: GmColors.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroFallback extends StatelessWidget {
  const _HeroFallback({required this.color, required this.initial});

  final Color color;
  final String initial;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.35), GmColors.bg],
        ),
      ),
      child: Center(
        child: Text(
          initial,
          style: const TextStyle(
            fontFamily: GmText.display,
            fontSize: 72,
            fontWeight: FontWeight.w800,
            color: GmColors.fg,
          ),
        ),
      ),
    );
  }
}

class _DeepChapter extends StatelessWidget {
  const _DeepChapter({
    required this.no,
    required this.title,
    required this.color,
    required this.child,
  });

  final int no;
  final String title;
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 30),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: GmColors.hair)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                no.toString().padLeft(2, '0'),
                style: TextStyle(
                  fontFamily: GmText.mono,
                  fontWeight: FontWeight.w500,
                  fontSize: 11,
                  letterSpacing: 1.5,
                  color: color,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                title,
                style: const TextStyle(
                  fontFamily: GmText.display,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  color: GmColors.fg,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _ParaGroup extends StatelessWidget {
  const _ParaGroup({required this.texts});

  final List<String> texts;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [for (final t in texts) _Para(t)],
    );
  }
}

class _Para extends StatelessWidget {
  const _Para(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Text(
        text,
        style: const TextStyle(
          fontFamily: GmText.body,
          fontSize: 16,
          height: 1.85,
          color: Color(0xDBF2F0EC),
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({required this.character, required this.heading});

  final GuinjiCharacter? character;
  final String heading;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: GmColors.card,
        border: Border.all(color: GmColors.hair),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _FaceAvatar(
            character: character,
            initial: '•',
            size: 36,
            ringColor: null,
            color: GmColors.muted,
            heroTagPrefix: 'role',
          ),
          const SizedBox(height: 10),
          Text(
            heading,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              height: 1.3,
              color: GmColors.fg,
            ),
          ),
        ],
      ),
    );
  }
}

class _FaceAvatar extends StatelessWidget {
  const _FaceAvatar({
    required this.character,
    required this.initial,
    required this.size,
    required this.ringColor,
    required this.color,
    this.heroTagPrefix = 'face',
  });

  final GuinjiCharacter? character;
  final String initial;
  final double size;
  final Color? ringColor;
  final Color color;

  /// 같은 캐릭터 아바타가 한 화면에 여러 번 쓰일 수 있어(편지 카드 +
  /// 역할 카드 등) Hero 태그 충돌을 막기 위한 구분용 접두사.
  final String heroTagPrefix;

  @override
  Widget build(BuildContext context) {
    final decoration = BoxDecoration(
      shape: BoxShape.circle,
      boxShadow: ringColor == null
          ? null
          : [BoxShadow(color: ringColor!, blurRadius: 0, spreadRadius: 1.5)],
    );
    if (character == null) {
      return Container(
        width: size,
        height: size,
        decoration: decoration.copyWith(color: color.withValues(alpha: 0.2)),
        alignment: Alignment.center,
        child: Text(
          initial,
          style: TextStyle(
            fontFamily: GmText.display,
            fontSize: size * 0.4,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      );
    }
    return Container(
      width: size,
      height: size,
      decoration: decoration,
      clipBehavior: Clip.antiAlias,
      // [결과페이지 확대 기능] 작은 원형 아바타도 탭하면 캐릭터 얼굴
      // 이미지를 전체화면으로 크게 볼 수 있다.
      child: ZoomableAssetImage(
        assetPath: character!.face,
        heroTag: 'guinji_deep_face_${heroTagPrefix}_${character!.id}',
        child: Image.asset(
          character!.face,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(
            color: color.withValues(alpha: 0.2),
            alignment: Alignment.center,
            child: Text(
              initial,
              style: TextStyle(
                fontFamily: GmText.display,
                fontSize: size * 0.4,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.45),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 38,
          height: 38,
          child: Icon(icon, color: Colors.white, size: 18),
        ),
      ),
    );
  }
}
