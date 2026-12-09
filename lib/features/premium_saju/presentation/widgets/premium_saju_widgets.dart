import 'package:flutter/material.dart';
import '../premium_saju_theme.dart';
import 'pouch_gold_icon.dart';

/// README §4-4/DEV_PROMPT.md 1단계 공통 위젯 모음.
/// `PremiumSajuTheme.build()`로 감싼 서브트리 안에서만 사용한다.

/// 주 버튼 `a3-btn-gold` — 높이 52, 모서리 12, btn 배경, 4.5초 주기 빛 흐름
/// 애니메이션(1.2초 지연 후 좌→우), 누르면 0.97 축소.
class GoldButton extends StatefulWidget {
  const GoldButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.enabled = true,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final Widget? icon;
  final bool enabled;
  final bool busy;

  @override
  State<GoldButton> createState() => _GoldButtonState();
}

class _GoldButtonState extends State<GoldButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sheenController;
  double _scale = 1.0;

  @override
  void initState() {
    super.initState();
    _sheenController = AnimationController(
      vsync: this,
      duration: PremiumSajuTokens.sheenDuration,
    )..repeat();
  }

  @override
  void dispose() {
    _sheenController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = PremiumSajuTheme.of(context);
    final active = widget.enabled && widget.onPressed != null;
    return GestureDetector(
      onTapDown: active ? (_) => setState(() => _scale = 0.97) : null,
      onTapUp: active ? (_) => setState(() => _scale = 1.0) : null,
      onTapCancel: active ? () => setState(() => _scale = 1.0) : null,
      onTap: active ? widget.onPressed : null,
      child: AnimatedScale(
        scale: _scale,
        duration: const Duration(milliseconds: 150),
        child: Opacity(
          opacity: active ? 1.0 : 0.45,
          child: Container(
            height: PremiumSajuTokens.buttonHeight,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: colors.btn,
              borderRadius: BorderRadius.circular(
                PremiumSajuTokens.radiusCard,
              ),
              boxShadow: [
                BoxShadow(
                  color: colors.btn.withValues(alpha: 0.32),
                  blurRadius: 24,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (widget.icon != null) ...[
                      widget.icon!,
                      const SizedBox(width: 8),
                    ],
                    Text(
                      widget.label,
                      style: TextStyle(
                        fontFamily: PremiumSajuTokens.fontUi,
                        fontWeight: FontWeight.w800,
                        fontSize: PremiumSajuTokens.buttonFontSize,
                        color: colors.onBtn,
                      ),
                    ),
                  ],
                ),
                // 빛 흐름 효과
                AnimatedBuilder(
                  animation: _sheenController,
                  builder: (context, _) {
                    final t = _sheenController.value;
                    return IgnorePointer(
                      child: FractionalTranslation(
                        translation: Offset(-1.3 + t * 2.6, 0),
                        child: Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                              colors: [
                                Colors.white.withValues(alpha: 0),
                                Colors.white.withValues(alpha: 0.55),
                                Colors.white.withValues(alpha: 0),
                              ],
                              stops: const [0.35, 0.5, 0.65],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 보조 버튼 `a3-btn-ghost` — 투명 배경, 테두리 ivory 22%, 높이 44.
class GhostButton extends StatelessWidget {
  const GhostButton({super.key, required this.label, this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = PremiumSajuTheme.of(context);
    return SizedBox(
      width: double.infinity,
      height: PremiumSajuTokens.ghostButtonMinHeight,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: colors.ivory.withValues(alpha: 0.22)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(PremiumSajuTokens.radiusCard),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: PremiumSajuTokens.fontUi,
            fontWeight: FontWeight.w600,
            fontSize: 14,
            color: colors.ivory,
          ),
        ),
      ),
    );
  }
}

/// 아이콘 원형 버튼 `a3-ib` — 40×40, card 배경.
class IconCircleButton extends StatelessWidget {
  const IconCircleButton({
    super.key,
    required this.child,
    this.onPressed,
    this.size = PremiumSajuTokens.iconCircleSize,
  });

  final Widget child;
  final VoidCallback? onPressed;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = PremiumSajuTheme.of(context);
    return InkWell(
      onTap: onPressed,
      customBorder: const CircleBorder(),
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.card,
          shape: BoxShape.circle,
          border: Border.all(color: colors.line2),
        ),
        child: child,
      ),
    );
  }
}

/// 카드 `a3-card` — 모서리 12, 테두리 ivory 14%, 배경 `--card`.
class SajuCard extends StatelessWidget {
  const SajuCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderColor,
    this.backgroundColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final colors = PremiumSajuTheme.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor ?? colors.card,
        borderRadius: BorderRadius.circular(PremiumSajuTokens.radiusCard),
        border: Border.all(color: borderColor ?? colors.cardBorder),
      ),
      child: child,
    );
  }
}

/// 표 행 `a3-row` — 위아래 12, 위쪽 1px line2. 첫 행은 선 없음(목록에서
/// [isFirst]로 표시).
class InfoRow extends StatelessWidget {
  const InfoRow({
    super.key,
    required this.label,
    required this.value,
    this.isFirst = false,
    this.valueColor,
  });

  final String label;
  final Widget value;
  final bool isFirst;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final colors = PremiumSajuTheme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: isFirst
            ? null
            : Border(top: BorderSide(color: colors.line2)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: PremiumSajuTokens.fontUi,
              fontSize: 13,
              color: colors.ivory2,
            ),
          ),
          value,
        ],
      ),
    );
  }

  /// 값이 단순 문자열일 때의 축약 생성자.
  static InfoRow text({
    required String label,
    required String value,
    bool isFirst = false,
    Color? valueColor,
  }) {
    return InfoRow(
      label: label,
      isFirst: isFirst,
      valueColor: valueColor,
      value: _InfoRowValueText(value: value, color: valueColor),
    );
  }
}

