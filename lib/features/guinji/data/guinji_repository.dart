import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../../core/api/api_result.dart';
import '../../../core/auth/auth_token_store.dart';
import '../../../core/config/env_config.dart';

/// 귀인지도(Guinji Map) — 백엔드 5개 공개 API 대응 Repository.
///
/// [백엔드 대응]
/// - `POST /api/public/guinji/maps` → [createMap]
/// - `GET  /api/public/guinji/maps/me` → [fetchMyMap]
/// - `POST /api/public/guinji/maps/{mapId}/members` → [joinMap]
/// - `GET  /api/public/guinji/g/{token}` → [fetchInvite]
/// - `POST /api/public/guinji/unlocks` → [unlock]
///
/// [귀인지도 초대링크 재발급 v1.1 추가분 — 소유자 전용 링크 관리]
/// - `POST /api/public/guinji/maps/{mapId}/reissue` → [reissueInviteLink]
///   (⚠️ Plan B 이후 더 이상 공유 링크 발급용으로 호출하지 않는다 — 아래 참고)
/// - `POST /api/public/guinji/maps/{mapId}/revoke` → [revokeInviteLink]
/// - `POST /api/public/guinji/maps/{mapId}/reactivate` → [reactivateInviteLink]
/// - `GET  /api/public/guinji/maps/{mapId}/invite-status` → [fetchInviteStatus]
///
/// [Plan B — 1회용 초대 토큰, 2027] `GuinjiMap.token`(영구 토큰)이 더 이상
/// `/g/{token}`에서 조회되지 않으므로(서버는 `GuinjiInvite.token`만 조회),
/// 공유 직전 반드시 [issueInvite]로 새 1회용 토큰을 발급받아 그 토큰으로
/// 공유 링크를 만들어야 한다 — `createMap`이 반환하는 `token`과
/// [reissueInviteLink]가 반환하는 `token`은 더 이상 공유 가능한 값이 아니다.
/// - `POST /api/public/guinji/invites` → [issueInvite]
///
/// [attendance_repository.dart와의 차이] 이 5개 라우트는 모두 `requireUser`로
/// JWT 인증을 강제하므로(admin_web `_shared.ts`), 매 요청에
/// `AuthTokenStore.authHeader()`로 얻은 `Authorization: Bearer <token>`
/// 헤더를 반드시 포함한다(attendance는 `userId` 쿼리/바디만으로 인증 없이
/// 호출 가능한 구버전 패턴이라 다름 — 신규 API는 전부 인증 필수).
class GuinjiRepository {
  /// POST /guinji/maps — 내 귀인지도 생성(이미 있으면 기존 지도를 그대로 반환, 멱등).
  /// 반환: {mapId, token, isNew}
  Future<ApiResult<Map<String, dynamic>>> createMap({
    String? name,
    String? gender, // 'male' | 'female' — 나의정보에서 고른 성별
    required Map<String, dynamic> saju,
    // [2026-12 버그수정 — "초대장 호스트 얼굴이 지도 중앙 '나' 얼굴과
    // 다른 사람으로 보인다"] [GuinjiCharacter.of]가 해시로 구체적으로
    // 고른 캐릭터 얼굴 자산 경로(예: "assets/images/guinji/chars/
    // m40b_face.jpg"). 서버에 영속 저장해, 비로그인 초대장(`/profile`)도
    // 지도 중앙 "나" 캡슐과 동일한 얼굴을 보여줄 수 있게 한다.
    String? ownerFacePath,
  }) async {
    final uri = Uri.parse(
      '${EnvConfig.adminApiBaseUrl}/api/public/guinji/maps',
    );
    debugPrint('[GuinjiRepository] [createMap] 요청 -> $uri');

    try {
      final authHeader = await AuthTokenStore.authHeader();
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json', ...authHeader},
            body: jsonEncode({
              if (name != null) 'name': name,
              if (gender != null) 'gender': gender,
              if (ownerFacePath != null) 'ownerFacePath': ownerFacePath,
              'saju': saju,
            }),
          )
          .timeout(const Duration(seconds: 15));

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400 || decoded['success'] != true) {
        final error = decoded['error'] as String? ?? '지도 생성에 실패했습니다.';
        debugPrint('[GuinjiRepository] [createMap] 실패 -> $error');
        return ApiResult.fail(error, code: decoded['code'] as String?);
      }

