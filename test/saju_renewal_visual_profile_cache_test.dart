import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/core/api/api_result.dart';
import 'package:flutter_app/features/auth/domain/user_model.dart';
import 'package:flutter_app/features/home/domain/manseryeok/jeontong_python_engine_gateway.dart';
import 'package:flutter_app/features/home/domain/manseryeok/luck_pillar_factory.dart'
    show buildLuckPillar;
import 'package:flutter_app/features/home/domain/manseryeok/python_luck_pillar_mapper.dart'
    show RawPythonLuckPillar;
import 'package:flutter_app/features/saju_renewal/data/saju_renewal_api.dart';
import 'package:flutter_app/features/saju_renewal/state/saju_renewal_provider.dart';

/// [Task 10 항목3 검증] "앱에서 동일한 사주를 화면 이동 때마다 반복 계산하는
/// 부분은 기존 계산 로직을 변경하지 않고, 한 번 계산한 결과를 재사용하도록
/// 개선해 주세요."
///
/// [검증 범위 — 계산 로직 불변성] 이 테스트는 [SajuVisualAdapter.build]가
/// 계산한 "값"이 몇 번을 다시 계산해도 동일함을 전제로, 03→04→05→07에
/// 해당하는 각 화면이 실제로 호출하는 진입점
/// [SajuRenewalProvider.visualProfileFor]가
/// 1) 동일 출생정보로는 매번 **동일한 객체 인스턴스**(=캐시 히트, 재계산
///    없음)를 돌려주고,
/// 2) 출생정보가 달라지면 **새로 계산**하며,
/// 3) 로그아웃/새 분석 시작 시 캐시가 무효화됨을 보증한다.
///
/// [계산 로직 자체는 테스트하지 않음] 8글자/오행 등 실제 계산값의 정확성은
/// `jeontong_eighty_golden_test.dart` 등 기존 골든 테스트와 이번 교차검증
/// 테스트(`saju_cross_engine_validation_test.dart`)의 책임이다. 이 파일은
/// 오직 "몇 번 계산하는가"(호출 횟수/캐싱)만 검증한다.
///
/// [사주엔진 통일 — 3단계, Task 12c 회귀수정] [SajuRenewalProvider
/// .visualProfileFor]가 로컬 PHASE1~4 직접 계산 대신 Python saju_engine
/// (admin_web `engine/pillars` 경유, [JeontongPythonEngineGateway])을
/// 유일한 계산처로 쓰도록 바뀌며 **동기 → 비동기**(`Future<SajuVisualProfile?>`)
/// 로 전환되었다. 순수 `test()`(바인딩 미초기화) 환경에서는 실제 HTTP
/// 호출이 불가능하므로(`Binding has not yet been initialized`),
/// [door_engine_gateway_dedup_test.dart]와 동일한 패턴으로 admin_web이
/// 실제로 반환한 값을 그대로 고정한 [_FixedJeontongPythonEngineGateway]
/// Fake를 주입해 네트워크 없이 검증한다 — 계산 로직 자체는 건드리지
/// 않는다(Fake는 "이미 검증된 실제 서버 응답값"을 재생할 뿐).
void main() {
  UserModel user({
    String birthDate = '1990-05-15',
    String? birthTime = '14:30',
    bool isLunar = false,
    bool birthTimeUnknown = false,
    String gender = 'male',
  }) => UserModel(
    id: 'u1',
    nickname: '테스트',
    birthDate: birthDate,
    birthTime: birthTime,
    isLunar: isLunar,
    birthTimeUnknown: birthTimeUnknown,
    gender: gender,
    grade: 'normal',
  );

  SajuRenewalProvider provider() => SajuRenewalProvider(
    SajuRenewalApi(),
    jeontongGateway: const _FixedJeontongPythonEngineGateway(),
  );

  test('동일 출생정보로 반복 호출해도 계산은 1회만 수행되고(동일 인스턴스 '
      '재사용) 02~07 화면이 받는 값은 모두 같다', () async {
    final p = provider();
    final u = user();

    final p1 = await p.visualProfileFor(u); // 화면③(계산중) 상당
    final p2 = await p.visualProfileFor(u); // 화면④(분석완료) 상당
    final p3 = await p.visualProfileFor(u); // 화면⑤(미리보기) 상당
    final p4 = await p.visualProfileFor(u); // 화면⑦(상세) 상당

    expect(p1, isNotNull);
    // [핵심 검증] 4번의 호출이 모두 "같은 객체"를 반환해야만 실제로
    // 재계산이 일어나지 않았다고 확신할 수 있다(값만 같고 매번 새
    // 객체라면 재계산이 일어난 것 — identical()로 엄격히 검증).
    expect(identical(p1, p2), isTrue, reason: '04 화면 진입 시 재계산되면 안 됨');
    expect(identical(p1, p3), isTrue, reason: '05 화면 진입 시 재계산되면 안 됨');
    expect(identical(p1, p4), isTrue, reason: '07 화면 진입 시 재계산되면 안 됨');
  });

  test(
    '[중복 네트워크 요청 방지] 같은 출생정보로 거의 동시에(await 없이) '
    '여러 화면이 진입해도 Python 엔진은 1회만 호출된다(진행 중인 Future '
    '공유 — pending cache)',
    () async {
      final gateway = _CountingJeontongPythonEngineGateway();
      final p = SajuRenewalProvider(SajuRenewalApi(), jeontongGateway: gateway);
      final u = user();

      // await 없이 동시에 4번 호출(02/03/04/05 화면이 거의 동시에
      // initState()를 실행하는 상황을 재현).
      final futures = [
        p.visualProfileFor(u),
        p.visualProfileFor(u),
        p.visualProfileFor(u),
        p.visualProfileFor(u),
      ];
      final results = await Future.wait(futures);

      expect(results.every((r) => r != null), isTrue);
      expect(identical(results[0], results[1]), isTrue);
      expect(identical(results[0], results[2]), isTrue);
      expect(identical(results[0], results[3]), isTrue);
      expect(
        gateway.fetchFromInputCallCount,
        1,
        reason: '동시 진입 4회가 네트워크 요청 4번으로 이어지면 안 된다.',
      );
    },
  );

  test(
    '[사주엔진 통일 — Task 12c] Provider가 반환한 값이 Python 게이트웨이가 '
    '돌려준 4주 간지를 그대로 반영한다(계산 로직이 아니라 배선만 검증)',
    () async {
      final p = provider();
      final u = user(); // 1990-05-15 14:30 male

      final result = await p.visualProfileFor(u);

      expect(result, isNotNull);
      // admin_web 실제 응답(curl로 확인, 2026-엔진연결 작업 고정값):
      // 년庚午 월辛巳 일庚辰 시癸未.
      final hanja = result!.pillars
          .map((pillar) => '${pillar?.stemHanja}${pillar?.branchHanja}')
          .toList();
      expect(hanja, contains('庚午'));
      expect(hanja, contains('辛巳'));
      expect(hanja, contains('庚辰'));
      expect(hanja, contains('癸未'));
    },
  );

  test('출생정보(생년월일)가 달라지면 캐시를 쓰지 않고 다시 계산한다', () async {
    final p = provider();
    final p1 = await p.visualProfileFor(user(birthDate: '1990-05-15'));
    final p2 = await p.visualProfileFor(user(birthDate: '1985-01-01'));

    expect(p1, isNotNull);
    expect(p2, isNotNull);
    expect(identical(p1, p2), isFalse);
    // 실제로 다른 날짜이므로 일주(day pillar) 간지 조합 전체가 달라야
    // 한다(천간만 보면 우연히 같은 글자가 나올 수 있어 지지까지 함께
    // 비교한다 — 생년월일이 다른데 결과가 완전히 같다면 캐시 키 설계
    // 결함).
    final day1 = '${p1!.pillars[1]?.stemHanja}${p1.pillars[1]?.branchHanja}';
    final day2 = '${p2!.pillars[1]?.stemHanja}${p2.pillars[1]?.branchHanja}';
    expect(day1, isNot(day2));
  });

  test('출생시간이 다르면(시주에 영향) 캐시를 쓰지 않고 다시 계산한다', () async {
    final p = provider();
    final p1 = await p.visualProfileFor(user(birthTime: '02:00'));
    final p2 = await p.visualProfileFor(user(birthTime: '14:30'));

    expect(identical(p1, p2), isFalse);
  });

  test('clearOnLogout() 호출 후에는 캐시가 무효화되어 다시 계산한다(계정 '
      '격리 — 사용자A의 계산 결과가 사용자B에게 재사용되면 안 됨)', () async {
    final p = provider();
    final u = user();
    final p1 = await p.visualProfileFor(u);
    p.clearOnLogout();
    final p2 = await p.visualProfileFor(u);

    expect(identical(p1, p2), isFalse);
  });

  test('startNewAnalysis() 호출 후에는 캐시가 무효화되어 다시 계산한다('
      '출생정보를 다시 입력하는 흐름이므로 이전 값이 남아있으면 안 됨)', () async {
    final p = provider();
    final u = user();
    final p1 = await p.visualProfileFor(u);
    p.startNewAnalysis();
    final p2 = await p.visualProfileFor(u);

    expect(identical(p1, p2), isFalse);
  });

  test('출생정보가 없는 사용자는 null을 반환하고 예외를 던지지 않는다', () async {
    final p = provider();
    final u = UserModel(
      id: 'u2',
      nickname: '정보없음',
      birthDate: null,
      grade: 'normal',
    );
    expect(await p.visualProfileFor(u), isNull);
    expect(await p.visualProfileFor(null), isNull);
  });
}

