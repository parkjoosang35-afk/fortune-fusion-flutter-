import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import '../../auth/application/auth_provider.dart';
import '../../notification/data/notification_preference_repository.dart';
import 'app_info_screen_v3.dart';
import 'birth_info_screen_v3.dart';
import 'policy_document_screen_v3.dart';
import 'real_name_screen_v3.dart';
import 'theme/mypage_v3_icons.dart';
import 'theme/mypage_v3_theme.dart';
import 'theme/mypage_v3_widgets.dart';
import 'withdraw_screen_v3.dart';

/// [마이페이지 v3 리뉴얼 — S12 설정]
///
/// `design_handoff_mypage_v3.zip` README §4 S12 스펙(그룹 라벨 13px/700
/// `--mp-gold`, 행은 `MpV3Panel` 평면 리스트, 구분선 `hair2`)에 따른 신규
/// 화면이다. 직전 "미니멀(한지 크림)" 버전(`settings_minimal_screen.dart`)을
/// 대체하며, 기존 파일은 프로젝트 관례에 따라 삭제하지 않고 유지한다.
/// `/my/settings` 라우트만 이 화면을 가리키도록 교체한다
/// (S01/S03/S09와 동일한 "신규 파일 + 라우트만 교체" 패턴).
///
/// 데이터 소스/로직은 미니멀 버전과 완전히 동일하게 재사용한다(스킨만 교체):
/// - [AuthProvider]: currentUser(realName/birthDate/birthTime/isLunar/
///   birthTimeUnknown)
/// - [NotificationPreferenceRepository]: getPreferences()/updatePreference()
///   — 서버 화이트리스트(marketing/fortune_update/community 3종)만 그대로
///   노출한다. README가 보여주는 4행(앱 푸시/소원 소식/야간 알림/혜택·이벤트)
///   중 "앱 푸시 알림" 전체 on/off 단일 필드, "야간 알림" 전용 필드는 서버에
///   없다 — README §11 "기획 확인 필요" 항목과 같은 open item이라 새 서버
///   필드를 임의로 만들지 않는다.
/// - "실명 등록·수정"/"이용약관"/"개인정보처리방침"/"계정삭제 안내"/
///   "앱 정보"/"회원탈퇴" 전부 README §4 S14~S17 전용 v3 신규 화면
///   ([RealNameScreenV3]/[PolicyDocumentScreenV3]/[AppInfoScreenV3]/
///   [WithdrawScreenV3])으로 연결한다(기존 미니멀 버전 파일은 삭제하지
///   않고 유지, 호출부만 교체 — 로직은 전부 그대로 재사용).
/// - "출생정보 수정"은 README S13 전용 v3 신규 화면 [BirthInfoScreenV3]
///   (`birth_info_screen_v3.dart`)로 연결한다 — README가 v3에서 유일하게
///   "한자를 모두 한글로" 바꾸라 명시한 화면이라 신규 작성했다.
class SettingsScreenV3 extends StatefulWidget {
  const SettingsScreenV3({super.key});

  @override
  State<SettingsScreenV3> createState() => _SettingsScreenV3State();
}

