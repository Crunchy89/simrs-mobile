import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:simrs_mobile/services/auth_api.dart';

void main() {
  test('apiUri builds /api/v1 paths and rewrites legacy /api', () {
    expect(
      apiUri('http://host:4444/', '/home').toString(),
      'http://host:4444/api/v1/home',
    );
    expect(
      apiUri('http://host:4444', '/api/doctor/records').toString(),
      'http://host:4444/api/v1/doctor/records',
    );
    expect(
      apiUri('http://host:4444', '/api/v1/me/logins').toString(),
      'http://host:4444/api/v1/me/logins',
    );
  });

  test('login posts username and returns the API message', () async {
    final api = AuthApi(
      baseUrl: 'http://localhost:4444',
      client: MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.toString(), 'http://localhost:4444/api/v1/login');
        return http.Response(
          jsonEncode({
            'success': false,
            'message': 'Email atau Password salah',
            'error': 'invalid_credentials',
          }),
          401,
        );
      }),
    );

    final outcome = await api.login(
      username: 'user@rsud.local',
      password: 'secret12',
    );

    expect(outcome.success, isFalse);
    expect(outcome.message, 'Email atau Password salah');
  });

  test('current user loads the SIMRS profile with the bearer token', () async {
    final api = AuthApi(
      baseUrl: 'http://localhost:4444',
      client: MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.toString(), 'http://localhost:4444/api/v1/me');
        expect(request.headers['Authorization'], 'Bearer test-token');
        return http.Response(
          jsonEncode({
            'success': true,
            'message': 'OK',
            'data': {
              'id': 7,
              'firstname': 'Siti',
              'lastname': 'Rahma',
              'email': 'user@rsud.local',
              'level': 2,
              'locationname': 'Poli Umum',
              'locationcode': 'PU',
              'nowa': '08123456789',
            },
          }),
          200,
        );
      }),
    );

    final result = await api.currentUser('test-token');

    expect(result.profile?.fullName, 'Siti Rahma');
    expect(result.profile?.level, 2);
    expect(result.profile?.locationName, 'Poli Umum');
  });

  test('menu icon urls stay on the API host', () {
    expect(
      menuIconUrl('http://10.0.2.2:4444', '/assets/images/users/igd.png'),
      'http://10.0.2.2:4444/assets/images/users/igd.png',
    );
    expect(menuIconUrl('http://10.0.2.2:4444', ''), '');
  });

  test('profile photo uses the SIMRS users_simrs folder', () {
    expect(
      profilePhotoUrl('http://192.168.1.6:4444', '040426123.jpg'),
      'http://192.168.1.6:4444/assets/images/users_simrs/040426123.jpg',
    );
    expect(profilePhotoUrl('http://192.168.1.6:4444', ''), isNull);
    expect(profilePhotoUrl('http://192.168.1.6:4444', '../secret.png'), isNull);
  });

  test('password change posts both fields with the bearer token', () async {
    final api = AuthApi(
      baseUrl: 'http://localhost:4444',
      client: MockClient((request) async {
        expect(
          request.url.toString(),
          'http://localhost:4444/api/v1/me/password',
        );
        expect(request.headers['Authorization'], 'Bearer test-token');
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['old_password'], 'secret0');
        expect(body['password'], 'secret12');
        expect(body['password_confirm'], 'secret12');
        return http.Response(
          jsonEncode({
            'success': true,
            'message': 'Data Berhasil Diubah',
            'data': null,
          }),
          200,
        );
      }),
    );

    final result = await api.changePassword(
      'test-token',
      oldPassword: 'secret0',
      password: 'secret12',
      passwordConfirm: 'secret12',
    );
    expect(result.success, isTrue);
    expect(result.message, 'Data Berhasil Diubah');
  });

  test('profile update posts the SIMRS biodata fields', () async {
    final api = AuthApi(
      baseUrl: 'http://localhost:4444',
      client: MockClient((request) async {
        expect(
          request.url.toString(),
          'http://localhost:4444/api/v1/me/profile',
        );
        expect(request.headers['Authorization'], 'Bearer test-token');
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['firstname'], 'Siti');
        expect(body['lastname'], 'Rahma');
        expect(body['password'], '');
        expect(body['password_confirm'], '');
        return http.Response(
          jsonEncode({
            'success': true,
            'message': 'Data Berhasil Diubah',
            'data': null,
          }),
          200,
        );
      }),
    );

    final result = await api.updateProfile(
      'test-token',
      firstname: 'Siti',
      lastname: 'Rahma',
      password: '',
      passwordConfirm: '',
    );
    expect(result.success, isTrue);
    expect(result.message, 'Data Berhasil Diubah');
  });

  test('forgot password posts the email and returns a reset link', () async {
    final api = AuthApi(
      baseUrl: 'http://localhost:4444',
      client: MockClient((request) async {
        expect(
          request.url.toString(),
          'http://localhost:4444/api/v1/forgot-password',
        );
        expect(request.headers.containsKey('Authorization'), isFalse);
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['email'], 'user@rsud.local');
        expect(body.containsKey('password'), isFalse);
        expect(body.containsKey('reset_url'), isFalse);
        return http.Response(
          jsonEncode({
            'success': true,
            'message': 'Jika email terdaftar, tautan reset telah dikirim.',
            'data': null,
          }),
          200,
        );
      }),
    );

    final result = await api.requestPasswordReset(email: 'user@rsud.local');
    expect(result.success, isTrue);
    expect(result.message, contains('email'));
  });
}