class _InfoRowValueText extends StatelessWidget {
  const _InfoRowValueText({required this.value, this.color});
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = PremiumSajuTheme.of(context);
    return Text(
      value,
      style: TextStyle(
        fontFamily: PremiumSajuTokens.fontUi,
        fontWeight: FontWeight.w700,
        fontSize: 14,
        color: color ?? colors.ivory,
      ),
    );
  }
}

/// 선택 칩 `a3-chip` — 높이 38, 알약 모양, 선택 시 btn 배경.
class SajuChoiceChip extends StatelessWidget {
  const SajuChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = PremiumSajuTheme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(PremiumSajuTokens.radiusPill),
      child: Container(
        constraints: const BoxConstraints(
          minHeight: PremiumSajuTokens.chipMinHeight,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? colors.btn : colors.card,
          borderRadius: BorderRadius.circular(PremiumSajuTokens.radiusPill),
          border: selected ? null : Border.all(color: colors.line2),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: colors.btn.withValues(alpha: 0.4),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: PremiumSajuTokens.fontUi,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            fontSize: PremiumSajuTokens.chipFontSize,
            color: selected ? colors.onBtn : colors.ivory,
          ),
        ),
      ),
    );
  }
}

/// 섹션 라벨 `a3-label` — 800, 13.5px, 위 20 아래 8 여백.
class SajuSectionLabel extends StatelessWidget {
  const SajuSectionLabel({super.key, required this.text, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = PremiumSajuTheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            text,
            style: TextStyle(
              fontFamily: PremiumSajuTokens.fontUi,
              fontWeight: FontWeight.w800,
              fontSize: PremiumSajuTokens.labelSize,
              color: colors.ivory,
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// 화면 제목 `a3-title` — Noto Serif KR 800, 25px/1.3/-0.04em, `\n` 줄바꿈 지원.
class SajuScreenTitle extends StatelessWidget {
  const SajuScreenTitle(this.text, {super.key, this.fontSize});

  final String text;
  final double? fontSize;

  @override
  Widget build(BuildContext context) {
    final colors = PremiumSajuTheme.of(context);
    return Text(
      text,
      style: TextStyle(
        fontFamily: PremiumSajuTokens.fontDisplay,
        fontWeight: FontWeight.w800,
        fontSize: fontSize ?? PremiumSajuTokens.screenTitleSize,
        height: 1.3,
        letterSpacing: -0.04 * (fontSize ?? PremiumSajuTokens.screenTitleSize),
        color: colors.ivory,
      ),
    );
  }
}

/// 본문 `a3-body` — Pretendard 500, 14.5px/1.65, ivory 92%.
class SajuBodyText extends StatelessWidget {
  const SajuBodyText(
    this.text, {
    super.key,
    this.textAlign,
    this.fontSize,
    this.color,
  });

  final String text;
  final TextAlign? textAlign;
  final double? fontSize;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = PremiumSajuTheme.of(context);
    return Text(
      text,
      textAlign: textAlign,
      style: TextStyle(
        fontFamily: PremiumSajuTokens.fontUi,
        fontWeight: FontWeight.w500,
        fontSize: fontSize ?? PremiumSajuTokens.bodySize,
        height: 1.65,
        color: color ?? colors.ivory.withValues(alpha: 0.92),
      ),
    );
  }
}

/// 상단 모노 라벨(`a3-mono`)에 대응하되, README §3 원칙(영문 모노 라벨 금지)에
/// 따라 **한글 전용** 보조 캡션으로 쓴다(예: "POUCH · 복주머니 결제" 대신
/// "복주머니 결제"만 노출).
class SajuCaptionLabel extends StatelessWidget {
  const SajuCaptionLabel(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = PremiumSajuTheme.of(context);
    return Text(
      text,
      style: TextStyle(
        fontFamily: PremiumSajuTokens.fontUi,
        fontWeight: FontWeight.w500,
        fontSize: 11,
        letterSpacing: 0.02,
        color: color ?? colors.ivory.withValues(alpha: 0.8),
      ),
    );
  }
}

/// 상단바 — 왼쪽 뒤로가기(생략 가능) · 가운데 한글 제목 · 오른쪽 선택 아이콘.
class SajuHeaderBar extends StatelessWidget {
  const SajuHeaderBar({
    super.key,
    this.onBack,
    required this.title,
    this.trailing,
    this.showBack = true,
  });

  final VoidCallback? onBack;
  final String title;
  final Widget? trailing;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final colors = PremiumSajuTheme.of(context);
    return SizedBox(
      height: 44,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (showBack)
            IconCircleButton(
              onPressed: onBack ?? () => Navigator.of(context).maybePop(),
              child: Icon(Icons.arrow_back, size: 18, color: colors.ivory),
            )
          else
            const SizedBox(width: PremiumSajuTokens.iconCircleSize),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: PremiumSajuTokens.fontUi,
                fontWeight: FontWeight.w700,
                fontSize: PremiumSajuTokens.headerTitleSize,
                color: colors.ivory,
              ),
            ),
          ),
          trailing ??
              const SizedBox(width: PremiumSajuTokens.iconCircleSize),
        ],
      ),
    );
  }
}

