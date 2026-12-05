// [미리보기 — 디자인 명세 대조용] 궁합지도 메인(S01) 실렌더 스크린샷.
// 서버 네트워크 없이 12명 더미 데이터를 반환하는 Fake Repository로
// [GunghapHomeScreen]을 실제 위젯 트리로 그려, 사용자가 제공한 디자인
// 명세 이미지(390x844)와 1:1로 비교하기 위한 테스트.
// 실행: flutter test test/gunghap_home_screen_preview_test.dart
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:flutter_app/core/api/api_result.dart';
import 'package:flutter_app/features/gunghap/application/gunghap_provider.dart';
import 'package:flutter_app/features/gunghap/data/gunghap_repository.dart';
import 'package:flutter_app/features/gunghap/presentation/gunghap_home_screen.dart';

class _FakeMapRepository extends GunghapRepository {
  @override
  Future<ApiResult<Map<String, dynamic>>> fetchMap() async {
    Map<String, dynamic> person(
      String key,
      String name,
      String element,
      int score,
      String majorId,
    ) => {
      'personKey': key,
      'name': name,
      'element': element,
      'stem': '甲',
      'score': score,
      'majorId': majorId,
      'resultId': 'r_$key',
      'history': <dynamic>[],
    };

    return ApiResult.ok({
      'me': {'stem': '甲', 'element': '木'},
      'people': [
        person('p1', '민준', '木', 86, 'love'),
        person('p2', '현우', '火', 71, 'love'),
        person('p3', '엄마', '土', 94, 'family'),
        person('p4', '아빠', '金', 73, 'family'),
        person('p5', '소율', '水', 64, 'marriage'),
        person('p6', '친구', '木', 48, 'friend'),
        person('p7', '지우', '火', 48, 'friend'),
        person('p8', '하늘', '水', 92, 'intimacy'),
        person('p9', '예린', '土', 52, 'persona'),
        person('p10', '준호', '金', 69, 'wealth'),
        person('p11', '서연', '木', 88, 'business'),
        person('p12', '팀장님', '水', 55, 'business'),
        person('p13', '도윤', '火', 81, 'persona'),
      ],
    });
  }
}

Future<ByteData> _fontData(String path) async {
  final f = File(path);
  return ByteData.view(f.readAsBytesSync().buffer);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('궁합지도 메인(S01) 디자인 명세 대조 미리보기', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.runAsync(() async {
      // Pretendard가 없으면 NanumSquare로 대체(폰트 유무보다 레이아웃이 중요).
      final candidates = [
        '/usr/share/fonts/truetype/pretendard/Pretendard-Bold.ttf',
        '/usr/share/fonts/truetype/nanum/NanumSquareR.ttf',
      ];
      for (final path in candidates) {
        if (File(path).existsSync()) {
          final data = await _fontData(path);
          final loader = FontLoader('Pretendard')..addFont(Future.value(data));
          await loader.load();
          break;
        }
      }
    });

    await tester.pumpWidget(
      MaterialApp(
        home: ChangeNotifierProvider(
          create: (_) => GunghapProvider(_FakeMapRepository()),
          child: const GunghapHomeScreen(),
        ),
      ),
    );

    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }

    await expectLater(
      find.byType(GunghapHomeScreen),
      matchesGoldenFile('goldens/gunghap_home_preview.png'),
    );
  }, timeout: const Timeout(Duration(minutes: 3)));
}
