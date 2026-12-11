// [궁합지도 Flutter 화면 개발 — §2②] 궁합지도 전용 카카오톡 공유.
//
// guinji_share_kakao.dart / guinji_map_share_screen.dart의 shareGuinjiMapInvite
// 패턴을 그대로 재사용한다(§6 "기존 귀인지도 엔진의 검증된 기능을 분석하여
// 재사용한다" 원칙) — 새로운 공유 메커니즘을 발명하지 않는다. 차이점은 오직
// 링크 경로(`/gh/{token}` vs `/g/{token}`)와 안내 문구뿐이다.
//
// [v4 핸드오프 반영 — S13] 00_DEV_MAPPING.md §5 S13 "Footer 3분할: 카카오톡 ·
// 문자 · 링크 복사"를 지원하기 위해 [GunghapShareTarget]을 추가했다.
// guinji_map_share_screen.dart의 GuinjiShareTarget(sms/kakao/more) 분기
// 패턴을 그대로 이식했다(웹에서 sms: 스킴이 net::ERR_UNKNOWN_URL_SCHEME로
// 깨지는 문제를 이미 그쪽에서 해결해 둔 로직을 재사용).
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kakao_flutter_sdk_share/kakao_flutter_sdk_share.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/env_config.dart';
import '../../../core/util/safe_share.dart';
import '../../../core/widgets/app_toast.dart';

/// [v4 핸드오프 S13] 공유 Footer 3분할 버튼이 가리키는 대상.
enum GunghapShareTarget { kakao, sms, more }

/// [궁합지도 초대장 OG/카카오 공유 업그레이드] 짧은 캐시버스팅 코드 생성기.
///
/// `guinji_share_screen.dart`의 [generateGuinjiShareCode](절대 변경 금지
/// API)와 완전히 동일한 알고리즘을 궁합지도 전용으로 로컬 복제했다(기능
/// 영역 분리 원칙 — gunghap 기능은 guinji 기능 파일을 import하지 않는다).
/// 6자리 소문자+숫자 코드로, 서버(admin_web) `/gh/[token]/page.tsx`와
/// `/api/public/og/gunghap/[token]/[shareCode]/route.ts`가 이미 이 값을
/// 받아 2단 캐시버스팅(쿼리스트링 + OG 이미지 경로)에 사용하도록 구현되어
/// 있다.
const _kShareCodeAlphabet = 'abcdefghijklmnopqrstuvwxyz0123456789';
final math.Random _shareCodeRandom = math.Random();

String generateGunghapShareCode({int length = 6}) {
  return List.generate(
    length,
    (_) =>
        _kShareCodeAlphabet[_shareCodeRandom.nextInt(
          _kShareCodeAlphabet.length,
        )],
  ).join();
}

/// 궁합지도 초대 링크. 서버 랜딩페이지(`/gh/{token}`, admin_web 측)가 초대
/// 내용을 보여주고 앱으로 열기를 지원한다는 전제(귀인지도 `/g/{token}`과
/// 동일 패턴).
///
/// [궁합지도 초대장 OG/카카오 공유 업그레이드] 서버에 궁합지도 전용 동적 OG
/// 이미지 생성 라우트(`/api/public/og/gunghap/[token]/[shareCode]/route.ts`)가
/// 신설되어, 호출될 때마다 [generateGunghapShareCode]로 새 코드를 만들어
/// `?v=` 쿼리스트링으로 붙인다(귀인지도 [buildGuinjiInviteLink]와 동일한
/// 2단 캐시버스팅 — 쿼리스트링 + OG 이미지 경로 세그먼트).
String buildGunghapInviteLink(String token) {
  final shareCode = generateGunghapShareCode();
  return '${EnvConfig.adminApiBaseUrl}/gh/$token?v=$shareCode';
}

/// 궁합지도 초대장 OG 카드 이미지 URL. 서버(admin_web)의 신규 동적 라우트
/// `/api/public/og/gunghap/{token}/{shareCode}.png`를 그대로 따른다(가로
/// 1200×630 — 귀인지도 `ogInviteUrl`과 동일 패턴). 주제(majorId)별
/// 일러스트 선택은 서버가 DB의 `GunghapInvite.majorId`를 직접 조회해
/// 처리하므로, 클라이언트는 majorId를 URL에 실어 보낼 필요가 없다.
String ogInviteUrl(String token) =>
    '${_webOrigin(token)}/api/public/og/gunghap/$token/${generateGunghapShareCode()}.png';

String _webOrigin(String token) {
  final uri = Uri.parse(buildGunghapInviteLink(token));
  return '${uri.scheme}://${uri.host}${uri.hasPort ? ':${uri.port}' : ''}';
}

