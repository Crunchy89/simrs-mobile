import 'package:simrs_mobile/services/app_env.dart';

String apiBaseUrl() => envApiBaseUrl() ?? 'http://localhost:4444';

Future<String> resolveApiBaseUrl() async => apiBaseUrl();
