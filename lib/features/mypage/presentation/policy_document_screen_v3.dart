import 'package:flutter/material.dart';

import '../../../core/config/env_config.dart';
import '../../guinji/presentation/guinji_policy_webview.dart';
import 'theme/mypage_v3_theme.dart';
import 'theme/mypage_v3_widgets.dart';

/// [마이페이지 v3 리뉴얼 — S15 약관 문서]
///
/// `design_handoff_mypage_v3.zip` README §4 S15 스펙에 따른 신규 화면이다.
/// 직전 "미니멀(한지 크림)" 버전(`policy_document_minimal_screen.dart`)을
/// 대체하며, 기존 파일은 프로젝트 관례에 따라 삭제하지 않고 유지한다.
///
/// README는 조항 타이포(Mono "시행일 2026 · 01 · 01", 제목 15px/800, 본문
/// 13px/1.8)를 명시하면서도 "실제 원문은 관리자 페이지(CMS)나 웹뷰로
/// 불러오기"라고 분명히 밝히고 있다 — 미니멀 버전과 완전히 동일하게
/// [PolicyWebView](`guinji_policy_webview.dart` 조건부 export)를 그대로
/// 재사용해 admin_web이 서빙하는 실제 약관 페이지를 불러온다("로직은
/// 그대로, 스킨만 교체" 원칙). admin_web 쪽 페이지 자체(조항 제목/본문
/// 스타일 포함)는 변경하지 않는다.
class PolicyDocumentScreenV3 extends StatelessWidget {
  const PolicyDocumentScreenV3({
    super.key,
    required this.title,
    required this.path,
  });

  /// 상단바에 표시할 제목(예: "이용약관", "개인정보처리방침", "계정삭제 안내").
  final String title;

  /// admin_web 기준 상대 경로(예: "/terms", "/privacy-policy",
  /// "/account-deletion").
  final String path;

  @override
  Widget build(BuildContext context) {
    final url = '${EnvConfig.adminApiBaseUrl}$path';
    return Scaffold(
      backgroundColor: MpV3Colors.bgBottom,
      body: MpV3Background(
        child: SafeArea(
          child: Column(
            children: [
              MpV3AppHeader(
                title: title,
                onBack: () => Navigator.of(context).pop(),
              ),
              // 실제 약관 원문은 CMS/웹뷰(admin_web)로 불러온다.
              Expanded(
                child: Container(
                  color: Colors.white,
                  child: PolicyWebView(url: url),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
