import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Bundled login mark (always available offline).
const kLoginLogoAsset = 'assets/login/logo_rsudp.webp';

/// Bundled sponsor marks in the same order as the SIMRS web login.
const kLoginSponsorAssets = <String>[
  'assets/login/aprialideni.png',
  'assets/login/logo.jpeg',
  'assets/login/logo_rsudp.webp',
  'assets/login/bsrefull.png',
];

/// Maps SIMRS public paths (or flutter asset paths) onto bundled login images.
const _bundledLoginAssetByPath = <String, String>{
  'assets/login/logo_rsudp.png': 'assets/login/logo_rsudp.webp',
  'assets/login/logo_rsudp.webp': 'assets/login/logo_rsudp.webp',
  'assets/login/depok.png': 'assets/login/depok.webp',
  'assets/login/depok.webp': 'assets/login/depok.webp',
  'assets/login/logoAsa.png': 'assets/login/logoAsa.webp',
  'assets/login/logoAsa.webp': 'assets/login/logoAsa.webp',
  'assets/login/aprialideni.png': 'assets/login/aprialideni.png',
  'assets/login/logo.jpeg': 'assets/login/logo.jpeg',
  'assets/login/bsrefull.png': 'assets/login/bsrefull.png',
  'assets/images/gallery/logo_rsudp.png': 'assets/login/logo_rsudp.webp',
  'assets/images/gallery/depok.png': 'assets/login/depok.webp',
  'assets/images/gallery/logoAsa.png': 'assets/login/logo_rsudp.webp',
  'assets/images/aprialideni.png': 'assets/login/aprialideni.png',
  'assets/images/logo.jpeg': 'assets/login/logo.jpeg',
  'assets/images/bsrefull.png': 'assets/login/bsrefull.png',
};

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

/// Login mark asset path. Falls back to the bundled RSUD Praya logo.
String envLoginLogoAsset() {
  if (!dotenv.isInitialized) {
    return kLoginLogoAsset;
  }
  final value = dotenv.maybeGet('LOGIN_LOGO_URL')?.trim();
  return bundledLoginAsset(value) ?? kLoginLogoAsset;
}

/// Sponsor mark asset paths. Falls back to the bundled set.
List<String> envLoginSponsorAssets() {
  if (!dotenv.isInitialized) {
    return kLoginSponsorAssets;
  }
  final value = dotenv.maybeGet('LOGIN_SPONSOR_LOGOS')?.trim();
  if (value == null || value.isEmpty) {
    return kLoginSponsorAssets;
  }
  final mapped = <String>[
    for (final part in value.split(','))
      ?bundledLoginAsset(part.trim()),
  ];
  return mapped.isEmpty ? kLoginSponsorAssets : mapped;
}

/// Resolves a path to a bundled Flutter asset when known.
String? bundledLoginAsset(String? value) {
  if (value == null || value.isEmpty) {
    return null;
  }
  if (value.startsWith('http://') || value.startsWith('https://')) {
    return null;
  }
  final normalized = value.startsWith('/') ? value.substring(1) : value;
  return _bundledLoginAssetByPath[normalized];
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
