import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../guinji/theme/guinji_colors.dart';
import '../../guinji/theme/guinji_typography.dart';
import '../../guinji/widgets/guinji_button.dart';

/// [6-7-4-B-4 전면개정 — 2026-10-29, 리디자인 2026-12] 얼굴관상·손금 기능
/// 진입 시 필요한 "민감정보(얼굴·손바닥 사진) 처리 동의" 1회성 팝업.
///
/// 작업지시(`귀인지도_이용약관_개인정보처리방침_개정판.md` A-4) 원문:
/// "얼굴관상·손금 기능 진입 시 별도 동의 팝업(1회. '사진은 분석에만
/// 사용되며 저장되지 않습니다' 문구 + 동의/거부. 거부 시 해당 기능만
/// 제한)". 개인정보처리방침 1조 다항과 동일한 취지를 유지한다.
///
/// [리디자인 F03/P03] 다이얼로그 2버튼(동의/거부) 구조를 디자인 핸드오프의
/// 4체크(필수3+선택1) 바텀시트 구조로 개편했다. 저장 로직은 보존:
/// `sensitive_photo_consent_$feature` 키는 "필수 3개 모두 체크 + 확인"
/// 시에만 true로 저장(기존과 동일한 "동의=true" 의미), 거부(=닫기)는
/// 저장하지 않아 다음 진입 시 다시 노출된다. [선택] 체크값은 신규 키
/// `reading_keep_text_$feature`(풀이 결과를 글로만 남길지)로 별도 저장한다.
class SensitivePhotoConsentDialog {
  SensitivePhotoConsentDialog._();

  static String _prefsKey(String feature) => 'sensitive_photo_consent_$feature';
  static String _keepTextKey(String feature) => 'reading_keep_text_$feature';

  /// 이미 동의한 적이 있으면 true.
  static Future<bool> hasAgreed(String feature) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_prefsKey(feature)) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> _markAgreed(String feature) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefsKey(feature), true);
    } catch (_) {
      // 저장 실패해도 이번 실행 흐름은 계속 진행(다음 진입 시 재노출될 수 있음).
    }
  }

  /// [선택] "풀이 결과를 글로만 남겨둘게요" 값 저장.
  static Future<void> _saveKeepText(String feature, bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keepTextKey(feature), value);
    } catch (_) {}
  }

  /// [선택] 값 조회 — 보관함 상단 ⋯ 메뉴 "풀이 글 남기기 켜기/끄기" 등에서 사용.
  static Future<bool> getKeepText(String feature) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keepTextKey(feature)) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> setKeepText(String feature, bool value) =>
      _saveKeepText(feature, value);

  /// 이미 동의했으면 즉시 true를 반환하고, 처음이면 팝업을 띄워 사용자의
  /// 선택(동의=true/거부=false)을 반환한다. 동의 시에만 플래그를 저장한다.
  ///
  /// [featureLabel] 예: '관상', '손금' — 팝업 문구에 노출.
  /// [feature] 예: 'face', 'palm' — SharedPreferences 키 구분용.
  static Future<bool> ensureConsent(
    BuildContext context, {
    required String feature,
    required String featureLabel,
  }) async {
    if (await hasAgreed(feature)) return true;
    if (!context.mounted) return false;

    final agreed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _ConsentSheet(feature: feature, featureLabel: featureLabel),
    );

    if (agreed == true) {
      await _markAgreed(feature);
      return true;
    }
    return false;
  }
}

class _ConsentSheet extends StatefulWidget {
  final String feature;
  final String featureLabel;
  const _ConsentSheet({required this.feature, required this.featureLabel});

  @override
  State<_ConsentSheet> createState() => _ConsentSheetState();
}

class _ConsentSheetState extends State<_ConsentSheet> {
  // 필수 3개 + 선택 1개.
  bool _analyze = false; // 필수: 사진 분석 동의
  bool _deleteImmediately = false; // 필수: 즉시 삭제
  bool _over14 = false; // 필수: 만 14세 이상
  bool _keepTextOnly = false; // 선택: 결과를 글로만 남김

  bool get _allRequired => _analyze && _deleteImmediately && _over14;
  bool get _allChecked => _allRequired && _keepTextOnly;

  void _toggleAll(bool value) {
    setState(() {
      _analyze = value;
      _deleteImmediately = value;
      _over14 = value;
      _keepTextOnly = value;
    });
  }

