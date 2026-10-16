import 'package:flutter/foundation.dart';

/// Which `.env.*` file to load.
///
/// Default (no `--dart-define`):
/// - `flutter run` / debug / profile → `.env.development`
/// - `flutter build apk` / appbundle / ipa (release) → `.env.production`
///
/// Optional override:
/// - `flutter run --dart-define=APP_ENV=production`
/// - `flutter build apk --dart-define=APP_ENV=development`
String resolveEnvFileName() {
  return isProductionBuild ? '.env.production' : '.env.development';
}

/// Release APK/IPA (or forced `APP_ENV=production`).
bool get isProductionBuild {
  const override = String.fromEnvironment('APP_ENV');
  switch (override.toLowerCase()) {
    case 'production':
    case 'prod':
      return true;
    case 'development':
    case 'dev':
      return false;
    default:
      return kReleaseMode;
  }
}

/// Debug/`flutter run` (or forced `APP_ENV=development`).
bool get isDevelopmentBuild => !isProductionBuild;
