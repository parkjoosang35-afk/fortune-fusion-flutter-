import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/shrine_v3_theme.dart';

/// README §2 공통 레이아웃 — "모든 화면 상단에 「‹ 뒤로가기」 +
/// 「서울대 무당 도완녀의 부적」(금색, 18px, 한 줄)" 공용 상단바.
///
/// 기존에는 S2/S3/S6 각 화면이 저마다 다른 `AppBar(title: Text('...'))`를
/// 썼다(04 "직접 고르기", 09 "신당 부적함" 등) — README가 요구하는 통일된
/// "서울대 무당 도완녀의 부적" 한 줄 타이틀로 교체하고, 반투명 남색 +
/// blur 16, 아래 헤어라인(스크롤해도 고정) 스펙을 그대로 구현한다.
class ShrineV3TopBar extends StatelessWidget implements PreferredSizeWidget {
  const ShrineV3TopBar({super.key, this.onBack});

  /// null이면 `Navigator.pop`을 그대로 호출한다.
  final VoidCallback? onBack;

  @override
  Size get preferredSize => const Size.fromHeight(60);

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          height: preferredSize.height,
          decoration: BoxDecoration(
            color: ShrineV3Colors.paper.withValues(alpha: 0.86),
            border: const Border(
              bottom: BorderSide(color: ShrineV3Colors.line),
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: Row(
              children: [
                const SizedBox(width: 20),
                // QA 1차 §1: 뒤로가기는 원형 36×36 + 테두리 1px 금색 22%
                // (v5.css `.tb .back{width:36px;height:36px;border-radius:
                // 50%;border:1px solid var(--line)}`) — 기존 IconButton은
                // 테두리 없는 '‹' 텍스트만 있어 디자인과 달랐다.
                InkWell(
                  onTap: onBack ?? () => Navigator.of(context).maybePop(),
                  customBorder: const CircleBorder(),
                  child: Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: ShrineV3Colors.line, width: 1),
                    ),
                    child: const Text(
                      '‹',
                      style: TextStyle(
                        color: ShrineV3Colors.gold,
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        height: 1,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '서울대 무당 도완녀의 부적',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ShrineV3TextStyles.title.copyWith(
                      fontSize: 18,
                      color: ShrineV3Colors.gold,
                    ),
                  ),
                ),
                const SizedBox(width: 48),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