/// [1990-05-15, 14:00] admin_web `engine/pillars` 실제 응답(curl로 직접
/// 확인, 재계산 아님) — 년庚午 월辛巳 일庚辰 시癸未, 대운 9개.
JeontongPythonPillars _pillars19900515_14() => JeontongPythonPillars(
  yearPillar: buildLuckPillar('庚', '午'),
  monthPillar: buildLuckPillar('辛', '巳'),
  dayPillar: buildLuckPillar('庚', '辰'),
  hourPillar: buildLuckPillar('癸', '未'),
  dayStemHanja: '庚',
  gender: 'male',
  rawLuckPillars: const [
    RawPythonLuckPillar(startAge: 1, startYear: 1990, ganZhi: ''),
    RawPythonLuckPillar(startAge: 8, startYear: 1997, ganZhi: '壬午'),
    RawPythonLuckPillar(startAge: 18, startYear: 2007, ganZhi: '癸未'),
    RawPythonLuckPillar(startAge: 28, startYear: 2017, ganZhi: '甲申'),
    RawPythonLuckPillar(startAge: 38, startYear: 2027, ganZhi: '乙酉'),
    RawPythonLuckPillar(startAge: 48, startYear: 2037, ganZhi: '丙戌'),
    RawPythonLuckPillar(startAge: 58, startYear: 2047, ganZhi: '丁亥'),
    RawPythonLuckPillar(startAge: 68, startYear: 2057, ganZhi: '戊子'),
    RawPythonLuckPillar(startAge: 78, startYear: 2067, ganZhi: '己丑'),
  ],
);

