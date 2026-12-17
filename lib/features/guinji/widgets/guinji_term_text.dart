// lib/features/guinji/widgets/guinji_term_text.dart
// [귀인지도 수정요청 1 — 전문 용어 가독성 개선] 일간/식상/재성/일지/십성/
// 합충/비견/겁재/비화 같은 전문 용어가 설명 없이 그대로 노출된다는 리포트에
// 따라, 터치 시 쉬운 설명을 보여주는 용어-텍스트 위젯.
//
// `lib/features/saju_renewal/widgets/saju_story_widgets.dart`의
// `SajuTermScope`/`SajuTermText`/`_DashedUnderline`/`showSajuTermSheet`를
// 1:1 이식한다 — 특히 `SajuTermText`는 "RichText의 WidgetSpan은 일반
// 히트테스트로는 탭되지 않는다"는 3단계 실측 디버깅(해당 파일 주석 참고)
// 끝에 `GestureBinding.instance.pointerRouter.addGlobalRoute()`로 히트테스트
// 트리를 완전히 우회하는 해법에 도달했으므로, 같은 해법을 그대로 재사용한다
// (새로 다시 디버깅할 필요 없음). 사전만 귀인지도 전용
// (`guinji_term_dictionary.dart`)으로 바꿨다 — saju_renewal 쪽 사전은
// 서버(interpret 응답) termKey와 1:1 계약이라 귀인지도가 직접 증설할 수 없다.
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../deep/guinji_term_dictionary.dart';
import '../theme/guinji_map_theme.dart';

/// [SajuTermScope] 1:1 대응 — 트리 어딘가에 등록된 [GuinjiTermText]가 용어를
/// 탭했을 때 열어야 할 시트 콜백을 하위로 전파한다.
class GuinjiTermScope extends InheritedWidget {
  const GuinjiTermScope({
    super.key,
    required this.onOpenTerm,
    required super.child,
  });

  final void Function(String termKey) onOpenTerm;

  static void Function(String termKey)? maybeOf(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<GuinjiTermScope>();
    return scope?.onOpenTerm;
  }

  @override
  bool updateShouldNotify(GuinjiTermScope oldWidget) =>
      oldWidget.onOpenTerm != onOpenTerm;
}

class _TermHitBox {
  _TermHitBox({required this.boxKey, required this.termKey});
  final GlobalKey boxKey;
  final String termKey;
}

/// `[[termKey|쉬운 표현]]` 마크업이 섞인 문자열을 파싱해, 등록된 용어는
/// 점선 밑줄 + 탭-시트로, 미등록 용어는 쉬운 표현만 평범하게 렌더한다.
class GuinjiTermText extends StatefulWidget {
  const GuinjiTermText({
    super.key,
    required this.text,
    this.style,
    this.textAlign,
  });

  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;

  static final RegExp _termPattern = RegExp(r'\[\[([^|\]]+)\|([^\]]+)\]\]');

  /// 마크업이 깨진(`[[` 미닫힘 등) 구간에 남는 토큰을 제거해 사용자에게
  /// 마크업 원문이 노출되지 않게 한다(saju_story_widgets.dart와 동일 로직).
  static String _stripBrokenMarkup(String raw) {
    var out = raw;
    out = out.replaceAll(RegExp(r'\[\[[^|\]]*\|'), '');
    out = out.replaceAll('[[', '');
    out = out.replaceAll(']]', '');
    out = out.replaceAll(']', '');
    return out;
  }

  /// 히트 영역 세로 최소 32pt(레이아웃 자체 높이에 영향 없이 확장).
  static const double minTermHitHeight = 32;

  @override
  State<GuinjiTermText> createState() => _GuinjiTermTextState();
}

class _GuinjiTermTextState extends State<GuinjiTermText> {
  List<_TermHitBox> _termBoxes = const [];
  void Function(String termKey)? _opener;

  @override
  void initState() {
    super.initState();
    GestureBinding.instance.pointerRouter.addGlobalRoute(
      _handleGlobalPointerEvent,
    );
  }

  @override
  void dispose() {
    GestureBinding.instance.pointerRouter.removeGlobalRoute(
      _handleGlobalPointerEvent,
    );
    super.dispose();
  }

