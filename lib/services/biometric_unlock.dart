import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

class BiometricUnlock {
  BiometricUnlock({LocalAuthentication? auth, FlutterSecureStorage? storage})
    : _auth = auth ?? LocalAuthentication(),
      _storage = storage ?? const FlutterSecureStorage();

  static const _tokenKey = 'simrs_token';
  static const _enabledKey = 'simrs_biometric_enabled';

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

  Future<bool> confirm({String reason = 'Sign in to SIMRS'}) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: false,
      );
    } on PlatformException {
      return false;
    } on Object {
      return false;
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
