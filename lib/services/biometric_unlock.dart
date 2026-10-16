import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

enum UnlockResult { success, canceled, needsSetup }

enum DeviceSignIn { password, fingerprint, face, pin }

class BiometricUnlock {
  BiometricUnlock({LocalAuthentication? auth, FlutterSecureStorage? storage})
    : _auth = auth ?? LocalAuthentication(),
      _storage = storage ?? const FlutterSecureStorage();

  static const _tokenKey = 'simrs_token';
  static const _enabledKey = 'simrs_biometric_enabled';
  static const _settingsChannel = MethodChannel('simrs/settings');

  final LocalAuthentication _auth;
  final FlutterSecureStorage _storage;

  Future<bool> canUse() async {
    try {
      return await _auth.isDeviceSupported();
    } on Object {
      return false;
    }
  }

  Future<bool> isEnabled() async {
    try {
      if (await _storage.read(key: _enabledKey) == '1') {
        return true;
      }
      return await hasSavedSession();
    } on Object {
      return false;
    }
  }

  Future<void> setEnabled(bool enabled) async {
    try {
      if (enabled) {
        await _storage.write(key: _enabledKey, value: '1');
        return;
      }
      await _storage.delete(key: _enabledKey);
      await clear();
    } on Object {
      return;
    }
  }

  Future<bool> hasSavedSession() async {
    try {
      final token = await readToken();
      return token != null && token.isNotEmpty;
    } on Object {
      return false;
    }
  }

  Future<DeviceSignIn> activeSignIn() async {
    if (!await isEnabled() || !await hasSavedSession()) {
      return DeviceSignIn.password;
    }
    return enrolledSignIn();
  }

  Future<DeviceSignIn> enrolledSignIn() async {
    try {
      final enrolled = await _auth.getAvailableBiometrics();
      if (enrolled.contains(BiometricType.fingerprint) ||
          enrolled.contains(BiometricType.strong)) {
        return DeviceSignIn.fingerprint;
      }
      if (enrolled.contains(BiometricType.face) ||
          enrolled.contains(BiometricType.weak)) {
        return DeviceSignIn.face;
      }
      if (await _auth.isDeviceSupported()) {
        return DeviceSignIn.pin;
      }
    } on Object {
      return DeviceSignIn.password;
    }
    return DeviceSignIn.password;
  }

  Future<UnlockResult> confirm({String reason = 'Sign in to SimCare'}) async {
    final method = await enrolledSignIn();
    if (method == DeviceSignIn.password) {
      await openFingerprintSettings();
      return UnlockResult.needsSetup;
    }
    try {
      final confirmed = await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: method != DeviceSignIn.pin,
      );
      return confirmed ? UnlockResult.success : UnlockResult.canceled;
    } on LocalAuthException catch (error) {
      if (error.code == LocalAuthExceptionCode.noBiometricsEnrolled ||
          error.code == LocalAuthExceptionCode.noCredentialsSet ||
          error.code == LocalAuthExceptionCode.noBiometricHardware) {
        await openFingerprintSettings();
        return UnlockResult.needsSetup;
      }
      return UnlockResult.canceled;
    } on Object {
      return UnlockResult.canceled;
    }
  }

  Future<void> openFingerprintSettings() async {
    if (kIsWeb) {
      return;
    }
    try {
      await _settingsChannel.invokeMethod<bool>('openFingerprintSettings');
    } on Object {
      return;
    }
  }

  Future<void> saveToken(String token) async {
    try {
      await _storage.write(key: _tokenKey, value: token);
    } on Object {
      return;
    }
  }

  Future<String?> readToken() async {
    try {
      return await _storage.read(key: _tokenKey);
    } on Object {
      return null;
    }
  }

  Future<void> clear() async {
    try {
      await _storage.delete(key: _tokenKey);
    } on Object {
      return;
    }
  }
}
