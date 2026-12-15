/// [정통종합사주 · 도완녀 리포트 PDF] 오행별 고정 사전 — README §5-1.
///
/// 디자인 핸드오프 `README.md` §5-1 "원소별 고정 사전(용신/일간 기준으로
/// 자동 선택)"을 그대로 코드화한다. 색/방향/숫자/음식 예/일간 상징은 전통
/// 명리학에서 오행별로 통용되는 **보편 고정 대응표**이며, 개인별로 달라지는
/// 값이 아니다(사람마다 달라지는 것은 "어떤 오행을 쓸지"를 결정하는
/// 용신/희신 판정뿐 — [YongsinProfile] 참고).
///
/// [절대 원칙] 이 파일 자체는 어떤 개인화 로직도 담지 않는다 — 오행
/// 하나를 key로 받아 고정된 표를 그대로 반환하는 순수 조회 테이블이다.
library;

import 'package:flutter/material.dart';

import '../../../home/domain/saju_engine.dart' show ganImage;

/// 오행 1종에 대한 README §5-1 한 행(row) 전체.
class ElementDictionaryEntry {
  const ElementDictionaryEntry({
    required this.element,
    required this.colorNames,
    required this.swatchColors,
    required this.direction,
    required this.numbers,
    required this.foodSummary,
    required this.daymasterSymbols,
    required this.snack,
    required this.tea,
    required this.spice,
    required this.habit,
    required this.industries,
  });

  /// '목' | '화' | '토' | '금' | '수'.
  final String element;

  /// README 표의 "색" 칸 원문(예: "초록·청록").
  final String colorNames;

  /// 처방전 인포그래픽의 색 스와치 2개(README는 색 이름만 정의 — 실제 표시용
  /// hex 2개는 이 프로젝트에서 `infographics.js` 샘플(화 원소 `#C2553F`/
  /// `#E08A3C`)과 어울리도록 추가 지정한 고정값이다. 오행마다 2개씩
  /// 고정이며 개인별로 달라지지 않는다).
  final List<Color> swatchColors;

  /// README 표의 "방향" 칸(예: "동").
  final String direction;

  /// README 표의 "숫자" 칸(예: [3, 8]).
  final List<int> numbers;

  /// README 표의 "음식 예" 칸 원문(예: "신맛, 푸른 채소").
  final String foodSummary;

  /// README 표의 "일간 상징" 칸 중 대표 1개(양간 기준) — 실제 그림은
  /// `ganImage`(10종)와 1:1 대응한다(목=甲, 화=丙, 토=戊, 금=庚, 수=壬).
  final String daymasterSymbols;

  /// 07 몸 이야기 "식탁 카드 4개" 중 간식 칸.
  final String snack;

  /// 07 몸 이야기 "식탁 카드 4개" 중 차 칸.
  final String tea;

  /// 07 몸 이야기 "식탁 카드 4개" 중 양념 칸.
  final String spice;

  /// 07 몸 이야기 "식탁 카드 4개" 중 습관 칸.
  final String habit;

  /// 05 일 이야기 "업종 태그" — 이 오행이 기본/보완 산업으로 선택됐을 때
  /// 보여줄 업종 4개(README 예시 "부동산·농식품·건설·컨설팅"=토,
  /// "콘텐츠·식음료·광고·에너지"=화와 같은 형태의 고정 사전).
  final List<String> industries;
}

