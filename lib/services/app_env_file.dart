import 'package:flutter/foundation.dart';

/// Which `.env.*` file to load.
///
/// Override with:
/// `flutter run --dart-define=APP_ENV=production`
/// `flutter build apk --dart-define=APP_ENV=development`
String resolveEnvFileName() {
  const override = String.fromEnvironment('APP_ENV');
  switch (override.toLowerCase()) {
    case 'production':
    case 'prod':
      return '.env.production';
    case 'development':
    case 'dev':
      return '.env.development';
    default:
      // Release → production; debug/profile → development.
      return kReleaseMode ? '.env.production' : '.env.development';
  }
}
