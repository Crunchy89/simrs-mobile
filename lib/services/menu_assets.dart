import 'package:simrs_mobile/services/auth_api.dart';

/// Bundled home-menu illustrations (no network).
String? localMenuAssetFor(HomeEntry entry) {
  final id = entry.id.toLowerCase().trim();
  final title = entry.title.toLowerCase();
  final path = entry.path.toLowerCase();

  if (id == 'igd' || title == 'igd' || path.contains('/igd')) {
    return 'assets/menu/igd.webp';
  }
  if (id == 'rajal' ||
      title.contains('rawat jalan') ||
      path.contains('/rajal')) {
    return 'assets/menu/rajal.webp';
  }
  if (id == 'ranap' ||
      title.contains('rawat inap') ||
      path.contains('/ranap')) {
    return 'assets/menu/ranap.webp';
  }
  if (id == 'pulang' ||
      title.contains('pulang') ||
      path.contains('/pulang')) {
    return 'assets/menu/pulang.webp';
  }
  return null;
}
