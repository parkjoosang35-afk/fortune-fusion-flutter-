import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import '../../auth/application/auth_provider.dart';
import '../../notification/data/notification_preference_repository.dart';
import 'app_info_minimal_screen.dart';
import 'birth_info_minimal_screen.dart';
import 'policy_document_minimal_screen.dart';
import 'real_name_minimal_screen.dart';
import 'theme/mypage_minimal_theme.dart';
import 'theme/mypage_toast.dart';
import 'withdraw_minimal_screen.dart';
import '../../../theme/app_background.dart';

/// [마이페이지 리뉴얼 · DEV 2026-11-06 §S12] "설정" 화면.
///
/// design_handoff_mypage_minimal.zip README §4 "S12 설정" 스펙(그룹
/// 라벨 13px/600 ink3, 행 padding 17 0)에 따른 전면 신규 화면이다. 기존
/// `SettingsScreen`(다크 `UnifiedColors` 톤, Container+Border 그룹박스)은
/// README가 요구하는 레이아웃(구분선만 있는 플랫 리스트, 그룹 라벨 스타일)과
/// 크게 달라 같은 파일을 리스킨하는 대신 새 파일로 작성했다 — 기존 파일은
/// 프로젝트 관례에 따라 삭제하지 않고 코드베이스에 유지한다. 대신
/// `/my/settings` 라우트만 이 화면을 가리키도록 app_router.dart를
/// 교체한다(S03/S05/S09/S11과 동일한 "신규 파일 + 라우트만 교체" 패턴).
///
/// 데이터 소스(변경 없음, 기존 Provider/Repository 재사용):
/// - [AuthProvider]: currentUser(realName/birthDate/birthTime/isLunar/
///   birthTimeUnknown), withdraw()
/// - [NotificationPreferenceRepository]: getPreferences()/updatePreference()
///   — 서버 화이트리스트(marketing/fortune_update/community 3종)를 그대로
///   노출한다. README가 요구하는 4행(앱 푸시/소원 소식/야간 알림/혜택·이벤트)
///   중 "앱 푸시 알림"은 마이 메인의 전체 토글과 동일한 개념이나 서버에
///   전체 on/off 단일 필드가 없으므로, 기존 SettingsScreen과 동일하게
///   "서버가 지원하는 카테고리만 그대로 렌더링"한다 — "야간 알림" 전용
///   서버 필드가 없다는 점은 README §11 "기획 확인이 필요한 항목"에
///   명시적으로 남아 있는 사항이라 새 서버 필드를 임의로 만들지 않는다
///   ("로직은 그대로, 스킨만 교체" 원칙).
///
/// [범위 결정] README S17(회원탈퇴) 서브 화면은 이번 작업 범위가 아니다.
/// 이 화면에서는 기존 인프라를 그대로 재사용한다:
/// - "출생정보 수정": README S13 전용 신규 화면 [BirthInfoMinimalScreen]
///   (`birth_info_minimal_screen.dart`)으로 연결한다.
/// - "실명 등록·수정": README S14 전용 신규 화면 [RealNameMinimalScreen]
///   (`real_name_minimal_screen.dart`)으로 연결한다.
/// - "이용약관/개인정보처리방침/계정삭제 안내": README S15 전용 신규 화면
///   [PolicyDocumentMinimalScreen](`policy_document_minimal_screen.dart`)
///   으로 연결한다 — README가 명시한 것처럼 실제 약관 원문은 새로 만들지
///   않고 guinji에서 이미 쓰고 있는 [PolicyWebView]로 admin_web의
///   `/terms`/`/privacy-policy`/`/account-deletion` 페이지를 그대로 불러온다.
///   기존 외부 브라우저 호출(`_openPolicyLink`, launchUrl externalApplication)는
///   이 화면으로 대체되어 제거했다.
/// - "앱 정보": README S16 전용 신규 화면 [AppInfoMinimalScreen]
///   (`app_info_minimal_screen.dart`)으로 연결한다 — 버전 토스트만 띄우던
///   임시 구현을 대체한다.
/// - "회원탈퇴": README S17 전용 신규 화면 [WithdrawMinimalScreen]
///   (`withdraw_minimal_screen.dart`)으로 연결한다 — 이 화면이 직접 갖고
///   있던 D3 확인 다이얼로그(`_showMyPageConfirmDialog`/
///   `_confirmWithdraw`)는 S17 화면으로 옮기고 여기서는 제거했다.
class SettingsMinimalScreen extends StatefulWidget {
  const SettingsMinimalScreen({super.key});

  @override
  State<SettingsMinimalScreen> createState() => _SettingsMinimalScreenState();
}

