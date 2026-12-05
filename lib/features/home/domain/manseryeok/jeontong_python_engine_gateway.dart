/// [귀인지도 사주엔진 통일 — 3단계, TodoWrite Task 6] Python saju_engine을
/// "유일한 계산처"로 승격시키는 공용 단일 진입점 게이트웨이.
///
/// [설계 원칙 — 재구현 금지 그대로 계승] 이 클래스는 사주를 계산하지
/// 않는다. admin_web이 신설한 공개 API(`POST
/// /api/public/saju-renewal/engine/pillars`, [route.ts] 참고)를 호출해
/// Python `saju_calculator.py`/`saju_facts.py`(절대 변경 금지, admin_web이
/// `getSajuFacts()`로 캐시 포함 호출)가 계산한 "4주 간지(진태양시 보정
/// 반영) + 대운 9개(절기 보정 반영, 소운기 1개 혼입 → 이하 참고)"를 그대로
/// 가져와 Dart [Pillar]/[RawPythonLuckPillar] 타입으로 옮길 뿐이다.
///
/// [HTTP 패턴 재사용] [GuinjiRepository.createMap] 등 기존 Repository와
/// 동일한 통신 패턴(`http.post` + [AuthTokenStore.authHeader] +
/// `jsonDecode` + [ApiResult.ok]/[ApiResult.fail])을 그대로 따른다 — 새로운
/// 통신 규약을 만들지 않는다.
///
/// [두 가지 입력 모드 — admin_web route.ts와 1:1 대응]
/// - [fetchFromProfile]: 모드 A(로그인 프로필 기반). 홈 화면 교차검증,
///   귀인지도/궁합지도에서 "나"의 사주처럼 이미 로그인된 사용자의 저장된
///   생년월일시를 그대로 쓰는 소비처가 사용한다.
/// - [fetchFromInput]: 모드 B(화면 직접 입력, 로그인 불필요). 귀인지도
///   참여 폼(초대받은 지인이 직접 입력), 정통사주 리뉴얼 입력 화면의
///   실시간 미리보기처럼 로그인 여부와 무관하게 화면에서 바로 입력받은
///   생년월일시를 서버에 넘기는 소비처가 사용한다.
///
/// [반환값 — JeontongPythonPillars] 4주 Pillar(시주는 출생시각 모름이면
/// null) + 일간 한자 + 성별 + 원본 대운 리스트([RawPythonLuckPillar],
/// 소운기 포함 최대 9건)를 담는다. 이 값을 그대로
/// [mapPythonLuckPillarsToDaewoon]에 넘기면 9개 [DaewoonEntry]를 얻을 수
/// 있고(9번째 대운 보완 로직 포함), 4주 Pillar는
/// [TwelveStagesEngine.analyzeFromPillars]/[PureSewoonEngine.analyzeYears]/
/// [PureWolwoonEngine.analyzeYear] 등 기존 검증된 순수함수 엔진들의
/// 입력으로 그대로 재사용된다(Task 7에서 소비) — "엔진 재구현"이 아니라
/// "입력 공급처만 Python으로 교체"하는 것이 이 게이트웨이의 유일한 책임.
library;

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../../core/api/api_result.dart';
import '../../../../core/auth/auth_token_store.dart';
import '../../../../core/config/env_config.dart';
import 'luck_pillar_factory.dart' show buildLuckPillar;
import 'python_luck_pillar_mapper.dart' show RawPythonLuckPillar;
import 'saju_profile.dart' show Pillar;

/// admin_web `engine/pillars` 성공 응답(`data` 필드)을 그대로 옮긴 결과.
class JeontongPythonPillars {
  const JeontongPythonPillars({
    required this.yearPillar,
    required this.monthPillar,
    required this.dayPillar,
    this.hourPillar,
    required this.dayStemHanja,
    required this.gender,
    required this.rawLuckPillars,
  });

  final Pillar yearPillar;
  final Pillar monthPillar;
  final Pillar dayPillar;

  /// 출생시각을 모르면(`birthTimeUnknown`/엔진이 시주 미계산) null.
  final Pillar? hourPillar;

  /// 일간(日干) 한자 — 십신 계산 기준(`day_master.gan`).
  final String dayStemHanja;

  /// 'male' | 'female'.
  final String gender;

  /// Python이 공급한 원본 대운 리스트(소운기 1개 + 대운 8개, 최대 9건).
  /// [mapPythonLuckPillarsToDaewoon]에 그대로 전달한다.
  final List<RawPythonLuckPillar> rawLuckPillars;
}

/// [DefaultJeontongPythonEngineGateway]의 추상 인터페이스 — 오케스트레이터/
/// 테스트가 구체 HTTP 구현에 직접 묶이지 않도록 분리한다
/// ([DoorEngineGateway]와 동일한 선례).
abstract class JeontongPythonEngineGateway {
  /// 모드 A(로그인 프로필 기반) — 바디 없이 호출하면 admin_web이 로그인
  /// 사용자의 UserProfile에서 생년월일시를 조회한다. 로그인되어 있지
  /// 않으면 `LOGIN_REQUIRED`(401) 에러로 실패한다.
  Future<ApiResult<JeontongPythonPillars>> fetchFromProfile();

