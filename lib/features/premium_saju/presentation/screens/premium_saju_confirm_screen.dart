import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../auth/application/auth_provider.dart';
import '../../../wallet/application/wallet_provider.dart';
import '../../application/premium_saju_state.dart';
import '../premium_saju_flow.dart';
import '../premium_saju_theme.dart';
import '../widgets/mini_cover.dart';
import '../widgets/pouch_gold_icon.dart';
import '../widgets/pouch_shortage_sheet.dart';
import '../widgets/premium_saju_screen_scaffold.dart';
import '../widgets/premium_saju_widgets.dart';
import 'premium_saju_use_confirm_sheet.dart';

/// README §5 "05 신청 확인" — 정통종합사주는 복주머니 990개(9,900원 상당)로
/// 결제한다. 결제/곳간/구독/환불은 전부 기존 복주머니 통합 결제 모듈을
/// 그대로 쓴다(DEV_PROMPT.md 금지사항 — 새로 만들거나 재설계하지 않는다).
///
/// [QA 수정] 상단 바 제목이 'STEP 3 / 3 · 신청 확인'으로 영문 모노 라벨을
/// 포함하고 있었다 — README §3-1이 명시적으로 금지한 'STEP 1 / 3' 형식의
/// 라벨과 동일한 위반이었다. README §5 "05"의 상단 바 제목 예시
/// "\"신청 확인\""(§4-3 표)대로 한글 라벨만 남겼다.
const int kPremiumSajuNeedPouch = 990;

class PremiumSajuConfirmScreen extends StatelessWidget {
  const PremiumSajuConfirmScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;
    final premiumState = context.watch<PremiumSajuState>();
    final have = context.watch<WalletProvider>().balance;
    final reality = premiumState.reality;
    final timeKnown = premiumState.timeKnown;

    final name = user?.realName?.trim().isNotEmpty == true
        ? user!.realName!
        : (user?.nickname ?? '회원');
    final birthText = user?.birthDate ?? '정보 없음';
    final timeText = timeKnown ? (user?.birthTime ?? '정보 없음') : '시간 모름';
    final enough = have >= kPremiumSajuNeedPouch;

    return PremiumSajuScreenScaffold(
      screenId: PremiumSajuScreenId.confirm,
      child: Builder(
        builder: (context) {
          final colors = PremiumSajuTheme.of(context);
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: SajuHeaderBar(title: '신청 확인'),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          MiniCover(name: name, width: 86),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SajuCaptionLabel(
                                  '정통종합사주 · PDF',
                                  color: colors.gold,
                                ),
                                const SizedBox(height: 6),
                                SajuScreenTitle(
                                  '$name 님의\n정통종합사주',
                                  fontSize: 19,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      SajuCard(
                        child: Column(
                          children: [
                            InfoRow.text(
                              label: '기본정보',
                              value: '출생 $birthText · $timeText',
                              isFirst: true,
                            ),
                            InfoRow(
                              label: '현실정보',
                              value: _RealitySummary(
                                reality: reality,
                                colors: colors,
                              ),
                            ),
                            if (reality.question.trim().isNotEmpty)
                              InfoRow.text(
                                label: '남기신 질문',
                                value: '“${reality.question.trim()}”',
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      SajuCard(
                        borderColor: colors.line,
                        child: Column(
                          children: [
                            InfoRow(
                              label: '필요한 복주머니',
                              isFirst: true,
                              value: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  PouchCount(
                                    n: kPremiumSajuNeedPouch,
                                    size: 18,
                                    color: colors.ivory,
                                  ),
                                  Text(
                                    '9,900원 상당',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: colors.ivory2,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            InfoRow(
                              label: '보유 복주머니',
                              value: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  PouchCount(
                                    n: have,
                                    size: 18,
                                    color: colors.ivory,
                                  ),
                                  if (!enough) ...[
                                    const SizedBox(width: 8),
                                    Text(
                                      '${kPremiumSajuNeedPouch - have}개 부족',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                        color: kPremiumSajuWarning,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      SajuBodyText(
                        '복주머니 1개 = 10원. 완성된 종합사주는 환불되지 '
                        '않아요. 생성에는 약 2~3분이 걸려요. 앱을 닫아도 '
                        '계속 만들어지며, 완성되면 알려 드려요.',
                        fontSize: 12.5,
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: GoldButton(
                  label: enough
                      ? '복주머니 $kPremiumSajuNeedPouch개로 만들기'
                      : '복주머니 채우고 만들기',
                  onPressed: () {
                    if (enough) {
                      showPremiumSajuUseConfirmSheet(context);
                    } else {
                      // README 06d("이어서 정통종합사주 만들기") 대응 — 부족분을
                      // 채우러 가는 즉시 06(사용 확인 시트)을 이 화면(05) 위에
                      // 같은 Navigator 스택으로 쌓아 둔다. PouchCheckoutScreen
                      // 자체는 수정하지 않고(기존 결제 모듈 그대로 재사용),
                      // 결제 완료 화면의 "정통종합사주 이어서 만들기" 버튼은
                      // packWithResume()이 설정한 resumeLabel로 이미 노출된다.
                      showPouchShortageSheet(
                        context,
                        item: kPremiumSajuShortageItem,
                        need: kPremiumSajuNeedPouch,
                        onAfter: () => showPremiumSajuUseConfirmSheet(context),
                      );
                    }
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

class _RealitySummary extends StatelessWidget {
  const _RealitySummary({required this.reality, required this.colors});

  final PremiumSajuRealityInfo reality;
  final PremiumSajuColors colors;

  @override
  Widget build(BuildContext context) {
    final parts = <String>[
      if (reality.marriage?.isNotEmpty ?? false) reality.marriage!,
      if (reality.kids?.isNotEmpty ?? false) reality.kids!,
      if (reality.job?.isNotEmpty ?? false) reality.job!,
      if (reality.love?.isNotEmpty ?? false) reality.love!,
      if (reality.interest.isNotEmpty) reality.interest.join(' · '),
    ];
    if (parts.isEmpty) {
      return Text(
        '미입력 · 조건부 해석',
        style: TextStyle(
          fontFamily: PremiumSajuTokens.fontUi,
          fontSize: 12.5,
          color: colors.ivory2.withValues(alpha: 0.7),
        ),
      );
    }
    return Flexible(
      child: Text(
        parts.join(' · '),
        textAlign: TextAlign.right,
        style: TextStyle(
          fontFamily: PremiumSajuTokens.fontUi,
          fontWeight: FontWeight.w700,
          fontSize: 13,
          color: colors.ivory,
        ),
      ),
    );
  }
}
