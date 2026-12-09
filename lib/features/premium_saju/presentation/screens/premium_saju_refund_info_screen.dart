import 'package:flutter/material.dart';

import '../premium_saju_flow.dart';
import '../premium_saju_theme.dart';
import '../widgets/premium_saju_screen_scaffold.dart';
import '../widgets/premium_saju_widgets.dart';

/// README §5 "13b 환불 정책 안내".
class PremiumSajuRefundInfoScreen extends StatelessWidget {
  const PremiumSajuRefundInfoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PremiumSajuScreenScaffold(
      screenId: PremiumSajuScreenId.refundInfo,
      child: Builder(
        builder: (context) {
          final colors = PremiumSajuTheme.of(context);
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: SajuHeaderBar(title: '환불 안내'),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SajuScreenTitle('완성된 종합사주는\n환불되지 않아요'),
                      const SizedBox(height: 16),
                      _RefundCard(
                        title: '완성된 종합사주',
                        badge: '환불 불가',
                        badgeColor: kPremiumSajuWarning,
                        body:
                            '한 사람을 위해 만든 디지털 풀이서라 생성이 '
                            '시작되면 사용한 복주머니는 돌려 드리지 않아요.',
                        colors: colors,
                      ),
                      const SizedBox(height: 10),
                      _RefundCard(
                        title: '생성이 끝내 실패한 경우',
                        badge: '자동 반환',
                        badgeColor: kPremiumSajuOk,
                        body:
                            '다시 시도해도 만들지 못하면 복주머니 990개를 '
                            '자동으로 돌려 드려요.',
                        colors: colors,
                      ),
                      const SizedBox(height: 10),
                      _RefundCard(
                        title: '결제로 담은 복주머니(미사용)',
                        badge: '구매 7일 이내 환불',
                        badgeColor: colors.btn,
                        body:
                            '곳간에서 결제해 담은 복주머니 중 쓰지 않은 '
                            '만큼만 환불돼요. 출석 체크 · 이벤트 등으로 받은 '
                            '복주머니는 환불 대상이 아니에요.',
                        colors: colors,
                      ),
                      const SizedBox(height: 16),
                      SajuBodyText(
                        '풀이서 내용에 오류(엔진 계산값과 다른 문장 등)가 '
                        '있으면 보관함 › 문의하기로 알려 주세요. 확인 후 '
                        '같은 리포트를 무료로 다시 만들어 드려요.',
                        fontSize: 12.5,
                        color: colors.ivory2,
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: GoldButton(
                  label: '보관함으로',
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _RefundCard extends StatelessWidget {
  const _RefundCard({
    required this.title,
    required this.badge,
    required this.badgeColor,
    required this.body,
    required this.colors,
  });

  final String title;
  final String badge;
  final Color badgeColor;
  final String body;
  final PremiumSajuColors colors;

  @override
  Widget build(BuildContext context) {
    return SajuCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontFamily: PremiumSajuTokens.fontUi,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    color: colors.ivory,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    fontFamily: PremiumSajuTokens.fontUi,
                    fontWeight: FontWeight.w700,
                    fontSize: 10.5,
                    color: badgeColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SajuBodyText(body, fontSize: 12.5),
        ],
      ),
    );
  }
}