  Future<void> _confirm() async {
    if (!_allRequired) return;
    await SensitivePhotoConsentDialog._saveKeepText(widget.feature, _keepTextOnly);
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  bool get _isFace => widget.feature == 'face';

  @override
  Widget build(BuildContext context) {
    final bodyPart = _isFace ? '얼굴' : '손바닥';
    final analyzeDesc = _isFace
        ? '윤곽과 이목구비의 위치·비율만 재요. 누구인지 알아보는 데에는 쓰지 않아요.'
        : '손금 선의 길이·깊이·기울기만 재요. 지문은 읽지 않아요.';

    // [반응형 화면 규격 통일 지시서] 고정 Column에 SingleChildScrollView
    // 보호가 없으면 작은 화면+큰 textScale 조합에서 세로 오버플로가
    // 발생한다. 내용이 화면보다 작을 때는 시각적으로 동일하고, 넘칠 때만
    // 스크롤되도록 SingleChildScrollView로 감싼다.
    return SafeArea(
      child: Container(
        margin: const EdgeInsets.only(left: 12, right: 12, bottom: 12),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        decoration: BoxDecoration(
          color: GuinjiColors.bg1,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: GuinjiColors.line),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: GuinjiColors.cardAccent,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: GuinjiColors.line),
                    ),
                    child: Text(
                      widget.featureLabel,
                      style: GuinjiType.uiChip.copyWith(
                        fontSize: 12,
                        color: GuinjiColors.glow,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                '$bodyPart 사진을\n잠시 비춰도 될까요',
                style: GuinjiType.h1,
              ),
              const SizedBox(height: 8),
              Text(
                '${widget.featureLabel} 풀이를 위해 카메라로 $bodyPart(을)를 비춰요.\n'
                '아래 내용을 확인한 뒤에 시작할게요.',
                style: GuinjiType.bodySmall,
              ),
              const SizedBox(height: 16),

              // 전체 토글
              _ConsentRow(
                checked: _allChecked,
                required: false,
                title: '모두 확인했어요',
                onTap: () => _toggleAll(!_allChecked),
                emphasized: true,
              ),
              const SizedBox(height: 8),
              Divider(color: GuinjiColors.line, height: 1),
              const SizedBox(height: 8),

              _ConsentRow(
                checked: _analyze,
                required: true,
                title: '$bodyPart 사진 분석에 동의해요',
                desc: analyzeDesc,
                onTap: () => setState(() => _analyze = !_analyze),
              ),
              const SizedBox(height: 10),
              _ConsentRow(
                checked: _deleteImmediately,
                required: true,
                title: '사진은 풀이가 끝나면 바로 지워져요',
                desc: '저장하거나 다른 곳에 보내지 않고, 학습에도 쓰지 않아요.',
                onTap: () => setState(() => _deleteImmediately = !_deleteImmediately),
              ),
              const SizedBox(height: 10),
              _ConsentRow(
                checked: _over14,
                required: true,
                title: '만 14세 이상이에요',
                onTap: () => setState(() => _over14 = !_over14),
              ),
              const SizedBox(height: 10),
              _ConsentRow(
                checked: _keepTextOnly,
                required: false,
                title: '풀이 결과를 글로만 남겨둘게요',
                desc: '사진 없이 풀이 문장과 수치만 나의 기록에서 다시 볼 수 있어요.',
                onTap: () => setState(() => _keepTextOnly = !_keepTextOnly),
              ),

              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  '개인정보 처리방침 자세히 보기 ›',
                  style: GuinjiType.caption.copyWith(
                    decoration: TextDecoration.underline,
                    decorationColor: GuinjiColors.muted,
                  ),
                ),
              ),
              const SizedBox(height: 14),

              Opacity(
                opacity: _allRequired ? 1 : 0.45,
                child: GuinjiPrimaryButton(
                  label: _allRequired
                      ? '동의하고 $bodyPart 비추기'
                      : '필수 항목을 확인해 주세요',
                  onPressed: _allRequired ? _confirm : null,
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: Text('다음에 할게요', style: GuinjiType.caption),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConsentRow extends StatelessWidget {
  final bool checked;
  final bool required;
  final String title;
  final String? desc;
  final VoidCallback onTap;
  final bool emphasized;

  const _ConsentRow({
    required this.checked,
    required this.required,
    required this.title,
    this.desc,
    required this.onTap,
    this.emphasized = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: emphasized
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 10)
            : EdgeInsets.zero,
        decoration: emphasized
            ? BoxDecoration(
                color: checked ? GuinjiColors.cardAccent : GuinjiColors.card,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: GuinjiColors.line),
              )
            : null,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 20,
              height: 20,
              margin: const EdgeInsets.only(top: 1),
              decoration: BoxDecoration(
                color: checked ? GuinjiColors.cta : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: checked ? GuinjiColors.cta : GuinjiColors.line,
                  width: 1.4,
                ),
              ),
              child: checked
                  ? const Icon(Icons.check, size: 14, color: GuinjiColors.ctaInk)
                  : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (!emphasized) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: (required ? GuinjiColors.accent : GuinjiColors.crystal)
                                .withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            required ? '필수' : '선택',
                            style: GuinjiType.monoSm.copyWith(
                              fontSize: 9.5,
                              letterSpacing: 0.2,
                              color: required ? GuinjiColors.accent : GuinjiColors.crystal,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: Text(
                          title,
                          style: emphasized
                              ? GuinjiType.cardTitle
                              : GuinjiType.cardTitle.copyWith(fontSize: 14),
                        ),
                      ),
                    ],
                  ),
                  if (desc != null) ...[
                    const SizedBox(height: 3),
                    Text(desc!, style: GuinjiType.caption.copyWith(height: 1.5)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