  /// 앱 전역 포인터 업(=탭 완료) 이벤트를 받아, 글로벌 좌표가 등록된 용어 중
  /// 하나의 32pt 확장 영역에 포함되는지 직접 판정한다. 위젯 트리의
  /// 히트테스트 경계(조상의 size.contains() 게이트)와 완전히 무관하게
  /// 동작한다(saju_story_widgets.dart와 동일 해법).
  void _handleGlobalPointerEvent(PointerEvent event) {
    if (event is! PointerUpEvent) return;
    final opener = _opener;
    if (opener == null || _termBoxes.isEmpty) return;
    for (final box in _termBoxes) {
      final renderObject = box.boxKey.currentContext?.findRenderObject();
      if (renderObject is! RenderBox || !renderObject.attached) continue;
      final origin = renderObject.localToGlobal(Offset.zero);
      final size = renderObject.size;
      final extra =
          math.max(0.0, GuinjiTermText.minTermHitHeight - size.height) / 2;
      final expanded = Rect.fromLTRB(
        origin.dx,
        origin.dy - extra,
        origin.dx + size.width,
        origin.dy + size.height + extra,
      );
      if (expanded.contains(event.position)) {
        opener(box.termKey);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final opener = GuinjiTermScope.maybeOf(context);
    final base =
        widget.style ??
        const TextStyle(fontSize: 13, height: 1.5, color: GmColors.fg);
    final spans = <InlineSpan>[];
    final termBoxes = <_TermHitBox>[];
    var last = 0;
    for (final m in GuinjiTermText._termPattern.allMatches(widget.text)) {
      if (m.start > last) {
        spans.add(
          TextSpan(
            text: GuinjiTermText._stripBrokenMarkup(
              widget.text.substring(last, m.start),
            ),
          ),
        );
      }
      final key = m.group(1)!;
      final label = m.group(2)!;

      final registered = guinjiTermLookup(key) != null;
      if (!registered) {
        if (kDebugMode) {
          debugPrint('[GuinjiTermText] 미등록 termKey: "$key" (label="$label")');
        }
        spans.add(TextSpan(text: label, style: base));
        last = m.end;
        continue;
      }

      final boxKey = GlobalKey();
      termBoxes.add(_TermHitBox(boxKey: boxKey, termKey: key));

      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: _GuinjiDashedUnderline(
              key: boxKey,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 1),
                child: RichText(
                  text: TextSpan(
                    style: base.copyWith(color: GmColors.gold),
                    children: [
                      TextSpan(text: label),
                      TextSpan(
                        text: ' ?',
                        style: TextStyle(
                          fontSize: (base.fontSize ?? 13) * 0.6,
                          color: GmColors.gold.withValues(alpha: 0.75),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      last = m.end;
    }
    if (last < widget.text.length) {
      spans.add(
        TextSpan(
          text: GuinjiTermText._stripBrokenMarkup(widget.text.substring(last)),
        ),
      );
    }
    final richText = RichText(
      textAlign: widget.textAlign ?? TextAlign.start,
      text: TextSpan(style: base, children: spans),
    );
    _termBoxes = termBoxes;
    _opener = opener;
    return richText;
  }
}

/// 점선 밑줄([child] 하단에 2pt 대시/2pt 간격으로 그림) — 탭 가능 용어 표시.
class _GuinjiDashedUnderline extends StatelessWidget {
  const _GuinjiDashedUnderline({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: const _GuinjiDashedUnderlinePainter(),
      child: child,
    );
  }
}

class _GuinjiDashedUnderlinePainter extends CustomPainter {
  const _GuinjiDashedUnderlinePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = GmColors.gold.withValues(alpha: 0.7)
      ..strokeWidth = 1;
    const dashWidth = 2.0;
    const gapWidth = 2.0;
    final y = size.height - 1;
    var x = 0.0;
    while (x < size.width) {
      final end = math.min(x + dashWidth, size.width);
      canvas.drawLine(Offset(x, y), Offset(end, y), paint);
      x += dashWidth + gapWidth;
    }
  }

  @override
  bool shouldRepaint(covariant _GuinjiDashedUnderlinePainter oldDelegate) =>
      false;
}

/// 용어 바텀시트 — 쉬운 설명 1~2문장 + 닫기(근거는 항상 1클릭 원칙).
Future<void> showGuinjiTermSheet(
  BuildContext context, {
  required String termLabel,
  required String definition,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (context) {
      return SafeArea(
        top: false,
        child: Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
          decoration: BoxDecoration(
            color: GmColors.sheet,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: GmColors.line),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.5),
                blurRadius: 40,
                offset: const Offset(0, -8),
              ),
            ],
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: GmColors.line,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Text(
                  '쉬운 설명',
                  style: TextStyle(
                    fontFamily: GmText.mono,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.3,
                    color: GmColors.gold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  termLabel,
                  style: const TextStyle(
                    fontFamily: GmText.display,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: GmColors.fg,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  definition,
                  style: const TextStyle(
                    fontFamily: GmText.ui,
                    fontSize: 14,
                    height: 1.6,
                    color: GmColors.muted,
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: GmColors.cardTint,
                      foregroundColor: GmColors.fg,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(color: GmColors.line),
                      ),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text(
                      '확인',
                      style: TextStyle(
                        fontFamily: GmText.ui,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// 화면 최상단에 한 번 감싸면 하위 [GuinjiTermText]의 탭을 전부
/// [showGuinjiTermSheet]로 연결해 주는 헬퍼(각 화면에서 반복되는
/// `onOpenTerm` 보일러플레이트를 줄인다).
class GuinjiTermSheetHost extends StatelessWidget {
  const GuinjiTermSheetHost({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GuinjiTermScope(
      onOpenTerm: (termKey) {
        final term = guinjiTermLookup(termKey);
        if (term == null) return;
        showGuinjiTermSheet(
          context,
          termLabel: term.sheetTitle,
          definition: term.note,
        );
      },
      child: child,
    );
  }
}
