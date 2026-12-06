import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../theme/lucky_box_tokens.dart';
import '../../../wallet/application/wallet_provider.dart';
import 'lucky_box_tile.dart';
import 'mini_pouch_icon.dart';

/// [복주머니 탭 V3] dev-spec.md §2 화면 구조 + §0 매핑표 전체를 반영한
/// 메인 콘텐츠(히어로/복주머니 판(AltarPanel)+그리드/하단 문구). 곳간
/// 배너는 V3에서 완전히 삭제되었다(항목3, P0) — 곳간은 이제 헤더의 잔액
/// pill을 탭하면 열리는 바텀시트로만 진입한다([PouchHeader.onBalanceTap]).
/// 뒤로가기 버튼과 스크롤 블러 헤더, CTA 버튼은 부모([PouchBoxTabScreen])가
/// Stack으로 얹으므로, 이 위젯은 스크롤 영역 내부 콘텐츠만 담당한다.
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
        // [복주머니 탭 V3] dev-spec.md §3-2 히어로 — eyebrow(◇ 오늘의 운 ◇)
        // + 제목(오늘의 복주머니) + "최대 N개" + 서브카피. V2에는 eyebrow와
        // 제목 줄 자체가 없었다(§0 항목4, P0).
        Center(
          child: Column(
            children: [
              const Text(
                '◇ 오늘의 운 ◇',
                style: TextStyle(
                  fontFamily: LuckyBoxTokens.fontBody,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                  letterSpacing: 3.75,
                  color: LuckyBoxTokens.gold,
                ),
              ),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth.isFinite
                      ? constraints.maxWidth
                      : 360.0;
                  return Text(
                    '오늘의 복주머니',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: LuckyBoxTokens.fontDisplay,
                      fontWeight: FontWeight.w900,
                      fontSize: (width * 0.076).clamp(26, 36),
                      height: 1.22,
                      letterSpacing: -1,
                      color: LuckyBoxTokens.fgPrimary,
                    ),
                  );
                },
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    '최대 ',
                    style: TextStyle(
                      fontFamily: LuckyBoxTokens.fontDisplay,
                      fontWeight: FontWeight.w900,
                      fontSize: 20,
                      color: LuckyBoxTokens.fgSecondary.withValues(alpha: 0.72),
                    ),
                  ),
                  ShaderMask(
                    shaderCallback: (bounds) =>
                        LuckyBoxTokens.heroTextGradient.createShader(bounds),
                    blendMode: BlendMode.srcIn,
                    child: const Text(
                      '100개',
                      style: TextStyle(
                        fontFamily: LuckyBoxTokens.fontDisplay,
                        fontWeight: FontWeight.w900,
                        fontSize: 20,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                done ? '오늘의 복주머니를 모두 열었어요' : '아홉 개 중 마음이 가는 하나를 골라보세요',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: LuckyBoxTokens.fontUi,
                  fontWeight: FontWeight.w500,
                  fontSize: 13.5,
                  color: LuckyBoxTokens.fgSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        // [복주머니 탭 V3] dev-spec.md §3-3 "복주머니 판"(AltarPanel) — 9칸
        // 그리드를 단일 패널로 감싸고, 패널 헤더(왼쪽 "15~100개" 칩 / 오른쪽
        // 복주머니 5개 아이콘 daily-open 인디케이터 + n/5)를 추가한다(§0
        // 항목5, P0). 기존 _DailyProgress(가로 바)는 이 인디케이터로 대체.
        _AltarPanel(
          usedCount: usedCount,
          dailyLimit: dailyLimit,
          child: LayoutBuilder(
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
        ),
        const SizedBox(height: 14),
        // [복주머니 탭 V3] dev-spec.md §0 항목13(P1) "하단 문구" 신규 추가.
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 12),
          child: Center(
            child: Text(
              '복은 고른 이의 마음을 따라 열립니다',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: LuckyBoxTokens.fontBody,
                fontStyle: FontStyle.italic,
                fontSize: 12.5,
                color: LuckyBoxTokens.fgMuted,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// [복주머니 탭 V3] dev-spec.md §3-3 "복주머니 판" 전체 — 골드 22% 테두리,
/// 상단 중앙 골드 라디얼 글로우, radius 24의 패널 안에 [PanelHeader] +
/// 9칸 그리드([child])를 담는다.
class _AltarPanel extends StatelessWidget {
  final int usedCount;
  final int dailyLimit;
  final Widget child;

  const _AltarPanel({
    required this.usedCount,
    required this.dailyLimit,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LuckyBoxTokens.panelBg,
        borderRadius: BorderRadius.circular(LuckyBoxTokens.rSheet),
        border: Border.all(color: LuckyBoxTokens.panelBorder),
      ),
      child: Stack(
        children: [
          // 상단 중앙 골드 라디얼 글로우(패널 내부에 클립되도록 ClipRRect로 감쌈).
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(LuckyBoxTokens.rSheet),
              child: Align(
                alignment: const Alignment(0, -1.1),
                child: Container(
                  width: 320,
                  height: 160,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        LuckyBoxTokens.gold.withValues(alpha: 0.14),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _PanelHeader(usedCount: usedCount, dailyLimit: dailyLimit),
              const SizedBox(height: 14),
              child,
            ],
          ),
        ],
      ),
    );
  }
}

/// [복주머니 탭 V3] dev-spec.md §3-3 패널 헤더 — 왼쪽 "15~100개" 칩,
/// 오른쪽 복주머니 5개 아이콘(연 칸 수만큼 발광) + "n/5". 기존
/// `_HeaderChip`(오늘의 행운상자) + `_DailyProgress`(가로 바)를 대체한다.
class _PanelHeader extends StatelessWidget {
  final int usedCount;
  final int dailyLimit;
  const _PanelHeader({required this.usedCount, required this.dailyLimit});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: LuckyBoxTokens.gold.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(LuckyBoxTokens.rPill),
            border: Border.all(color: LuckyBoxTokens.lineHint),
          ),
          child: Text(
            '${RewardConfig.rewardMin}~${RewardConfig.rewardMax}개',
            style: const TextStyle(
              fontFamily: LuckyBoxTokens.fontUi,
              fontWeight: FontWeight.w700,
              fontSize: 12,
              color: LuckyBoxTokens.goldLight,
            ),
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < dailyLimit; i++) ...[
              _DailyPouchDot(lit: i < usedCount),
              if (i != dailyLimit - 1) const SizedBox(width: 3),
            ],
            const SizedBox(width: 6),
            Text(
              '$usedCount/$dailyLimit',
              style: const TextStyle(
                fontFamily: LuckyBoxTokens.fontUi,
                fontWeight: FontWeight.w600,
                fontSize: 12,
                color: LuckyBoxTokens.fgSecondary,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _DailyPouchDot extends StatelessWidget {
  final bool lit;
  const _DailyPouchDot({required this.lit});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      decoration: lit
          ? BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: LuckyBoxTokens.gold.withValues(alpha: 0.55),
                  blurRadius: 6,
                ),
              ],
            )
          : null,
      child: Opacity(
        opacity: lit ? 1.0 : 0.28,
        child: const MiniPouchIcon(size: 17, lit: true),
      ),
    );
  }
}

/// §2 화면 구조의 FIXED HEADER(‹ + 제목 + 잔액 pill, 스크롤 시 블러).
/// [복주머니 탭 V3] dev-spec.md §0 항목3(P0) "곳간 배너 삭제 → 잔액 pill
/// 탭 시 곳간 바텀시트 열기" — [onBalanceTap]을 추가해 호출부가
/// `showGotganSheet(context)`를 연결한다.
class PouchHeader extends StatelessWidget {
  final bool scrolled;
  final VoidCallback onBack;
  final VoidCallback onBalanceTap;

  const PouchHeader({
    super.key,
    required this.scrolled,
    required this.onBack,
    required this.onBalanceTap,
  });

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
                _BalancePill(balance: balance, onTap: onBalanceTap),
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
  final VoidCallback onTap;
  const _BalancePill({required this.balance, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      identifier: 'pouch_box_balance_pill',
      button: true,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(LuckyBoxTokens.rPill),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(LuckyBoxTokens.rPill),
          child: Container(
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
          ),
        ),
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
    // [복주머니 탭 V3] dev-spec.md §0 항목9(P0) "CTA 색: 미선택=회색 →
    // 항상 골드 그라디언트(미선택 88%/선택 100%+글로우), 하루 5회를 모두
    // 쓴 경우에만 진짜 회색/비활성으로 전환". 더 이상 "선택 안 함"과
    // "오늘 소진"을 같은 disabledBg로 묶지 않는다 — 진짜 비활성은
    // blocked(비로그인) 또는 done(소진)뿐이다.
    final trulyDisabled = blocked || done;
    final goldState = !trulyDisabled; // 골드 그라디언트를 보여줄지 여부
    final selectedFull = goldState && hasSelection; // 100% + 글로우
    final ctaOn = selectedFull && !loading; // 실제 탭 가능 여부
    final label = blocked
        ? reasonLabel!
        : done
        ? '내일 다시 만나요'
        : (hasSelection ? '광고 보고 복주머니 열기' : '복주머니를 하나 골라주세요');

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
      decoration: const BoxDecoration(
        // V3: 하단 CTA 뒤 페이드도 화면 전체와 동일한 단색 #111C33 기준.
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00111C33), LuckyBoxTokens.base],
          stops: [0, 0.45],
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: SizedBox(
            width: double.infinity,
            height: 54,
            child: Opacity(
              // 미선택(idle)-but-골드 상태는 88% 투명도로 은은하게,
              // selectedFull/진짜비활성은 100%.
              opacity: goldState && !selectedFull
                  ? LuckyBoxTokens.ctaIdleOpacity
                  : 1.0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: goldState ? LuckyBoxTokens.lavenderGradient : null,
                  color: goldState ? null : LuckyBoxTokens.ctaDisabledBg,
                  borderRadius: BorderRadius.circular(LuckyBoxTokens.rPill),
                  boxShadow: selectedFull ? LuckyBoxTokens.ctaGlow() : null,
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
                                if (goldState && hasSelection) ...[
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
                                      '광고',
                                      style: TextStyle(
                                        fontFamily: LuckyBoxTokens.fontUi,
                                        fontWeight: FontWeight.w700,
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
                                    color: goldState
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
      ),
    );
  }
}
