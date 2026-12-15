import 'dart:convert';

import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// [관상·손금 쿠팡 복귀 임시 사진 캐시 — 2026-12]
///
/// 배경(README §10 "쿠팡 프리패스 받으러 앱 이탈 → 복귀" 예외 처리):
/// 쿠팡 프리패스를 받으러 외부 브라우저/앱으로 나가는 동안 OS가 메모리
/// 확보를 위해 Flutter 프로세스를 통째로 kill할 수 있다. 기존에는 얼굴/손
/// 사진을 메모리(Provider 필드)에만 들고 있었으므로, 프로세스가 죽으면
/// 사진이 완전히 사라져 사용자가 처음부터 재촬영해야 했다 — 사용자가
/// "영상 보고 왔는데 다시 찍으라고 하면 너무 힘들다"고 지적한 문제.
///
/// [개인정보 원칙 일부 완화 — 사용자 승인] 기존 "사진은 서버·디스크에
/// 저장하지 않는다" 원칙을 지키되, **쿠팡 이동 직전부터 복귀 직후까지의
/// 아주 짧은 창(최대 [_ttl])에 한해서만, AES-256-CBC로 암호화한 상태로
/// 기기 로컬(SharedPreferences)에 잠깐 보관**하도록 예외를 둔다.
/// - 평문으로 저장하지 않는다(암호화 키는 기기 로컬 SharedPreferences에
///   별도 보관 — 서버로 전송되지 않고, 이 기기를 벗어나지 않는다).
/// - [consume]으로 꺼내는 즉시(성공/실패 무관) 캐시를 지운다(1회성 소비).
/// - 정상적으로 프로세스가 살아남아 쿠팡에서 돌아온 경우에도
///   [clear]를 즉시 호출해 캐시를 남겨두지 않는다(아래 호출부 참고).
/// - [_ttl](30분)이 지났거나 로그아웃하면 무조건 폐기한다.
/// - 서버에는 절대 업로드하지 않는다 — 분석 API(`analyze()`) 호출 자체는
///   기존과 동일하게 메모리 바이트를 쓰고, 이 캐시는 오직 "kill 복구"
///   용도로만 쓰인다.
class FacePalmPendingPhotoCache {
  FacePalmPendingPhotoCache._();

  static const Duration _ttl = Duration(minutes: 30);

  static const _keyFaceData = 'face_pending_photo_cache_v1';
  static const _keyPalmData = 'palm_pending_photo_cache_v1';
  static const _keyEncKey = 'face_palm_pending_photo_cache_key_v1';

  /// 기기에 저장된 AES 키를 가져오거나(없으면) 새로 생성해 저장한다.
  /// 키 자체도 기기 로컬에만 머무르며 서버로 전송되지 않는다.
  static Future<enc.Key> _getOrCreateKey(SharedPreferences prefs) async {
    final existing = prefs.getString(_keyEncKey);
    if (existing != null) {
      try {
        return enc.Key.fromBase64(existing);
      } catch (_) {
        // 손상된 값이면 아래에서 새로 생성.
      }
    }
    final fresh = enc.Key.fromSecureRandom(32);
    await prefs.setString(_keyEncKey, fresh.base64);
    return fresh;
  }

  static String _keyFor(String feature) =>
      feature == 'face' ? _keyFaceData : _keyPalmData;

  /// 쿠팡 프리패스 게이트(결과보기 3택 시트)를 열기 직전에 호출한다.
  /// [feature]는 'face' 또는 'palm'. [meta]는 손금의 경우 현재 촬영 중인
  /// 손 방향 등 복원 시 함께 필요한 부가 정보(선택, JSON 직렬화 가능한
  /// 값만) — 암호화 대상은 아니고(민감정보 아님) 평문 그대로 함께 저장한다.
  static Future<void> save(
    String feature,
    Uint8List bytes, {
    Map<String, dynamic>? meta,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = await _getOrCreateKey(prefs);
      final iv = enc.IV.fromSecureRandom(16);
      final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));
      final encrypted = encrypter.encryptBytes(bytes, iv: iv);

      final payload = jsonEncode({
        'iv': iv.base64,
        'data': encrypted.base64,
        'savedAt': DateTime.now().toIso8601String(),
        'meta': meta,
      });
      await prefs.setString(_keyFor(feature), payload);
    } catch (e) {
      // 캐시는 "있으면 좋은" 보조 기능이다 — 실패해도 기존 분석 흐름(메모리
      // 바이트 기반)에는 전혀 영향을 주지 않으므로 조용히 무시한다.
      if (kDebugMode) {
        debugPrint('[FacePalmPendingPhotoCache] save 실패($feature): $e');
      }
    }
  }

  /// 정상적으로(프로세스가 살아남아) 쿠팡 흐름이 끝났을 때, 또는 분석이
  /// 끝났을 때 호출해 캐시를 지운다 — 더 이상 필요 없는 임시 데이터를
  /// 남겨두지 않기 위함이다.
  static Future<void> clear(String feature) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keyFor(feature));
    } catch (_) {}
  }

  /// 촬영 화면 진입 시 1회 호출 — 복구할 캐시가 있으면 복호화해
  /// `(bytes, meta)` 레코드로 반환하고 즉시 캐시를 지운다(1회성 소비,
  /// 중복 복원 방지). 없거나, 만료됐거나, 손상됐으면 null을 반환한다.
  static Future<(Uint8List bytes, Map<String, dynamic>? meta)?> consume(
    String feature,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_keyFor(feature));
      if (raw == null) return null;
      // 1회성 소비 — 성공/실패와 무관하게 먼저 지운다.
      await prefs.remove(_keyFor(feature));

      final json = jsonDecode(raw) as Map<String, dynamic>;
      final savedAt = DateTime.tryParse(json['savedAt'] as String? ?? '');
      if (savedAt == null || DateTime.now().difference(savedAt) > _ttl) {
        return null;
      }

      final existingKey = prefs.getString(_keyEncKey);
      if (existingKey == null) return null;
      final key = enc.Key.fromBase64(existingKey);
      final iv = enc.IV.fromBase64(json['iv'] as String);
      final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));
      final decrypted = encrypter.decryptBytes(
        enc.Encrypted.fromBase64(json['data'] as String),
        iv: iv,
      );
      final meta = json['meta'] as Map<String, dynamic>?;
      return (Uint8List.fromList(decrypted), meta);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[FacePalmPendingPhotoCache] consume 실패($feature): $e');
      }
      return null;
    }
  }

  /// 로그아웃 시 반드시 호출 — face/palm 둘 다 무조건 폐기한다(계정 간
  /// 사진 데이터 잔존 방지, 기존 clearOnLogout과 동일한 원칙).
  static Future<void> clearAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keyFaceData);
      await prefs.remove(_keyPalmData);
      // 암호화 키 자체는 남겨둬도 무방하다(평문 데이터가 없으므로 키만
      // 남아 있어도 유출 위험이 없다) — 그러나 완전한 초기화를 위해
      // 함께 제거한다.
      await prefs.remove(_keyEncKey);
    } catch (_) {}
  }
}
