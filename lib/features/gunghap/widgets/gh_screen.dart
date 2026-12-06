// ═══════════════════════════════════════════════════════════════
// FILE: gh_screen.dart
// [궁합지도 Star Map 디자인 적용] `flutter_starter/.../gh_screen.dart`
// 포팅본 + gh-ui.jsx의 GHMono/GHChip/GHCard/GHSectionHead/GHSteps/
// GHTitle/GHCheck/GHToggle/GHField/GHInputBox/GHSegment/GHTier 등
// 공용 UI 프리미티브를 Dart로 이식해 함께 모아둔다(이번 작업 범위인
// 01/02/03 화면 구현에 필요한 만큼만 포팅).
// ═══════════════════════════════════════════════════════════════
import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../theme/gh_tokens.dart';
import '../theme/gh_typography.dart';
import '../../../theme/app_background.dart';

class GHScreen extends StatelessWidget {
  const GHScreen({
    super.key,
    this.appBar,
    required this.child,
    this.footer,
    this.bottomNav,
    this.padded = true,
    this.controller,
    this.onWillPop,
  });
  final PreferredSizeWidget? appBar;
  final Widget child;
  final Widget? footer;
  final Widget? bottomNav;
  final bool padded;
  final ScrollController? controller;

  /// v4 §3 — S15 로딩 → S42 확인 시트 등 뒤로가기/Android 백버튼 가로채기.
  /// `true`를 반환하면 실제로 pop을 수행한다(이 위젯이 Navigator.pop을 호출).
  final Future<bool> Function()? onWillPop;

  @override
  Widget build(BuildContext context) {
    // [반응형 수정 — N4 스크롤 우선] 키보드가 올라와 가용 높이가 극단적으로
    // 줄어들면(appBar+footer+bottomNav 고정 높이 합이 가용 공간을 초과) 기존
    // Expanded 구조가 RenderFlex overflow를 일으킨다. 키보드가 없는 평상시는
    // 기존 구조를 1px도 바꾸지 않아 N1(기준선 보존)을 지키고, 키보드가 열린
    // 경우에만 appBar/footer/bottomNav까지 포함해 전체를 하나의
    // SingleChildScrollView로 감싸 스크롤 가능하게 전환한다(N4).
    final keyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;
    final contentPadding = padded
        ? const EdgeInsets.fromLTRB(20, 4, 20, 28)
        : EdgeInsets.zero;

    final Widget column = keyboardOpen
        ? SingleChildScrollView(
            controller: controller,
            child: Column(
              children: [
                if (appBar != null) appBar!,
                Padding(padding: contentPadding, child: child),
                if (footer != null)
                  _Footer(hasNav: bottomNav != null, child: footer!),
                if (bottomNav != null) bottomNav!,
              ],
            ),
          )
        : Column(
            children: [
              if (appBar != null) appBar!,
              Expanded(
                child: SingleChildScrollView(
                  controller: controller,
                  padding: contentPadding,
                  child: child,
                ),
              ),
              if (footer != null)
                _Footer(hasNav: bottomNav != null, child: footer!),
              if (bottomNav != null) bottomNav!,
            ],
          );

    final body = Scaffold(
      backgroundColor: AppBackground.base,
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          const Positioned.fill(child: GHBackdrop()),
          SafeArea(bottom: bottomNav == null && footer == null, child: column),
        ],
      ),
    );
    if (onWillPop == null) return body;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        if (await onWillPop!() && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: body,
    );
  }
}

/// [v4 §1] 고정 버튼 영역 — v3 흰 94%+blur → **#18233F 94% + blur 18**.
class _Footer extends StatelessWidget {
  const _Footer({required this.child, required this.hasNav});
  final Widget child;
  final bool hasNav;
  @override
  Widget build(BuildContext context) {
    final bottom = hasNav
        ? 12.0
        : max(12.0, MediaQuery.of(context).padding.bottom + 8);
    const footerColor = GHColors.card; // #18233F
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: -28,
          height: 28,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    footerColor.withValues(alpha: 0),
                    footerColor.withValues(alpha: .94),
                  ],
                ),
              ),
            ),
          ),
        ),
        ClipRect(
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              color: footerColor.withValues(alpha: .94),
              padding: EdgeInsets.fromLTRB(20, 12, 20, bottom),
              child: child,
            ),
          ),
        ),
      ],
    );
  }
}

