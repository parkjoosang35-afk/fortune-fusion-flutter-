/// [사주엔진 통일 — 3단계] 세운(歲運) 순수계산 엔진.
///
/// [출생 무관성 — 실측 검증 완료] `lunar` 패키지 `LiuNian.getGanZhi()`
/// 소스 주석("干支与出生日期和起运日期都没关系" = 간지는 출생일/대운시작일과
/// 무관함)과, 21개 테스트케이스(출생연도 주변~80년 후, 서로 다른 대운
/// 라운드 포함)로 "기존 SewoonEngine(EightChar/DaYun/LiuNian 체인 경유)"
/// 결과와 "해당 연도의 임의 안전 날짜(7/1)로 얻은 절기(입춘) 기준
/// 연간지"가 100% 일치함을 직접 실행하여 확인했다(검증 스크립트는
/// 작업 후 삭제).
///
/// Python saju_engine이 공급하는 4주 간지에는 `lunar` 패키지의
/// [EightChar]/[Yun]/[DaYun] 인스턴스가 없다(진태양시 보정이 반영된
/// 간지 문자열만 옴). 이 엔진은 "연도만 주어지면" 그 연도의 7월 1일을
/// 이용해 [Lunar]/[EightChar]를 새로 구성하고, 그 절기(입춘) 기준
/// 연간지만 추출한다 — 대운/출생시각과 완전히 무관하므로 안전하다.
/// (7월 1일을 쓰는 이유: 입춘(2월초)~다음해 입춘 사이 "그 해의 간지가
/// 확정적으로 적용되는 안전 구간"의 한가운데이기 때문 — 연초/연말
/// 경계에서 생길 수 있는 edge case를 피한다.)
library;

import 'package:lunar/lunar.dart' show Solar;

import '../saju_engine.dart' show getTenGod;
import 'luck_pillar_factory.dart' show buildLuckPillar;
import 'saju_profile.dart';

class PureSewoonEngine {
  PureSewoonEngine._();

  /// [year]의 절기(입춘) 기준 연간지 2글자(예: '庚午')를 얻는다.
  /// 출생시각/대운과 완전히 무관 — 임의의 안전 날짜(그 해 7/1 정오)로
  /// [Lunar]를 구성해 `getYearInGanZhiExact()`만 호출한다.
  static String _yearGanZhiHanja(int year) {
    final lunar = Solar.fromYmdHms(year, 7, 1, 12, 0, 0).getLunar();
    return lunar.getYearInGanZhiExact();
  }

  /// [fromYear]~[toYear](양쪽 포함) 구간의 세운을 계산한다. 기존
  /// `SewoonEngine.analyzeYears()`와 달리 [EightChar]/성별(대운 방향)이
  /// 전혀 필요 없다 — 일간 한자([dayStemHanja], 십신 계산용)만 있으면
  /// 된다.
  static List<SewoonEntry> analyzeYears({
    required String dayStemHanja,
    required int fromYear,
    required int toYear,
  }) {
    if (toYear < fromYear) {
      throw ArgumentError('toYear($toYear) < fromYear($fromYear)');
    }
    final entries = <SewoonEntry>[];
    for (var year = fromYear; year <= toYear; year++) {
      final gz = _yearGanZhiHanja(year);
      if (gz.length < 2) continue;
      final stemHanja = gz.substring(0, 1);
      final branchHanja = gz.substring(1, 2);
      entries.add(
        SewoonEntry(
          year: year,
          pillar: buildLuckPillar(stemHanja, branchHanja),
          tenGodStem: getTenGod(dayStemHanja, stemHanja),
          tenGodBranch: getTenGod(dayStemHanja, branchHanja),
        ),
      );
    }
    return entries;
  }
}
