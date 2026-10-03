import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

class BiometricUnlock {
  BiometricUnlock({LocalAuthentication? auth, FlutterSecureStorage? storage})
    : _auth = auth ?? LocalAuthentication(),
      _storage = storage ?? const FlutterSecureStorage();

  static const _tokenKey = 'simrs_token';

  final LocalAuthentication _auth;
  final FlutterSecureStorage _storage;

  Future<bool> canUse() async {
    try {
      return await _auth.isDeviceSupported() && await _auth.canCheckBiometrics;
    } on Object {
      return false;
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

  Future<bool> confirm() async {
    try {
      return await _auth.authenticate(
        localizedReason: 'Sign in to SIMRS',
        biometricOnly: true,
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