class _SettingsMinimalScreenState extends State<SettingsMinimalScreen> {
  final _notificationPrefRepo = NotificationPreferenceRepository();
  List<NotificationPreferenceItem> _notificationPrefs = [];
  bool _notificationPrefsLoading = true;

  String? _appVersionLabel;

  static const Map<String, String> _categoryLabels = {
    'community': '소원 소식',
    'fortune_update': '운세 업데이트',
    'marketing': '혜택 · 이벤트 소식',
  };

  @override
  void initState() {
    super.initState();
    _loadNotificationPrefs();
    _loadAppVersion();
  }

  Future<void> _loadAppVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      setState(() => _appVersionLabel = info.version);
    } catch (e) {
      debugPrint('[SettingsMinimalScreen] [_loadAppVersion] 실패 -> $e');
      if (!mounted) return;
      setState(() => _appVersionLabel = '확인 불가');
    }
  }

  Future<void> _loadNotificationPrefs() async {
    final result = await _notificationPrefRepo.getPreferences();
    if (!mounted) return;
    setState(() {
      if (result.success && result.data != null) {
        _notificationPrefs = result.data!;
      }
      _notificationPrefsLoading = false;
    });
  }

  Future<void> _toggleNotificationPref(
    NotificationPreferenceItem item,
    bool value,
  ) async {
    final index = _notificationPrefs.indexWhere(
      (e) => e.category == item.category,
    );
    if (index < 0) return;
    setState(() {
      _notificationPrefs[index] = NotificationPreferenceItem(
        category: item.category,
        isEnabled: value,
      );
    });

    final result = await _notificationPrefRepo.updatePreference(
      category: item.category,
      isEnabled: value,
    );
    if (!mounted) return;
    if (!result.success) {
      // 실패 시 로컬 상태를 원복한다(README §7 "낙관적 업데이트, 실패하면
      // 되돌림" 스펙 그대로).
      setState(() => _notificationPrefs[index] = item);
      showMyPageToast(context, result.errorMessage ?? '설정 저장에 실패했습니다.');
    }
  }

  /// README S13 스펙의 "1980.08.09 양력 · 巳時" 포맷 서브텍스트.
  /// 12지지 시간대 경계(子時 23–01 … 亥時 21–23)는 명리학의 고정된 관례값이라
  /// README §11 "기획 확인 필요" 목록에 없는 상수로 간주해 하드코딩한다.
  String _birthSubtitle(dynamic user) {
    final birthDate = user?.birthDate as String?;
    if (birthDate == null || birthDate.isEmpty) return '아직 등록하지 않았어요';
    final calendar = (user.isLunar as bool? ?? false) ? '음력' : '양력';
    final dateLabel = birthDate.replaceAll('-', '.');
    final birthTimeUnknown = user.birthTimeUnknown as bool? ?? false;
    final birthTime = user.birthTime as String?;
    if (birthTimeUnknown || birthTime == null || birthTime.isEmpty) {
      return '$dateLabel $calendar';
    }
    final hour = int.tryParse(birthTime.split(':').first) ?? -1;
    final hourZhiLabel = _hourZhiLabel(hour);
    if (hourZhiLabel == null) return '$dateLabel $calendar';
    return '$dateLabel $calendar · $hourZhiLabel';
  }

  static const List<String> _hourZhiNames = [
    '子時', '丑時', '寅時', '卯時', '辰時', '巳時',
    '午時', '未時', '申時', '酉時', '戌時', '亥時',
  ];

  /// 0~23시 → 12지지 시간대 라벨. 子時는 23:00~00:59로 경계가 걸쳐 있다.
  String? _hourZhiLabel(int hour) {
    if (hour < 0 || hour > 23) return null;
    final index = ((hour + 1) ~/ 2) % 12;
    return _hourZhiNames[index];
  }

  void _openPolicyDocument(BuildContext context, String title, String path) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            PolicyDocumentMinimalScreen(title: title, path: path),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final isLoggedIn = auth.isLoggedIn;
    final user = auth.currentUser;

    return Scaffold(
      backgroundColor: AppBackground.base,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            // README "서브화면 공통 셸" 상단바: padding 52 12 10,
            // grid 44 1fr 44, 가운데 타이틀 17px/800.
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 52, 12, 10),
                child: Row(
                  children: [
                    SizedBox(
                      width: 44,
                      height: 40,
                      child: IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        padding: EdgeInsets.zero,
                        icon: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          size: 18,
                          // [2026-12 전역 배경 통일] 다크 Scaffold 위라서
                          // 라이트용 ink 대신 화이트 톤 사용.
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const Expanded(
                      child: Text(
                        '설정',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: MyPageFonts.ui,
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                          height: 1.2,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 44),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                MyPageSpacing.subX,
                0,
                MyPageSpacing.subX,
                60,
              ),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  if (isLoggedIn) ...[
                    const _GroupLabel('계정'),
                    _SettingsRow(
                      title: '실명 등록 · 수정',
                      subtitle: (user?.realName == null ||
                              user!.realName!.trim().isEmpty)
                          ? '미등록'
                          : user.realName,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const RealNameMinimalScreen(),
                        ),
                      ),
                    ),
                    _SettingsRow(
                      title: '출생정보 수정',
                      subtitle: _birthSubtitle(user),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const BirthInfoMinimalScreen(),
                        ),
                      ),
                    ),
                  ],
                  const _GroupLabel('알림'),
                  if (_notificationPrefsLoading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: MyPageColors.red,
                          ),
                        ),
                      ),
                    )
                  else
                    for (final pref in _notificationPrefs)
                      _SettingsToggleRow(
                        title: _categoryLabels[pref.category] ?? pref.category,
                        value: pref.isEnabled,
                        onChanged: (v) => _toggleNotificationPref(pref, v),
                      ),
                  const _GroupLabel('약관 및 정책'),
                  _SettingsRow(
                    title: '이용약관',
                    onTap: () =>
                        _openPolicyDocument(context, '이용약관', '/terms'),
                  ),
                  _SettingsRow(
                    title: '개인정보처리방침',
                    onTap: () => _openPolicyDocument(
                      context,
                      '개인정보처리방침',
                      '/privacy-policy',
                    ),
                  ),
                  _SettingsRow(
                    title: '계정삭제 안내',
                    onTap: () => _openPolicyDocument(
                      context,
                      '계정삭제 안내',
                      '/account-deletion',
                    ),
                  ),
                  const _GroupLabel(''),
                  _SettingsRow(
                    title: '앱 정보',
                    valueLabel: _appVersionLabel ?? '확인 중...',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const AppInfoMinimalScreen(),
                      ),
                    ),
                  ),
                  if (isLoggedIn)
                    _SettingsRow(
                      title: '회원탈퇴',
                      isDanger: true,
                      showDivider: false,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const WithdrawMinimalScreen(),
                        ),
                      ),
                    ),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// README §S12 그룹 라벨: 13px/600 ink3, margin 30 0 4.
