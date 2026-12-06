import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../auth/application/auth_provider.dart';
import '../data/real_name_hanja_store.dart';
import 'theme/mypage_v3_theme.dart';
import 'theme/mypage_v3_widgets.dart';

/// [마이페이지 v3 리뉴얼 — S14 실명 등록]
///
/// `design_handoff_mypage_v3.zip` README §4 S14 스펙("풀이에 쓰일 / 이름을
/// 알려 주세요", 이름 입력칸, 저장)에 따른 신규 화면이다. 직전
/// "미니멀(한지 크림)" 버전(`real_name_minimal_screen.dart`)을 대체하며,
/// 기존 파일은 프로젝트 관례에 따라 삭제하지 않고 유지한다. `settings_
/// screen_v3.dart`의 "실명 등록·수정" 진입점만 이 화면을 가리키도록
/// 교체한다(S01/S03/S09/S12/S13과 동일한 "신규 파일 + 호출부만 교체"
/// 패턴).
///
/// [범위 결정 — 한글/한자 2개 입력의 서로 다른 저장 경로, 미니멀 버전과
/// 완전히 동일]
/// - 이름(한글): 기존 서버 필드 [UserModel.realName]로 저장한다 —
///   [AuthProvider.updateProfile](realName:)을 그대로 호출("로직은 그대로,
///   스킨만 교체" 원칙).
/// - 이름(한자 · 선택): 대응 서버 컬럼이 없어 로컬 전용
///   [RealNameHanjaStore](SharedPreferences 기반)를 그대로 재사용한다.
class RealNameScreenV3 extends StatefulWidget {
  const RealNameScreenV3({super.key});

  @override
  State<RealNameScreenV3> createState() => _RealNameScreenV3State();
}

class _RealNameScreenV3State extends State<RealNameScreenV3> {
  final TextEditingController _koreanController = TextEditingController();
  final TextEditingController _hanjaController = TextEditingController();

  bool _submitting = false;
  bool _hanjaLoaded = false;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().currentUser;
    if (user != null) {
      _koreanController.text = user.realName?.trim() ?? '';
      _loadHanja(user.id);
    } else {
      _hanjaLoaded = true;
    }
  }

  Future<void> _loadHanja(String userId) async {
    final saved = await RealNameHanjaStore.get(userId);
    if (!mounted) return;
    setState(() {
      if (saved != null && saved.isNotEmpty) {
        _hanjaController.text = saved;
      }
      _hanjaLoaded = true;
    });
  }

  @override
  void dispose() {
    _koreanController.dispose();
    _hanjaController.dispose();
    super.dispose();
  }

  Future<void> _submit(BuildContext context) async {
    final korean = _koreanController.text.trim();
    if (korean.isEmpty) {
      showMpV3Toast(context, '이름을 입력해주세요');
      return;
    }

    setState(() => _submitting = true);
    final auth = context.read<AuthProvider>();
    final user = auth.currentUser;
    final ok = await auth.updateProfile(realName: korean);
    if (!context.mounted) return;

    if (!ok) {
      setState(() => _submitting = false);
      showMpV3Toast(
        context,
        auth.lastProfileUpdateError ?? '이름을 저장하지 못했습니다. 다시 시도해주세요.',
      );
      return;
    }

    // [범위 결정] 한자 이름은 로컬 전용 저장소에만 반영한다(서버 왕복
    // 불필요 — RealNameHanjaStore 문서 주석 참고).
    if (user != null) {
      await RealNameHanjaStore.save(user.id, _hanjaController.text);
    }
    if (!context.mounted) return;

    setState(() => _submitting = false);
    showMpV3Toast(context, '이름을 저장했어요');
    Navigator.of(context).pop();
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
                title: '실명 등록',
                onBack: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    MpV3Spacing.subX,
                    6,
                    MpV3Spacing.subX,
                    40,
                  ),
                  children: [
                    const Text(
                      '풀이에 쓰일\n이름을 알려 주세요',
                      style: MpV3TextStyles.hero,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      '성명학 풀이와 궁합에 함께 쓰여요',
                      style: MpV3TextStyles.body,
                    ),
                    const SizedBox(height: 28),
                    const _FieldLabel('이름 (한글)'),
                    _UnderlineInput(
                      controller: _koreanController,
                      hintText: '이름을 입력해주세요',
                    ),
                    const SizedBox(height: 28),
                    const _FieldLabel('이름 (한자 · 선택)'),
                    _UnderlineInput(
                      controller: _hanjaController,
                      hintText: '金瑞娟',
                    ),
                  ],
                ),
              ),
              MpV3Dock(
                label: _submitting ? '저장 중...' : '저장하기',
                enabled: !_submitting && _hanjaLoaded,
                onTap: (_submitting || !_hanjaLoaded)
                    ? null
                    : () => _submit(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(label, style: MpV3TextStyles.caption),
    );
  }
}

class _UnderlineInput extends StatelessWidget {
  const _UnderlineInput({required this.controller, required this.hintText});
  final TextEditingController controller;
  final String hintText;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      maxLength: 12,
      style: const TextStyle(
        fontFamily: MpV3Fonts.ui,
        fontSize: 18,
        color: MpV3Colors.ink,
      ),
      decoration: InputDecoration(
        isDense: true,
        counterText: '',
        hintText: hintText,
        hintStyle: const TextStyle(
          fontFamily: MpV3Fonts.ui,
          fontSize: 18,
          color: MpV3Colors.ink3,
        ),
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        enabledBorder: const UnderlineInputBorder(
          borderSide: BorderSide(color: MpV3Colors.hair, width: 1.5),
        ),
        focusedBorder: const UnderlineInputBorder(
          borderSide: BorderSide(color: MpV3Colors.gold, width: 1.5),
        ),
      ),
    );
  }
}