class GHAppBar extends StatelessWidget implements PreferredSizeWidget {
  const GHAppBar({
    super.key,
    this.title,
    this.onBack,
    this.leading,
    this.actions = const [],
  });
  final String? title;
  final VoidCallback? onBack;
  final Widget? leading;
  final List<Widget> actions;
  @override
  Size get preferredSize => const Size.fromHeight(GHSpace.appBar);
  // [버그 수정 — 사용자 지적] 기존 Row(Expanded/Flexible/Expanded) 구조는
  // 좌측(뒤로가기)·우측(actions) 폭이 서로 다르면 가운데 Flexible 타이틀이
  // 화면 진짜 중앙이 아니라 좌측으로 쏠려 보이는 문제가 있었다(actions가
  // 비어 있어도 좌측 뒤로가기 버튼의 실제 폭만큼 타이틀이 밀림). Stack +
  // Center + Positioned.fill 구조로 교체해 타이틀을 좌우 버튼 유무/폭과
  // 무관하게 항상 화면(AppBar) 정중앙에 고정한다.
  //
  // [2차 버그 수정 — 사용자 재지적] 위 Stack에 `width`를 지정하지 않아
  // SizedBox가 자식(Stack)의 "내재적 너비(intrinsic width)"로 수축했다.
  // Stack은 기본적으로(StackFit.loose) Positioned가 아닌 자식(= 타이틀
  // Text)의 크기만큼만 자기 크기를 정하므로, 결과적으로 AppBar 전체가
  // 타이틀 텍스트 너비 + 패딩만큼만 좁게 렌더링되고, 그 안의
  // Positioned(left:0)/Positioned(right:0)인 ←/＋ 버튼이 화면 좌우
  // 끝이 아니라 타이틀 글자 바로 옆에 다닥다닥 붙어버렸다(제보 스크린샷의
  // 증상과 완전히 일치). `width: double.infinity`로 SizedBox를 화면
  // 전체 폭으로 강제해, ← 는 화면 맨 왼쪽, ＋ 는 화면 맨 오른쪽,
  // 타이틀은 화면 정중앙에 오도록 고정한다.
  @override
  Widget build(BuildContext context) => SizedBox(
    height: GHSpace.appBar,
    width: double.infinity,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 48),
              child: Text(
                title!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: GHText.cardTitle(size: 16),
              ),
            ),
          Positioned(
            left: 0,
            child:
                leading ??
                (onBack != null
                    ? GHIconButton(glyph: '←', onTap: onBack!, label: '뒤로')
                    : const SizedBox()),
          ),
          if (actions.isNotEmpty)
            Positioned(
              right: 0,
              child: Row(mainAxisSize: MainAxisSize.min, children: actions),
            ),
        ],
      ),
    ),
  );
}

/// [v4 — design_files/gunghap/gh-home-map2.jsx 뒤로가기/+ 버튼 스펙,
/// 사용자 첨부 스크린샷 대조 완료] 44×44 원형 · 네이비 반투명 배경
/// rgba(24,35,63,.7)(=GHColors.card 70%) · 1.5px 테두리(lineSoft) ·
/// 흰 화살표 18px. 기존 40×40/border두께1/size16을 v4 스펙으로 확대.
class GHIconButton extends StatelessWidget {
  const GHIconButton({
    super.key,
    required this.glyph,
    required this.onTap,
    required this.label,
  });
  final String glyph;
  final VoidCallback onTap;
  final String label;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: InkResponse(
      onTap: onTap,
      radius: 24,
      child: Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: GHColors.card.withValues(alpha: .7),
          border: Border.all(color: GHColors.lineSoft, width: 1.5),
        ),
        child: Text(
          glyph,
          style: GHText.ui(size: 18, color: Colors.white),
        ),
      ),
    ),
  );
}

