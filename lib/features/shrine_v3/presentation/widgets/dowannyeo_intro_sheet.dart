import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/shrine_v3_theme.dart';
import 'shrine_asset_path.dart';
import '../../../../core/widgets/sized_asset_image.dart';

/// M1 "도완녀 선생님 소개" 바텀시트 — 기존 "민세레나"(가상 캐릭터) 소개를
/// 완전히 대체한다. design_handoff_doawannyeo_app/prototype/app.jsx의
/// `DwModal` 컴포넌트 + README §3 M1 스펙을 그대로 옮긴 것.
///
/// ⚠ 실존 인물입니다. 출시 전에 사진 사용과 소개 문구에 대해 본인 동의와
/// 감수를 받아야 합니다(README §3 M1 / §9 배포 전 점검 9항).
Future<void> showDowannyeoIntroSheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    // [버그 수정 2026-12-07→08, 최종] 뒤 화면 글자가 비쳐 보이는 문제를
    // 1차로는 barrierColor를 92% 알파로, 2차로는 완전 불투명(검정)으로
    // 바꿔 "해결"했었지만, 디자인팀의 QA 1차 수정요청서가 이를 **버그로
    // 재지정**했다: "위 64px은 반투명 딤(검정 칠 금지), 뒤 앱 화면이
    // 비칩니다" — 즉 완전히 가리는 게 아니라 v5.css `.ov{background:
    // rgba(5,8,20,.72);backdrop-filter:blur(8px)}`처럼 "흐릿하게 비치는"
    // 효과가 올바른 디자인 의도였다.
    //
    // showModalBottomSheet의 barrierColor 파라미터 자체는 블러를 지원하지
    // 않으므로(단색 틴트만 가능), barrier는 완전 투명(Colors.transparent)
    // 으로 두어 실제 barrier는 아무것도 그리지 않게 하고, 대신 builder가
    // 돌려주는 콘텐츠 맨 아래에 화면 전체 크기의 BackdropFilter(blur 8)
    // + rgba(5,8,20,.72) 딤 레이어를 직접 그린다 — 이 레이어가 barrier
    // 뒤로 비치는 실제 앱 화면(S6 "내 부적함" 등)을 블러 처리해, 글자
    // 윤곽 자체가 뭉개지면서도(확대해도 안 읽힘) 동시에 "뒤 화면이
    // 비침"이라는 디자인 요구도 그대로 지킨다.
    barrierColor: Colors.transparent,
    builder: (_) => const _DowannyeoIntroSheet(),
  );
}

/// 걸어온 길 탭 — app.jsx `TLD` 타임라인 7단계.
const List<(String, String, String)> _timeline = [
  ('대학 시절', '서울대 음대', '서울대학교 음악대학에서 첼로를 전공했어요.'),
  ('유학', '독일', '독일에서 음악 공부를 이어 갔어요. 독일문화원에서 훗날의 남편 돈연 스님을 처음 만났어요.'),
  ('1993년', '결혼', '편지로 이어 온 인연 끝에, 송광사 학승이자 시인이던 돈연 스님과 결혼했어요.'),
  (
    '1990–2000년대',
    '메주와 첼리스트',
    '강원도 정선에서 남편과 친환경 된장 회사를 세웠어요. 고급 호텔과 청와대에도 들어가며 연 매출 60억 원을 올렸어요.',
  ),
  ('2010년', '신내림', '지리산과 계룡산에서 백일기도를 드린 끝에 신내림을 받았어요.'),
  ('그 뒤', '도완녀 신당', '서울 강동구에 신당을 열었고, 지금은 강원도 정선에 신당을 두고 있어요.'),
  ('2024년', '문학박사', '「서울굿 불사거리의 신」 연구로 문학박사 학위를 받았어요.'),
];

class _DowannyeoIntroSheet extends StatefulWidget {
  const _DowannyeoIntroSheet();

  @override
  State<_DowannyeoIntroSheet> createState() => _DowannyeoIntroSheetState();
}

