// lib/core/responsive/layout_debug.dart
//
// [Phase1 완결] 귀인지도-반응형-개발지시서-v1.md §4에 이름만 명시된
// "debug 모드 계측 오버레이 + overflow 수집" 파일. 세부 스펙이 지시서에
// 없어 다음 설계 원칙으로 직접 구현한다:
//
//   1. kDebugMode(또는 kProfileMode)가 아니면 아무 것도 하지 않는다 —
//      릴리스 빌드 성능/시각에 절대 영향을 주지 않는다(§3 N7 성능 원칙과
//      동일한 정신: 디버그 계측이 프로덕션에 새지 않게 한다).
//   2. "overflow 수집"은 `FlutterError.onError`를 가로채
//      RenderFlex/RenderBox 오버플로 에러 메시지를 누적 기록한다.
//      기존 전역 핸들러(Crashlytics 등)가 있다면 체이닝해 호출하므로
//      이 파일이 다른 에러 리포팅을 가리지 않는다.
//   3. "계측 오버레이"는 화면 한 귀퉁이에 현재 `ResponsiveSpec`
//      (widthClass/heightClass/size/textScale)과 지금까지 수집된
//      overflow 건수를 작게 표시하는 선택적 배지다 — 탭하면 상세 로그를
//      보여준다. 화면 레이아웃 자체에는 관여하지 않는다(Positioned로
//      최상단에 얹는 순수 오버레이).
//   4. 이 파일은 공통 인프라이며 어떤 화면 코드도 참조하지 않는다
//      (1d — "화면 적용 0"). 실제 적용은 추후 `main.dart`/`app.dart`에서
//      `LayoutDebugOverlay`로 앱 전체를 감싸는 것을 호출 측이 선택할 때
//      이루어진다 — 이 커밋 자체는 그 연결을 포함하지 않는다.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'responsive_scope.dart';

/// 수집된 오버플로 1건의 기록.
@immutable
class LayoutOverflowRecord {
  const LayoutOverflowRecord({required this.message, required this.timestamp});

  final String message;
  final DateTime timestamp;
}

/// 디버그 전용 레이아웃 계측 저장소. `kDebugMode`가 아니면 아무 동작도
/// 하지 않는 no-op으로 동작한다.
abstract final class LayoutDebug {
  static final ValueNotifier<List<LayoutOverflowRecord>> overflows =
      ValueNotifier<List<LayoutOverflowRecord>>(const []);

  static bool _installed = false;

  /// `FlutterError.onError`를 가로채 오버플로 에러를 [overflows]에
  /// 누적한다. 앱 부팅 시 1회만 호출하면 된다(중복 호출은 안전하게
  /// 무시된다). 기존 핸들러가 있으면 먼저 호출해 체이닝한다.
  static void install() {
    if (!kDebugMode || _installed) return;
    _installed = true;

    final previousOnError = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) {
      previousOnError?.call(details);
      final summary = details.summary.toString();
      final isOverflow =
          summary.contains('overflowed') || summary.contains('RenderFlex');
      if (isOverflow) {
        overflows.value = [
          ...overflows.value,
          LayoutOverflowRecord(message: summary, timestamp: DateTime.now()),
        ];
      }
    };
  }

  /// 테스트/핫리스타트 사이 상태를 비운다.
  static void reset() {
    overflows.value = const [];
  }
}

/// 디버그 모드에서만 화면 모서리에 현재 [ResponsiveSpec] 판정과 누적
/// overflow 건수를 보여주는 얇은 배지. 릴리스 빌드에서는 [child]를
/// 그대로 반환한다(오버레이 자체가 트리에 들어가지 않음).
class LayoutDebugOverlay extends StatelessWidget {
  const LayoutDebugOverlay({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!kDebugMode) return child;

    return Stack(
      children: [
        child,
        Positioned(right: 4, top: 4, child: SafeArea(child: _DebugBadge())),
      ],
    );
  }
}

class _DebugBadge extends StatelessWidget {
  const _DebugBadge();

  @override
  Widget build(BuildContext context) {
    final spec = context.spec;
    return ValueListenableBuilder<List<LayoutOverflowRecord>>(
      valueListenable: LayoutDebug.overflows,
      builder: (context, records, _) {
        final hasOverflow = records.isNotEmpty;
        return GestureDetector(
          onTap: () => _showLog(context, records),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
              color: (hasOverflow ? Colors.red : Colors.black87).withValues(
                alpha: 0.7,
              ),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              '${spec.widthClass.name}/${spec.heightClass.name} '
              '${spec.size.width.toStringAsFixed(0)}x'
              '${spec.size.height.toStringAsFixed(0)} '
              '@${spec.textScale.toStringAsFixed(1)}'
              '${hasOverflow ? ' ⚠${records.length}' : ''}',
              style: const TextStyle(color: Colors.white, fontSize: 10),
            ),
          ),
        );
      },
    );
  }

  void _showLog(BuildContext context, List<LayoutOverflowRecord> records) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Overflow 로그 (${records.length}건)'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final r in records.reversed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    '${r.timestamp.toIso8601String()}\n${r.message}',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              LayoutDebug.reset();
              Navigator.of(context).pop();
            },
            child: const Text('초기화'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('닫기'),
          ),
        ],
      ),
    );
  }
}
