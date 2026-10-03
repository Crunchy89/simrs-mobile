import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:nsd/nsd.dart';
import 'package:simrs_mobile/services/app_env.dart';

String apiBaseUrl() {
  final fromFile = envApiBaseUrl();
  if (fromFile != null) {
    return fromFile;
  }
  const override = String.fromEnvironment('API_BASE_URL');
  if (override.isNotEmpty) {
    return override;
  }
  if (Platform.isAndroid) {
    return 'http://10.0.2.2:4444';
  }
  return 'http://127.0.0.1:4444';
}

/// Finds the SIMRS API announced on the current Wi-Fi.
///
/// Phones cannot use the emulator address 10.0.2.2. The API publishes
/// `_simrs._tcp` so a device on the same network can use its LAN address.
Future<String> resolveApiBaseUrl() async {
  final configured = envApiBaseUrl();
  if (configured != null) {
    debugPrint('SIMRS API $configured');
    return configured;
  }
  final discovered = await _discoverSimrs();
  if (discovered != null) {
    debugPrint('SIMRS API $discovered');
    return discovered;
  }
  final fallback = apiBaseUrl();
  debugPrint('SIMRS API $fallback');
  return fallback;
}

Future<String?> _discoverSimrs() async {
  Discovery? discovery;
  try {
    discovery = await startDiscovery(
      '_simrs._tcp',
      ipLookupType: IpLookupType.v4,
    ).timeout(const Duration(seconds: 2));
    final found = Completer<Service?>();
    void consider() {
      for (final service in discovery!.services) {
        if (_serviceUrl(service) != null && !found.isCompleted) {
          found.complete(service);
          return;
        }
      }
    }

    discovery.addListener(consider);
    consider();
    final service = await found.future.timeout(
      const Duration(seconds: 3),
      onTimeout: () => null,
    );
    discovery.removeListener(consider);
    final url = service == null ? null : _serviceUrl(service);
    return url;
  } on Object {
    return null;
  } finally {
    final active = discovery;
    if (active != null) {
      try {
        await stopDiscovery(active);
      } on Object {
        // The chosen address is already known.
      }
    }
  }
}

String? _serviceUrl(Service service) {
  final port = service.port ?? 4444;
  final addresses = service.addresses ?? const <InternetAddress>[];
  for (final address in addresses) {
    if (_usableLanAddress(address)) {
      return 'http://${address.address}:$port';
    }
  }
  final host = service.host?.replaceAll(RegExp(r'\.$'), '');
  if (host == null || host.isEmpty || host == 'localhost') {
    return null;
  }
  return 'http://$host:$port';
}

bool _usableLanAddress(InternetAddress address) {
  if (address.type != InternetAddressType.IPv4 || address.isLoopback) {
    return false;
  }
  final ip = address.address;
  return ip.startsWith('192.168.') ||
      ip.startsWith('10.') ||
      ip.startsWith('172.');
}
