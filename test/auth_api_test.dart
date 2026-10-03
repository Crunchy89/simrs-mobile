import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:simrs_mobile/services/auth_api.dart';

void main() {
  test('login posts username and returns the API message', () async {
    final api = AuthApi(
      baseUrl: 'http://localhost:4444',
      client: MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.toString(), 'http://localhost:4444/api/login');
        return http.Response(
          jsonEncode({'berhasil': false, 'pesan': 'Email atau Password salah'}),
          401,
        );
      }),
    );

    final outcome = await api.login(
      username: 'user@rsud.local',
      password: 'secret1',
    );

    expect(outcome.success, isFalse);
    expect(outcome.message, 'Email atau Password salah');
  });

  test('current user loads the SIMRS profile with the bearer token', () async {
    final api = AuthApi(
      baseUrl: 'http://localhost:4444',
      client: MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.toString(), 'http://localhost:4444/api/me');
        expect(request.headers['Authorization'], 'Bearer test-token');
        return http.Response(
          jsonEncode({
            'id': 7,
            'firstname': 'Siti',
            'lastname': 'Rahma',
            'email': 'user@rsud.local',
            'level': 2,
            'locationname': 'Poli Umum',
            'locationcode': 'PU',
            'nowa': '08123456789',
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
}
