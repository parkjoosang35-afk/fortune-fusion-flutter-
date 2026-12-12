import 'package:flutter/material.dart';

import '../theme/shrine_v3_theme.dart';
import 'dowannyeo_intro_sheet.dart';
import 'shrine_asset_path.dart';
import '../../../../core/widgets/sized_asset_image.dart';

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
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          // v5.css `.by.big{border-radius:20px;border-color:var(--gold);
          // background:radial-gradient(80% 120% at 0% 50%,rgba(217,181,
          // 106,.18),transparent 70%),var(--card)}` — 기존 flat
          // radius:16 card 배경은 방사형 금빛 그라데이션 오버레이가
          // 빠져 있었다.
          gradient: RadialGradient(
            center: const Alignment(-1.0, 0.0),
            radius: 1.4,
            colors: [
              ShrineV3Colors.gold.withValues(alpha: 0.18),
              ShrineV3Colors.card,
            ],
            stops: const [0.0, 0.7],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: ShrineV3Colors.gold, width: 1.2),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              // [이미지 로딩 버그 수정] cacheWidth/cacheHeight 없이 원본
              // 해상도(845×1024)로 디코딩되던 것을 실제 표시 크기(84×96)
              // 기준 디코딩으로 바꾼다.
              child: SizedAssetImage(
                path: shrineSceneImage('dowannyeo'),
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
                  // v5.css `.by.big b{font:900 16px/1.35 var(--font-display)}`
                  // — 제목은 body(Pretendard)가 아니라 display(세리프)
                  // 폰트여야 한다.
                  Text(
                    title,
                    style: ShrineV3TextStyles.title.copyWith(fontSize: 16),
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
