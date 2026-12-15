// [F18 "풀이 마친 후 안내" — README §3-F18]
// F17/P20 총결과 화면의 단일 CTA "[풀이 마치기]"가 호출하는 공용 진입점.
//
// README: "[풀이 마치기] 처리: reading_keep_text_face == true면
// ReadingArtifactStore.save() → F18". 즉 저장 여부는 동의 시트에서 받은
// [선택] "풀이 결과를 글로만 남겨둘게요" 값에 달려 있고, F18 화면 자체는
// 저장 여부와 무관하게 항상 보여준다(저장했을 때만 "보관함에서 보기"
// 버튼이 노출됨 — F18 화면 내부에서 분기).
library;

import 'package:flutter/material.dart';
import '../data/reading_artifact_store.dart';
import '../domain/reading_artifact.dart';
import 'reading_finish_screen.dart';
import 'sensitive_photo_consent_dialog.dart';

Future<void> finishReading(
  BuildContext context, {
  required ReadingArtifact artifact,
  required String feature,
  required String otherLabel,
  required String otherRoute,
}) async {
  final keepText = await SensitivePhotoConsentDialog.getKeepText(feature);
  if (keepText) {
    await ReadingArtifactStore.save(artifact);
  }
  if (!context.mounted) return;
  Navigator.of(context).pushReplacement(
    MaterialPageRoute(
      builder: (_) => ReadingFinishScreen(
        kind: artifact.kind,
        saved: keepText,
        otherLabel: otherLabel,
        otherRoute: otherRoute,
      ),
    ),
  );
}
