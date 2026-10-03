import 'package:flutter_dotenv/flutter_dotenv.dart';

/// API address from `.env`. Empty when the file was not loaded.
String? envApiBaseUrl() {
  if (!dotenv.isInitialized) {
    return null;
  }
  final value = dotenv.maybeGet('API_BASE_URL')?.trim();
  if (value == null || value.isEmpty) {
    return null;
  }
  return value;
}
