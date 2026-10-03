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
    this.foto = '',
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
      foto: _text(json['foto']),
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
  final String foto;

  /// SIMRS stores the filename in users.foto and the file under
  /// assets/images/users_simrs. Empty means no photo.
  String? photoUrl(String baseUrl) => profilePhotoUrl(baseUrl, foto);

  StaffProfile copyWith({String? foto}) {
    return StaffProfile(
      id: id,
      firstname: firstname,
      lastname: lastname,
      email: email,
      locationName: locationName,
      locationCode: locationCode,
      phone: phone,
      level: level,
      role: role,
      foto: foto ?? this.foto,
    );
  }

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

String? profilePhotoUrl(String baseUrl, String foto) {
  final name = foto.trim();
  if (name.isEmpty ||
      name.contains('..') ||
      name.contains('/') ||
      name.contains('\\')) {
    return null;
  }
  return menuIconUrl(baseUrl, '/assets/images/users_simrs/$name');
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
    this.foto = '',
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
      foto: _text(json['foto']),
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
  final String foto;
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

class PhotoUpload {
  const PhotoUpload({this.foto, this.message});

  final String? foto;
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

  Future<PhotoUpload> uploadPhoto(
    String token,
    List<int> bytes,
    String filename,
  ) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/api/me/foto'),
    );
    request.headers['Authorization'] = 'Bearer $token';
    request.files.add(
      http.MultipartFile.fromBytes('file', bytes, filename: filename),
    );
    try {
      final streamed = await _client
          .send(request)
          .timeout(const Duration(seconds: 30));
      final response = await http.Response.fromStream(streamed);
      final decoded = jsonDecode(response.body);
      final foto = decoded is Map ? decoded['foto'] : null;
      if (response.statusCode == 200 &&
          decoded is Map &&
          decoded['berhasil'] == true &&
          foto is String &&
          foto.isNotEmpty) {
        return PhotoUpload(foto: foto);
      }
      final message = decoded is Map && decoded['pesan'] is String
          ? decoded['pesan'] as String
          : 'Foto gagal diupload';
      return PhotoUpload(message: message);
    } on TimeoutException {
      return const PhotoUpload(message: 'Could not reach the server');
    } on Object {
      return const PhotoUpload(message: 'Could not reach the server');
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
