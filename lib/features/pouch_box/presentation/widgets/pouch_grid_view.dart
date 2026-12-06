import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../theme/lucky_box_tokens.dart';
import '../../../wallet/application/wallet_provider.dart';
import 'gotgan_mark.dart';
import 'gotgan_sheet.dart';
import 'lucky_box_tile.dart';
import 'mini_pouch_icon.dart';

/// [복주머니 탭 V2] dev-spec.md §2 화면 구조 + §0 매핑표 전체를 반영한
/// 메인 콘텐츠(헤더/곳간배너/히어로/진행도바/그리드). 뒤로가기 버튼과
/// 스크롤 블러 헤더, CTA 버튼은 부모([PouchBoxTabScreen])가 Stack으로
/// 얹으므로, 이 위젯은 스크롤 영역 내부 콘텐츠만 담당한다.
class PouchGridView extends StatelessWidget {
  /// 타일 탭(선택/해제) 콜백 — 인덱스를 그대로 전달한다.
  final void Function(int index) onTapTile;

  /// 각 타일의 현재 상태(선택/연/잠김 등) — 호출부가 매 프레임 계산해 전달.
  final PouchTileState Function(int index) tileStateOf;

  /// opened[index] -> 받은 금액(연 칸에 `+N` 표시용).
  final Map<int, int> opened;

  /// 폭발 원점 계산을 위해 각 타일의 GlobalKey를 부모가 쥐고 있다가
  /// 전달한다(§3 "폭발이 고른 칸 위치에서 시작").
  final List<GlobalKey> tileKeys;

  const PouchGridView({
    super.key,
    required this.onTapTile,
    required this.tileStateOf,
    required this.opened,
    required this.tileKeys,
  });

  @override
  Widget build(BuildContext context) {
    final usedCount = opened.length;
    final dailyLimit = RewardConfig.dailyLimit;
    final done = usedCount >= dailyLimit;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _GotganBanner(onTap: () => showGotganSheet(context)),
        const SizedBox(height: 18),
        Center(
          child: Column(
            children: [
              const _HeaderChip(),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth.isFinite
                      ? constraints.maxWidth
                      : 360.0;
                  return ShaderMask(
                    shaderCallback: (bounds) =>
                        LuckyBoxTokens.heroTextGradient.createShader(bounds),
                    blendMode: BlendMode.srcIn,
                    child: Text(
                      '최대 ${RewardConfig.rewardMax}개',
                      textAlign: TextAlign.center,
                      style: LuckyBoxTokens.display.copyWith(
                        fontSize: LuckyBoxTokens.heroFontSize(width),
                        color: Colors.white,
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 2),
              Text(
                done
                    ? '오늘의 복주머니를 모두 열었어요'
                    : '${RewardConfig.rewardMin}개 ~ ${RewardConfig.rewardMax}개  ·  아홉 개 중 하나를 골라보세요',
                textAlign: TextAlign.center,
                style: LuckyBoxTokens.caption.copyWith(
                  fontSize: 13.5,
                  color: LuckyBoxTokens.fgSecondary,
                ),
              ),
              const SizedBox(height: 10),
              _DailyProgress(usedCount: usedCount, dailyLimit: dailyLimit),
            ],
          ),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : 360.0;
            final gap = LuckyBoxTokens.gridGap(width);
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: gap,
                crossAxisSpacing: gap,
              ),
              itemCount: RewardConfig.slots,
              itemBuilder: (context, i) {
                return KeyedSubtree(
                  key: tileKeys[i],
                  child: LuckyBoxTile(
                    index: i,
                    state: tileStateOf(i),
                    amount: opened[i],
                    onTap: () => onTapTile(i),
                  ),
                );
              },
            );
          },
        ),
      ],
    );
  }
}

class _GotganBanner extends StatelessWidget {
  final VoidCallback onTap;
  const _GotganBanner({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      identifier: 'pouch_box_gotgan_banner',
      button: true,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(LuckyBoxTokens.rCard),
        child: InkWell(
          borderRadius: BorderRadius.circular(LuckyBoxTokens.rCard),
          onTap: onTap,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  LuckyBoxTokens.gold.withValues(alpha: 0.12),
                  LuckyBoxTokens.goldLight.withValues(alpha: 0.04),
                ],
              ),
              border: Border.all(color: LuckyBoxTokens.line),
              borderRadius: BorderRadius.circular(LuckyBoxTokens.rCard),
            ),
            child: Row(
              children: [
                const GotganMark(size: 36),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '곳간에서 복주머니 담기',
                        style: TextStyle(
                          fontFamily: LuckyBoxTokens.fontBody,
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                          color: LuckyBoxTokens.fgPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '광고 보고 +3개 · 출석체크 · 적립 내역',
                        style: LuckyBoxTokens.caption.copyWith(
                          fontSize: 12,
                          color: LuckyBoxTokens.fgSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    border: Border.all(color: LuckyBoxTokens.lineHint),
                    borderRadius: BorderRadius.circular(LuckyBoxTokens.rPill),
                  ),
                  child: const Text(
                    '0/5',
                    style: TextStyle(
                      fontFamily: LuckyBoxTokens.fontMono,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                      color: LuckyBoxTokens.goldLight,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                const Text(
                  '›',
                  style: TextStyle(
                    color: LuckyBoxTokens.fgSecondary,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HeaderChip extends StatelessWidget {
  const _HeaderChip();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
      decoration: BoxDecoration(
        color: LuckyBoxTokens.gold.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(LuckyBoxTokens.rPill),
        border: Border.all(color: LuckyBoxTokens.lineHint),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MiniPouchIcon(size: 14),
          const SizedBox(width: 6),
          Text('오늘의 행운상자', style: LuckyBoxTokens.chip),
        ],
      ),
    );
  }
}

class _DailyProgress extends StatelessWidget {
  final int usedCount;
  final int dailyLimit;
  const _DailyProgress({required this.usedCount, required this.dailyLimit});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < dailyLimit; i++) ...[
          AnimatedContainer(
            duration: const Duration(milliseconds: 400),
            width: 18,
            height: 5,
            decoration: BoxDecoration(
              color: i < usedCount
                  ? LuckyBoxTokens.gold
                  : Colors.white.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(3),
              boxShadow: i < usedCount
                  ? [
                      BoxShadow(
                        color: LuckyBoxTokens.gold.withValues(alpha: 0.6),
                        blurRadius: 6,
                      ),
                    ]
                  : null,
            ),
          ),
          if (i != dailyLimit - 1) const SizedBox(width: 6),
        ],
        const SizedBox(width: 4),
        Text(
          '$usedCount/$dailyLimit',
          style: const TextStyle(
            fontFamily: LuckyBoxTokens.fontMono,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
            color: LuckyBoxTokens.goldLight,
          ),
        ),
      ],
    );
  }
}

/// §2 화면 구조의 FIXED HEADER(‹ + 제목 + 잔액 pill, 스크롤 시 블러).
class PouchHeader extends StatelessWidget {
  final bool scrolled;
  final VoidCallback onBack;

