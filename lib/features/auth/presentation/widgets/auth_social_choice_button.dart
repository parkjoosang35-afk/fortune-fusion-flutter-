import 'package:flutter/material.dart';

/// 카카오/구글/네이버 소셜 로그인·가입 공용 버튼 — "박스(pill)" 스타일.
///
/// [로그인 화면 디자인 통일 — 2026-12 사용자 요청] "이메일로 로그인" 진입
/// 전(02 회원가입/로그인 선택, `signup_choice_screen.dart`)과 진입 후
/// (이메일 로그인, `login_screen.dart`)의 소셜 버튼이 서로 다른 스타일
/// (전자: 브랜드 색 꽉 찬 pill box / 후자: 어두운 회색 윤곽선 버튼)이라
/// 통일성이 없다는 지적에 따라, 기존 `signup_choice_screen.dart`의
/// `_SocialChoiceButton`(private)을 이 공용 위젯으로 승격해 두 화면이
/// 동일한 위젯·동일한 스타일을 공유하도록 한다(복붙 아님 — 단일 소스).
class AuthSocialChoiceButton extends StatelessWidget {
  const AuthSocialChoiceButton({
    super.key,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.iconLabel,
    required this.label,
    required this.onTap,
    this.iconBorder,
    this.iconColor,
  });

  final Color backgroundColor;
  final Color foregroundColor;
  final String iconLabel;
  final String label;
  final VoidCallback? onTap;
  final Color? iconBorder;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;
    return SizedBox(
      height: 54,
      child: Material(
        color: disabled
            ? backgroundColor.withValues(alpha: 0.5)
            : backgroundColor,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                left: 18,
                child: Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: iconColor == null
                        ? foregroundColor
                        : Colors.transparent,
                    border: iconBorder != null
                        ? Border.all(color: iconBorder!)
                        : null,
                  ),
                  child: Text(
                    iconLabel,
                    style: TextStyle(
                      fontFamily: 'Pretendard',
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: iconColor ?? backgroundColor,
                    ),
                  ),
                ),
              ),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'Pretendard',
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: foregroundColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
