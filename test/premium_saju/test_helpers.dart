// [정통종합사주 · 도완녀 리포트 PDF] 테스트 전용 Pillar/엔진 결과 생성 헬퍼.
//
// 실제 엔진(ManseryeokCoreEngine 등)을 다시 계산하지 않고, 신규 도메인
// 엔진(wealth/career/love/family/health 등)이 입력으로 받는 값 객체만
// 손으로 구성해 단위 테스트를 빠르고 결정론적으로 만든다.
import 'package:flutter_app/features/home/domain/manseryeok/saju_profile.dart';

/// 천간+지지 한자만으로 [Pillar]를 만든다(오행/음양은 고정 조견표에서
/// 조회 — 테스트 가독성을 위해 흔히 쓰는 조합만 지원).
const Map<String, (String, String)> _stemInfo = {
  '甲': ('목', '양'),
  '乙': ('목', '음'),
  '丙': ('화', '양'),
  '丁': ('화', '음'),
  '戊': ('토', '양'),
  '己': ('토', '음'),
  '庚': ('금', '양'),
  '辛': ('금', '음'),
  '壬': ('수', '양'),
  '癸': ('수', '음'),
};
const Map<String, (String, String)> _branchInfo = {
  '子': ('수', '양'),
  '丑': ('토', '음'),
  '寅': ('목', '양'),
  '卯': ('목', '음'),
  '辰': ('토', '양'),
  '巳': ('화', '음'),
  '午': ('화', '양'),
  '未': ('토', '음'),
  '申': ('금', '양'),
  '酉': ('금', '음'),
  '戌': ('토', '양'),
  '亥': ('수', '음'),
};
const Map<String, String> _stemKr = {
  '甲': '갑',
  '乙': '을',
  '丙': '병',
  '丁': '정',
  '戊': '무',
  '己': '기',
  '庚': '경',
  '辛': '신',
  '壬': '임',
  '癸': '계',
};
const Map<String, String> _branchKr = {
  '子': '자',
  '丑': '축',
  '寅': '인',
  '卯': '묘',
  '辰': '진',
  '巳': '사',
  '午': '오',
  '未': '미',
  '申': '신',
  '酉': '유',
  '戌': '술',
  '亥': '해',
};

Pillar testPillar(String stemHanja, String branchHanja) {
  final s = _stemInfo[stemHanja]!;
  final b = _branchInfo[branchHanja]!;
  return Pillar(
    stemHanja: stemHanja,
    branchHanja: branchHanja,
    stemKr: _stemKr[stemHanja]!,
    branchKr: _branchKr[branchHanja]!,
    stemElement: s.$1,
    stemYinYang: s.$2,
    branchElement: b.$1,
    branchYinYang: b.$2,
    jiaZiIndex: 0,
  );
}

DaewoonEntry testDaewoon({
  required int index,
  required int startAge,
  required int startYear,
  required String stemHanja,
  required String branchHanja,
  String tenGodStem = '',
  String tenGodBranch = '',
}) {
  return DaewoonEntry(
    index: index,
    startAge: startAge,
    startYear: startYear,
    pillar: testPillar(stemHanja, branchHanja),
    tenGodStem: tenGodStem,
    tenGodBranch: tenGodBranch,
  );
}

SewoonEntry testSewoon({
  required int year,
  required String stemHanja,
  required String branchHanja,
  String tenGodStem = '',
  String tenGodBranch = '',
}) {
  return SewoonEntry(
    year: year,
    pillar: testPillar(stemHanja, branchHanja),
    tenGodStem: tenGodStem,
    tenGodBranch: tenGodBranch,
  );
}

StrengthProfile testStrength({required String verdict, required double score}) {
  return StrengthProfile(
    verdict: verdict,
    score: score,
    monthOrderScore: 0,
    rootScore: 0,
    supportScore: 0,
    controlScore: 0,
    drainScore: 0,
    detail: const [],
  );
}

YongsinProfile testYongsin({
  String method = '억부',
  required String yongsin,
  String heesin = '',
  String gisin = '',
  String gusin = '',
}) {
  return YongsinProfile(
    method: method,
    yongsin: yongsin,
    heesin: heesin,
    gisin: gisin,
    gusin: gusin,
    reasoning: 'test',
  );
}
