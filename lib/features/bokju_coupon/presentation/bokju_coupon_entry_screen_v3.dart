import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../mypage/presentation/theme/mypage_v3_icons.dart';
import '../../mypage/presentation/theme/mypage_v3_theme.dart';
import '../../mypage/presentation/theme/mypage_v3_widgets.dart';
import '../application/bokju_coupon_provider.dart';
import 'bokju_coupon_scan_screen.dart';

/// [마이페이지 v3 리뉴얼 — S05 쿠폰 등록]
///
/// `design_handoff_mypage_v3.zip` README §4 S05 스펙("받은 쿠폰 코드를 /
/// 적어 주세요". 밑줄 입력칸(Mono 20px, 대문자, 글자 간격 .3em, 최대
/// 12자). "QR 코드로 스캔하기" 보조 버튼. 안내 2줄. 6자 이상 입력해야 버튼
/// 활성)에 따른 신규 화면이다. 직전 "미니멀(한지 크림)" 버전
/// (`bokju_coupon_entry_minimal_screen.dart`)을 대체하며, 기존 파일은
/// 프로젝트 관례에 따라 삭제하지 않고 유지한다. `/reward/coupon/scan`
/// 라우트만 이 화면을 가리키도록 교체한다.
///
/// [로직은 그대로] 입력받은 코드로 실제 조회/등록을 수행하는 로직
/// (`loadPreview()` → `redeem()` 순차 호출, 에러 코드별 토스트 분기,
/// URL에서 토큰만 추출하는 방어 로직, 대문자 강제 포매터)은 원본
/// `bokju_coupon_entry_minimal_screen.dart`와 완전히 동일하다 — 스킨
/// (색상/폰트/레이아웃 톤)만 v3 Midnight Navy+Gold로 교체했다.
class BokjuCouponEntryScreenV3 extends StatefulWidget {
  const BokjuCouponEntryScreenV3({super.key});

  @override
  State<BokjuCouponEntryScreenV3> createState() =>
      _BokjuCouponEntryScreenV3State();
}

