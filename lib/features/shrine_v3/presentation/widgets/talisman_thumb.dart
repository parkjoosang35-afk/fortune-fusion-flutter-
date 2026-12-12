import 'package:flutter/material.dart';

import '../../domain/talisman_item.dart';
import '../theme/shrine_v3_theme.dart';
import 'shrine_asset_path.dart';
import '../../../../core/widgets/sized_asset_image.dart';

/// 03/04/05/06/09/10 화면이 공용으로 쓰는 부적 썸네일(README/HTML
/// 프로토타입 `PH`/`GenImg` 역할). [thumb]가 true면 목록/카드용 썸네일
/// 경로(thumbPath, 없으면 imagePath)를 쓰고, false면 05/10/확대보기용
/// 원본(imagePath)을 쓴다.
class TalismanThumb extends StatelessWidget {
  const TalismanThumb({
    super.key,
    required this.talisman,
    required this.width,
    this.height,
    this.useThumb = true,
    this.borderRadius = 10,
    this.preserveAspectRatio = false,
  });

  final TalismanItem talisman;
  final double width;
  final double? height;
  final bool useThumb;
  final double borderRadius;

  /// QA 1차 §4 "상세: 폭 150, 원본 비율 유지(늘이거나 누르지 않음)".
  /// true면 [height]/기본 2.3 비율을 강제하지 않고 폭만 고정한 채
  /// 이미지 자체의 원본 가로:세로 비율대로 세로 길이가 자연스럽게
  /// 정해지도록 한다(Flutter는 width만 주어지면 height를 이미지의
  /// 고유 비율에 맞춰 스스로 계산한다 — BoxFit.contain으로 크롭 없이
  /// 전체 그림을 그대로 보여준다).
  final bool preserveAspectRatio;

  @override
  Widget build(BuildContext context) {
    final path = useThumb && talisman.thumbPath != null
        ? shrineAssetPath(talisman.thumbPath!)
        : shrineAssetPath(talisman.imagePath);
    if (preserveAspectRatio) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        // [이미지 로딩 버그 수정] 원본 해상도 그대로 디코딩되던 것을
        // 실제 표시 폭 기준으로 제한한다(SizedAssetImage).
        child: SizedAssetImage(
          path: path,
          width: width,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => SizedBox(
            width: width,
            height: width * 2.3,
            child: Container(
              color: ShrineV3Colors.paperDark,
              alignment: Alignment.center,
              child: Text(
                talisman.hanja,
                style: ShrineV3TextStyles.title.copyWith(
                  fontSize: width * 0.4,
                  color: ShrineV3Colors.seal,
                ),
              ),
            ),
          ),
        ),
      );
    }
    final h = height ?? width * 2.3;
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedAssetImage(
        path: path,
        width: width,
        height: h,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Container(
          width: width,
          height: h,
          color: ShrineV3Colors.paperDark,
          alignment: Alignment.center,
          child: Text(
            talisman.hanja,
            style: ShrineV3TextStyles.title.copyWith(
              fontSize: width * 0.4,
              color: ShrineV3Colors.seal,
            ),
          ),
        ),
      ),
    );
  }
}
