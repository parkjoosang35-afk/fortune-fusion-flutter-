import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../auth/application/auth_provider.dart';
import '../../application/premium_saju_state.dart';
import '../premium_saju_flow.dart';
import '../premium_saju_theme.dart';
import '../widgets/premium_saju_screen_scaffold.dart';
import '../widgets/premium_saju_widgets.dart';
import 'premium_saju_preview_screen.dart';
import 'premium_saju_time_unknown_sheet.dart';
import '../../../saju_renewal/screens/birth_input_screen.dart';

/// README §5 "02 기본정보 확인" — `app3-screens.jsx`의 `A3Basic` 1:1 포팅.
///
/// [절대 원칙] 완전 기존 회원(이미 사주를 입력한 회원)에게 생년월일을
/// 다시 입력받지 않는다 — `AuthProvider.currentUser`(이미 가입 시
/// `BirthdayPickerModal`로 1회 저장된 값)를 그대로 읽어 표시만 한다.
/// "정보가 없거나 틀리면" 분기는 이 턴에서 새 화면을 만들지 않고, 기존
/// 앱의 마이페이지 "사주정보 수정" 화면으로 보낸다(README 명시사항 —
/// DEV_PROMPT.md "새 화면/시스템을 만들지 않는다" 원칙).
///
/// [QA 수정 — 운세서비스 수정요청 서비스-3] 위 원칙대로 "기존정보(자동
/// 연결)" 화면에는 수정 진입점이 없어, 정보가 틀려도 고칠 방법이 없는
/// 버그였다. 마이페이지(`my_screen_v3.dart`)가 이미 쓰고 있는 동일한
/// `BirthInputScreen(isEditMode: true)` 경로를 그대로 재사용해 "정보
/// 수정" 링크를 추가한다 — 새 화면/로직을 만들지 않는다는 원칙을 지킨다.
///
/// [QA 수정] 상단 바 제목이 'STEP 1 / 3 · 기본정보'로 영문 모노 라벨을
/// 포함하고 있었다 — README §3-1이 "영문 모노 라벨(`STEP 1 / 3` 등)은
/// 넣지 않습니다"라고 명시적으로 금지한 항목과 글자 그대로 일치하는
/// 위반이었다. README §5 "02"의 "상단 제목: '기본정보'" 명세대로
/// 한글 라벨만 남겼다.
class PremiumSajuBasicScreen extends StatelessWidget {
  const PremiumSajuBasicScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;

    return PremiumSajuScreenScaffold(
      screenId: PremiumSajuScreenId.basic,
      child: Builder(
        builder: (context) {
          final colors = PremiumSajuTheme.of(context);
          final premiumState = context.watch<PremiumSajuState>();

          final name = user?.realName?.trim().isNotEmpty == true
              ? user!.realName!
              : (user?.nickname ?? '회원');
          final sex = switch (user?.gender) {
            'male' || 'M' || '남' || '남성' => '남성',
            'female' || 'F' || '여' || '여성' => '여성',
            _ => '비공개',
          };
          final birthText = user?.birthDate ?? '정보 없음';
          final calendarText = user?.isLunar == true
              ? (user?.isLeapMonth == true ? '음력(윤달)' : '음력')
              : '양력';
          final timeKnown = premiumState.timeKnown;
          final timeText = timeKnown
              ? (user?.birthTime ?? '정보 없음')
              : '모름';

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: SajuHeaderBar(
                  title: '기본정보',
                  onBack: () => Navigator.of(context).maybePop(),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SajuScreenTitle('저장된 사주정보를\n불러왔어요'),
                      const SizedBox(height: 8),
                      SajuBodyText(
                        '회원님의 기존 정보예요. 다르면 수정해 주세요.',
                      ),
                      const SizedBox(height: 20),
                      SajuCard(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          children: [
                            InfoRow.text(
                              label: '이름',
                              value: name,
                              isFirst: true,
                            ),
                            InfoRow.text(label: '성별', value: sex),
                            InfoRow.text(label: '생년월일', value: birthText),
                            InfoRow.text(
                              label: '양력 · 음력',
                              value: calendarText,
                            ),
                            InfoRow.text(label: '태어난 시간', value: timeText),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: kPremiumSajuOk,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '기존 회원정보에서 자동으로 연결됨',
                              style: TextStyle(
                                fontSize: 12,
                                color: colors.ivory2,
                              ),
                            ),
                          ),
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () async {
                              await Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const BirthInputScreen(
                                    isEditMode: true,
                                  ),
                                ),
                              );
                              // [수정 후 즉시 반영] BirthInputScreen이
                              // AuthProvider.currentUser를 갱신하므로,
                              // 이 화면은 `context.watch<AuthProvider>()`
                              // 를 이미 쓰고 있어 pop 후 자동 리빌드된다
                              // — 별도 setState 불필요.
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              child: Text(
                                '정보 수정',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: colors.gold,
                                  decoration: TextDecoration.underline,
                                  decorationColor: colors.gold,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (!timeKnown) ...[
                        const SizedBox(height: 14),
                        SajuCard(
                          borderColor: colors.line,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '태어난 시간을 모르셔도 괜찮아요',
                                style: TextStyle(
                                  fontFamily: PremiumSajuTokens.fontUi,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                  color: colors.gold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              SajuBodyText(
                                '시주를 제외하고 계산하며, 자녀 · 말년 등 '
                                '일부 해석은 범위를 넓게 표시해요.',
                                fontSize: 12.5,
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: Column(
                  children: [
                    GoldButton(
                      label: '이 정보로 무료 미리보기',
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const PremiumSajuPreviewScreen(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    GhostButton(
                      label: '태어난 시간을 몰라요',
                      onPressed: () => showPremiumSajuTimeUnknownSheet(context),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