  const PouchHeader({super.key, required this.scrolled, required this.onBack});

  @override
  Widget build(BuildContext context) {
    final balance = context.watch<WalletProvider>().balance;
    final topInset = MediaQuery.paddingOf(context).top;

    return AnimatedContainer(
      duration: LuckyBoxTokens.headerFade,
      padding: EdgeInsets.only(top: topInset + 6, bottom: 10),
      decoration: BoxDecoration(
        color: scrolled ? LuckyBoxTokens.headerScrolled : Colors.transparent,
        border: Border(
          bottom: BorderSide(
            color: scrolled ? LuckyBoxTokens.line : Colors.transparent,
          ),
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: LuckyBoxTokens.contentMaxWidth,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Semantics(
                      identifier: 'pouch_box_back_button',
                      button: true,
                      child: InkWell(
                        onTap: onBack,
                        borderRadius: BorderRadius.circular(20),
                        child: const SizedBox(
                          width: 40,
                          height: 40,
                          child: Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 18,
                            color: LuckyBoxTokens.fgPrimary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 2),
                    Text('복주머니', style: LuckyBoxTokens.title),
                  ],
                ),
                _BalancePill(balance: balance),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BalancePill extends StatelessWidget {
  final int balance;
  const _BalancePill({required this.balance});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(7, 5, 12, 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        border: Border.all(color: LuckyBoxTokens.line),
        borderRadius: BorderRadius.circular(LuckyBoxTokens.rPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MiniPouchIcon(size: 18),
          const SizedBox(width: 6),
          Text(
            '$balance',
            style: const TextStyle(
              fontFamily: LuckyBoxTokens.fontDisplay,
              fontWeight: FontWeight.w900,
              fontSize: 15,
              color: LuckyBoxTokens.fgPrimary,
            ),
          ),
          const SizedBox(width: 2),
          Text(
            '개',
            style: LuckyBoxTokens.caption.copyWith(
              fontSize: 12,
              color: LuckyBoxTokens.fgSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// §2 화면 구조의 FIXED CTA(위로 페이드 그라디언트 + 3상태 버튼).
class PouchCta extends StatelessWidget {
  final bool hasSelection;
  final bool done;
  final bool loading;
  final String? reasonLabel;
  final VoidCallback onTap;

  const PouchCta({
    super.key,
    required this.hasSelection,
    required this.done,
    required this.loading,
    required this.reasonLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final blocked = reasonLabel != null; // 비로그인 등
    final ctaOn = !blocked && !done && hasSelection && !loading;
    final label = blocked
        ? reasonLabel!
        : done
        ? '내일 다시 만나요'
        : (hasSelection ? 'AD 광고 보고 복주머니 열기' : '복주머니를 하나 골라주세요');

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x000C1426), LuckyBoxTokens.bg2],
          stops: [0, 0.45],
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: SizedBox(
            width: double.infinity,
            height: 54,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: ctaOn ? LuckyBoxTokens.lavenderGradient : null,
                color: ctaOn ? null : LuckyBoxTokens.ctaDisabledBg,
                borderRadius: BorderRadius.circular(LuckyBoxTokens.rPill),
                boxShadow: ctaOn ? LuckyBoxTokens.ctaGlow() : null,
              ),
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(LuckyBoxTokens.rPill),
                child: InkWell(
                  borderRadius: BorderRadius.circular(LuckyBoxTokens.rPill),
                  onTap: ctaOn ? onTap : null,
                  child: Center(
                    child: loading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.4,
                              color: LuckyBoxTokens.fgOnGlow,
                            ),
                          )
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (ctaOn) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(
                                      alpha: 0.15,
                                    ),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Text(
                                    'AD',
                                    style: TextStyle(
                                      fontFamily: LuckyBoxTokens.fontMono,
                                      fontSize: 10,
                                      color: LuckyBoxTokens.fgOnGlow,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                              ],
                              Text(
                                label,
                                style: LuckyBoxTokens.button.copyWith(
                                  color: ctaOn
                                      ? LuckyBoxTokens.fgOnGlow
                                      : LuckyBoxTokens.fgMuted,
                                  fontSize: 16.5,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