/// [1990-05-15, 02:00] 위와 생년월일 동일, 시간만 달라 시주만 다르다
/// (丁丑) — 대운은 생년월일 기준이라 동일하게 유지됨(curl로 확인).
JeontongPythonPillars _pillars19900515_02() => JeontongPythonPillars(
  yearPillar: buildLuckPillar('庚', '午'),
  monthPillar: buildLuckPillar('辛', '巳'),
  dayPillar: buildLuckPillar('庚', '辰'),
  hourPillar: buildLuckPillar('丁', '丑'),
  dayStemHanja: '庚',
  gender: 'male',
  rawLuckPillars: _pillars19900515_14().rawLuckPillars,
);

/// [1985-01-01, 14:00] admin_web 실제 응답(curl로 직접 확인) — 년甲子
/// 월丙子 일庚子 시癸未, 대운 9개.
JeontongPythonPillars _pillars19850101_14() => JeontongPythonPillars(
  yearPillar: buildLuckPillar('甲', '子'),
  monthPillar: buildLuckPillar('丙', '子'),
  dayPillar: buildLuckPillar('庚', '子'),
  hourPillar: buildLuckPillar('癸', '未'),
  dayStemHanja: '庚',
  gender: 'male',
  rawLuckPillars: const [
    RawPythonLuckPillar(startAge: 1, startYear: 1985, ganZhi: ''),
    RawPythonLuckPillar(startAge: 2, startYear: 1986, ganZhi: '丁丑'),
    RawPythonLuckPillar(startAge: 12, startYear: 1996, ganZhi: '戊寅'),
    RawPythonLuckPillar(startAge: 22, startYear: 2006, ganZhi: '己卯'),
    RawPythonLuckPillar(startAge: 32, startYear: 2016, ganZhi: '庚辰'),
    RawPythonLuckPillar(startAge: 42, startYear: 2026, ganZhi: '辛巳'),
    RawPythonLuckPillar(startAge: 52, startYear: 2036, ganZhi: '壬午'),
    RawPythonLuckPillar(startAge: 62, startYear: 2046, ganZhi: '癸未'),
    RawPythonLuckPillar(startAge: 72, startYear: 2056, ganZhi: '甲申'),
  ],
);