/// [궁합지도 초대장 OG/카카오 공유 업그레이드] 카카오톡 FeedTemplate(이미지
/// 카드 포함) — 귀인지도 `guinjiInviteTemplate()` 패턴을 그대로 이식했다.
/// [topicLabel]이 있으면 제목/설명에 반영해, 받는 사람이 "무슨 궁합으로
/// 초대됐는지" 카카오 미리보기만 보고도 알 수 있게 한다.
FeedTemplate gunghapInviteTemplate({
  required String token,
  String? ownerName,
  String? topicLabel,
}) {
  final host = ownerName ?? '친구';
  final inviteLink = Uri.parse(buildGunghapInviteLink(token));
  final title = topicLabel == null
      ? '$host님이 궁합지도에 초대했어요' // K-1 ≤24자 내외
      : '$host님의 "$topicLabel" 궁합지도';
  final description = topicLabel == null
      ? '생년월일만 넣으면 두 사람의 궁합이 30초 만에 나와요' // K-2 ≤40자 내외
      : '$topicLabel, 생년월일만 넣으면 바로 확인해요';
  return FeedTemplate(
    content: Content(
      title: title,
      description: description,
      imageUrl: Uri.parse(ogInviteUrl(token)),
      imageWidth: 1200,
      imageHeight: 630,
      link: Link(webUrl: inviteLink, mobileWebUrl: inviteLink),
    ),
    buttons: [
      Button(
        title: '궁합 확인하기',
        link: Link(webUrl: inviteLink, mobileWebUrl: inviteLink),
      ),
      Button(
        // [2027-03 "설계 리포트" 안 B — 귀인지도 guinjiInviteTemplate과
        // 동일 원칙] 받는 사람이 "둘 중 하나는 설치해야 하나?"로 오인하지
        // 않도록 선택사항임을 문구에 명시한다. 동작(미설치 시 카카오가
        // 마켓으로 이동)은 변경하지 않는다.
        title: '앱으로 보기(선택)', // 미설치 시 카카오가 마켓으로 이동
        link: Link(androidExecutionParams: {'gh': token}),
      ),
    ],
  );
}

/// 카카오톡 설치 시 `ShareClient.shareDefault(template: FeedTemplate(...))`로
/// 이미지 카드가 포함된 공유 시트를 직접 띄우고, 실패/미설치/웹이면
/// `safeShareText`로 폴백한다(귀인지도와 동일한 폴백 원칙).
///
/// [2026-11 궁합 주제 반영 지시서 — Section 1] [topicLabel]은 사용자가
/// 고른 궁합 분야/세부 카테고리 표시 문구(예: "연애 궁합 · 썸 단계
/// 궁합")다. null이면(주제 미선택 — 레거시 흐름) 기존 일반 문구를 그대로
/// 쓴다. 지정되면 메시지에 주제를 명시해, 받는 사람이 "무슨 궁합으로
/// 초대됐는지" 바로 알 수 있게 한다.
Future<void> shareGunghapInvite(
  BuildContext context,
  String? token, {
  String? ownerName,
  String? topicLabel,
  // [v4 핸드오프 S13] 기본값 kakao — 기존 호출부(카카오톡 버튼/자동 공유)는
  // 동작을 전혀 바꾸지 않는다. S13 Footer의 문자/더보기 버튼만 새 값을 넘긴다.
  GunghapShareTarget target = GunghapShareTarget.kakao,
}) async {
  if (token == null || token.isEmpty) return;
  final link = buildGunghapInviteLink(token);
  final message = topicLabel == null
      ? '${ownerName ?? '친구'}님이 궁합지도에 당신을 초대했어요!\n'
            '링크를 열고 생년월일만 입력하면 두 사람의 궁합을 바로 볼 수 있어요.\n$link'
      : '${ownerName ?? '친구'}님이 "$topicLabel" 궁합지도에 당신을 초대했어요!\n'
            '링크를 열고 생년월일만 입력하면 두 사람의 $topicLabel 궁합을 바로 볼 수 있어요.\n$link';

  Future<void> copyAndToast(String toastMessage) async {
    await Clipboard.setData(ClipboardData(text: message));
    if (!context.mounted) return;
    AppToast.show(context, toastMessage);
  }

  // [v4 핸드오프 S13 — 문자 버튼] guinji_map_share_screen.dart와 동일하게,
  // 웹에서는 `sms:` 스킴이 새 탭에서 처리되지 못해 오류 화면이 뜨는 문제를
  // 피하려고 네이티브에서만 시도하고 웹은 바로 클립보드 폴백으로 넘어간다.
  if (target == GunghapShareTarget.sms) {
    if (!kIsWeb) {
      final smsUri = Uri(
        scheme: 'sms',
        path: '',
        queryParameters: {'body': message},
      );
      try {
        if (await launchUrl(smsUri, mode: LaunchMode.externalApplication)) {
          return;
        }
      } catch (e) {
        if (kDebugMode) debugPrint('[GunghapShare] sms 실행 실패: $e');
      }
    }
    await copyAndToast('문자 앱을 열 수 없어 메시지를 복사했어요.');
    return;
  }

  if (target == GunghapShareTarget.kakao && !kIsWeb) {
    try {
      final available = await ShareClient.instance
          .isKakaoTalkSharingAvailable();
      if (available) {
        final shareUri = await ShareClient.instance.shareDefault(
          template: gunghapInviteTemplate(
            token: token,
            ownerName: ownerName,
            topicLabel: topicLabel,
          ),
        );
        await ShareClient.instance.launchKakaoTalk(shareUri);
        return;
      } else if (kDebugMode) {
        debugPrint('[GunghapShare] 카카오톡 미설치/공유 불가 — 공통 폴백으로 전환');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[GunghapShare] 카카오톡 공유 실패: $e — 공통 폴백으로 전환');
      }
    }
  }

  if (!context.mounted) return;
  await safeShareText(
    context,
    message,
    subject: '궁합지도 초대 · 귀인지도',
    copiedMessage: '초대 메시지를 복사했어요. 카카오톡 등 원하는 앱에 붙여넣어 전달해 주세요.',
    failedMessage: '공유 시트를 열 수 없어 링크를 복사했어요.',
  );
}

