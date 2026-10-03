import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:simrs_mobile/services/api_base_url.dart';

class StaffProfile {
  const StaffProfile({
    required this.id,
    required this.firstname,
    required this.lastname,
    required this.email,
    required this.locationName,
    required this.locationCode,
    required this.phone,
    this.level,
    this.role = '',
  });

  factory StaffProfile.fromJson(Map<String, dynamic> json) {
    return StaffProfile(
      id: json['id'] is num ? (json['id'] as num).toInt() : 0,
      firstname: _text(json['firstname']),
      lastname: _text(json['lastname']),
      email: _text(json['email']),
      locationName: _text(json['locationname']),
      locationCode: _text(json['locationcode']),
      phone: _text(json['nowa']),
      level: json['level'] is num ? (json['level'] as num).toDouble() : null,
      role: _text(json['role']),
    );
  }

  final int id;
  final String firstname;
  final String lastname;
  final String email;
  final String locationName;
  final String locationCode;
  final String phone;
  final double? level;
  final String role;

  String get fullName {
    final name = '$firstname $lastname'.trim();
    return name.isEmpty ? email : name;
  }

  String get initials {
    final parts = fullName
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase());
    final letters = parts.join();
    return letters.isEmpty ? '?' : letters;
  }
}

String _text(Object? value) => value is String ? value.trim() : '';

class HomeEntry {
  const HomeEntry({
    required this.id,
    required this.title,
    required this.path,
    this.icon = '',
    this.children = const [],
  });

  factory HomeEntry.fromJson(Map<String, dynamic> json) {
    return HomeEntry(
      id: _text(json['id']),
      title: _text(json['title']),
      path: _text(json['path']),
      icon: _text(json['icon']),
      children: _entries(json['children']),
    );
  }

  final String id;
  final String title;
  final String path;
  final String icon;
  final List<HomeEntry> children;
}

String menuIconUrl(String baseUrl, String icon) {
  if (icon.isEmpty) {
    return '';
  }
  if (icon.startsWith('http://') || icon.startsWith('https://')) {
    return icon;
  }
  final base = baseUrl.endsWith('/')
      ? baseUrl.substring(0, baseUrl.length - 1)
      : baseUrl;
  final path = icon.startsWith('/') ? icon : '/$icon';
  return '$base$path';
}

class HomeScreen {
  const HomeScreen({
    required this.level,
    required this.role,
    required this.kind,
    required this.firstname,
    required this.lastname,
    required this.email,
    required this.locationName,
    required this.locationCode,
    required this.modules,
    required this.menu,
  });

  factory HomeScreen.fromJson(Map<String, dynamic> json) {
    return HomeScreen(
      level: json['level'] is num ? (json['level'] as num).toInt() : -1,
      role: _text(json['role']),
      kind: _text(json['kind']),
      firstname: _text(json['firstname']),
      lastname: _text(json['lastname']),
      email: _text(json['email']),
      locationName: _text(json['locationname']),
      locationCode: _text(json['locationcode']),
      modules: _entries(json['modules']),
      menu: _entries(json['menu']),
    );
  }

  final int level;
  final String role;
  final String kind;
  final String firstname;
  final String lastname;
  final String email;
  final String locationName;
  final String locationCode;
  final List<HomeEntry> modules;
  final List<HomeEntry> menu;

  String get fullName {
    final name = '$firstname $lastname'.trim();
    return name.isEmpty ? email : name;
  }

  bool get isDoctorDashboard => kind == 'dpjp';
}

class HomeLoad {
  const HomeLoad({this.home, this.message});

  final HomeScreen? home;
  final String? message;
}

List<HomeEntry> _entries(Object? value) {
  if (value is! List) {
    return const [];
  }
  return [
    for (final item in value)
      if (item is Map<String, dynamic>)
        HomeEntry.fromJson(item)
      else if (item is Map)
        HomeEntry.fromJson(Map<String, dynamic>.from(item)),
  ];
}

class LoginOutcome {
  const LoginOutcome({
    required this.success,
    required this.message,
    this.token,
    this.user,
  });

  final bool success;
  final String message;
  final String? token;
  final StaffProfile? user;
}

class ProfileLoad {
  const ProfileLoad({this.profile, this.message});

  final StaffProfile? profile;
  final String? message;
}

class AuthApi {
  AuthApi({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      baseUrl = baseUrl ?? apiBaseUrl();

  final http.Client _client;
  final String baseUrl;

  Future<LoginOutcome> login({
    required String username,
    required String password,
  }) async {
    try {
      final response = await _client
          .post(
            Uri.parse('$baseUrl/api/login'),
            headers: const {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'username': username, 'password': password}),
          )
          .timeout(const Duration(seconds: 15));

      final decoded = jsonDecode(response.body);
      final message = decoded is Map && decoded['pesan'] is String
          ? decoded['pesan'] as String
          : 'Login failed';
      final success =
          response.statusCode == 200 &&
          decoded is Map &&
          decoded['berhasil'] == true;
      final userJson = decoded is Map ? decoded['user'] : null;
      final token = decoded is Map && decoded['token'] is String
          ? decoded['token'] as String
          : null;

      return LoginOutcome(
        success: success,
        message: message,
        token: token,
        user: _profileFrom(userJson),
      );
    } on TimeoutException {
      return const LoginOutcome(
        success: false,
        message: 'Could not reach the server',
      );
    } on Object {
      return const LoginOutcome(
        success: false,
        message: 'Could not reach the server',
      );
    }
  }

  Future<ProfileLoad> currentUser(String token) async {
    try {
      final response = await _client
          .get(
            Uri.parse('$baseUrl/api/me'),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 15));

      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || decoded is! Map) {
        final message = decoded is Map && decoded['pesan'] is String
            ? decoded['pesan'] as String
            : 'Could not load profile';
        return ProfileLoad(message: message);
      }

      return ProfileLoad(profile: _profileFrom(decoded));
    } on TimeoutException {
      return const ProfileLoad(message: 'Could not reach the server');
    } on Object {
      return const ProfileLoad(message: 'Could not reach the server');
    }
  }

  Future<HomeLoad> home(String token) async {
    try {
      final response = await _client
          .get(
            Uri.parse('$baseUrl/api/home'),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 15));

      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || decoded is! Map) {
        final message = decoded is Map && decoded['pesan'] is String
            ? decoded['pesan'] as String
            : 'Could not load the dashboard';
        return HomeLoad(message: message);
      }

      final json = decoded is Map<String, dynamic>
          ? decoded
          : Map<String, dynamic>.from(decoded);
      return HomeLoad(home: HomeScreen.fromJson(json));
    } on TimeoutException {
      return const HomeLoad(message: 'Could not reach the server');
    } on Object {
      return const HomeLoad(message: 'Could not reach the server');
    }
  }

  Future<void> logout(String token) async {
    try {
      await _client
          .post(
            Uri.parse('$baseUrl/api/logout'),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 15));
    } on Object {
      // Leaving the profile still ends the session on this device.
    }
  }
}

StaffProfile? _profileFrom(Object? json) {
  if (json is Map<String, dynamic>) {
    return StaffProfile.fromJson(json);
  }
  if (json is Map) {
    return StaffProfile.fromJson(Map<String, dynamic>.from(json));
  }
  return null;
}