/// [v4 — `00_CHANGES_v4.md` §1] 네이비 배경 — 180° #192749 → #0F182F(55%)
/// → #0D162C 세로 그라데이션 + 상단 핑크 10%·보라 12% radial 워시 +
/// 별빛 점 7개(흰 50%). (v3 화이트 테마를 전면 대체)
class GHBackdrop extends StatelessWidget {
  const GHBackdrop({super.key, this.intensity = 1});
  final double intensity;

  /// 고정 좌표(화면 상단 영역에 흩뿌린 별빛 점 7개) — 매 rebuild마다
  /// 위치가 바뀌지 않도록 const 리스트로 고정한다. (dx, dy, size)는
  /// 화면 비율(0~1)로 표현해 다양한 화면 폭/높이에 비례 배치된다.
  static const _stars = [
    (0.12, 0.06, 2.0),
    (0.34, 0.03, 1.4),
    (0.58, 0.09, 1.8),
    (0.78, 0.04, 1.3),
    (0.90, 0.14, 2.0),
    (0.22, 0.17, 1.3),
    (0.66, 0.20, 1.6),
  ];

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(gradient: GHGradients.screen),
        ),
      ),
      Positioned(
        left: 0,
        right: 0,
        top: 0,
        height: 320,
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(gradient: GHGradients.backdropPink),
          ),
        ),
      ),
      Positioned(
        left: 0,
        right: 0,
        top: 0,
        height: 320,
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(gradient: GHGradients.backdropLavender),
          ),
        ),
      ),
      Positioned.fill(
        child: IgnorePointer(
          child: LayoutBuilder(
            builder: (context, c) => Stack(
              children: [
                for (final (dx, dy, r) in _stars)
                  Positioned(
                    left: c.maxWidth * dx,
                    top: c.maxHeight * dy,
                    child: Container(
                      width: r * 2,
                      height: r * 2,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: .5),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ],
  );
}

// ─────────────────────────────────────────────────────────
// Common primitives (gh-ui.jsx 이식)
// ─────────────────────────────────────────────────────────

class GHMono extends StatelessWidget {
  const GHMono(this.text, {super.key, this.color});
  final String text;
  final Color? color;
  @override
  Widget build(BuildContext context) =>
      Text(text, style: GHText.mono(color: color ?? GHColors.gray));
}

class GHChip extends StatelessWidget {
  const GHChip({
    super.key,
    required this.label,
    required this.active,
    this.onTap,
  });
  final String label;
  final bool active;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(GHRadius.chip),
        color: active
            ? GHColors.gold.withValues(alpha: .12)
            : GHColors.cardSolid.withValues(alpha: .6),
        border: Border.all(color: active ? GHColors.gold : GHColors.lineSoft),
      ),
      child: Text(
        label,
        style: GHText.ui(
          size: 12,
          weight: FontWeight.w600,
          color: active ? GHColors.gold : GHColors.gray,
        ),
      ),
    ),
  );
}

class GHCard extends StatefulWidget {
  const GHCard({
    super.key,
    required this.child,
    this.onTap,
    this.selected = false,
    this.padding = const EdgeInsets.all(18),
    this.borderRadius = GHRadius.card,
    this.height,
    this.minHeight,
  });
  final Widget child;
  final VoidCallback? onTap;
  final bool selected;
  final EdgeInsets padding;
  final double borderRadius;
  final double? height;
  final double? minHeight;

  @override
  State<GHCard> createState() => _GHCardState();
}

