// test/support/fortune_fixtures.dart
//
// "진행 너 이번에는 정말 반응형 앱 잘 개발해줘" 지시에 따른 Phase 1b(2차)
// — docs/phase0_baseline.md의 24화면 중 WrCanvasScaler/전용 overflow
// 테스트가 전혀 없던 "진짜 미착수 9화면"(palm_result/face_result/
// face_history/palm_analyzing/tarot_intro/tarot_loading/gunghap_result/
// tour21/wallet_minimal)을 kMatrix(15케이스)로 실측하기 위한 공용
// Provider/모델 픽스처. 각 화면의 기존 Provider.debugInjectResult/
// debugSetResult 등 "테스트 전용 헬퍼"를 그대로 재사용하며, 새 Fake
// 클래스는 네트워크를 타는 Repository를 대체할 때만 최소로 만든다.
//
// 금지 사항: 이 파일은 순수 테스트 인프라이며 lib/features/** 코드를
// 참조만 하고 수정하지 않는다.

import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_app/core/theme/text_scale_provider.dart';
import 'package:flutter_app/features/fortune/face/application/face_provider.dart';
import 'package:flutter_app/features/fortune/face/data/face_repository.dart';
import 'package:flutter_app/features/fortune/face/domain/face_model.dart';
import 'package:flutter_app/features/fortune/palm/application/palm_provider.dart';
import 'package:flutter_app/features/fortune/palm/data/palm_repository.dart';
import 'package:flutter_app/features/fortune/palm/domain/palm_model.dart';
import 'package:flutter_app/features/fortune/tarot/application/tarot_provider.dart';
import 'package:flutter_app/features/fortune/tarot/application/tarot_session_controller.dart';
import 'package:flutter_app/features/fortune/tarot/data/tarot_repository.dart';
import 'package:flutter_app/features/gunghap/application/gunghap_provider.dart';
import 'package:flutter_app/features/gunghap/data/gunghap_repository.dart';
import 'package:flutter_app/features/luckpouch/application/luck_pouch_provider.dart';
import 'package:flutter_app/features/wallet/application/wallet_provider.dart';
import 'package:flutter_app/features/wallet/data/wallet_repository.dart';
import 'package:flutter_app/features/fortune_ad/application/fortune_ad_provider.dart';
import 'package:flutter_app/features/fortune_ad/data/fortune_ad_repository.dart';

/// 손금 결과 화면 공통 픽스처. 긴 텍스트(좁은 화면 + 글자확대에서 잘림이
/// 가장 잘 드러나는 조건)로 채운다.
PalmResultModel buildPalmResult() => PalmResultModel(
  id: 'palm-fixture',
  lines: {
    '생명선': '생명선이 길고 선명하게 뻗어 있어 타고난 체력과 회복력이 뛰어납니다. '
        '중간에 끊김 없이 이어지는 모습은 꾸준한 건강 관리 습관과도 연결됩니다.',
    '두뇌선': '두뇌선이 완만한 곡선을 그리며 감정선과 적절한 간격을 유지합니다.',
    '감정선': '감정선이 검지 아래까지 뻗어 있어 다정하고 표현력이 풍부한 성향입니다.',
    '운명선': '운명선이 손목에서 중지까지 곧게 이어져 있어 목표 지향적인 삶을 암시합니다.',
  },
  topicResults: {
    '재물': '재물운이 서서히 상승하는 흐름이며 장기 투자에 유리합니다.',
    '애정': '애정운은 안정적이며 신뢰를 바탕으로 한 관계가 오래 지속됩니다.',
    '직업': '직업운은 창의성을 발휘할 수 있는 분야에서 두각을 나타냅니다.',
    '건강': '건강운은 전반적으로 양호하나 수면 관리에 신경쓰면 좋습니다.',
  },
  summary: '전체적으로 안정과 성장이 함께하는 손금입니다. 꾸준함을 무기로 삼으면 '
      '올해 하반기부터 눈에 띄는 변화가 찾아올 것입니다.',
  createdAt: DateTime(2026, 12, 4),
);

/// 관상 결과 화면 공통 픽스처(손금과 동일한 길이 전략).
FaceResultModel buildFaceResult() => FaceResultModel(
  id: 'face-fixture',
  features: {
    '이마': '이마가 넓고 둥글어 포용력과 리더십을 겸비한 인상입니다. 초년 운세가 '
        '순탄하게 풀리는 형상으로, 윗사람의 도움을 받기 쉬운 상입니다.',
    '눈': '눈매가 또렷하고 안정적이라 신뢰감을 주는 인상입니다.',
    '코': '코가 곧고 콧대가 두둑해 중년 재물운이 좋은 편입니다.',
    '입': '입가에 미소가 자연스러워 대인관계 운이 원만합니다.',
    '턱': '턱선이 부드럽고 균형이 잡혀 있어 말년운이 안정적입니다.',
  },
  topicResults: {
    '재물': '재물운은 중년 이후 크게 트이는 상입니다.',
    '애정': '애정운은 온화하고 배려심 많은 상대를 만날 가능성이 높습니다.',
    '직업': '직업운은 사람을 상대하는 분야에서 빛을 발합니다.',
    '건강': '건강운은 무난하나 소화기 건강에 유의하세요.',
  },
  summary: '전반적으로 균형 잡힌 관상으로, 대인관계와 리더십에서 강점을 보입니다. '
      '꾸준한 노력이 쌓여 중년 이후 큰 결실을 맺는 형상입니다.',
  createdAt: DateTime(2026, 12, 4),
);

