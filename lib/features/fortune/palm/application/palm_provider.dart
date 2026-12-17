import 'package:flutter/foundation.dart';
import '../../../../core/utils/load_state.dart';
import '../data/palm_repository.dart';
import '../domain/palm_model.dart';

/// 07단계(추가) §3.3 - AI 손금 Provider
/// 기존 `LoadState<PalmResultModel>` 패턴은 그대로 유지하고,
/// 카메라/갤러리로 선택한 이미지를 임시 보관하는 [selectedImageBytes] 상태를 추가한다.
///
/// 07단계(추가, 수정) §3.3 - Flutter Web은 `dart:io`의 File을 지원하지 않으므로
/// (웹에서 File.readAsBytes 등 호출 시 UnsupportedError 발생), 웹/Android 모두에서
/// 동일하게 동작하는 [Uint8List](바이트 배열) 기반으로 이미지를 보관한다.
class PalmProvider extends ChangeNotifier {
  final PalmRepository _repository;
  PalmProvider(this._repository);

  LoadState<PalmResultModel> _state = const LoadState.initial();
  LoadState<PalmResultModel> get state => _state;

  List<PalmResultModel> _history = [];
  List<PalmResultModel> get history => _history;

  /// [Stage2 결함수정 — 결함-A10-01] 로그아웃 시 이전 계정의 손금 분석
  /// 결과/이력이 잔존해 다음 계정에 노출되지 않도록 초기화한다.
  void clearOnLogout() {
    _state = const LoadState.initial();
    _history = [];
    _leftResult = null;
    _rightResult = null;
    _sequenceActive = false;
    notifyListeners();
  }

  // ───────────────────────── 양손 순차 촬영(C안) ─────────────────────────
  // [손금 왼손→오른손 순차 촬영 — 사용자 결정 C안, 2026-12] 서버에 새
  // "pair" API를 만들지 않고(§ 백엔드 접근 불가), 기존 "1 과금 = 1
  // analyze() 호출" 불변 원칙을 그대로 지키면서 왼손→오른손을 순서대로
  // 2번 촬영·2번 과금한다. 이 블록의 상태는 전부 additive이며, 기존
  // 단일 촬영 경로(예: 보관함 화면의 "손금 보러 가기" 같은 우회 진입점이
  // startHandSequence()를 거치지 않고 곧장 /ai-fortune/palm/capture로
  // 들어오는 경우)는 _sequenceActive가 false로 유지되어 원래 동작(단일
  // 손 촬영 → 바로 결과)을 100% 그대로 유지한다.
  bool _sequenceActive = false;
  bool get sequenceActive => _sequenceActive;

  PalmResultModel? _leftResult;
  PalmResultModel? get leftResult => _leftResult;

  PalmResultModel? _rightResult;
  PalmResultModel? get rightResult => _rightResult;

  /// 왼손·오른손 결과가 모두 모였는지 — 결과/타임라인 화면이 이 값으로
  /// "양손 병합 아티팩트(fromPalmPair)"를 쓸지, 기존 단일 아티팩트
  /// (fromPalm)를 쓸지 분기한다.
  bool get hasPairResult => _leftResult != null && _rightResult != null;

  /// 왼손 분석이 끝나고 오른손 촬영을 기다리는 중인지 — PalmCaptureScreen이
  /// 이 값으로 "왼손 완료 · 오른손 차례" 안내 배너를 보여줄지 결정한다.
  bool get isSecondHandPending =>
      _sequenceActive && _leftResult != null && _rightResult == null;

  /// PalmIntroScreen "양손 비추기" CTA에서 호출 — 항상 왼손부터 시작한다.
  void startHandSequence() {
    _sequenceActive = true;
    _leftResult = null;
    _rightResult = null;
    _handSide = PalmHandSide.left;
    _state = const LoadState.initial();
    notifyListeners();
  }

  /// 왼손 분석 성공 직후, 오른손 촬영 단계로 넘어갈 때 호출.
  void goToRightHand() {
    _handSide = PalmHandSide.right;
    _state = const LoadState.initial();
    notifyListeners();
  }

  /// [안전장치] 이전 순차 촬영 사이클이 이미 완료된 채(hasPairResult==true)
  /// [PalmCaptureScreen]에 다시 진입하면(예: 히스토리 화면의 "손금 보러
  /// 가기"처럼 PalmIntroScreen을 거치지 않는 기존 진입점) 묵은 양손 상태가
  /// 남아 화면이 잘못된 "오른손 차례" 안내를 보여줄 수 있다. 이런 경우만
  /// 조용히 단일 촬영 모드로 되돌린다 — 아직 진행 중인 사이클
  /// (isSecondHandPending)은 절대 건드리지 않는다.
  void resetStaleCompletedSequence() {
    if (hasPairResult) {
      _sequenceActive = false;
      _leftResult = null;
      _rightResult = null;
    }
  }

  /// [테스트 전용 — 외부 검수 지시 ③ Task 5] 실제 서버 왕복(POST
  /// /api/public/fortune/palm) 없이 [PalmResultScreen] 위젯 트리를 결과
  /// 성공 상태로 곧바로 전환하기 위한 헬퍼. TarotProvider.debugInjectResult
  /// 와 동일한 패턴 — 위젯 테스트 전용이며 앱 정상 동작 경로(analyze/
  /// retry/selectFromHistory)에는 전혀 영향을 주지 않는다.
  @visibleForTesting
  void debugInjectResult(PalmResultModel result) {
    _state = LoadState.success(result);
    notifyListeners();
  }