class _SettingsScreenV3State extends State<SettingsScreenV3> {
  final _notificationPrefRepo = NotificationPreferenceRepository();
  List<NotificationPreferenceItem> _notificationPrefs = [];
  bool _notificationPrefsLoading = true;
  final ScrollController _scrollController = ScrollController();
  bool _stuck = false;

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
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    final stuck = _scrollController.offset > 8;
    if (stuck != _stuck) setState(() => _stuck = stuck);
  }

  Future<void> _loadAppVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      setState(() => _appVersionLabel = info.version);
    } catch (e) {
      debugPrint('[SettingsScreenV3] [_loadAppVersion] 실패 -> $e');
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
      // 되돌림" 스펙 그대로 — 미니멀 버전과 동일 로직).
      setState(() => _notificationPrefs[index] = item);
      showMpV3Toast(context, result.errorMessage ?? '설정 저장에 실패했습니다.');
    }
  }

  /// README S13 스펙의 "1980.08.09 양력 · 巳時" 포맷 서브텍스트.
  /// 12지지 시간대 경계값은 명리학 고정 관례값이라 하드코딩한다(미니멀
  /// 버전과 동일 — 정통사주 엔진과는 무관한 표시용 텍스트).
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

  String? _hourZhiLabel(int hour) {
    if (hour < 0 || hour > 23) return null;
    final index = ((hour + 1) ~/ 2) % 12;
    return _hourZhiNames[index];
  }

  void _openPolicyDocument(BuildContext context, String title, String path) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PolicyDocumentScreenV3(title: title, path: path),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final isLoggedIn = auth.isLoggedIn;
    final user = auth.currentUser;

    return Scaffold(
      backgroundColor: MpV3Colors.bgBottom,
      body: MpV3Background(
        child: SafeArea(
          child: Column(
            children: [
              MpV3AppHeader(
                title: '설정',
                stuck: _stuck,
                onBack: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: ListView(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(
                    MpV3Spacing.subX,
                    4,
                    MpV3Spacing.subX,
                    40,
                  ),
                  children: [
                    if (isLoggedIn) ...[
                      const _GroupLabel('계정'),
                      MpV3Panel(
                        child: Column(
                          children: [
                            // [마이페이지 — 가입 경로 표시, 2026-12] 카카오/
                            // 구글/이메일 중 어떤 방법으로 가입했는지는
                            // 사용자가 임의로 바꿀 수 있는 값이 아니므로
                            // (탭해도 이동할 화면이 없음) chevron 없는 순수
                            // 정보 표시 행으로 둔다. onTap은 UI 패턴 유지를
                            // 위해 빈 콜백을 넘긴다.
                            _SettingsRow(
                              icon: 'idcard',
                              title: '가입 방법',
                              valueLabel: user?.signupChannelLabel ?? '-',
                              onTap: () {},
                            ),
                            const _RowDivider(),
                            _SettingsRow(
                              icon: 'idcard',
                              title: '실명 등록 · 수정',
                              subtitle: (user?.realName == null ||
                                      user!.realName!.trim().isEmpty)
                                  ? '미등록'
                                  : user.realName,
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const RealNameScreenV3(),
                                ),
                              ),
                            ),
                            const _RowDivider(),
                            _SettingsRow(
                              icon: 'moon',
                              title: '출생정보 수정',
                              subtitle: _birthSubtitle(user),
                              showDivider: false,
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const BirthInfoScreenV3(),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const _GroupLabel('알림'),
                    MpV3Panel(
                      child: _notificationPrefsLoading
                          ? const Padding(
                              padding: EdgeInsets.symmetric(vertical: 24),
                              child: Center(
                                child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: MpV3Colors.gold,
                                  ),
                                ),
                              ),
                            )
                          : Column(
                              children: [
                                for (var i = 0;
                                    i < _notificationPrefs.length;
                                    i++) ...[
                                  if (i > 0) const _RowDivider(),
                                  _SettingsToggleRow(
                                    title: _categoryLabels[
                                            _notificationPrefs[i].category] ??
                                        _notificationPrefs[i].category,
                                    value: _notificationPrefs[i].isEnabled,
                                    onChanged: (v) => _toggleNotificationPref(
                                      _notificationPrefs[i],
                                      v,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                    ),
                    const _GroupLabel('약관 및 정책'),
                    MpV3Panel(
                      child: Column(
                        children: [
                          _SettingsRow(
                            icon: 'doc',
                            title: '이용약관',
                            onTap: () => _openPolicyDocument(
                                context, '이용약관', '/terms'),
                          ),
                          const _RowDivider(),
                          _SettingsRow(
                            icon: 'shieldok',
                            title: '개인정보처리방침',
                            onTap: () => _openPolicyDocument(
                              context,
                              '개인정보처리방침',
                              '/privacy-policy',
                            ),
                          ),
                          const _RowDivider(),
                          _SettingsRow(
                            icon: 'leave',
                            title: '계정삭제 안내',
                            showDivider: false,
                            onTap: () => _openPolicyDocument(
                              context,
                              '계정삭제 안내',
                              '/account-deletion',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const _GroupLabel('앱 정보'),
                    MpV3Panel(
                      child: _SettingsRow(
                        icon: 'info',
                        title: '버전 정보',
                        valueLabel: _appVersionLabel ?? '확인 중...',
                        showDivider: false,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const AppInfoScreenV3(),
                          ),
                        ),
                      ),
                    ),
                    if (isLoggedIn) ...[
                      const SizedBox(height: MpV3Spacing.gapSection),
                      MpV3Panel(
                        child: _SettingsRow(
                          icon: 'logout',
                          title: '회원탈퇴',
                          isDanger: true,
                          showDivider: false,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const WithdrawScreenV3(),
                            ),
                          ),
                        ),
                      ),
                    ],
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

/// README §S12 그룹 라벨: 13px/700 `--mp-gold`, margin 24 0 8.
class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 24, 4, 8),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: MpV3Fonts.ui,
          fontWeight: FontWeight.w700,
          fontSize: 13,
          letterSpacing: 0.2,
          color: MpV3Colors.gold,
        ),
      ),
    );
  }
}

class _RowDivider extends StatelessWidget {
  const _RowDivider();

  @override
  Widget build(BuildContext context) {
    return const Divider(
      height: 1,
      thickness: 1,
      color: MpV3Colors.hair2,
      indent: 18,
      endIndent: 18,
    );
  }
}

/// README §S12 행: 좌측 아이콘 + 제목/서브타이틀 + 우측 값 또는 chevR.
class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.valueLabel,
    this.isDanger = false,
    this.showDivider = true,
  });

  final String icon;
  final String title;
  final String? subtitle;
  final String? valueLabel;
  final VoidCallback onTap;
  final bool isDanger;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final titleColor = isDanger ? MpV3Colors.danger : MpV3Colors.ink;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        child: Row(
          children: [
            SizedBox(
              width: 24,
              child: MpV3Icon(
                icon,
                size: 20,
                color: isDanger ? MpV3Colors.danger : MpV3Colors.gold,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontFamily: MpV3Fonts.ui,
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
                          fontFamily: MpV3Fonts.ui,
                          fontWeight: FontWeight.w500,
                          fontSize: 12,
                          color: MpV3Colors.ink3,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (valueLabel != null)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Text(
                  valueLabel!,
                  style: const TextStyle(
                    fontFamily: MpV3Fonts.ui,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: MpV3Colors.ink3,
                  ),
                ),
              )
            else if (!isDanger)
              const MpV3Icon('chevR', size: 16, color: MpV3Colors.ink3),
          ],
        ),
      ),
    );
  }
}

/// README §S12 알림 토글 행: 제목 15px/600 + 우측 금색 Switch.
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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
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
          Switch.adaptive(
            value: value,
            onChanged: onChanged,
            activeThumbColor: MpV3Colors.onGold,
            activeTrackColor: MpV3Colors.gold,
            inactiveThumbColor: MpV3Colors.ink3,
            inactiveTrackColor: MpV3Colors.btn2,
          ),
        ],
      ),
    );
  }
}
