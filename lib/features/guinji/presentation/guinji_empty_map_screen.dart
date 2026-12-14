import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/app_toast.dart';
import '../application/guinji_provider.dart';
import '../theme/guinji_theme.dart';
import '../widgets/guinji_bg_atmosphere.dart';
import 'guinji_share_screen.dart';
import '../../../theme/app_background.dart';

/// 귀인지도(Guinji Map) — 04. 빈 지도 화면(🔴 바이럴의 첫 화면).
///
/// [귀인지도 실구현] 아직 아무도 참여하지 않은 상태(서버 `GET
/// /guinji/maps/me`의 members가 비어있음)의 빈 궤도(5개 관계유형 링) +
/// 안내 문구 + 초대 CTA 2단. "첫 지인 초대하기"는 공유(S8) 화면으로
/// 이동하고, "링크 복사해서 보내기" Ghost CTA는 1회용 초대 토큰을 발급받아
/// 그 링크를 클립보드에 복사한다.
///
/// [Plan B — 1회용 초대 토큰] 예전에는 [GuinjiProvider.mapToken](영구
/// 토큰)을 그대로 복사했는데, 서버의 `/g/{token}` 계열 라우트가 더 이상
/// 영구 토큰을 조회하지 않아(`GuinjiInvite.token`만 조회) 이 버튼으로
/// 복사한 링크는 실제로는 전부 404였다. 탭할 때마다
/// `GuinjiProvider.issueInviteLink()`로 새 1회용 토큰을 먼저 발급받은 뒤
/// 그 토큰으로 링크를 만든다(`guinji_map_share_screen.dart`의
/// `_issueAndShareGuinjiInvite`와 동일한 패턴).
class GuinjiEmptyMapScreen extends StatelessWidget {
  const GuinjiEmptyMapScreen({super.key});