class _DowannyeoIntroSheetState extends State<_DowannyeoIntroSheet> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    // README: "상단을 64px 띄워서 시계와 노치에 가리지 않게 합니다."
    final topInset = MediaQuery.of(context).padding.top;
    return Stack(
      children: [
        // QA 1차 §5: 위 64px(및 시트가 덮지 않는 모든 영역)은 "검정이
        // 아니라 반투명 딤 rgba(5,8,20,.72) + blur 8 (뒤 앱 화면이
        // 비침)" — showModalBottomSheet의 barrierColor는 블러를 지원하지
        // 않아 불투명/반투명 단색 틴트로는 이 스펙을 만족할 수 없으므로,
        // barrier 자체는 투명하게 두고 이 레이어가 화면 전체(모달
        // 라우트 전체 높이)에 걸쳐 직접 블러+딤을 그린다.
        Positioned.fill(
          child: IgnorePointer(
            ignoring: true,
            child: ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                child: ColoredBox(
                  color: const Color(0xFF05081A).withValues(alpha: 0.72),
                ),
              ),
            ),
          ),
        ),
        Builder(
          // [버그 수정 — 사용자 리포트: "선생님 소개 밑에잘림 고정크기
          // 스크롤로 수정해줘"] 이전에는 DraggableScrollableSheet(
          // initialChildSize 0.88~maxChildSize 0.94)로 시트 자체의 키가
          // 드래그에 따라 유동적으로 바뀌었는데, 내부 ListView 맨 끝
          // 문구("공개된 언론 보도를 바탕으로...")가 시스템 네비게이션
          // 바로 가려지는 하단 safe area를 전혀 고려하지 않아, 화면
          // 기기(특히 제스처 내비게이션 없이 버튼형 내비게이션 바가 있는
          // 기종)에서 마지막 줄이 실제로 가려 보이는 버그였다. 시트
          // 높이를 화면의 고정 비율(0.88, "고정크기")로 못박고, 내부를
          // Expanded + ListView(스크롤 가능)로 유지하되 ListView 맨 아래에
          // MediaQuery bottom safe area를 더해 마지막 문구가 반드시 화면
          // 안쪽(네비게이션 바 위)에서 끝까지 스크롤되어 보이게 한다.
          builder: (context) {
            final bottomInset = MediaQuery.of(context).padding.bottom;
            final sheetHeight = MediaQuery.of(context).size.height * 0.88;
            return Padding(
              padding: EdgeInsets.only(
                top: 64 - topInset < 0 ? 0 : 64 - topInset,
              ),
              child: SizedBox(
                height: sheetHeight,
                width: double.infinity,
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    color: ShrineV3Colors.paper,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(24),
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(24),
                    ),
                    child: Stack(
                      children: [
                        Column(
                          children: [
                            // dm-hero: 사진 위쪽 정렬(폭 250)로 얼굴이 잘리지 않게.
                            SizedBox(
                              height: 240,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Container(color: ShrineV3Colors.paperDark),
                                  Align(
                                    alignment: Alignment.topCenter,
                                    child: SizedBox(
                                      width: 250,
                                      // [이미지 로딩 버그 수정] 원본 해상도
                                      // 대신 표시 폭(250) 기준으로 디코딩.
                                      child: SizedAssetImage(
                                        path: shrineSceneImage('dowannyeo'),
                                        width: 250,
                                        fit: BoxFit.fitWidth,
                                        alignment: Alignment.topCenter,
                                        errorBuilder: (_, __, ___) => Container(
                                          height: 240,
                                          color: ShrineV3Colors.paperDark,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Positioned.fill(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            ShrineV3Colors.paper.withValues(
                                              alpha: 0,
                                            ),
                                            ShrineV3Colors.paper,
                                          ],
                                          stops: const [0.55, 1.0],
                                        ),
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    left: 20,
                                    bottom: 14,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: ShrineV3Colors.gold
                                                .withValues(alpha: 0.18),
                                            borderRadius: BorderRadius.circular(
                                              999,
                                            ),
                                            border: Border.all(
                                              color: ShrineV3Colors.gold,
                                            ),
                                          ),
                                          child: Text(
                                            '도완녀의 부적',
                                            // QA 1차 §5: 글자 간격 0(띄엄띄엄
                                            // 금지) — 공유 mono 스타일의
                                            // 기본 letterSpacing(0.5)을 이
                                            // 알약에서만 0으로 덮어쓴다.
                                            style: ShrineV3TextStyles.mono
                                                .copyWith(
                                                  fontSize: 10,
                                                  letterSpacing: 0,
                                                ),
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        const Text(
                                          '도완녀 선생님',
                                          style: TextStyle(
                                            fontFamily: 'NotoSerifKR',
                                            fontWeight: FontWeight.w900,
                                            fontSize: 22,
                                            color: ShrineV3Colors.ink,
                                          ),
                                        ),
                                        Text(
                                          '첼리스트 · 무속인 · 문학박사',
                                          style: ShrineV3TextStyles.ui.copyWith(
                                            fontSize: 11.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              child: ListView(
                                padding: EdgeInsets.fromLTRB(
                                  20,
                                  14,
                                  20,
                                  24 + bottomInset,
                                ),
                                children: [
                                  Container(
                                    padding: const EdgeInsets.only(left: 12),
                                    decoration: const BoxDecoration(
                                      border: Border(
                                        left: BorderSide(
                                          color: ShrineV3Colors.gold,
                                          width: 2,
                                        ),
                                      ),
                                    ),
                                    child: Text(
                                      '"굿은 우리의 전통문화예요. 당신의 소망도 정성으로 써 올리겠습니다."',
                                      style: ShrineV3TextStyles.body.copyWith(
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  // [버그 수정 2026-12-08] QA 1차 §5: "탭(선택 안
                                  // 됨) 배경 rgba(255,255,255,.045) · 테두리 금색
                                  // 22% · 글자 rgba(243,234,215,.72) — 흰 배경
                                  // 금지 / 탭(선택됨) 배경 #d9b56a · 글자 #1a1408
                                  // · 체크 아이콘 없음 / 탭 크기 3등분, 높이 36,
                                  // 모서리 999, 12.5px 800". Material 기본
                                  // ChoiceChip은 선택 시 자동으로 체크 아이콘을
                                  // 그리고, 비선택 배경이 테마에 따라 거의
                                  // 흰색(240,235,239 실측)으로 렌더링되는 치명적
                                  // 버그였다 — 앱 기본 컴포넌트를 쓰지 않고
                                  // 시제품 모양 그대로 직접 만든 Container+
                                  // GestureDetector로 교체한다(README 원칙 3
                                  // "앱 기본 컴포넌트로 바꾸지 않습니다").
                                  Row(
                                    children: List.generate(3, (i) {
                                      const labels = [
                                        '걸어온 길',
                                        '이런 분이에요',
                                        '신당 이야기',
                                      ];
                                      final on = _tab == i;
                                      return Expanded(
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 3,
                                          ),
                                          child: GestureDetector(
                                            onTap: () =>
                                                setState(() => _tab = i),
                                            child: Container(
                                              height: 36,
                                              alignment: Alignment.center,
                                              decoration: BoxDecoration(
                                                color: on
                                                    ? ShrineV3Colors.gold
                                                    : ShrineV3Colors.card,
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                                border: Border.all(
                                                  color: ShrineV3Colors.line,
                                                ),
                                              ),
                                              child: Text(
                                                labels[i],
                                                style: TextStyle(
                                                  fontFamily: 'Pretendard',
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: on
                                                      ? const Color(0xFF1A1408)
                                                      : ShrineV3Colors.ink2,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      );
                                    }),
                                  ),
                                  const SizedBox(height: 14),
                                  if (_tab == 0) ..._buildTimelineTab(),
                                  if (_tab == 1) ..._buildPersonalityTab(),
                                  if (_tab == 2) ..._buildShrineStoryTab(),
                                  const SizedBox(height: 16),
                                  Text(
                                    '공개된 언론 보도를 바탕으로 정리했어요 · 연합뉴스(2023) · MBN 특종세상(2024)',
                                    textAlign: TextAlign.center,
                                    style: ShrineV3TextStyles.ui.copyWith(
                                      fontSize: 11,
                                      color: ShrineV3Colors.ink3,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        Positioned(
                          right: 8,
                          top: 8,
                          child: IconButton(
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(
                              Icons.close,
                              color: ShrineV3Colors.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  List<Widget> _buildTimelineTab() => [
    ..._timeline.map(
      (e) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 92,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: ShrineV3Colors.card,
                border: Border.all(color: ShrineV3Colors.line),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                e.$1,
                textAlign: TextAlign.center,
                style: ShrineV3TextStyles.ui.copyWith(
                  fontSize: 11,
                  color: ShrineV3Colors.gold,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    e.$2,
                    style: ShrineV3TextStyles.body.copyWith(fontSize: 14),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    e.$3,
                    style: ShrineV3TextStyles.ui.copyWith(fontSize: 12.5),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  ];

  List<Widget> _buildPersonalityTab() => [
    _msSection('음악가', '지금도 첼로를 놓지 않아요. 아이들이 찾아온 날 밤이면 첼로를 연주해 들려준다고 해요.'),
    _msSection('사업가', '강원도 산골에서 시작한 된장이 전국에 알려졌어요. 손으로 빚는 정성을 가장 소중히 여겨요.'),
    _msSection('학자', '굿을 마치고 돌아와 공부에 몰두해, 서울굿을 연구한 논문으로 문학박사가 되었어요.'),
    _msSection('엄마', '1남 2녀 삼 남매를 키웠어요.'),
  ];

  List<Widget> _buildShrineStoryTab() => [
    _msSection(
      '신내림',
      '2010년, 지리산과 계룡산에서 백일기도를 올린 끝에 신내림을 받았어요. "무당이 된 일은 굉장히 고마운 일"이라고 말해요.',
    ),
    _msSection('도완녀 신당', '서울 강동구에서 시작해 지금은 강원도 정선에 신당을 두고 있어요.'),
    Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '방송 · 인터뷰',
            style: ShrineV3TextStyles.body.copyWith(fontSize: 14),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: ['MBN 특종세상', '채널A', '문화일보', '스포츠경향']
                .map(
                  (x) => Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: ShrineV3Colors.card,
                      border: Border.all(color: ShrineV3Colors.line),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(x, style: const TextStyle(fontSize: 11.5)),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    ),
  ];

  Widget _msSection(String title, String body) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: ShrineV3TextStyles.body.copyWith(fontSize: 14)),
        const SizedBox(height: 6),
        Text(body, style: ShrineV3TextStyles.ui.copyWith(fontSize: 12.5)),
      ],
    ),
  );
}