  // 07단계(추가) §3.3 - 촬영/선택된 손금 사진(바이트). 분석 완료 즉시 자동 해제됨.
  Uint8List? _selectedImageBytes;
  Uint8List? get selectedImageBytes => _selectedImageBytes;
  bool get hasSelectedImage => _selectedImageBytes != null;

  // [귀인지도 리스킨] 사용자가 촬영/분석하려는 손 방향. 기본값은 오른손.
  PalmHandSide _handSide = PalmHandSide.right;
  PalmHandSide get handSide => _handSide;

  /// PalmCaptureScreen의 손 선택 토글에서 호출
  void setHandSide(PalmHandSide side) {
    if (_handSide == side) return;
    _handSide = side;
    notifyListeners();
  }

  /// PalmCaptureScreen에서 카메라 촬영 또는 갤러리 선택 완료 시 호출
  void setSelectedImage(Uint8List bytes) {
    _selectedImageBytes = bytes;
    notifyListeners();
  }

  /// 사용자가 미리보기에서 선택을 취소/재선택할 때 호출
  void clearSelectedImage() {
    _selectedImageBytes = null;
    notifyListeners();
  }

  Future<void> analyze({String? paymentMethod, String? transactionId}) async {
    _state = const LoadState.loading();
    notifyListeners();

    final result = await _repository.analyze(
      image: _selectedImageBytes,
      hand: _handSide,
      paymentMethod: paymentMethod,
      transactionId: transactionId,
    );

    if (result.success && result.data != null) {
      _state = LoadState.success(result.data!);
      // [C안] 순차 촬영 중이면 지금 분석한 손이 왼손인지 오른손인지에
      // 맞춰 각각 보관한다 — 기존 단일 촬영 경로(_sequenceActive==false)는
      // 이 분기를 타지 않아 동작이 전혀 바뀌지 않는다.
      if (_sequenceActive) {
        if (_handSide == PalmHandSide.left) {
          _leftResult = result.data;
        } else {
          _rightResult = result.data;
        }
      }
    } else {
      _state = LoadState.error(result.errorMessage ?? '손금 분석에 실패했습니다.');
    }

    // 09단계 §7 개인정보보호 원칙 - 분석이 끝나면(성공/실패 무관) 사진은 즉시 파기(메모리 해제)
    _selectedImageBytes = null;
    notifyListeners();
  }

  Future<void> retry() => analyze();

  /// 보관함/히스토리에서 과거 결과 1건만 단독 열람할 때 호출 — 이 경로는
  /// 항상 "단일 결과" 아티팩트(fromPalm)로만 표시되어야 하므로, 혹시
  /// 이전 세션의 양손 순차 상태가 남아 있다면 함께 초기화해 결과 화면이
  /// 실수로 fromPalmPair 분기를 타지 않게 한다.
  void _resetSequenceForStandaloneView() {
    _sequenceActive = false;
    _leftResult = null;
    _rightResult = null;
  }

  Future<void> loadHistory() async {
    final result = await _repository.getHistory();
    if (result.success) {
      _history = result.data!;
      notifyListeners();
    }
  }

  /// [손금 "입력 정보가 없습니다" 버그수정 — 2026-? ] 기존에는 `_history`에
  /// 해당 id가 없으면(예: 히스토리 화면에서 넘어왔지만 이 Provider
  /// 인스턴스에서는 아직 `loadHistory()`가 끝나지 않은 레이스 상황, 혹은
  /// `PalmReadingTimelineScreen`이 결과 없이 `/ai-fortune/palm/result`로
  /// 인자 없이 되돌아가 resultId 자체가 null인 경우) 조용히 아무 것도 하지
  /// 않아 `state`가 영원히 `.initial`에 머물렀다 — 이것이 "손금 · 종결"
  /// 화면에서 `AppErrorState(message: '입력 정보가 없습니다.')`가 재시도
  /// 버튼도 없이 고착되어 보이는 버그의 근본 원인이다(palm_result_screen.dart
  /// 의 `LoadStatus.initial` 분기). 이제 못 찾으면 먼저 `loadHistory()`를
  /// 한 번 더 실행해 재조회하고, 그래도 없으면 명확한 에러 상태(재시도
  /// 버튼 있음, palm_result_screen.dart의 `LoadStatus.error` 분기가 이미
  /// `onRetry`로 촬영 화면 이동을 제공함)로 전환한다 — "고착"을 없앤다.
  Future<void> selectFromHistory(String id) async {
    final found = _history.where((e) => e.id == id).toList();
    if (found.isNotEmpty) {
      _resetSequenceForStandaloneView();
      _state = LoadState.success(found.first);
      notifyListeners();
      return;
    }
    _state = const LoadState.loading();
    notifyListeners();
    await loadHistory();
    final retry = _history.where((e) => e.id == id).toList();
    if (retry.isNotEmpty) {
      _resetSequenceForStandaloneView();
      _state = LoadState.success(retry.first);
    } else {
      _state = const LoadState.error(
        '이 결과를 찾을 수 없어요. 분석 기록이 삭제되었거나 만료되었을 수 있어요.',
      );
    }
    notifyListeners();
  }
}