/// [네트워크 없는 Fake] 이 테스트 파일이 쓰는 3가지 생년월일시 조합에
/// 대해 admin_web `engine/pillars`의 실제 응답을 고정 재생한다. 그 외
/// 입력은 테스트 설계 범위를 벗어난 것이므로 명시적으로 실패시킨다
/// (조용한 폴백 금지 원칙 — [door_engine_gateway_dedup_test.dart]와
/// 동일한 설계).
class _FixedJeontongPythonEngineGateway implements JeontongPythonEngineGateway {
  const _FixedJeontongPythonEngineGateway();

  @override
  Future<ApiResult<JeontongPythonPillars>> fetchFromProfile() async {
    return ApiResult.fail(
      '[_FixedJeontongPythonEngineGateway] fetchFromProfile 미지원(테스트에서 사용 안 함)',
    );
  }

  @override
  Future<ApiResult<JeontongPythonPillars>> fetchFromInput({
    required String birthDate,
    String? birthTime,
    required String gender,
    bool isLunar = false,
    bool isLeapMonth = false,
  }) async {
    if (birthDate == '1990-05-15' && birthTime == '14:00') {
      return ApiResult.ok(_pillars19900515_14());
    }
    if (birthDate == '1990-05-15' && birthTime == '02:00') {
      return ApiResult.ok(_pillars19900515_02());
    }
    if (birthDate == '1985-01-01' && birthTime == '14:00') {
      return ApiResult.ok(_pillars19850101_14());
    }
    return ApiResult.fail(
      '[_FixedJeontongPythonEngineGateway] 지원하지 않는 테스트 입력: '
      '$birthDate $birthTime',
    );
  }
}

/// [중복 네트워크 요청 방지 검증 전용 Fake] [_FixedJeontongPythonEngineGateway]
/// 와 동일한 고정 응답을 돌려주되, `fetchFromInput()` 호출 횟수를 센다.
class _CountingJeontongPythonEngineGateway
    implements JeontongPythonEngineGateway {
  int fetchFromInputCallCount = 0;

  @override
  Future<ApiResult<JeontongPythonPillars>> fetchFromProfile() async {
    return ApiResult.fail(
      '[_CountingJeontongPythonEngineGateway] fetchFromProfile 미지원(테스트에서 사용 안 함)',
    );
  }

  @override
  Future<ApiResult<JeontongPythonPillars>> fetchFromInput({
    required String birthDate,
    String? birthTime,
    required String gender,
    bool isLunar = false,
    bool isLeapMonth = false,
  }) async {
    fetchFromInputCallCount++;
    if (birthDate == '1990-05-15' && birthTime == '14:00') {
      return ApiResult.ok(_pillars19900515_14());
    }
    return ApiResult.fail(
      '[_CountingJeontongPythonEngineGateway] 지원하지 않는 테스트 입력: '
      '$birthDate $birthTime',
    );
  }
}
