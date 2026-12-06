import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../attendance/application/attendance_provider.dart';
import '../../auth/application/auth_provider.dart';
import '../../fortune/shared/data/reading_artifact_store.dart';
import '../../pass/application/pass_provider.dart';
import '../../wallet/application/wallet_provider.dart';
import '../../wishroom/application/wishroom_provider.dart';
import '../../wishroom/data/models.dart';
import 'theme/mypage_v3_theme.dart';
import 'theme/mypage_v3_widgets.dart';

/// [마이페이지 v3 리뉴얼 — S17 회원탈퇴]
///
/// `design_handoff_mypage_v3.zip` README §4 S17 스펙(히어로 타이틀, 리드
/// 문단, "사라지는 항목" dashed 구분선 표 — 값은 `--mp-gold-2`, 체크박스로
/// 게이팅되는 CTA, D3 확인 다이얼로그)에 따른 신규 화면이다. 직전
/// "미니멀(한지 크림)" 버전(`withdraw_minimal_screen.dart`)을 대체하며,
/// 기존 파일은 프로젝트 관례에 따라 삭제하지 않고 유지한다. `settings_screen_v3`
/// 의 "회원탈퇴" 행만 이 화면을 가리키도록 교체한다(S01/S03/.../S16과 동일한
/// "신규 파일 + 호출부만 교체" 패턴).
///
/// [데이터 소스 — 로직은 미니멀 버전과 완전히 동일, 새 서버 API 없음]
/// - 보유 복주머니: [WalletProvider.balance].
/// - 밝히고 있는 소원: [WishRoomProvider.room]이 null이 아니고 상태가
///   SEALED/ARCHIVED가 아니면 1, 아니면 0 (`vault_screen.dart`와 동일 관례).
/// - 저장한 풀이: [ReadingArtifactStore.list().length] (로컬 저장소, 최대
///   12개).
/// - 연속 출석: [AttendanceProvider.streak].
/// 화면 진입 시 각 Provider의 `load()`/`loadMyRoom()`을 호출해 최신값을
/// 보장한다(이미 로드돼 있어도 재호출은 안전).
///
/// [D3 확인 다이얼로그] README §4 D3 스펙 그대로 기존 `showMpV3ConfirmDialog()`
/// 공용 위젯(icon: 'leave')을 재사용한다 — 미니멀 버전처럼 다이얼로그를 이
/// 화면에 직접 복제하지 않는다(v3에서는 이미 공용 위젯이 존재하므로).
///
/// [제출 흐름 — 미니멀 버전과 동일 순서]
/// D3 확인 → [PassProvider.resetOnLogout()](인증 토큰이 아직 살아있는 동안
/// 먼저 호출해 서버측 프리패스를 만료) → [AuthProvider.withdraw()] → 성공 시
/// `/login`으로 이동, 실패 시 토스트.
class WithdrawScreenV3 extends StatefulWidget {
  const WithdrawScreenV3({super.key});

  @override
  State<WithdrawScreenV3> createState() => _WithdrawScreenV3State();
}

class _WithdrawScreenV3State extends State<WithdrawScreenV3> {
  bool _checked = false;
  bool _submitting = false;