class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    if (label.isEmpty) return const SizedBox(height: 26);
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 30, 0, 4),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: MyPageFonts.ui,
          fontWeight: FontWeight.w600,
          fontSize: 13,
          // [2026-12 전역 배경 통일] 다크 배경용 옅은 화이트 톤.
          color: Color(0x99FFFFFF),
        ),
      ),
    );
  }
}

/// README §S12 행: padding 17 0, 15px/600, 서브 12px/600, 우측 › 또는 값.
class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.title,
    required this.onTap,
    this.subtitle,
    this.valueLabel,
    this.isDanger = false,
    this.showDivider = true,
  });

  final String title;
  final String? subtitle;
  final String? valueLabel;
  final VoidCallback onTap;
  final bool isDanger;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final titleColor = isDanger ? MyPageColors.red2 : Colors.white;

    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 17),
        decoration: BoxDecoration(
          border: showDivider
              ? const Border(
                  bottom: BorderSide(color: Color(0x29FFFFFF), width: 1),
                )
              : null,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontFamily: MyPageFonts.ui,
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                      color: titleColor,
                    ),
                  ),
                  if (subtitle != null && subtitle!.trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        subtitle!,
                        style: const TextStyle(
                          fontFamily: MyPageFonts.ui,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                          color: Color(0x99FFFFFF),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (valueLabel != null)
              Text(
                valueLabel!,
                style: const TextStyle(
                  fontFamily: MyPageFonts.ui,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: Color(0x99FFFFFF),
                ),
              )
            else if (!isDanger)
              const Icon(
                Icons.chevron_right_rounded,
                color: Color(0x99FFFFFF),
              ),
          ],
        ),
      ),
    );
  }
}

/// README §S12 알림 토글 행: 행 padding 17 0, 제목 15px/600 + 우측 Switch.
class _SettingsToggleRow extends StatelessWidget {
  const _SettingsToggleRow({
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 13),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0x29FFFFFF), width: 1)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontFamily: MyPageFonts.ui,
                fontWeight: FontWeight.w600,
                fontSize: 15,
                color: Colors.white,
              ),
            ),
          ),
          Switch.adaptive(
            value: value,
            onChanged: onChanged,
            activeThumbColor: Colors.white,
            activeTrackColor: MyPageColors.red,
            inactiveThumbColor: Colors.white,
            inactiveTrackColor: const Color(0x1F2A1F14),
          ),
        ],
      ),
    );
  }
}