/// 바텀시트 셸 — 위 모서리 22, navy 배경, 뒤에 scrim.
class BottomSheetScaffoldContent extends StatelessWidget {
  const BottomSheetScaffoldContent({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(20, 24, 20, 30),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colors = PremiumSajuTheme.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: colors.navy,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(PremiumSajuTokens.radiusSheetTop),
        ),
        border: Border(top: BorderSide(color: colors.line)),
      ),
      child: SafeArea(top: false, child: child),
    );
  }

  /// `showModalBottomSheet`에 넘길 공통 헬퍼.
  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    bool isDismissible = true,
    bool enableDrag = true,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: isDismissible,
      enableDrag: enableDrag,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      builder: (ctx) => BottomSheetScaffoldContent(child: builder(ctx)),
    );
  }
}

/// 잔액 표(README §그룹2) — 필요/보유/부족(또는 남는) 3행.
class PouchBalanceRow extends StatelessWidget {
  const PouchBalanceRow({super.key, required this.have, required this.need});

  final int have;
  final int need;

  @override
  Widget build(BuildContext context) {
    final colors = PremiumSajuTheme.of(context);
    final short = (need - have) > 0 ? need - have : 0;
    return SajuCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        children: [
          InfoRow(
            label: '필요한 복주머니',
            isFirst: true,
            value: PouchCount(n: need, size: 18, color: colors.ivory),
          ),
          InfoRow(
            label: '보유 복주머니',
            value: PouchCount(n: have, size: 18, color: colors.ivory),
          ),
          InfoRow(
            label: short > 0 ? '부족한 복주머니' : '사용 후 남는 복주머니',
            value: PouchCount(
              n: short > 0 ? short : (have - need),
              size: 18,
              color: short > 0 ? kPremiumSajuWarning : colors.btn,
            ),
          ),
        ],
      ),
    );
  }
}
