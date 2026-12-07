import 'package:flutter/material.dart';

import '../theme/shrine_v3_theme.dart';
import 'shrine_asset_path.dart';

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
    backgroundColor: ShrineV3Colors.paper,
    // [버그 수정 2026-12-07, 2차] 기본 barrierColor(Colors.black54,
    // 알파 54%)는 배경이 이미 어두운 네이비(paper #0B1330)일 때 뒤
    // 화면의 밝은 회색 텍스트(예: S6 "내 부적함" 타이틀)를 충분히
    // 가리지 못해, 시트 상단 둥근 모서리 위쪽 여백(initialChildSize
    // 0.88이라 화면 상단 12%는 바텀시트가 덮지 않음)에서 뒷글자가
    // 비쳐 보이는 버그였다.
    //
    // 1차 시도로 alpha: 0.92만 줬을 때는 실측(스크린샷 픽셀 분석)
    // 결과 밝기 자체는 92% 줄었지만(흰 글자 243 → 19), 글자 "윤곽"은
    // 그대로 남아 확대하면 다시 또렷이 읽혔다 — 디자인 레퍼런스
    // (v5.css `.ov{background:rgba(5,8,20,.72);backdrop-filter:
    // blur(8px)}`)는 단순히 어둡게만 하는 게 아니라 블러로 글자
    // 윤곽 자체를 뭉갠다. showModalBottomSheet의 barrierColor는
    // 블러를 지원하지 않으므로, 가장 확실한 해법은 barrier를 완전
    // 불투명(alpha 1.0)으로 만들어 뒤 화면이 전혀 비치지 않게
    // 하는 것이다.
    barrierColor: Colors.black,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => const _DowannyeoIntroSheet(),
  );
}

/// 걸어온 길 탭 — app.jsx `TLD` 타임라인 7단계.
const List<(String, String, String)> _timeline = [
  ('대학 시절', '서울대 음대', '서울대학교 음악대학에서 첼로를 전공했어요.'),
  (
    '유학',
    '독일',
    '독일에서 음악 공부를 이어 갔어요. 독일문화원에서 훗날의 남편 돈연 스님을 처음 만났어요.',
  ),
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
    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      maxChildSize: 0.94,
      minChildSize: 0.5,
      expand: false,
      builder: (context, scrollController) {
        return Padding(
          padding: EdgeInsets.only(top: 64 - topInset < 0 ? 0 : 64 - topInset),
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
                            child: Image.asset(
                              shrineSceneImage('dowannyeo'),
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
                                  ShrineV3Colors.paper.withValues(alpha: 0),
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
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: ShrineV3Colors.gold.withValues(
                                    alpha: 0.18,
                                  ),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: ShrineV3Colors.gold,
                                  ),
                                ),
                                child: Text(
                                  '도완녀의 부적',
                                  style: ShrineV3TextStyles.mono.copyWith(
                                    fontSize: 10,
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
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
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
                        Row(
                          children: List.generate(3, (i) {
                            const labels = ['걸어온 길', '이런 분이에요', '신당 이야기'];
                            final on = _tab == i;
                            return Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 3,
                                ),
                                child: ChoiceChip(
                                  label: Text(labels[i]),
                                  selected: on,
                                  onSelected: (_) =>
                                      setState(() => _tab = i),
                                  labelStyle: TextStyle(
                                    fontSize: 12,
                                    color: on
                                        ? ShrineV3Colors.paper
                                        : ShrineV3Colors.ink2,
                                  ),
                                  selectedColor: ShrineV3Colors.gold,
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
                  icon: const Icon(Icons.close, color: ShrineV3Colors.ink),
                ),
              ),
            ],
          ),
        );
      },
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
    _msSection(
      '음악가',
      '지금도 첼로를 놓지 않아요. 아이들이 찾아온 날 밤이면 첼로를 연주해 들려준다고 해요.',
    ),
    _msSection(
      '사업가',
      '강원도 산골에서 시작한 된장이 전국에 알려졌어요. 손으로 빚는 정성을 가장 소중히 여겨요.',
    ),
    _msSection(
      '학자',
      '굿을 마치고 돌아와 공부에 몰두해, 서울굿을 연구한 논문으로 문학박사가 되었어요.',
    ),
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