/// [v4 핸드오프 S13] 「⧉ 메시지 복사」/「⧉ 링크 복사」 전용 — 공유 시트를
/// 거치지 않고 바로 클립보드에 넣는다.
Future<void> copyGunghapInviteLink(
  BuildContext context,
  String? token, {
  bool fullMessage = false,
  String? ownerName,
  String? topicLabel,
}) async {
  if (token == null || token.isEmpty) return;
  final link = buildGunghapInviteLink(token);
  final text = fullMessage
      ? (topicLabel == null
            ? '${ownerName ?? '친구'}님이 궁합지도 초대장을 보냈어요.\n'
                  '"나와 당신의 궁합이 궁금하지 않으세요?"\n'
                  '생년월일만 입력하면 바로 확인할 수 있어요.\n$link'
            : '${ownerName ?? '친구'}님이 "$topicLabel" 궁합지도 초대장을 보냈어요.\n'
                  '"나와 당신의 궁합이 궁금하지 않으세요?"\n'
                  '생년월일만 입력하면 바로 확인할 수 있어요.\n$link')
      : link;
  await Clipboard.setData(ClipboardData(text: text));
  if (!context.mounted) return;
  AppToast.show(
    context,
    fullMessage ? '초대 메시지를 복사했어요.' : '링크를 복사했어요.',
  );
}

/// [궁합지도 "결과 카드" FeedTemplate화 — 2027-02] `ShareService`가 생성한
/// 공식 공유 레코드(`shareId`) 기반 OG 카드 이미지 URL. 귀인지도
/// `guinji_share_kakao.dart`의 [shareOgImageUrl]과 완전히 동일한 서버
/// 엔드포인트(`/api/public/og/share/{shareId}.png`, resultType='gunghap'로
/// 생성됨)를 그대로 재사용한다(기능 영역 분리 원칙 — guinji 파일을
/// import하지 않고 로컬에 동일 함수를 복제).
String gunghapShareOgImageUrl(String shareId) =>
    '${EnvConfig.adminApiBaseUrl}/api/public/og/share/${Uri.encodeComponent(shareId)}.png';

/// [궁합지도 "결과 카드" FeedTemplate화 — 2027-02] 궁합지도 결과 공유
/// 전용 개인화 카드. 귀인지도 `guinjiRelationDetailTemplate()`과 동일한
/// 패턴 — `ShareService.shareResult()`가 발급한 `shareId`/`deepLinkUrl`을
/// 그대로 받아 이미지(서버가 shareId로 동적 생성하는 OG 카드) + 두 사람
/// 이름 + 분야 + 점수 + 결과 확인 링크를 담는다. 새 서버 라우트를 만들지
/// 않고 기존 `/api/public/og/share/{shareId}.png`·`/r/{shareId}` 인프라를
/// 그대로 재사용한다.
FeedTemplate gunghapResultTemplate({
  required String ownerName,
  required String guestName,
  required String majorName,
  required String shareId,
  required String deepLinkUrl,
  int? score,
}) {
  final scoreText = score != null ? ' · $score점' : '';
  return FeedTemplate(
    content: Content(
      title: '$ownerName님과 $guestName님의 $majorName 결과', // ≤24자 내외
      description: '우리 궁합도 확인해 보세요$scoreText · 귀인지도',
      imageUrl: Uri.parse(gunghapShareOgImageUrl(shareId)),
      imageWidth: 1200,
      imageHeight: 630,
      link: Link(
        webUrl: Uri.parse(deepLinkUrl),
        mobileWebUrl: Uri.parse(deepLinkUrl),
      ),
    ),
    buttons: [
      Button(
        title: '결과 확인하기', // 미설치자도 /r/{id} SSR 웹페이지로 폴백해 바로 확인 가능
        link: Link(
          webUrl: Uri.parse(deepLinkUrl),
          mobileWebUrl: Uri.parse(deepLinkUrl),
        ),
      ),
    ],
  );
}

/// [미사용 예비] 네이티브에서 직접 URL을 여는 경우가 필요할 때를 대비한
/// 헬퍼(현재 호출부 없음 — lint 무시 목적 아님, 추후 "앱에서 보기" 버튼 등에
/// 재사용 가능하도록 남겨둔다).
Future<bool> tryOpenGunghapInviteLink(String token) async {
  final uri = Uri.parse(buildGunghapInviteLink(token));
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}
