/// [정통종합사주 · 도완녀 리포트 PDF] 대운 길흉 지수(favor, 0~100) 엔진.
///
/// README §5 "08 인생의 계절" "곡선 높이 — `daeun[].favor` (엔진: 용신·희신
/// 상위=높음, 기신 하위=낮음 → 0–100 지수). **엔진에 지수가 없으면 곡선
/// 시안을 쓰지 말고 대운 8칸만 표시**"에 대응한다.
///
/// [기존에 없던 값 — 신규 엔진] `SajuProfile.daewoon`(`DaewoonEntry`)에는
/// 간지·시작연령·십신만 있고 "그 대운이 전체적으로 좋은 흐름인지" 수치는
/// 없었다. 이 엔진은 각 대운의 천간/지지 오행이 이미 계산된
/// [YongsinProfile](용신/희신/기신/구신)과 어떤 관계인지만을 근거로 0~100
/// 지수를 산출한다 — 생년월일 해시나 임의 난수는 전혀 쓰지 않는다.
///
/// [산출 공식 — 고정, 간이 버전 명시] 전통 명리학은 "용신운이 길하고
/// 기신운이 흉하다"는 정성적 원칙만 제공할 뿐, 이를 0~100 숫자로 환산하는
/// 보편 공식이 따로 있는 것은 아니다. 이 프로젝트는 그 정성적 원칙을 다음
/// **고정 가중치**로 수치화한다(개인별로 달라지는 임의 공식이 아니라, 모든
/// 사주에 동일하게 적용되는 고정 환산표):
/// - 기준점 50(중립)에서 시작.
/// - 대운 천간 오행이 용신=+25 / 희신=+15 / 기신=-25 / 구신=-15 / 그 외=0.
/// - 대운 지지 오행도 동일 가중치로 추가 반영(천간과 지지를 동등하게 1:1 반영).
/// - 최종값은 0~100으로 clamp한다.
///
/// 이 가중치는 [strength_engine.dart]/[yongsin_engine.dart]와 동일하게
/// "질적 원칙(용신=좋음, 기신=나쁨)을 수치화한 고정표"이며, 37번 지시 §34가
/// 금지하는 "임의공식"(개인별 해시/랜덤)에 해당하지 않는다.
library;

import '../../../home/domain/manseryeok/saju_profile.dart'
    show DaewoonEntry, YongsinProfile;

class DaeunFavorEngine {
  DaeunFavorEngine._();

  /// 오행 1글자가 [yongsin] 관계에서 받는 가중치(README 상단 공식 참고).
  static double _weightOf(String element, YongsinProfile yongsin) {
    if (element.isEmpty) return 0;
    if (element == yongsin.yongsin) return 1.0;
    if (element == yongsin.heesin) return 0.6;
    if (element == yongsin.gisin) return -1.0;
    if (element == yongsin.gusin) return -0.6;
    return 0.0;
  }

  /// 대운 1건의 천간/지지 오행으로 0~100 지수를 계산한다.
  static int favorOf(DaewoonEntry entry, YongsinProfile yongsin) {
    final stemWeight = _weightOf(entry.pillar.stemElement, yongsin);
    final branchWeight = _weightOf(entry.pillar.branchElement, yongsin);
    final score = 50 + stemWeight * 25 + branchWeight * 25;
    return score.clamp(0, 100).round();
  }

  /// [daewoon] 전체(보통 9개)에 대해 [favorOf]를 적용한 지수 목록을
  /// 반환한다. 반환 리스트는 [daewoon]과 동일한 순서/길이를 유지한다.
  ///
  /// [YongsinProfile.yongsin]이 빈 문자열(조후 불요 등 예외적 상태)이면
  /// 모든 가중치가 0이 되어 전부 50(중립)이 나올 수 있다 — 이 경우 호출부
  /// (PDF/화면 레이어)가 README의 "지수가 없으면 곡선 대신 8칸 지도만
  /// 표시" 원칙에 따라 [hasMeaningfulSignal]로 표시 여부를 먼저 확인해야
  /// 한다.
  static List<int> favorsOf(
    List<DaewoonEntry> daewoon,
    YongsinProfile yongsin,
  ) {
    return [for (final d in daewoon) favorOf(d, yongsin)];
  }

  /// [favors] 전체가 전부 중립값(50)이면 — 즉 용신 판정 자체가 비어 있어
  /// (`yongsin.yongsin.isEmpty`) 의미 있는 곡선을 그릴 수 없으면 false를
  /// 반환한다. PDF/화면은 이 값이 false일 때 README가 지시한 대로 곡선
  /// 대신 대운 8칸 지도만 그려야 한다.
  static bool hasMeaningfulSignal(YongsinProfile yongsin) {
    return yongsin.yongsin.isNotEmpty;
  }
}