      final data = decoded['data'] as Map<String, dynamic>;
      return ApiResult.ok(data);
    } catch (e) {
      debugPrint('[GuinjiRepository] [createMap] 예외 -> $e');
      return ApiResult.fail('지도 생성 중 오류가 발생했습니다: $e');
    }
  }

  /// GET /guinji/maps/me — 내 지도 + 멤버 + 관계 목록 조회.
  /// 지도가 없으면 data:null인 채로 success:true를 반환한다(에러 아님).
  Future<ApiResult<Map<String, dynamic>?>> fetchMyMap() async {
    final uri = Uri.parse(
      '${EnvConfig.adminApiBaseUrl}/api/public/guinji/maps/me',
    );
    debugPrint('[GuinjiRepository] [fetchMyMap] 요청 -> $uri');

    try {
      final authHeader = await AuthTokenStore.authHeader();
      final response = await http
          .get(uri, headers: {'Accept': 'application/json', ...authHeader})
          .timeout(const Duration(seconds: 15));

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400 || decoded['success'] != true) {
        final error = decoded['error'] as String? ?? '지도 조회에 실패했습니다.';
        debugPrint('[GuinjiRepository] [fetchMyMap] 실패 -> $error');
        return ApiResult.fail(error, code: decoded['code'] as String?);
      }

      final data = decoded['data'] as Map<String, dynamic>?;
      return ApiResult.ok(data);
    } catch (e) {
      debugPrint('[GuinjiRepository] [fetchMyMap] 예외 -> $e');
      return ApiResult.fail('지도 조회 중 오류가 발생했습니다: $e');
    }
  }

  /// POST /guinji/maps/{mapId}/members — 지인(guest)이 자신의 사주로 지도에 참여.
  /// 반환: {memberId, relationship:{relationType, chemistryScore, ohaengEvidence}}
  Future<ApiResult<Map<String, dynamic>>> joinMap({
    required String mapId,
    required String name,
    required String solarLunar, // 'solar' | 'lunar'
    required String birthDate, // 'YYYY-MM-DD'
    String? birthTime, // 'HH:mm' | null
    required Map<String, dynamic> saju,
  }) async {
    final uri = Uri.parse(
      '${EnvConfig.adminApiBaseUrl}/api/public/guinji/maps/$mapId/members',
    );
    debugPrint('[GuinjiRepository] [joinMap] 요청 -> $uri');

    try {
      final authHeader = await AuthTokenStore.authHeader();
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json', ...authHeader},
            body: jsonEncode({
              'name': name,
              'solarLunar': solarLunar,
              'birthDate': birthDate,
              'birthTime': birthTime,
              'saju': saju,
            }),
          )
          .timeout(const Duration(seconds: 15));

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400 || decoded['success'] != true) {
        final error = decoded['error'] as String? ?? '참여에 실패했습니다.';
        debugPrint('[GuinjiRepository] [joinMap] 실패 -> $error');
        return ApiResult.fail(error, code: decoded['code'] as String?);
      }

      final data = decoded['data'] as Map<String, dynamic>;
      return ApiResult.ok(data);
    } catch (e) {
      debugPrint('[GuinjiRepository] [joinMap] 예외 -> $e');
      return ApiResult.fail('참여 처리 중 오류가 발생했습니다: $e');
    }
  }

  /// POST /guinji/maps/{mapId}/members/direct — 지도 소유자(로그인 회원)가
  /// 초대 링크 없이 지인 정보를 직접 입력해 즉시 멤버로 등록한다.
  ///
  /// [궁합지도 DIRECT 방식과 동일한 개념] 궁합지도(gunghap)의
  /// `createDirect`에 대응하는 귀인지도 버전. [joinMap]과 달리 지인 본인이
  /// 아니라 "소유자"가 호출하므로 반드시 인증 헤더를 포함하고, 사주값
  /// (`saju`)은 보내지 않는다 — 서버가 B안 비대칭 신뢰 모델에 따라 지인의
  /// 사주를 직접 계산한다(admin_web
  /// `maps/[mapId]/members/direct/route.ts` 참고).
  ///
  /// 반환: {memberId, relationship:{relationType, chemistryScore,
  /// ohaengEvidence}, created}
  Future<ApiResult<Map<String, dynamic>>> addMemberDirect({
    required String mapId,
    required String name,
    required String gender, // 'male' | 'female'
    required String solarLunar, // 'solar' | 'lunar'
    required String birthDate, // 'YYYY-MM-DD'
    String? birthTime, // 'HH:mm' | null
    bool isLeapMonth = false,
  }) async {
    final uri = Uri.parse(
      '${EnvConfig.adminApiBaseUrl}/api/public/guinji/maps/$mapId/members/direct',
    );
    debugPrint('[GuinjiRepository] [addMemberDirect] 요청 -> $uri');

    try {
      final authHeader = await AuthTokenStore.authHeader();
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json', ...authHeader},
            body: jsonEncode({
              'name': name,
              'gender': gender,
              'solarLunar': solarLunar,
              'birthDate': birthDate,
              'birthTime': birthTime,
              'isLeapMonth': isLeapMonth,
            }),
          )
          .timeout(const Duration(seconds: 15));

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400 || decoded['success'] != true) {
        final error = decoded['error'] as String? ?? '등록에 실패했습니다.';
        debugPrint('[GuinjiRepository] [addMemberDirect] 실패 -> $error');
        return ApiResult.fail(error, code: decoded['code'] as String?);
      }

      final data = decoded['data'] as Map<String, dynamic>;
      return ApiResult.ok(data);
    } catch (e) {
      debugPrint('[GuinjiRepository] [addMemberDirect] 예외 -> $e');
      return ApiResult.fail('등록 처리 중 오류가 발생했습니다: $e');
    }
  }

  /// GET /guinji/g/{token} — 초대 링크 유효성 확인(딥링크 진입 시 최초 호출).
  /// 반환: {mapId, ownerName, joined, expired}
  /// [주의] 404 응답도 body에 `code`(NOT_FOUND|EXPIRED)가 담겨 있으므로
  /// statusCode만으로 판단하지 않고 항상 body를 파싱해 errorCode로 넘긴다.
  ///
  /// [버그 수정 — 딥링크 비로그인 진입] 백엔드(`_shared.ts` requireUser)는
  /// 귀인지도 전 API에 로그인을 강제하므로, 카톡 등으로 공유 링크를 받은
  /// 지인이 앱에 로그인하지 않은 상태로 딥링크에 진입하면 이 API가 401을
  /// 반환한다. 이전에는 이 401도 다른 에러(NOT_FOUND/EXPIRED)와 동일하게
  /// "초대 링크를 확인할 수 없습니다"로 뭉뚱그려져, 정작 가장 흔한 진입
  /// 경로(비로그인 지인의 최초 클릭)에서 사용자가 로그인 화면으로 안내받지
  /// 못하고 막다른 길에 갇히는 문제가 있었다. statusCode==401을 명시적으로
  /// `UNAUTHORIZED` 코드로 구분해 반환하고, 호출부(GuinjiJoinScreen)가 이
  /// 코드를 보고 로그인 유도 흐름으로 분기하도록 한다.
  Future<ApiResult<Map<String, dynamic>>> fetchInvite(String token) async {
    final uri = Uri.parse(
      '${EnvConfig.adminApiBaseUrl}/api/public/guinji/g/$token',
    );
    debugPrint('[GuinjiRepository] [fetchInvite] 요청 -> $uri');

    try {
      final authHeader = await AuthTokenStore.authHeader();
      final response = await http
          .get(uri, headers: {'Accept': 'application/json', ...authHeader})
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 401) {
        debugPrint('[GuinjiRepository] [fetchInvite] 401 -> 로그인 필요');
        return ApiResult.fail('로그인이 필요합니다.', code: 'UNAUTHORIZED');
      }

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400 || decoded['success'] != true) {
        final error = decoded['error'] as String? ?? '초대 링크를 확인할 수 없습니다.';
        debugPrint('[GuinjiRepository] [fetchInvite] 실패 -> $error');
        return ApiResult.fail(error, code: decoded['code'] as String?);
      }

      final data = decoded['data'] as Map<String, dynamic>;
      return ApiResult.ok(data);
    } catch (e) {
      debugPrint('[GuinjiRepository] [fetchInvite] 예외 -> $e');
      return ApiResult.fail('초대 링크 확인 중 오류가 발생했습니다: $e');
    }
  }

  /// GET /guinji/g/{token}/profile — 게스트(비로그인) 호스트 프로필 미리보기.
  ///
  /// [2026-10 초대장 리디자인 v2 — "나는 OOO님에게 어떤 사람일까?"] 제출
  /// *전*에 초대장 화면에 호스트 이름과 "캐릭터 유형"(예: "큰 나무형")을
  /// 보여주기 위한 전용 조회 API(admin_web
  /// `g/[token]/profile/route.ts` 참고 — 인증 불필요, 화이트리스트
  /// 2필드만 반환: ownerName/characterType). [fetchInvite]와 달리 로그인을
  /// 요구하지 않는다 — 비로그인 게스트가 초대장 카드를 보는 시점에 호출.
  /// 실패해도 화면 전체를 막지 않도록 호출부에서 조용히 무시할 수 있다
  /// (반환 null이면 일반화된 문구로 폴백).
  ///
  /// 반환: {ownerName, characterType: {element, hanja, title, tagline,
  /// description, color} | null}
  Future<ApiResult<Map<String, dynamic>>> fetchHostProfile(String token) async {
    final uri = Uri.parse(
      '${EnvConfig.adminApiBaseUrl}/api/public/guinji/g/$token/profile',
    );
    debugPrint('[GuinjiRepository] [fetchHostProfile] 요청 -> $uri (인증 헤더 없음)');

    try {
      final response = await http
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 15));

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400 || decoded['success'] != true) {
        final error = decoded['error'] as String? ?? '호스트 정보 조회에 실패했습니다.';
        debugPrint('[GuinjiRepository] [fetchHostProfile] 실패 -> $error');
        return ApiResult.fail(error, code: decoded['code'] as String?);
      }

      final data = decoded['data'] as Map<String, dynamic>;
      return ApiResult.ok(data);
    } catch (e) {
      debugPrint('[GuinjiRepository] [fetchHostProfile] 예외 -> $e');
      return ApiResult.fail('호스트 정보 조회 중 오류가 발생했습니다: $e');
    }
  }

  /// POST /guinji/g/{token}/join — 게스트(비로그인) 웹 참여.
  ///
  /// [바이럴 게스트 원칙 — 절대] 이 메서드는 [AuthTokenStore.authHeader]를
  /// 절대 사용하지 않는다. 카톡 등으로 초대 링크를 받은 지인이 회원가입 없이
  /// 웹에서 이름·생년월일만 입력하면 그 자리에서 (1) 관계 결과가 나오고
  /// (2) 실제로 지도에 반영된다(admin_web `g/[token]/join/route.ts` 참고 —
  /// 로그인 불필요, DB 실저장, idempotent). 포인트는 지급되지 않는다.
  ///
  /// 반환: {ownerName, relationType, chemistryScore, timeUnknown,
  /// dayMasterKr, dayMasterElement, joined:true, mapSummary:{total,counts}}
  Future<ApiResult<Map<String, dynamic>>> joinAnonymous({
    required String token,
    required String name,
    required String birthDate, // 'YYYY-MM-DD'
    String calendarType = 'solar', // 'solar' | 'lunar'
    String? birthTime, // 'HH:mm' | null (모르면 null)
    required String gender, // 'male' | 'female'
    required bool agreePolicy,
    required bool agreeAge14,
  }) async {
    final uri = Uri.parse(
      '${EnvConfig.adminApiBaseUrl}/api/public/guinji/g/$token/join',
    );
    debugPrint('[GuinjiRepository] [joinAnonymous] 요청 -> $uri (인증 헤더 없음)');

    try {
      // [주의] 여기서는 AuthTokenStore.authHeader()를 절대 호출하지 않는다
      // (게스트 웹 참여는 로그인 상태와 완전히 무관해야 한다).
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'name': name,
              'birthDate': birthDate,
              'calendarType': calendarType,
              'birthTime': birthTime,
              'gender': gender,
              'agreePolicy': agreePolicy,
              'agreeAge14': agreeAge14,
            }),
          )
          .timeout(const Duration(seconds: 15));

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400 || decoded['success'] != true) {
        final error = decoded['error'] as String? ?? '참여에 실패했습니다.';
        debugPrint('[GuinjiRepository] [joinAnonymous] 실패 -> $error');
        return ApiResult.fail(error, code: decoded['code'] as String?);
      }

      final data = decoded['data'] as Map<String, dynamic>;
      return ApiResult.ok(data);
    } catch (e) {
      debugPrint('[GuinjiRepository] [joinAnonymous] 예외 -> $e');
      return ApiResult.fail('참여 처리 중 오류가 발생했습니다: $e');
    }
  }

  /// POST /guinji/g/{token}/preview — 게스트가 지도에 실제로 참여(저장)하지
  /// 않고 관계 결과만 먼저 미리 본다(admin_web `g/[token]/preview/route.ts`
  /// 참고 — 인증 불필요, DB 미저장, 순수 계산). I(Input) 화면에서 "결과
  /// 먼저 보기" 같은 선택적 미리보기 UX에 사용할 수 있다.
  ///
  /// [바이럴 게스트 원칙] 이 메서드도 [AuthTokenStore.authHeader]를
  /// 사용하지 않는다.
  ///
  /// 반환: {ownerName, relationType, chemistryScore, isPreview:true,
  /// timeUnknown, dayMasterKr, dayMasterElement}
  Future<ApiResult<Map<String, dynamic>>> previewAnonymous({
    required String token,
    required String name,
    required String birthDate, // 'YYYY-MM-DD'
    String calendarType = 'solar',
    String? birthTime,
    required String gender,
  }) async {
    final uri = Uri.parse(
      '${EnvConfig.adminApiBaseUrl}/api/public/guinji/g/$token/preview',
    );
    debugPrint('[GuinjiRepository] [previewAnonymous] 요청 -> $uri (인증 헤더 없음)');

    try {
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'name': name,
              'birthDate': birthDate,
              'calendarType': calendarType,
              'birthTime': birthTime,
              'gender': gender,
            }),
          )
          .timeout(const Duration(seconds: 15));

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400 || decoded['success'] != true) {
        final error = decoded['error'] as String? ?? '미리보기에 실패했습니다.';
        debugPrint('[GuinjiRepository] [previewAnonymous] 실패 -> $error');
        return ApiResult.fail(error, code: decoded['code'] as String?);
      }

      final data = decoded['data'] as Map<String, dynamic>;
      return ApiResult.ok(data);
    } catch (e) {
      debugPrint('[GuinjiRepository] [previewAnonymous] 예외 -> $e');
      return ApiResult.fail('미리보기 처리 중 오류가 발생했습니다: $e');
    }
  }

  /// GET /guinji/g/{token}/relation-summary — 비식별 집계만 반환
  /// (admin_web `g/[token]/relation-summary/route.ts` 참고 — 인증 불필요,
  /// 개인정보 노출 없음). L(Landing) 화면의 "지금까지 이런 인연들이" 같은
  /// 통계 노출에 사용할 수 있다.
  ///
  /// 반환: {total, counts}
  Future<ApiResult<Map<String, dynamic>>> fetchRelationSummary(
    String token,
  ) async {
    final uri = Uri.parse(
      '${EnvConfig.adminApiBaseUrl}/api/public/guinji/g/$token/relation-summary',
    );
    debugPrint(
      '[GuinjiRepository] [fetchRelationSummary] 요청 -> $uri (인증 헤더 없음)',
    );

    try {
      final response = await http
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 15));

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400 || decoded['success'] != true) {
        final error = decoded['error'] as String? ?? '통계 조회에 실패했습니다.';
        debugPrint('[GuinjiRepository] [fetchRelationSummary] 실패 -> $error');
        return ApiResult.fail(error, code: decoded['code'] as String?);
      }

      final data = decoded['data'] as Map<String, dynamic>;
      return ApiResult.ok(data);
    } catch (e) {
      debugPrint('[GuinjiRepository] [fetchRelationSummary] 예외 -> $e');
      return ApiResult.fail('통계 조회 중 오류가 발생했습니다: $e');
    }
  }

  /// DELETE /guinji/maps/{mapId}/members/{memberId} — 소유자가 잘못
  /// 입력된 멤버를 삭제(소프트 삭제)한다.
  ///
  /// [배경] 사용자가 격노하며 지적: "상대방이 생년월일을 잘못 넣거나
  /// 이름을 잘못 넣어서 귀인지도가 잘못 나올 때 삭제하는 게 없다" —
  /// 지도 소유자만 자기 지도의 멤버를 지울 수 있다(서버가
  /// `map.ownerId === auth.userId`를 확인, 타인의 지도는 403). 완전
  /// 삭제가 아니라 `GuinjiMapMember.status="removed"`로 바뀌는 소프트
  /// 삭제이며, 삭제 즉시 관계 집계·그래프에서도 제외된다.
  ///
  /// 반환: {alreadyRemoved: bool} — 이미 삭제된 멤버를 다시 호출해도
  /// 에러가 아니라 멱등하게 성공 처리된다(중복 클릭/재시도 안전).
  Future<ApiResult<Map<String, dynamic>>> deleteMember({
    required String mapId,
    required String memberId,
  }) async {
    final uri = Uri.parse(
      '${EnvConfig.adminApiBaseUrl}/api/public/guinji/maps/$mapId/members/$memberId',
    );
    debugPrint('[GuinjiRepository] [deleteMember] 요청 -> $uri');

    try {
      final authHeader = await AuthTokenStore.authHeader();
      final response = await http
          .delete(
            uri,
            headers: {'Content-Type': 'application/json', ...authHeader},
          )
          .timeout(const Duration(seconds: 15));

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400 || decoded['success'] != true) {
        final error = decoded['error'] as String? ?? '삭제에 실패했습니다.';
        debugPrint('[GuinjiRepository] [deleteMember] 실패 -> $error');
        return ApiResult.fail(error, code: decoded['code'] as String?);
      }

      final data = decoded['data'] as Map<String, dynamic>;
      return ApiResult.ok(data);
    } catch (e) {
      debugPrint('[GuinjiRepository] [deleteMember] 예외 -> $e');
      return ApiResult.fail('삭제 처리 중 오류가 발생했습니다: $e');
    }
  }

  /// PATCH /guinji/maps/{mapId}/members/{memberId} — 지도 소유자가 잘못
  /// 입력한 멤버의 이름/성별/생년월일/태어난 시간을 그 자리에서 고친다.
  ///
  /// [부분 수정] 호출부가 넘긴 필드만 JSON 바디에 포함시킨다(넘기지 않은
  /// 필드는 서버에서 기존 값을 그대로 유지 — `addMemberDirect`처럼 모든
  /// 필드를 필수로 보내지 않는다). `birthTime`은 명시적으로 `null`을 보내면
  /// "시간 모름"으로 바뀐다(필드 자체를 넘기지 않는 것과 다름 — 그래서
  /// `includeBirthTime` 플래그로 "이 필드를 이번 요청에 포함할지"를 따로
  /// 받는다).
  ///
  /// 생년월일/성별/양력음력/태어난시간 중 하나라도 보내면 서버가 사주를
  /// 재계산하고 관계(관계유형/궁합점수)를 재판정하며, 기존에 캐시돼 있던
  /// LLM 스페셜 해설을 무효화한다(이미 지불한 해금 기록은 유지).
  ///
  /// 반환: {memberId, name, gender, solarLunar, birthDate, birthTime,
  /// birthTimeMissing, relationship:{relationType, chemistryScore,
  /// ohaengEvidence}|null, recalculated}
  Future<ApiResult<Map<String, dynamic>>> editMember({
    required String mapId,
    required String memberId,
    String? name,
    String? gender, // 'male' | 'female'
    String? solarLunar, // 'solar' | 'lunar'
    String? birthDate, // 'YYYY-MM-DD'
    bool includeBirthTime = false,
    String? birthTime, // 'HH:mm' | null(= 시간 모름)
    bool isLeapMonth = false,
  }) async {
    final uri = Uri.parse(
      '${EnvConfig.adminApiBaseUrl}/api/public/guinji/maps/$mapId/members/$memberId',
    );
    debugPrint('[GuinjiRepository] [editMember] 요청 -> $uri');

    try {
      final authHeader = await AuthTokenStore.authHeader();
      final response = await http
          .patch(
            uri,
            headers: {'Content-Type': 'application/json', ...authHeader},
            body: jsonEncode({
              if (name != null) 'name': name,
              if (gender != null) 'gender': gender,
              if (solarLunar != null) 'solarLunar': solarLunar,
              if (birthDate != null) 'birthDate': birthDate,
              if (includeBirthTime) 'birthTime': birthTime,
              if (solarLunar != null || birthDate != null)
                'isLeapMonth': isLeapMonth,
            }),
          )
          .timeout(const Duration(seconds: 15));

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400 || decoded['success'] != true) {
        final error = decoded['error'] as String? ?? '수정에 실패했습니다.';
        debugPrint('[GuinjiRepository] [editMember] 실패 -> $error');
        return ApiResult.fail(error, code: decoded['code'] as String?);
      }

      final data = decoded['data'] as Map<String, dynamic>;
      return ApiResult.ok(data);
    } catch (e) {
      debugPrint('[GuinjiRepository] [editMember] 예외 -> $e');
      return ApiResult.fail('수정 처리 중 오류가 발생했습니다: $e');
    }
  }

  /// PATCH /guinji/maps/{mapId}/owner — 지도 소유자(본인)의 성별/생년월일시를
  /// 그 자리에서 고친다.
  ///
  /// [배경] 사용자 지적: "나도 잘못 넣었는데"(본인 성별/생년월일을 잘못
  /// 입력했는데 고칠 방법이 없다). [editMember]가 "지인(멤버)" 수정용이라면
  /// 이건 "지도 소유자 본인" 수정용 — admin_web
  /// `maps/[mapId]/owner/route.ts` 신규 PATCH에 대응한다.
  ///
  /// [editMember와의 핵심 차이 — 전원 재계산] 소유자는 지도 안의 모든
  /// 관계에서 고정 기준점이므로, 정보가 바뀌면 서버가 활성 멤버 "전원"의
  /// 관계를 재판정하고 LLM 캐시를 전부 무효화한다(멤버 1명만 재계산하는
  /// editMember와 다름 — 응답의 `recalculatedMemberCount`로 몇 명이
  /// 갱신됐는지 확인할 수 있다).
  ///
  /// [레거시 지도 방어] 이 지도가 마이그레이션 이전 생성분이라 서버에
  /// 저장된 원본 생년월일이 전혀 없는 상태에서 일부 필드만(예: 성별만)
  /// 보내면 서버가 400을 반환한다 — 최초 1회는 반드시 성별+양력음력+
  /// 생년월일을 전부 함께 보내야 한다(UI가 이를 강제해야 함).
  ///
  /// [부분 수정] [editMember]와 동일한 규칙 — 호출부가 넘긴 필드만 JSON
  /// 바디에 포함시킨다. `birthTime`은 명시적으로 `null`을 보내면 "시간
  /// 모름"으로 바뀐다(그래서 `includeBirthTime` 플래그로 "이 필드를 이번
  /// 요청에 포함할지"를 따로 받는다).
  ///
  /// 반환: {mapId, ownerGender, ownerSolarLunar, ownerBirthDate,
  /// ownerBirthTime, ownerBirthTimeMissing, ownerIsLeapMonth, recalculated,
  /// recalculatedMemberCount}
  ///
  /// [ownerFacePath] — [2026-12 버그수정 백필 전용] 레거시 지도(이
  /// 필드가 서버에 아직 저장된 적 없는 지도)의 owner_face_path를 채울
  /// 때만 쓴다. 사주 재계산이 필요 없는 단순 저장이라 다른 필드와 함께
  /// 보내지 않아도 된다(백필 호출은 이 필드 단독으로 보낸다).
  Future<ApiResult<Map<String, dynamic>>> updateOwner({
    required String mapId,
    String? gender, // 'male' | 'female'
    String? solarLunar, // 'solar' | 'lunar'
    String? birthDate, // 'YYYY-MM-DD'
    bool includeBirthTime = false,
    String? birthTime, // 'HH:mm' | null(= 시간 모름)
    bool isLeapMonth = false,
    String? ownerFacePath,
  }) async {
    final uri = Uri.parse(
      '${EnvConfig.adminApiBaseUrl}/api/public/guinji/maps/$mapId/owner',
    );
    debugPrint('[GuinjiRepository] [updateOwner] 요청 -> $uri');

    try {
      final authHeader = await AuthTokenStore.authHeader();
      final response = await http
          .patch(
            uri,
            headers: {'Content-Type': 'application/json', ...authHeader},
            body: jsonEncode({
              if (gender != null) 'gender': gender,
              if (solarLunar != null) 'solarLunar': solarLunar,
              if (birthDate != null) 'birthDate': birthDate,
              if (includeBirthTime) 'birthTime': birthTime,
              if (solarLunar != null || birthDate != null)
                'isLeapMonth': isLeapMonth,
              if (ownerFacePath != null) 'ownerFacePath': ownerFacePath,
            }),
          )
          .timeout(const Duration(seconds: 15));

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400 || decoded['success'] != true) {
        final error = decoded['error'] as String? ?? '수정에 실패했습니다.';
        debugPrint('[GuinjiRepository] [updateOwner] 실패 -> $error');
        return ApiResult.fail(error, code: decoded['code'] as String?);
      }

      final data = decoded['data'] as Map<String, dynamic>;
      return ApiResult.ok(data);
    } catch (e) {
      debugPrint('[GuinjiRepository] [updateOwner] 예외 -> $e');
      return ApiResult.fail('수정 처리 중 오류가 발생했습니다: $e');
    }
  }

  /// POST /guinji/maps/{mapId}/reissue — 초대 링크 재발급(소유자 전용).
  ///
  /// [귀인지도 초대링크 재발급 v1.1] 토큰 값 자체를 새로 발급하고
  /// inviteStatus를 active로 리셋한다(중단 중이었어도 재발급하면 즉시
  /// 살아난다). 옛 토큰은 이후 어디서도 조회되지 않는다(INVALID 화면으로
  /// 흡수) — 호출부는 성공 응답의 `warning` 문구를 재발급 직전 확인
  /// 다이얼로그에 표시해야 한다.
  ///
  /// 반환: {token, url, inviteStatus, tokenIssuedAt, ogImageUrl, warning}
  Future<ApiResult<Map<String, dynamic>>> reissueInviteLink({
    required String mapId,
  }) async {
    final uri = Uri.parse(
      '${EnvConfig.adminApiBaseUrl}/api/public/guinji/maps/$mapId/reissue',
    );
    debugPrint('[GuinjiRepository] [reissueInviteLink] 요청 -> $uri');

    try {
      final authHeader = await AuthTokenStore.authHeader();
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json', ...authHeader},
          )
          .timeout(const Duration(seconds: 15));

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400 || decoded['success'] != true) {
        final error = decoded['error'] as String? ?? '링크 재발급에 실패했습니다.';
        debugPrint('[GuinjiRepository] [reissueInviteLink] 실패 -> $error');
        return ApiResult.fail(error, code: decoded['code'] as String?);
      }

      final data = decoded['data'] as Map<String, dynamic>;
      return ApiResult.ok(data);
    } catch (e) {
      debugPrint('[GuinjiRepository] [reissueInviteLink] 예외 -> $e');
      return ApiResult.fail('링크 재발급 중 오류가 발생했습니다: $e');
    }
  }

  /// POST /guinji/maps/{mapId}/revoke — 초대 링크 중단(소유자 전용).
  ///
  /// [귀인지도 초대링크 재발급 v1.1] token 값은 그대로 두고 inviteStatus만
  /// revoked로 바꾼다. 이후 이 토큰으로 들어오는 신규 방문자는 REVOKED
  /// 화면(E1 변형)을 보며, 이미 지도에 합류한 멤버는 영향받지 않는다(앱
  /// 딥링크 경로 한정 — `GuinjiRepository.fetchInvite` 참고).
  ///
  /// 반환: {token, inviteStatus, revokedAt}
  Future<ApiResult<Map<String, dynamic>>> revokeInviteLink({
    required String mapId,
  }) async {
    final uri = Uri.parse(
      '${EnvConfig.adminApiBaseUrl}/api/public/guinji/maps/$mapId/revoke',
    );
    debugPrint('[GuinjiRepository] [revokeInviteLink] 요청 -> $uri');

    try {
      final authHeader = await AuthTokenStore.authHeader();
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json', ...authHeader},
          )
          .timeout(const Duration(seconds: 15));

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400 || decoded['success'] != true) {
        final error = decoded['error'] as String? ?? '링크 중단에 실패했습니다.';
        debugPrint('[GuinjiRepository] [revokeInviteLink] 실패 -> $error');
        return ApiResult.fail(error, code: decoded['code'] as String?);
      }

      final data = decoded['data'] as Map<String, dynamic>;
      return ApiResult.ok(data);
    } catch (e) {
      debugPrint('[GuinjiRepository] [revokeInviteLink] 예외 -> $e');
      return ApiResult.fail('링크 중단 중 오류가 발생했습니다: $e');
    }
  }

  /// POST /guinji/maps/{mapId}/reactivate — 초대 링크 중단 해제(소유자 전용).
  ///
  /// [귀인지도 초대링크 재발급 v1.1] inviteStatus를 active로 되돌리고
  /// revokedAt을 null로 리셋한다. token 값은 건드리지 않는다(revoke의
  /// 대칭 동작 — 새 토큰이 필요하면 [reissueInviteLink]를 별도로 호출).
  ///
  /// 반환: {token, inviteStatus}
  Future<ApiResult<Map<String, dynamic>>> reactivateInviteLink({
    required String mapId,
  }) async {
    final uri = Uri.parse(
      '${EnvConfig.adminApiBaseUrl}/api/public/guinji/maps/$mapId/reactivate',
    );
    debugPrint('[GuinjiRepository] [reactivateInviteLink] 요청 -> $uri');

    try {
      final authHeader = await AuthTokenStore.authHeader();
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json', ...authHeader},
          )
          .timeout(const Duration(seconds: 15));

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400 || decoded['success'] != true) {
        final error = decoded['error'] as String? ?? '링크 중단 해제에 실패했습니다.';
        debugPrint('[GuinjiRepository] [reactivateInviteLink] 실패 -> $error');
        return ApiResult.fail(error, code: decoded['code'] as String?);
      }

      final data = decoded['data'] as Map<String, dynamic>;
      return ApiResult.ok(data);
    } catch (e) {
      debugPrint('[GuinjiRepository] [reactivateInviteLink] 예외 -> $e');
      return ApiResult.fail('링크 중단 해제 중 오류가 발생했습니다: $e');
    }
  }

  /// GET /guinji/maps/{mapId}/invite-status — 초대 링크 현재 상태 조회
  /// (소유자 전용, 공유 화면 상태 표시용).
  ///
  /// [주의] `joinedMemberCount`는 "링크 유입 횟수"가 아니라 "실제로 지도에
  /// 합류한 활성 멤버 수"다(백엔드 지시서 §05 명세 그대로).
  ///
  /// 반환: {token, inviteStatus, tokenIssuedAt, joinedMemberCount}
  Future<ApiResult<Map<String, dynamic>>> fetchInviteStatus({
    required String mapId,
  }) async {
    final uri = Uri.parse(
      '${EnvConfig.adminApiBaseUrl}/api/public/guinji/maps/$mapId/invite-status',
    );
    debugPrint('[GuinjiRepository] [fetchInviteStatus] 요청 -> $uri');

    try {
      final authHeader = await AuthTokenStore.authHeader();
      final response = await http
          .get(uri, headers: {'Accept': 'application/json', ...authHeader})
          .timeout(const Duration(seconds: 15));

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400 || decoded['success'] != true) {
        final error = decoded['error'] as String? ?? '링크 상태 조회에 실패했습니다.';
        debugPrint('[GuinjiRepository] [fetchInviteStatus] 실패 -> $error');
        return ApiResult.fail(error, code: decoded['code'] as String?);
      }

      final data = decoded['data'] as Map<String, dynamic>;
      return ApiResult.ok(data);
    } catch (e) {
      debugPrint('[GuinjiRepository] [fetchInviteStatus] 예외 -> $e');
      return ApiResult.fail('링크 상태 조회 중 오류가 발생했습니다: $e');
    }
  }

  /// POST /guinji/invites — 1회용 초대 토큰 발급(소유자 전용, Plan B).
  ///
  /// [Plan B — 1회용 초대 토큰] `GuinjiMap.token`(영구 토큰)은 더 이상
  /// 공유용으로 쓰지 않는다(공유 즉시 만료되는 `GuinjiInvite` 레코드를
  /// 매번 새로 발급해 `/g/{token}`에 실어 보낸다). `mapId`를 따로 넘기지
  /// 않아도 서버가 인증 토큰(`auth.userId`)으로 소유자의 지도를 찾는다
  /// (404 `MAP_NOT_FOUND`), 지도의 초대 링크가 `revoked` 상태면 403
  /// `INVITE_REVOKED`를 반환한다(새 토큰 발급 전 [GuinjiProvider.inviteStatus]를
  /// 먼저 확인해 UI에서 막는 것을 권장).
  ///
  /// 반환: {inviteId, token, sharePath, expiresAt}(7일 후 만료 — 단, 이번
  /// 작업 범위에서는 공유 직후 즉시 소비되는 것을 전제로 하므로 만료 자체는
  /// UI에 노출하지 않는다).
  Future<ApiResult<Map<String, dynamic>>> issueInvite() async {
    final uri = Uri.parse(
      '${EnvConfig.adminApiBaseUrl}/api/public/guinji/invites',
    );
    debugPrint('[GuinjiRepository] [issueInvite] 요청 -> $uri');

    try {
      final authHeader = await AuthTokenStore.authHeader();
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json', ...authHeader},
          )
          .timeout(const Duration(seconds: 15));

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400 || decoded['success'] != true) {
        final error = decoded['error'] as String? ?? '초대 링크 발급에 실패했습니다.';
        debugPrint('[GuinjiRepository] [issueInvite] 실패 -> $error');
        return ApiResult.fail(error, code: decoded['code'] as String?);
      }

      final data = decoded['data'] as Map<String, dynamic>;
      return ApiResult.ok(data);
    } catch (e) {
      debugPrint('[GuinjiRepository] [issueInvite] 예외 -> $e');
      return ApiResult.fail('초대 링크 발급 중 오류가 발생했습니다: $e');
    }
  }

  /// POST /guinji/unlocks — 관계 상세의 스페셜 해설 해금(광고 또는 포인트).
  /// 반환: {unlocked: true, remainingToday, llmSource?, refunded?, detail?}
  /// [2026-12 LLM 연동] 해금 성공 직후 서버가 Anthropic LLM(claude-haiku-4-5)을
  /// 최대 2회(각 35초)까지 호출할 수 있어, 궁합지도 unlock()과 동일하게
  /// 15초 -> 90초로 늘린다(LLM 지연 여유분 확보).
  Future<ApiResult<Map<String, dynamic>>> unlock({
    required String memberId,
    required String method, // 'ad' | 'point'
  }) async {
    final uri = Uri.parse(
      '${EnvConfig.adminApiBaseUrl}/api/public/guinji/unlocks',
    );
    debugPrint('[GuinjiRepository] [unlock] 요청 -> $uri ($method)');

    try {
      final authHeader = await AuthTokenStore.authHeader();
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json', ...authHeader},
            body: jsonEncode({'memberId': memberId, 'method': method}),
          )
          .timeout(const Duration(seconds: 90));

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400 || decoded['success'] != true) {
        final error = decoded['error'] as String? ?? '해금에 실패했습니다.';
        debugPrint('[GuinjiRepository] [unlock] 실패 -> $error');
        return ApiResult.fail(error, code: decoded['code'] as String?);
      }

      final data = decoded['data'] as Map<String, dynamic>;
      return ApiResult.ok(data);
    } catch (e) {
      debugPrint('[GuinjiRepository] [unlock] 예외 -> $e');
      return ApiResult.fail('해금 처리 중 오류가 발생했습니다: $e');
    }
  }
}