/// 오행 → [ElementDictionaryEntry] 고정 사전(README §5-1 전체).
const Map<String, ElementDictionaryEntry> kElementDictionary = {
  '목': ElementDictionaryEntry(
    element: '목',
    colorNames: '초록·청록',
    swatchColors: [Color(0xFF3E7D52), Color(0xFF2F9E8F)],
    direction: '동',
    numbers: [3, 8],
    foodSummary: '신맛, 푸른 채소',
    daymasterSymbols: '큰 나무 / 풀꽃',
    snack: '푸른 과일(키위 등)',
    tea: '녹차 · 박하차',
    spice: '식초 한 방울',
    habit: '아침 스트레칭 · 가벼운 산책',
    industries: ['교육 · 출판', '섬유 · 패션', '목재 · 가구', '디자인'],
  ),
  '화': ElementDictionaryEntry(
    element: '화',
    colorNames: '빨강·주황',
    swatchColors: [Color(0xFFC2553F), Color(0xFFE08A3C)],
    direction: '남·남동',
    numbers: [2, 7],
    foodSummary: '쓴맛, 토마토·붉은 과일',
    daymasterSymbols: '태양 / 촛불',
    snack: '토마토 · 붉은 과일',
    tea: '커피 · 따뜻한 차',
    spice: '고추(부담 없는 범위)',
    habit: '규칙적인 식사 · 바깥 활동',
    industries: ['콘텐츠 · 미디어', '식음료', '광고 · 엔터', '에너지 · 전기'],
  ),
  '토': ElementDictionaryEntry(
    element: '토',
    colorNames: '노랑·황토',
    swatchColors: [Color(0xFFC9A227), Color(0xFFB3822E)],
    direction: '중앙',
    numbers: [5, 10],
    foodSummary: '단맛, 곡물',
    daymasterSymbols: '우뚝 선 산 / 들판',
    snack: '호박 · 고구마',
    tea: '둥글레차 · 결명자차',
    spice: '된장류 양념',
    habit: '규칙적인 식사 시간 지키기',
    industries: ['부동산', '농식품', '건설', '컨설팅'],
  ),
  '금': ElementDictionaryEntry(
    element: '금',
    colorNames: '흰색·금색',
    swatchColors: [Color(0xFFCFCFC4), Color(0xFFD4AF37)],
    direction: '서',
    numbers: [4, 9],
    foodSummary: '매운맛, 흰 음식',
    daymasterSymbols: '바위 / 보석',
    snack: '배 · 무',
    tea: '생강차',
    spice: '마늘',
    habit: '깊게 숨 쉬는 호흡 운동',
    industries: ['금융', '기계 · 자동차', '보석 · 귀금속', '법률 · 심사'],
  ),
  '수': ElementDictionaryEntry(
    element: '수',
    colorNames: '검정·남색',
    swatchColors: [Color(0xFF1C1F2B), Color(0xFF30415C)],
    direction: '북',
    numbers: [1, 6],
    foodSummary: '짠맛, 해조류',
    daymasterSymbols: '큰 바다 / 이슬비',
    snack: '미역 · 김',
    tea: '보리차 · 결명자차',
    spice: '소금은 적당히',
    habit: '물 충분히 마시기 · 숙면',
    industries: ['무역 · 물류', '서비스업', '관광 · 숙박', '수산 · 식품'],
  ),
};

/// 오행 1글자 → 대표 일간 한자(양간) — [ganImage]에서 일간 상징 그림 설명을
/// 그대로 가져오기 위한 매핑(목=甲, 화=丙, 토=戊, 금=庚, 수=壬).
const Map<String, String> kElementToYangDayStem = {
  '목': '甲',
  '화': '丙',
  '토': '戊',
  '금': '庚',
  '수': '壬',
};

/// [elementKr] 오행(목/화/토/금/수)에 대응하는 대표 일간 상징 설명을
/// [ganImage](10종 전체)에서 조회한다. 빈 문자열/알 수 없는 오행이면
/// null을 반환한다(README §2-① "값이 없으면 숨긴다" 원칙 준수용).
String? daymasterImageOfElement(String elementKr) {
  final stem = kElementToYangDayStem[elementKr];
  if (stem == null) return null;
  return ganImage[stem];
}

/// 10개 일간(갑~계) 전체 → 일간 상징 설명. [ganImage]를 그대로 노출한다
/// (일간 상징 일러스트 10종 자산 경로와 매칭할 때 사용).
const Map<String, String> kDayStemImage = ganImage;
