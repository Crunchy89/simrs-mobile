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

/// Login mark from `.env`. Empty when the file was not loaded.
String? envLoginLogoUrl() {
  if (!dotenv.isInitialized) {
    return null;
  }
  final value = dotenv.maybeGet('LOGIN_LOGO_URL')?.trim();
  return resolveAssetUrl(value);
}

/// Sponsor marks from `.env`, in the same order as the SIMRS login.
List<String> envLoginSponsorLogos() {
  if (!dotenv.isInitialized) {
    return const [];
  }
  final value = dotenv.maybeGet('LOGIN_SPONSOR_LOGOS')?.trim();
  if (value == null || value.isEmpty) {
    return const [];
  }
  return [
    for (final part in value.split(',')) ?resolveAssetUrl(part.trim()),
  ];
}

/// Joins a SIMRS public path such as assets/images/logo.jpeg onto the API host.
String? resolveAssetUrl(String? value) {
  if (value == null || value.isEmpty) {
    return null;
  }
  if (value.startsWith('http://') || value.startsWith('https://')) {
    return value;
  }
  final base = envApiBaseUrl();
  if (base == null) {
    return null;
  }
  final root = base.endsWith('/') ? base.substring(0, base.length - 1) : base;
  final path = value.startsWith('/') ? value : '/$value';
  return '$root$path';
}