  /// [V2 전환] 6종 관계유형(orbit 0→5, 안쪽→바깥쪽) 링 반지름/색상 순서.
  /// 기존 12종 시절 상수(relationJoryeok 등, 폐기된 코드)를 참조하던
  /// 자리를 V2 6종 색상으로 교체했다.
  static const List<double> _ringRadii = [55, 78, 100, 122, 144, 164];
  static const List<Color> _ringColors = [
    GuinjiColors.relationCheonGwii,
    GuinjiColors.relationHap,
    GuinjiColors.relationSangSaeng,
    GuinjiColors.relationSangGeuk,
    GuinjiColors.relationBiHwa,
    GuinjiColors.relationChung,
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppBackground.base,
      body: Stack(
        children: [
          const Positioned.fill(child: GuinjiBgAtmosphere()),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _IconButton(
                        icon: Icons.arrow_back,
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                      const SizedBox(width: 36),
                      const SizedBox(width: 36),
                    ],
                  ),
                  Expanded(
                    child: Center(
                      child: SizedBox(
                        width: 300,
                        height: 300,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            for (var i = 0; i < _ringRadii.length; i++)
                              _DashedRing(
                                radius: _ringRadii[i],
                                color: _ringColors[i],
                              ),
                            _MeNode(),
                            const Positioned(
                              top: 20,
                              child: _HintPill('WAITING FOR 貴'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const _DoryeongHint(),
                  const SizedBox(height: 12),
                  const Text(
                    '지도가 비어 있어요',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: GuinjiFonts.display,
                      fontWeight: FontWeight.w900,
                      fontSize: 22,
                      height: 1.2,
                      letterSpacing: -0.4,
                      color: GuinjiColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    '지인 한 분만 초대해도\n어떤 결의 사람인지 바로 알 수 있어요.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: GuinjiFonts.body,
                      fontSize: 12,
                      height: 1.5,
                      color: GuinjiColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _PrimaryCta(
                    // [2027-03 초대 용어 통일 — "설계 리포트" 승인분 안 A]
                    // 귀인지도/궁합지도 전역에서 "지인 초대하기"·"귀인
                    // 초대하기"·"초대장 만들기" 등으로 제각각이던 문구를
                    // "초대장 보내기" 하나로 통일한다(대표 피드백 — 같은
                    // 기능인데 이름이 달라 혼란). 동작(ShareScreen 이동)은
                    // 변경하지 않는다.
                    label: '첫 초대장 보내기',
                    onPressed: () {
                      // [Phase G-6] 공유(S8) 화면이 완성되어 실제로 연결한다.
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const GuinjiShareScreen(),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                  _GhostCta(
                    label: '링크 복사해서 카톡으로 보내기',
                    onPressed: () async {
                      final provider = context.read<GuinjiProvider>();
                      final token = await provider.issueInviteLink();
                      if (!context.mounted) return;
                      if (token == null) {
                        AppToast.show(
                          context,
                          provider.error ?? '링크 발급에 실패했습니다. 잠시 후 다시 시도해 주세요.',
                        );
                        return;
                      }
                      await Clipboard.setData(
                        ClipboardData(text: buildGuinjiInviteLink(token)),
                      );
                      if (!context.mounted) return;
                      AppToast.show(context, '링크를 복사했어요.');
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _IconButton extends StatelessWidget {
  const _IconButton({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: GuinjiColors.surfaceCard,
      shape: const CircleBorder(
        side: BorderSide(color: GuinjiColors.surfaceCardBorder),
      ),
      child: InkWell(
        onTap: onPressed,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 36,
          height: 36,
          child: Icon(icon, size: 18, color: GuinjiColors.textPrimary),
        ),
      ),
    );
  }
}

/// 5유형 관계 링 중 하나를 그리는 점선 원.
class _DashedRing extends StatelessWidget {
  const _DashedRing({required this.radius, required this.color});

  final double radius;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: radius * 2,
      height: radius * 2,
      child: CustomPaint(
        painter: _DashedCirclePainter(color: color.withValues(alpha: 0.35)),
      ),
    );
  }
}

class _DashedCirclePainter extends CustomPainter {
  _DashedCirclePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    const dashLength = 4.0;
    const gapLength = 4.0;
    final circumference = 2 * 3.14159265 * radius;
    final dashCount = (circumference / (dashLength + gapLength)).floor();
    final anglePerDash = (2 * 3.14159265) / dashCount;
    for (var i = 0; i < dashCount; i++) {
      final startAngle = i * anglePerDash;
      final sweepAngle = anglePerDash * (dashLength / (dashLength + gapLength));
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweepAngle,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DashedCirclePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// 중앙 "나" 노드.
class _MeNode extends StatelessWidget {
  const _MeNode();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: GuinjiColors.lavender,
        boxShadow: const [
          BoxShadow(color: GuinjiColors.glowShadow, blurRadius: 16),
        ],
      ),
      child: const Text(
        '나',
        style: TextStyle(
          fontFamily: GuinjiFonts.body,
          fontWeight: FontWeight.w700,
          fontSize: 14,
          color: GuinjiColors.ink,
        ),
      ),
    );
  }
}

class _HintPill extends StatelessWidget {
  const _HintPill(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: GuinjiColors.backgroundDeep.withValues(alpha: 0.7),
        border: Border.all(
          color: GuinjiColors.surfaceCardBorder,
          style: BorderStyle.solid,
        ),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontFamily: GuinjiFonts.mono,
          fontSize: 10,
          letterSpacing: 2.0,
          color: GuinjiColors.textSecondary,
        ),
      ),
    );
  }
}

/// 안내 말풍선.
class _DoryeongHint extends StatelessWidget {
  const _DoryeongHint();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: GuinjiColors.surfaceCard,
        border: Border.all(color: GuinjiColors.surfaceCardBorder),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Text(
        '아직 아무도\n만나지 않았어요',
        style: TextStyle(
          fontFamily: GuinjiFonts.body,
          fontWeight: FontWeight.w500,
          fontSize: 12,
          height: 1.4,
          color: GuinjiColors.textPrimary,
        ),
      ),
    );
  }
}

class _PrimaryCta extends StatelessWidget {
  const _PrimaryCta({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Material(
        color: GuinjiColors.lavender,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 15),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              boxShadow: const [
                BoxShadow(
                  color: GuinjiColors.glowShadow,
                  blurRadius: 20,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  '+ ',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: GuinjiColors.ink,
                  ),
                ),
                Text(
                  label,
                  style: const TextStyle(
                    fontFamily: GuinjiFonts.body,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: GuinjiColors.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GhostCta extends StatelessWidget {
  const _GhostCta({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              border: Border.all(color: GuinjiColors.surfaceCardBorder),
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: const TextStyle(
                fontFamily: GuinjiFonts.ui,
                fontWeight: FontWeight.w500,
                fontSize: 12,
                color: GuinjiColors.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
