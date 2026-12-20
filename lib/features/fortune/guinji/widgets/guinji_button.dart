// ═══════════════════════════════════════════════════════════════
// FILE: sintong_button.dart
// PURPOSE: Primary / Ghost 버튼 (테마에도 등록되어 있지만 명시 위젯)
//
// 사용:
//   GuinjiPrimaryButton(label: '촬영 시작하기', icon: Icons.camera_alt, onPressed: ...)
//   GuinjiGhostButton(label: '갤러리에서 불러오기', icon: Icons.photo_library, onPressed: ...)
// ═══════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';
import '../theme/guinji_colors.dart';
import '../theme/guinji_typography.dart';

class GuinjiPrimaryButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  const GuinjiPrimaryButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: GuinjiColors.glowShadow,
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: GuinjiColors.cta,
          foregroundColor: GuinjiColors.ctaInk,
          minimumSize: const Size(double.infinity, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        // [반응형 화면 규격 통일 지시서] 버튼 라벨은 현재 모두 짧은 문구만
        // 쓰지만(예: '촬영 시작하기'), textScale이 커지면 가로 RenderFlex
        // 오버플로가 발생할 수 있어 Flexible+ellipsis로 보호한다(실측:
        // sensitive_photo_consent_dialog.dart 사용처에서 320x568@2.0
        // 65px/@2.5 132px 가로 오버플로 확인). 현재 라벨 길이에서는 시각적
        // 변화 없음.
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 16, color: GuinjiColors.ctaInk),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                label,
                style: GuinjiType.button,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// [버그 수정 -- 2026-12] `GuinjiType.button`은 글자색이
/// `GuinjiColors.ctaInk`(거의 검정, #191919)로 고정되어 있다 --
/// 노란 배경인 GuinjiPrimaryButton에서는 맞는 색이지만, 투명/남색
/// 배경인 이 Ghost 버튼("갤러리에서 불러오기" / "총결과로 돌아가기" /
/// "보관함에서 보기" 등)에서는 글씨가 배경과 거의 같은 색이 되어 보이지
/// 않는 버그가 있었다(아이콘만 fg로 흰색이라 보이고 라벨 텍스트만 안
/// 보이던 현상 -- 사용자 리포트 스크린샷으로 재현 확인). 아래 build()에서
/// 색만 GuinjiColors.fg(설백)로 override한다.
class GuinjiGhostButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  const GuinjiGhostButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: GuinjiColors.fg,
        minimumSize: const Size(double.infinity, 48),
        side: BorderSide(color: GuinjiColors.line, width: 1),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      // [반응형 화면 규격 통일 지시서] SintongPrimaryButton과 동일한 이유로
      // Flexible+ellipsis 보호 적용.
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: GuinjiColors.fg),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Text(
              label,
              style: GuinjiType.button.copyWith(color: GuinjiColors.fg),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}