  int? _savedReadingsCount;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<WalletProvider>().load();
      context.read<AttendanceProvider>().load();
      context.read<WishRoomProvider>().loadMyRoom();
      _loadSavedReadingsCount();
    });
  }

  Future<void> _loadSavedReadingsCount() async {
    final items = await ReadingArtifactStore.list();
    if (!mounted) return;
    setState(() => _savedReadingsCount = items.length);
  }

  Future<void> _confirmWithdraw(BuildContext context) async {
    // README §4 D3: "정말 떠나시겠어요" — 아이콘 leave.
    final confirmed = await showMpV3ConfirmDialog(
      context,
      icon: 'leave',
      title: '정말 떠나시겠어요',
      message: '담아둔 소원과 복주머니가\n모두 사라져요',
      confirmLabel: '탈퇴',
      danger: true,
    );
    if (!confirmed || !context.mounted) return;

    setState(() => _submitting = true);

    // [6-6 QA Low#5 최소 수정과 동일한 순서] 인증 토큰이 아직 살아있는
    // 동안(AuthProvider.withdraw()가 토큰을 지우기 전) PassProvider.
    // resetOnLogout()을 먼저 호출해 서버측 프리패스를 만료시킨다.
    await context.read<PassProvider>().resetOnLogout();
    if (!context.mounted) return;

    final ok = await context.read<AuthProvider>().withdraw();
    if (!context.mounted) return;

    if (ok) {
      Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
    } else {
      setState(() => _submitting = false);
      showMpV3Toast(context, '탈퇴 처리에 실패했습니다.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final wallet = context.watch<WalletProvider>();
    final attendance = context.watch<AttendanceProvider>();
    final wishRoom = context.watch<WishRoomProvider>();

    final pouchCount = wallet.balance;
    final room = wishRoom.room;
    final hasActiveWish =
        room != null &&
        room.status != RoomStatus.SEALED &&
        room.status != RoomStatus.ARCHIVED;
    final wishCount = hasActiveWish ? 1 : 0;
    final savedReadingsCount = _savedReadingsCount ?? 0;
    final streakCount = attendance.streak;

    return Scaffold(
      backgroundColor: MpV3Colors.bgBottom,
      body: MpV3Background(
        child: SafeArea(
          child: Column(
            children: [
              MpV3AppHeader(
                title: '회원탈퇴',
                onBack: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    MpV3Spacing.subX,
                    20,
                    MpV3Spacing.subX,
                    140,
                  ),
                  children: [
                    const Text(
                      '떠나시기 전에\n한 번만 살펴봐 주세요',
                      style: MpV3TextStyles.hero,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      '탈퇴하면 아래 기록이 모두 사라지고\n다시 되돌릴 수 없어요',
                      style: MpV3TextStyles.body,
                    ),
                    // README ".lose" — 행 사이 dashed 구분선, 값은 gold2.
                    Padding(
                      padding: const EdgeInsets.only(top: 24),
                      child: Column(
                        children: [
                          _LoseRow(
                            label: '보유 복주머니',
                            value: '$pouchCount개',
                          ),
                          _LoseRow(
                            label: '밝히고 있는 소원',
                            value: '$wishCount개',
                          ),
                          _LoseRow(
                            label: '저장한 풀이',
                            value: '$savedReadingsCount개',
                          ),
                          _LoseRow(
                            label: '연속 출석',
                            value: '$streakCount일',
                            showDivider: false,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    InkWell(
                      onTap: () => setState(() => _checked = !_checked),
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _CheckBox(checked: _checked),
                            const SizedBox(width: 10),
                            const Text(
                              '위 내용을 확인했어요',
                              style: TextStyle(
                                fontFamily: MpV3Fonts.ui,
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: MpV3Colors.ink2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              MpV3Dock(
                label: _submitting ? '처리 중...' : '탈퇴하기',
                enabled: _checked && !_submitting,
                onTap: (_checked && !_submitting)
                    ? () => _confirmWithdraw(context)
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// README ".lose div" — 행 사이 가로 점선 구분선, 값은 `--mp-gold-2`로
/// 통일한다(미니멀 버전은 빨강이었으나 v3는 danger색 대신 gold2 사용 —
/// README S17 스펙 "값은 --mp-gold-2" 그대로).
class _LoseRow extends StatelessWidget {
  const _LoseRow({
    required this.label,
    required this.value,
    this.showDivider = true,
  });

  final String label;
  final String value;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontFamily: MpV3Fonts.ui,
              fontWeight: FontWeight.w500,
              fontSize: 15,
              color: MpV3Colors.ink,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontFamily: MpV3Fonts.ui,
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: MpV3Colors.gold2,
            ),
          ),
        ],
      ),
    );
    if (!showDivider) return row;
    return CustomPaint(
      painter: _DashedBottomLinePainter(color: MpV3Colors.hair),
      child: row,
    );
  }
}

/// 단일 가로 점선(해당 위젯 하단에만)을 그리는 경량 CustomPainter.
/// README ".lose div{border-bottom:1px dashed var(--hair)}" 스펙 전용.
class _DashedBottomLinePainter extends CustomPainter {
  const _DashedBottomLinePainter({required this.color});
  final Color color;

  static const double _dashWidth = 4;
  static const double _dashGap = 3;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    double x = 0;
    final y = size.height - 0.5;
    while (x < size.width) {
      canvas.drawLine(Offset(x, y), Offset(x + _dashWidth, y), paint);
      x += _dashWidth + _dashGap;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBottomLinePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// 22px 체크박스(선택 시 금색 배경+남색 체크) — `birth_info_screen_v3.dart`
/// `_CheckBox`와 동일 스펙을 복제(자기완결 관례).
class _CheckBox extends StatelessWidget {
  const _CheckBox({required this.checked});
  final bool checked;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: MpV3Motion.durUi,
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: checked ? MpV3Colors.gold : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: checked ? MpV3Colors.gold : MpV3Colors.hair,
          width: 1.5,
        ),
      ),
      child: checked
          ? const Icon(Icons.check, size: 14, color: MpV3Colors.onGold)
          : null,
    );
  }
}