class _BokjuCouponEntryScreenV3State extends State<BokjuCouponEntryScreenV3> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<BokjuCouponProvider>().reset();
    });
    _controller.addListener(() {
      setState(() {});
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  bool get _canSubmit => _controller.text.trim().length >= 6 && !_submitting;

  String _extractToken(String raw) {
    final trimmed = raw.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri != null && uri.pathSegments.isNotEmpty) {
      return uri.pathSegments.last;
    }
    return trimmed;
  }

  Future<void> _submit() async {
    if (!_canSubmit) return;
    final token = _extractToken(_controller.text);
    final provider = context.read<BokjuCouponProvider>();

    setState(() => _submitting = true);
    await provider.loadPreview(token);
    if (!mounted) return;

    if (provider.status == BokjuCouponFlowStatus.error) {
      setState(() => _submitting = false);
      _showErrorToast(provider.errorCode, provider.errorMessage);
      return;
    }

    final preview = provider.preview;
    if (preview == null || !preview.redeemable) {
      setState(() => _submitting = false);
      _showErrorToast(null, preview?.reasonIfNot ?? '쿠폰 코드를 다시 확인해 주세요.');
      return;
    }

    final ok = await provider.redeem();
    if (!mounted) return;
    setState(() => _submitting = false);

    if (!ok) {
      _showErrorToast(provider.errorCode, provider.errorMessage);
      return;
    }

    final result = provider.result;
    if (result == null) return;
    if (!mounted) return;
    showMpV3Toast(context, '복주머니 ${result.grantedAmount}개가 담겼어요');
    Navigator.of(context).pop();
  }

  void _showErrorToast(String? code, String? fallback) {
    final message = switch (code) {
      'ALREADY_USED' || 'COUPON_ALREADY_USED' => '이미 사용한 쿠폰이에요',
      'EXPIRED' => '기간이 지난 쿠폰이에요',
      _ => fallback ?? '쿠폰 코드를 다시 확인해 주세요',
    };
    if (!mounted) return;
    showMpV3Toast(context, message);
  }

  Future<void> _openQrScan() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const BokjuCouponScanScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MpV3Colors.bgBottom,
      body: MpV3Background(
        child: Stack(
          children: [
            SafeArea(
              bottom: false,
              child: Column(
                children: [
                  const MpV3AppHeader(title: '쿠폰 등록'),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(
                        MpV3Spacing.subX,
                        6,
                        MpV3Spacing.subX,
                        24,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 12),
                          // README §4-S05: 히어로 타이틀 26px/800 2줄,
                          // 둘째 줄은 gold2.
                          RichText(
                            text: const TextSpan(
                              style: MpV3TextStyles.hero,
                              children: [
                                TextSpan(text: '받은 쿠폰 코드를\n'),
                                TextSpan(
                                  text: '적어 주세요',
                                  style: TextStyle(color: MpV3Colors.gold2),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            '등록하면 복주머니가 바로 담겨요',
                            style: MpV3TextStyles.body,
                          ),
                          const SizedBox(height: 36),
                          _buildCodeField(),
                          const SizedBox(height: 16),
                          _buildQrButton(),
                          const SizedBox(height: 28),
                          _buildNotice(),
                        ],
                      ),
                    ),
                  ),
                  MpV3Dock(
                    label: _submitting ? '등록 중...' : '등록하기',
                    enabled: _canSubmit,
                    onTap: _canSubmit ? _submit : null,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // README §4-S05: 밑줄형 입력, 포커스 시 금색. Mono 20px, 대문자,
  // letter-spacing .3em, 최대 12자, placeholder SINTONG2026.
  Widget _buildCodeField() {
    return AnimatedBuilder(
      animation: _focusNode,
      builder: (context, child) {
        final focused = _focusNode.hasFocus;
        return Container(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: focused ? MpV3Colors.gold : MpV3Colors.hair,
                width: 1.5,
              ),
            ),
          ),
          padding: const EdgeInsets.only(bottom: 10),
          child: TextField(
            controller: _controller,
            focusNode: _focusNode,
            autofocus: true,
            maxLength: 12,
            textCapitalization: TextCapitalization.characters,
            inputFormatters: [_UpperCaseTextFormatter()],
            keyboardType: TextInputType.visiblePassword,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            cursorColor: MpV3Colors.gold,
            style: const TextStyle(
              fontFamily: MpV3Fonts.mono,
              fontWeight: FontWeight.w500,
              fontSize: 20,
              letterSpacing: 6,
              color: MpV3Colors.ink,
            ),
            decoration: const InputDecoration(
              hintText: 'SINTONG2026',
              hintStyle: TextStyle(
                fontFamily: MpV3Fonts.mono,
                fontWeight: FontWeight.w500,
                fontSize: 20,
                letterSpacing: 6,
                color: MpV3Colors.ink3,
              ),
              border: InputBorder.none,
              isDense: true,
              counterText: '',
            ),
          ),
        );
      },
    );
  }

  // README §4-S05: 보조 버튼 "QR 코드로 스캔하기"(ghost, 1px hair).
  Widget _buildQrButton() {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton(
        onPressed: _openQrScan,
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: MpV3Colors.hair, width: 1),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(MpV3Radius.btn),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const MpV3Icon('qr', size: 18, color: MpV3Colors.ink2),
            const SizedBox(width: 8),
            Text(
              'QR 코드로 스캔하기',
              style: MpV3TextStyles.row.copyWith(
                color: MpV3Colors.ink2,
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // README §4-S05: 안내 2줄, 좌측 1px 라인.
  Widget _buildNotice() {
    return Container(
      padding: const EdgeInsets.only(left: 14),
      decoration: const BoxDecoration(
        border: Border(left: BorderSide(color: MpV3Colors.hair, width: 1)),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('쿠폰은 계정당 한 번만 쓸 수 있어요', style: MpV3TextStyles.caption),
          SizedBox(height: 4),
          Text('유효기간이 지난 쿠폰은 등록되지 않아요', style: MpV3TextStyles.caption),
        ],
      ),
    );
  }
}

/// 입력을 항상 대문자로 강제한다(README §4-S05: "대문자" 표기).
class _UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return newValue.copyWith(
      text: newValue.text.toUpperCase(),
      selection: newValue.selection,
    );
  }
}
