import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app_version/data/app_version_repository.dart';
import 'theme/mypage_v3_icons.dart';
import 'theme/mypage_v3_theme.dart';
import 'theme/mypage_v3_widgets.dart';

/// [마이페이지 v3 리뉴얼 — S16 앱 정보]
///
/// `design_handoff_mypage_v3.zip` README §4 S16 스펙(84px 로고 타일
/// `compass`(금색 테두리), 앱 이름 28px, 버전 알약, 오픈소스 라이선스 /
/// 고객센터)에 따른 신규 화면이다. 직전 "미니멀(한지 크림)" 버전
/// (`app_info_minimal_screen.dart`)을 대체하며, 기존 파일은 프로젝트
/// 관례에 따라 삭제하지 않고 유지한다.
///
/// [로직 재사용, 스킨만 교체 — 미니멀 버전과 완전히 동일]
/// - 버전 표시/업데이트 체크: [AppVersionRepository.checkVersion]과
///   [AppVersionPolicy.hasNewerVersion]을 그대로 재사용한다. Web 플랫폼은
///   업데이트 체크 대상에서 제외(kIsWeb이면 스킵).
/// - 오픈소스 라이선스: Flutter 표준 [showLicensePage] 그대로 사용.
/// - 고객센터: 코드베이스 전체에 실제 연결 채널 정보가 없어(README §11과
///   동일 성격의 open item) 안내 토스트로 남겨둔다.
///
/// [브랜드명] 프로젝트 표준 앱 이름은 항상 "귀인지도"다(README 예시의
/// "신통방통"이 아니라 이 앱 실제 브랜드명을 사용).
class AppInfoScreenV3 extends StatefulWidget {
  const AppInfoScreenV3({super.key});

  @override
  State<AppInfoScreenV3> createState() => _AppInfoScreenV3State();
}

class _AppInfoScreenV3State extends State<AppInfoScreenV3> {
  String? _versionLabel;
  AppVersionPolicy? _policy;
  int? _currentVersionCode;

  @override
  void initState() {
    super.initState();
    _loadVersionInfo();
  }

  Future<void> _loadVersionInfo() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      setState(() {
        _versionLabel = info.version;
        _currentVersionCode = int.tryParse(info.buildNumber) ?? 0;
      });
    } catch (e) {
      debugPrint('[AppInfoScreenV3] [_loadVersionInfo] 실패 -> $e');
      if (!mounted) return;
      setState(() => _versionLabel = '확인 불가');
    }

    // [ForceUpdateGate와 동일 원칙] Web은 APK 배포 채널과 무관하므로 업데이트
    // 체크 대상에서 제외한다. 실패해도(fail-open) "최신 버전"으로만 표시.
    if (kIsWeb) return;
    try {
      final result = await AppVersionRepository().checkVersion();
      if (!mounted) return;
      if (result.success && result.data != null) {
        setState(() => _policy = result.data);
      }
    } catch (e) {
      debugPrint('[AppInfoScreenV3] [_loadVersionInfo] 업데이트 체크 예외 -> $e');
    }
  }

  bool get _hasNewerVersion {
    final policy = _policy;
    final current = _currentVersionCode;
    if (policy == null || current == null) return false;
    return policy.hasNewerVersion(current);
  }

  Future<void> _handleVersionPillTap(BuildContext context) async {
    final policy = _policy;
    if (!_hasNewerVersion || policy == null) return;
    final uri = Uri.tryParse(policy.updateUrl);
    if (uri == null) return;
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && context.mounted) {
      showMpV3Toast(context, '업데이트 페이지를 열 수 없습니다.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MpV3Colors.bgBottom,
      body: MpV3Background(
        child: SafeArea(
          child: Column(
            children: [
              MpV3AppHeader(
                title: '앱 정보',
                onBack: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    MpV3Spacing.subX,
                    0,
                    MpV3Spacing.subX,
                    40,
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(0, 36, 0, 30),
                      child: Column(
                        children: [
                          Container(
                            width: 84,
                            height: 84,
                            decoration: BoxDecoration(
                              gradient: MpV3Colors.cardGrad,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: MpV3Colors.gold,
                                width: 1.5,
                              ),
                              boxShadow: MpV3Shadows.gold,
                            ),
                            alignment: Alignment.center,
                            child: const MpV3Icon(
                              'compass',
                              size: 40,
                              color: MpV3Colors.gold2,
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            '귀인지도',
                            style: TextStyle(
                              fontFamily: MpV3Fonts.ui,
                              fontWeight: FontWeight.w800,
                              fontSize: 28,
                              color: MpV3Colors.ink,
                            ),
                          ),
                          const SizedBox(height: 18),
                          _VersionPill(
                            label: _hasNewerVersion
                                ? '업데이트 하기'
                                : '최신 버전 ${_versionLabel ?? '...'}',
                            tappable: _hasNewerVersion,
                            onTap: () => _handleVersionPillTap(context),
                          ),
                          const SizedBox(height: 22),
                          const Text(
                            '"마음이 머무는 곳에 복이 깃듭니다"',
                            textAlign: TextAlign.center,
                            style: MpV3TextStyles.body,
                          ),
                        ],
                      ),
                    ),
                    MpV3Panel(
                      child: Column(
                        children: [
                          _SettingsRow(
                            title: '오픈소스 라이선스',
                            onTap: () => showLicensePage(
                              context: context,
                              applicationName: '귀인지도',
                              applicationVersion: _versionLabel,
                            ),
                          ),
                          const Divider(
                            height: 1,
                            thickness: 1,
                            color: MpV3Colors.hair2,
                            indent: 18,
                            endIndent: 18,
                          ),
                          _SettingsRow(
                            title: '고객센터',
                            showDivider: false,
                            onTap: () =>
                                showMpV3Toast(context, '고객센터로 연결해요'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// README S16 버전 알약 — pill(gold 테두리, gold2 텍스트). 업데이트가
/// 있으면 탭 가능한 "업데이트 하기"로 바뀐다.
class _VersionPill extends StatelessWidget {
  const _VersionPill({
    required this.label,
    required this.tappable,
    required this.onTap,
  });

  final String label;
  final bool tappable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: MpV3Colors.btn2,
        borderRadius: BorderRadius.circular(MpV3Radius.pill),
        border: Border.all(color: MpV3Colors.btn2Bd),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: MpV3Fonts.ui,
          fontWeight: FontWeight.w600,
          fontSize: 12,
          color: MpV3Colors.gold2,
        ),
      ),
    );
    if (!tappable) return pill;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(MpV3Radius.pill),
      child: pill,
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.title,
    required this.onTap,
    this.showDivider = true,
  });

  final String title;
  final VoidCallback onTap;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontFamily: MpV3Fonts.ui,
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                  color: MpV3Colors.ink,
                ),
              ),
            ),
            const MpV3Icon('chevR', size: 16, color: MpV3Colors.ink3),
          ],
        ),
      ),
    );
  }
}
