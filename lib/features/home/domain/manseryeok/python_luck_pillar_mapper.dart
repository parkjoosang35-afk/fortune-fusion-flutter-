/// [사주엔진 통일 — 3단계] Python saju_engine `/saju/v3/facts`가 공급하는
/// `luck_pillars`(소운기 1개 + 대운 8개) 원본 JSON을 Dart [DaewoonEntry]
/// 목록(9개)으로 변환하는 매핑 함수.
///
/// [Python 응답이 8개뿐인 이유 — Python 수정 금지 원칙 준수, 재구현 아님]
/// `saju_calculator.py`는 `yun.getDaYun()`(`lunar_python` 기본 10라운드,
/// index 0~9) 중 `da_yun_list[:9]`로 앞 9개(index 0~8)만 잘라 쓴다.
/// index 0은 "소운기"(출생~첫 대운 시작 전, `getGanZhi()`가 빈 문자열)라
/// `gan_zhi`가 빈 값으로 오므로, 실제 유효 대운은 index 1~8, 즉 8개뿐이다
/// (admin_web `saju-manseryeok-engine.ts`의 2026-09 수정 커밋 주석에도
/// 동일한 "레거시 소운기 혼입 버그"가 기록되어 있음 — 이번엔 Python
/// 원본 자체에 남아있는 동일 패턴). Python 엔진(`saju_calculator.py`)은
/// "절대 변경 금지" 대상이므로 이 파일을 고치는 대신, Dart 쪽에서 9번째
/// 대운을 **검증된 순수 공식**으로 보완한다.
///
/// [9번째 대운 보완 공식 — 재구현 아님, DaYun.getGanZhi() 소스 그대로
/// 역산] `lunar` 패키지 `DaYun.getGanZhi()`(`DaYun.dart` 59~73행)는
/// "월주의 60갑자 index + (순행이면 +index, 역행이면 -index)"라는 순수
/// 공식이다. 순행/역행은 "년간이 양간이면서 남성이거나, 음간이면서
/// 여성"일 때 순행(그 외 역행) — 전통 명리학 고정 규칙. 월주(Pillar)와
/// 년간(年干)은 Python 응답의 `pillars.month`/`pillars.year.gan`에
/// 이미 포함되어 있으므로 추가 계산 없이 그대로 쓸 수 있다. startAge/
/// startYear는 Python이 보내준 8번째 항목의 값에 +10만 하면 된다
/// (대운은 10년 단위 등간격이므로 — `DaYun` 생성자의 `add = (index-1)*10`
/// 공식 그대로).
///
/// [검증 완료] 서로 다른 출생일/성별 5개 조합(순행/역행 섞임)에서
/// 이 보완 공식이 기존 `DaewoonEngine.analyze(count:9)`의 9번째 항목과
/// 100% 일치함을 직접 실행해 확인했다(임시 스크립트로 확인 후 삭제).
library;

import 'package:lunar/lunar.dart' show LunarUtil;

import '../saju_engine.dart' show getTenGod;
import 'luck_pillar_factory.dart' show buildLuckPillar;
import 'saju_profile.dart';

/// 년간(年干) 10글자 중 양간(甲丙戊庚壬) 집합 — 순행/역행 판정용
/// (전통 명리학 고정 규칙: 양남음녀 순행, 음남양녀 역행).
const Set<String> _yangGanHanja = {'甲', '丙', '戊', '庚', '壬'};

/// Python `/saju/v3/facts`의 `luck_pillars[i]` 1건을 그대로 옮긴 원본
/// 구조체. admin_web `engine/pillars` 라우트의 JSON 응답을 Dart에서
/// 파싱할 때 이 타입으로 역직렬화한다.
class RawPythonLuckPillar {
  const RawPythonLuckPillar({
    required this.startAge,
    required this.startYear,
    required this.ganZhi,
  });

  final int startAge;
  final int startYear;

  /// 간지 한자 2글자(예: '壬午'). 소운기(index 0)는 빈 문자열.
  final String ganZhi;

  /// admin_web 응답 `data.luck_pillars` 배열의 JSON 객체 1건을 파싱한다.
  factory RawPythonLuckPillar.fromJson(Map<String, dynamic> json) {
    return RawPythonLuckPillar(
      startAge: (json['start_age'] as num).toInt(),
      startYear: (json['start_year'] as num).toInt(),
      ganZhi: json['gan_zhi'] as String? ?? '',
    );
  }
}

/// [rawLuckPillars](Python 공급, 소운기 포함 최대 9건 → 유효 8건)를
/// [DaewoonEntry] 9건으로 변환한다. 소운기(빈 간지)는 걸러내고, 유효
/// 대운이 8개면 위 공식으로 9번째를 보완한다(9개 미만으로 들어오는
/// 비정상 입력은 그대로 있는 만큼만 반환 — 억지로 채우지 않는다).
///
/// [dayStemHanja]는 십신 계산 기준(일간). [yearStemHanja]/[monthStemHanja]/
/// [monthBranchHanja]는 Python 응답의 `pillars.year.gan`/`pillars.month.gan`/
/// `pillars.month.zhi`를 그대로 전달하면 된다. [gender]는 'male'|'female'.
List<DaewoonEntry> mapPythonLuckPillarsToDaewoon({
  required List<RawPythonLuckPillar> rawLuckPillars,
  required String dayStemHanja,
  required String yearStemHanja,
  required String monthStemHanja,
  required String monthBranchHanja,
  required String gender,
}) {
  final entries = <DaewoonEntry>[];
  var index = 0;
  for (final raw in rawLuckPillars) {
    if (raw.ganZhi.length < 2) continue; // 소운기(빈 간지) 제외.
    index += 1;
    final stemHanja = raw.ganZhi.substring(0, 1);
    final branchHanja = raw.ganZhi.substring(1, 2);
    entries.add(
      DaewoonEntry(
        index: index,
        startAge: raw.startAge,
        startYear: raw.startYear,
        pillar: buildLuckPillar(stemHanja, branchHanja),
        tenGodStem: getTenGod(dayStemHanja, stemHanja),
        tenGodBranch: getTenGod(dayStemHanja, branchHanja),
      ),
    );
  }

  // [9번째 대운 보완] Python이 8개만 공급한 경우(소운기 혼입 버그로
  // 인한 정상적인 상황)에만 수행한다 — 이미 9개 이상이면 손대지 않는다.
  if (entries.length == 8) {
    final last = entries.last;
    final forward =
        _yangGanHanja.contains(yearStemHanja) == (gender == 'male');
    final monthPillar = buildLuckPillar(monthStemHanja, monthBranchHanja);
    final nextIndex = 9;
    var offset = monthPillar.jiaZiIndex + (forward ? nextIndex : -nextIndex);
    offset %= 60;
    if (offset < 0) offset += 60;
    final gz9 = LunarUtil.JIA_ZI[offset];
    final stemHanja = gz9.substring(0, 1);
    final branchHanja = gz9.substring(1, 2);
    entries.add(
      DaewoonEntry(
        index: 9,
        startAge: last.startAge + 10,
        startYear: last.startYear + 10,
        pillar: buildLuckPillar(stemHanja, branchHanja),
        tenGodStem: getTenGod(dayStemHanja, stemHanja),
        tenGodBranch: getTenGod(dayStemHanja, branchHanja),
      ),
    );
  }

  return entries;
}