  /// 모드 B(화면 직접 입력, 로그인 불필요).
  Future<ApiResult<JeontongPythonPillars>> fetchFromInput({
    required String birthDate, // 'YYYY-MM-DD'
    String? birthTime, // 'HH:mm' | null(시간모름)
    required String gender, // 'male' | 'female'
    bool isLunar = false,
    bool isLeapMonth = false,
  });
}

/// [JeontongPythonEngineGateway]의 실사용 구현체.
class DefaultJeontongPythonEngineGateway
    implements JeontongPythonEngineGateway {
  const DefaultJeontongPythonEngineGateway();

  static Uri get _uri => Uri.parse(
    '${EnvConfig.adminApiBaseUrl}/api/public/saju-renewal/engine/pillars',
  );

  @override
  Future<ApiResult<JeontongPythonPillars>> fetchFromProfile() {
    return _post(const {});
  }

  @override
  Future<ApiResult<JeontongPythonPillars>> fetchFromInput({
    required String birthDate,
    String? birthTime,
    required String gender,
    bool isLunar = false,
    bool isLeapMonth = false,
  }) {
    return _post({
      'birth_date': birthDate,
      'birth_time': birthTime,
      'gender': gender,
      'is_lunar': isLunar,
      'is_leap_month': isLeapMonth,
    });
  }

  Future<ApiResult<JeontongPythonPillars>> _post(
    Map<String, dynamic> body,
  ) async {
    final uri = _uri;
    debugPrint('[JeontongPythonEngineGateway] [_post] 요청 -> $uri');

    try {
      final authHeader = await AuthTokenStore.authHeader();
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json', ...authHeader},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400 || decoded['success'] != true) {
        final error =
            decoded['error'] as String? ?? '사주 계산 결과를 가져오지 못했습니다.';
        debugPrint('[JeontongPythonEngineGateway] [_post] 실패 -> $error');
        return ApiResult.fail(error, code: decoded['code'] as String?);
      }

      final data = decoded['data'] as Map<String, dynamic>;
      final parsed = _parse(data);
      if (parsed == null) {
        debugPrint(
          '[JeontongPythonEngineGateway] [_post] 응답 형식 이상 -> $data',
        );
        return ApiResult.fail('사주 계산 결과 형식이 올바르지 않습니다.');
      }
      return ApiResult.ok(parsed);
    } catch (e) {
      debugPrint('[JeontongPythonEngineGateway] [_post] 예외 -> $e');
      return ApiResult.fail('사주 계산 중 오류가 발생했습니다: $e');
    }
  }

  JeontongPythonPillars? _parse(Map<String, dynamic> data) {
    final pillars = data['pillars'] as Map<String, dynamic>?;
    final dayMaster = data['day_master'] as Map<String, dynamic>?;
    final gender = data['gender'] as String?;
    if (pillars == null || dayMaster == null || gender == null) return null;

    final yearPillar = _buildPillarFromJson(
      pillars['year'] as Map<String, dynamic>?,
    );
    final monthPillar = _buildPillarFromJson(
      pillars['month'] as Map<String, dynamic>?,
    );
    final dayPillar = _buildPillarFromJson(
      pillars['day'] as Map<String, dynamic>?,
    );
    final hourPillar = _buildPillarFromJson(
      pillars['hour'] as Map<String, dynamic>?,
    );
    if (yearPillar == null || monthPillar == null || dayPillar == null) {
      return null;
    }

    final dayStemHanja = dayMaster['gan'] as String?;
    if (dayStemHanja == null || dayStemHanja.isEmpty) return null;

    final luckRaw = (data['luck_pillars'] as List<dynamic>?) ?? const [];
    final rawLuckPillars = luckRaw
        .map((e) => RawPythonLuckPillar.fromJson(e as Map<String, dynamic>))
        .toList();

    return JeontongPythonPillars(
      yearPillar: yearPillar,
      monthPillar: monthPillar,
      dayPillar: dayPillar,
      hourPillar: hourPillar,
      dayStemHanja: dayStemHanja,
      gender: gender,
      rawLuckPillars: rawLuckPillars,
    );
  }

  /// `{"gan":"庚","zhi":"午",...}` 형태의 JSON 1건을 [Pillar]로 변환한다.
  /// gan/zhi 중 하나라도 없거나 빈 문자열이면(시주 미계산 등) null.
  Pillar? _buildPillarFromJson(Map<String, dynamic>? json) {
    if (json == null) return null;
    final gan = json['gan'] as String?;
    final zhi = json['zhi'] as String?;
    if (gan == null || zhi == null || gan.isEmpty || zhi.isEmpty) return null;
    return buildLuckPillar(gan, zhi);
  }
}