class _GHCardState extends State<GHCard> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    final card = AnimatedScale(
      scale: _down ? .98 : 1,
      duration: GHMotion.press,
      child: Container(
        height: widget.height,
        constraints: widget.minHeight != null
            ? BoxConstraints(minHeight: widget.minHeight!)
            : null,
        padding: widget.padding,
        decoration: BoxDecoration(
          color: GHColors.card,
          borderRadius: BorderRadius.circular(widget.borderRadius),
          border: Border.all(
            color: widget.selected ? GHColors.gold : GHColors.lineSoft,
          ),
          boxShadow: widget.selected ? GHShadow.selected : null,
        ),
        child: widget.child,
      ),
    );
    if (widget.onTap == null) return card;
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: widget.onTap,
      child: card,
    );
  }
}

/// [S14/S16 명세 §3-2] 「웹 · 비로그인」 화면 공용 상단 잠금 URL 바
/// (44, r12, fieldBg) — 「🔒 guinjido.app/map/r/{code}」. GHAppBar·하단바
/// 없이 이 바 하나로 대체한다(S14 `_GhUrlBar`를 공용화해 S16도 재사용).
class GHUrlBar extends StatelessWidget {
  const GHUrlBar({super.key, this.path = 'guinjido.app/map/r'});
  final String path;
  @override
  Widget build(BuildContext context) => Container(
    height: 44,
    padding: const EdgeInsets.symmetric(horizontal: 14),
    decoration: BoxDecoration(
      color: GHColors.fieldBg,
      borderRadius: BorderRadius.circular(12),
    ),
    alignment: Alignment.centerLeft,
    child: Row(
      children: [
        const Icon(Icons.lock, size: 13, color: GHColors.gray),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            path,
            overflow: TextOverflow.ellipsis,
            style: GHText.ui(size: 12.5, color: GHColors.gray),
          ),
        ),
      ],
    ),
  );
}

class GHSectionHead extends StatelessWidget {
  const GHSectionHead({
    super.key,
    this.mono,
    required this.title,
    this.trailing,
  });
  final String? mono;
  final String title;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (mono != null) ...[
                GHMono(mono!, color: GHColors.gold),
                const SizedBox(height: 5),
              ],
              Text(title, style: GHText.cardTitle(size: 17)),
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    ),
  );
}

class GHSteps extends StatelessWidget {
  const GHSteps({
    super.key,
    required this.step,
    this.total = 4,
    this.labels = const ['분야', '나', '상대', '분석'],
  });
  final int step;
  final int total;
  final List<String> labels;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4, bottom: 22),
    child: Row(
      children: List.generate(total, (i) {
        final on = i < step;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: i == total - 1 ? 0 : 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 3,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(2),
                    color: on
                        ? GHColors.gold
                        : GHColors.gray.withValues(alpha: .18),
                    boxShadow: i == step - 1
                        ? [BoxShadow(color: GHColors.glowShadow, blurRadius: 8)]
                        : null,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  i < labels.length ? labels[i] : '',
                  style: GHText.ui(
                    size: 11,
                    weight: FontWeight.w600,
                    color: on
                        ? GHColors.gold
                        : GHColors.gray.withValues(alpha: .7),
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    ),
  );
}

class GHTitle extends StatelessWidget {
  const GHTitle({
    super.key,
    this.mono,
    required this.title,
    this.sub,
    this.center = false,
  });
  final String? mono;
  final String title;
  final String? sub;
  final bool center;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 22),
    child: Column(
      crossAxisAlignment: center
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        if (mono != null) ...[
          GHMono(mono!, color: GHColors.gold),
          const SizedBox(height: 10),
        ],
        Text(
          title,
          textAlign: center ? TextAlign.center : TextAlign.start,
          style: GHText.title(size: 24).copyWith(height: 1.32),
        ),
        if (sub != null) ...[
          const SizedBox(height: 10),
          Text(
            sub!,
            textAlign: center ? TextAlign.center : TextAlign.start,
            style: GHText.ui(size: 14, height: 1.6, color: GHColors.gray),
          ),
        ],
      ],
    ),
  );
}
