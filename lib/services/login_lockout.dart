import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Blocks password login after [maxAttempts] failures for [lockDuration].
class LoginLockout {
  LoginLockout({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const maxAttempts = 3;
  static const lockDuration = Duration(minutes: 2);

  static const _attemptsPrefix = 'login_fail_count_';
  static const _untilPrefix = 'login_lock_until_';

  final FlutterSecureStorage _storage;

  String _key(String email) => email.trim().toLowerCase();

  Future<Duration?> remainingLock(String email) async {
    final raw = await _storage.read(key: '$_untilPrefix${_key(email)}');
    if (raw == null || raw.isEmpty) {
      return null;
    }
    final until = DateTime.tryParse(raw);
    if (until == null) {
      return null;
    }
    final left = until.difference(DateTime.now());
    if (left <= Duration.zero) {
      await clear(email);
      return null;
    }
    return left;
  }

  Future<bool> isLocked(String email) async {
    return await remainingLock(email) != null;
  }

  /// Call after a failed password login. Returns lock remaining when locked.
  Future<Duration?> registerFailure(String email) async {
    final id = _key(email);
    if (id.isEmpty) {
      return null;
    }
    final existing = await remainingLock(email);
    if (existing != null) {
      return existing;
    }

    final raw = await _storage.read(key: '$_attemptsPrefix$id');
    final next = (int.tryParse(raw ?? '') ?? 0) + 1;
    if (next >= maxAttempts) {
      final until = DateTime.now().add(lockDuration);
      await _storage.write(key: '$_untilPrefix$id', value: until.toIso8601String());
      await _storage.write(key: '$_attemptsPrefix$id', value: '0');
      return lockDuration;
    }
    await _storage.write(key: '$_attemptsPrefix$id', value: '$next');
    return null;
  }

  Future<void> clear(String email) async {
    final id = _key(email);
    await _storage.delete(key: '$_attemptsPrefix$id');
    await _storage.delete(key: '$_untilPrefix$id');
  }

  /// Apply a server-side lock (e.g. HTTP 429 Retry-After).
  Future<void> applyServerLock(String email, Duration duration) async {
    final id = _key(email);
    if (id.isEmpty || duration <= Duration.zero) {
      return;
    }
    final until = DateTime.now().add(duration);
    await _storage.write(key: '$_untilPrefix$id', value: until.toIso8601String());
    await _storage.write(key: '$_attemptsPrefix$id', value: '0');
  }
}
