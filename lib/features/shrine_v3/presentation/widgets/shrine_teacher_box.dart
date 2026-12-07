import 'package:flutter/material.dart';

import '../theme/shrine_v3_theme.dart';
import 'dowannyeo_intro_sheet.dart';
import 'shrine_asset_path.dart';

/// README §3 "선생님 박스(크게)" — S3 상세 / S5 결과 화면이 공용으로 쓰는
/// 카드. 사진 84×96(radius 16) + 제목 + 부제 + "선생님 소개 보기 ›".
/// 금색 테두리, 누르면 M1([showDowannyeoIntroSheet])을 연다.
class ShrineTeacherBox extends StatelessWidget {
  const ShrineTeacherBox({
    super.key,
    required this.title,
    required this.subtitle,
  });

  /// S3: "도완녀 선생님이 직접 써 드려요" · S5: "도완녀 선생님이 직접 써
  /// 드린 부적이에요".
  final String title;

  /// S3: "첼리스트 · 무속인 · 문학박사" · S5: 소망 문구(인용).
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => showDowannyeoIntroSheet(context),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: ShrineV3Colors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: ShrineV3Colors.gold, width: 1.2),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.asset(
                shrineSceneImage('dowannyeo'),
                width: 84,
                height: 96,
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                errorBuilder: (_, __, ___) => Container(
                  width: 84,
                  height: 96,
                  color: ShrineV3Colors.paperDark,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: ShrineV3TextStyles.body.copyWith(
                      fontSize: 14,
                      color: ShrineV3Colors.ink,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: ShrineV3TextStyles.ui.copyWith(
                      fontSize: 12,
                      color: ShrineV3Colors.ink2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '선생님 소개 보기 ›',
                    style: ShrineV3TextStyles.ui.copyWith(
                      fontSize: 12,
                      color: ShrineV3Colors.gold,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