/// PalmProvider — 실제 네트워크 Repository를 그대로 주입하되,
/// debugInjectResult(@visibleForTesting)로 성공 상태를 즉시 주입한다.
PalmProvider buildPalmProvider({bool withResult = true}) {
  final provider = PalmProvider(PalmRepository());
  if (withResult) provider.debugInjectResult(buildPalmResult());
  return provider;
}

FaceProvider buildFaceProvider({bool withResult = true}) {
  final provider = FaceProvider(FaceRepository());
  if (withResult) provider.debugInjectResult(buildFaceResult());
  return provider;
}

/// 타로 로딩/인트로 화면용 — TarotProvider는 로딩 상태 그대로 둬도
/// TarotLoadingScreen이 렌더링된다(네비게이션은 4.4초 뒤에만 시도).
TarotProvider buildTarotProvider() => TarotProvider(TarotRepository());

TarotSessionController buildTarotSessionController() =>
    TarotSessionController();

/// 궁합 결과 화면 실측용 — 실제 서버 응답(gr_77, gunghap_result_blank_screen_test.dart
/// 에서 이미 검증된 fixture)을 그대로 재사용한다(새 모킹 금지, 긴 텍스트
/// 필드 일부만 보강해 잘림 재현 가능성을 높인다).
const Map<String, dynamic> kGunghapResultFixture = <String, dynamic>{
  'resultId': 'gr_77',
  'ownerName': null,
  'guestName': '아주 길게 늘려 쓴 상대방 닉네임 테스트용',
  'relationType': 'BI_HWA',
  'relationTypeLabel': '동류동반',
  'relationTypeDesc': '같은 오행으로 결이 비슷해 편안하게 동행하는 관계이며, 서로의 '
      '부족한 부분을 자연스럽게 채워주는 궁합으로 긴 설명 문구가 잘리지 않는지 '
      '확인하기 위해 일부러 길게 작성한 문장입니다.',
  'chemistryScore': 77,
  'grade': '중상',
  'gradeCode': 'B',
  'majorId': 'friend',
  'subName': '친구 궁합',
  'categories': [
    {'categoryId': 'friend', 'grade': '중상', 'gradeCode': 'B'},
  ],
  'unlocked': false,
  'unlockCost': 100,
  'owner': {
    'dayMasterKr': '갑',
    'dayMasterElement': '목',
    'elementCounts': {'목': 2, '화': 0, '토': 3, '금': 0, '수': 3},
  },
  'member': {
    'dayMasterKr': '을',
    'dayMasterElement': '목',
    'elementCounts': {'목': 1, '화': 2, '토': 0, '금': 1, '수': 4},
  },
};

GunghapProvider buildGunghapProvider() {
  final provider = GunghapProvider(GunghapRepository());
  provider.debugSetResult(kGunghapResultFixture);
  return provider;
}

/// wallet_minimal_screen / gunghap_result_screen 공통 — LuckPouchProvider는
/// WalletProvider를 감싸는 형태(실제 lib/ 구조 그대로).
List<SingleChildWidget> commonFortuneProviders() => [
  ChangeNotifierProvider<TextScaleProvider>(create: (_) => TextScaleProvider()),
  ChangeNotifierProvider<WalletProvider>(
    create: (_) => WalletProvider(WalletRepository()),
  ),
  ChangeNotifierProxyProvider<WalletProvider, LuckPouchProvider>(
    create: (ctx) => LuckPouchProvider(ctx.read<WalletProvider>()),
    update: (ctx, wallet, prev) => prev ?? LuckPouchProvider(wallet),
  ),
];

/// wallet_minimal_screen 전용 — WalletProvider/FortuneAdProvider가
/// initState의 postFrameCallback에서 즉시 .load()를 호출하므로(네트워크
/// Repository 그대로 사용, 실패해도 isLoading=false로 안전하게 종료되는
/// 기존 구현) 별도 Fake 없이 실제 Repository를 그대로 둔다.
List<SingleChildWidget> walletMinimalProviders() => [
  ChangeNotifierProvider<WalletProvider>(
    create: (_) => WalletProvider(WalletRepository()),
  ),
  ChangeNotifierProvider<FortuneAdProvider>(
    create: (_) => FortuneAdProvider(FortuneAdRepository()),
  ),
];

/// SharedPreferences 목업 초기화(여러 화면이 내부적으로 참조).
void ensureSharedPreferencesMock() {
  SharedPreferences.setMockInitialValues({});
}
