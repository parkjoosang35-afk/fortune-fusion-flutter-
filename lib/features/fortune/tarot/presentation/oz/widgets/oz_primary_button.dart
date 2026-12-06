import 'package:flutter/material.dart';
import '../oz_theme.dart';

/// [타로 오즈 리스킨] 골드 그라디언트 CTA 버튼. CSS 대응: .oz-primary-cta /
/// .oz-hero-card-cta.
///
/// README 금지사항 준수: 검은색 drop-shadow 대신 골드 글로우만 사용.
class OzPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final double height;
  final IconData? trailingIcon;

  /// [2026.12.06 핸드오프 §4 - CTA 버튼은 처음부터 골드] 기본값 false면
  /// 기존 동작(onPressed==null일 때 회색)을 그대로 유지한다(질문/카테고리
  /// 상세 화면 등 다른 화면은 영향 없음). true로 켜면 [onPressed]가
  /// null이어도 항상 골드 비주얼로 그리고(탭 자체는 여전히 막힘 —
  /// onPressed가 null이면 InkWell.onTap도 null), 버튼 라벨 텍스트만으로
  /// 단계(예: "N장 더 골라주세요" → "카드 펼치기 ✦" → "리딩 시작하기 ✦")를
  /// 안내한다. 카드뽑기 화면 전용으로만 사용한다.
  final bool forceGoldVisual;
  const OzPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.height = 52,
    this.trailingIcon,
    this.forceGoldVisual = false,
  });

  @override
  Widget build(BuildContext context) {
    final tappable = onPressed != null && !loading;
    final goldVisual = (tappable || forceGoldVisual) && !loading;
    return SizedBox(
      height: height,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(OzTokens.radiusMd),
          onTap: tappable ? onPressed : null,
          child: Ink(
            decoration: BoxDecoration(
              gradient: goldVisual
                  ? OzColors.goldGradient
                  : const LinearGradient(
                      colors: [Color(0xFF4A3D63), Color(0xFF352A4D)],
                    ),
              borderRadius: BorderRadius.circular(OzTokens.radiusMd),
              boxShadow: goldVisual
                  ? OzColors.goldGlow(alpha: 0.4, blur: 22)
                  : null,
            ),
            child: Center(
              child: loading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: Color(0xFF2A1A08),
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          label,
                          style: OzTypography.ctaLabel(
                            color: goldVisual
                                ? const Color(0xFF2A1A08)
                                : OzColors.faint,
                          ),
                        ),
                        if (trailingIcon != null) ...[
                          const SizedBox(width: 6),
                          Icon(
                            trailingIcon,
                            size: 16,
                            color: goldVisual
                                ? const Color(0xFF2A1A08)
                                : OzColors.faint,
                          ),
                        ],
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 작은 필(pill) 형태의 보조 골드 버튼(히어로 카드 CTA 등 컴팩트한 곳에 사용).
class OzPillButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  const OzPillButton({super.key, required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(OzTokens.radiusPill),
        onTap: onPressed,
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
          decoration: BoxDecoration(
            gradient: OzColors.goldGradient,
            borderRadius: BorderRadius.circular(OzTokens.radiusPill),
            boxShadow: OzColors.goldGlow(alpha: 0.35, blur: 14),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label, style: OzTypography.ctaLabel(fontSize: 12.5)),
              const SizedBox(width: 4),
              const Icon(
                Icons.arrow_forward_rounded,
                size: 14,
                color: Color(0xFF2A1A08),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
