// 공용 NavPill(뒤로가기+귀인지도 홈) + "귀인지도 홈으로 갈까요" 확인시트.
// app2/fx2.jsx › NavPill() · shell2.jsx › app.back()/app.exitHome()/exitAsk 1:1.
//
// [버그수정 — 전수 감사로 발견] 원본은 TopBar(nav=true)가 기본값이라 모든 메인
// 화면(홈·탐색·알림·꾸미기·보관함·캐릭터샵·타인의 소원방) 좌상단에 NavPill이
// 항상 떠 있다. 기존 Flutter 구현은 WrNavPill 클래스만 존재할 뿐(Welcome 화면
// 전용) 다른 화면 어디에도 쓰이지 않았다. 이 파일은 WrNavPill을 재노출하고,
// "뒤로가기 히스토리가 없으면(=탭 루트) 귀인지도 홈 확인" 로직은 Flutter
// Navigator 1.0 + IndexedStack 구조에 맞춰 단순화한다:
//   - onBack(): Navigator.maybePop()으로 push된 화면(캐릭터샵/타인방 등)에서는
//     그냥 뒤로 가고, WishRoomShell 탭 루트(= push된 라우트가 없음)에서는
//     원본과 동일하게 exitAsk 확인시트를 띄운다.
//   - onExitHome(): 원본처럼 확인 없이 곧장 앱 루트로 돌아간다(= 소원방 모듈
//     전체 종료, popUntil(isFirst)).
import 'package:flutter/material.dart';
import '../core/theme/wr_theme.dart';
import '../application/wishroom_provider.dart';
import 'package:provider/provider.dart';

export '../features/intro/wish_room_intro_screen.dart' show WrNavPill;

/// 소원방 모듈 전체를 벗어나 앱 홈으로. app2 exitHome() 1:1.
void wrExitHome(BuildContext context) {
  Navigator.of(context).popUntil((r) => r.isFirst);
}

/// 작성 화면 등 중첩 경로에서도 캐릭터 창 하나만 닫지 않고 탭 셸로 복귀한다.
void wrReturnToTab(BuildContext context, int index) {
  final provider = context.read<WishRoomProvider>();
  provider.requestTab(index);
  var foundShell = false;
  final navigator = Navigator.of(context);
  navigator.popUntil((route) {
    foundShell = route.settings.name == '/wishroom-shell';
    return foundShell || route.isFirst;
  });
  if (!foundShell) {
    // 첫 인트로에서 작성 화면으로 진입했다면 아직 셸이 없으므로 게이트로 이동.
    navigator.pushNamed('/wish-room');
  }
}

/// 탭 루트(= 더 이상 pop할 화면이 없음)에서 호출되는 뒤로가기.
/// Navigator.maybePop()이 실패(= 이 라우트가 네비게이션 스택의 바닥)하면
/// "귀인지도 홈으로 갈까요" 확인시트를 띄운다. push된 화면(캐릭터샵·타인의
/// 소원방 등)에서는 그냥 maybePop()만으로 충분하므로 이 함수를 쓰지 않는다.
Future<void> wrBackOrAskExit(BuildContext context, {String? message}) async {
  final popped = await Navigator.of(context).maybePop();
  if (popped || !context.mounted) return;
  _showExitAskSheet(context, message: message);
}

void _showExitAskSheet(BuildContext context, {String? message}) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    // [버그수정 — 실기기 재현, other_room_screen.dart와 동일 원인] 아래
    // builder가 반환하는 Container를 SafeArea(top:false)로 감싸 맨 아래 CTA가
    // 안드로이드 하단 제스처 네비게이션 바에 가리지 않게 한다.
    builder: (sheetCtx) => SafeArea(top: false, child: Container(
      decoration: WrDeco.sheet,
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
      // [반응형 화면 규격 통일 지시서] 이 시트는 소원방 탭 루트 화면들
      // (complete/decor/explore/notifications/main_room/vault)의 공용
      // 뒤로가기(wrBackOrAskExit)에서 공통으로 뜨는데, 기존 고정
      // Column(mainAxisSize: min)에 SingleChildScrollView 보호가 없어
      // 작은 화면(320px대) + 큰 textScale(1.5배 이상) 조합에서 세로
      // RenderFlex 오버플로가 발생했다(실측 56px/204px/365px, textScale
      // 1.5/2.0/2.5). 내용이 화면보다 작을 때는 기존과 시각적으로 동일하고,
      // 넘칠 때만 스크롤되도록 SingleChildScrollView로 감싼다 — 디자인/
      // 문구/버튼 변경 없음.
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🕯', style: TextStyle(fontSize: 48)),
            const SizedBox(height: 10),
            Text('귀인지도 홈으로 갈까요', style: WrF.display(18)),
            const SizedBox(height: 6),
            Text(
              message ?? '촛불은 계속 켜져 있어요. 언제든 다시 오세요.',
              textAlign: TextAlign.center,
              style: WrF.body(13, color: WrC.muted, height: 1.6),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(sheetCtx).pop(),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: WrC.line),
                    ),
                    child: Text('머무를게요', style: WrF.body(13, color: WrC.fg)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(sheetCtx).pop();
                      wrExitHome(context);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: WrC.blossom,
                    ),
                    child: const Text(
                      '홈으로',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    )),
  );
}
