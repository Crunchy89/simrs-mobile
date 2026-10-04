import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:simrs_mobile/main.dart';
import 'package:simrs_mobile/services/auth_api.dart';
import 'package:simrs_mobile/services/biometric_unlock.dart';
import 'package:simrs_mobile/views/login_view.dart';

class _IdleBiometrics extends BiometricUnlock {
  @override
  Future<bool> canUse() async => false;

  @override
  Future<bool> isEnabled() async => false;

  @override
  Future<bool> hasSavedSession() async => false;

  @override
  Future<void> clear() async {}
}

class _EnabledBiometrics extends _IdleBiometrics {
  @override
  Future<bool> isEnabled() async => true;

  @override
  Future<bool> hasSavedSession() async => true;

  @override
  Future<DeviceSignIn> activeSignIn() async => DeviceSignIn.fingerprint;
}

void main() {
  testWidgets('Login view rejects empty credentials', (tester) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text('SIMRS'), findsOneWidget);

    await tester.tap(find.byKey(const Key('sign-in-button')));
    await tester.pump();

    expect(find.text('Enter your email'), findsOneWidget);
    expect(find.text('Enter your password'), findsOneWidget);
  });

  testWidgets('Login view shows the API result', (tester) async {
    final api = AuthApi(
      baseUrl: 'http://localhost:4444',
      client: MockClient((request) async {
        if (request.url.path == '/api/logout') {
          expect(request.headers['Authorization'], 'Bearer test-token');
          return http.Response(
            jsonEncode({'berhasil': true, 'pesan': 'Anda telah keluar'}),
            200,
          );
        }
        if (request.url.path == '/api/beds') {
          expect(request.headers['Authorization'], 'Bearer test-token');
          return http.Response(
            jsonEncode({
              'rooms': [
                {
                  'name': 'Anggrek',
                  'classroom': 'Kelas 1',
                  'total': 10,
                  'empty': 2,
                  'filled': 8,
                },
              ],
            }),
            200,
          );
        }
        if (request.url.path == '/api/home') {
          expect(request.headers['Authorization'], 'Bearer test-token');
          return http.Response(
            jsonEncode({
              'level': 2,
              'role': 'RAWAT JALAN',
              'kind': 'modules',
              'firstname': 'Siti',
              'lastname': 'Rahma',
              'email': 'user@rsud.local',
              'locationname': 'Poli Umum',
              'locationcode': 'PU',
              'modules': [
                {
                  'id': 'rawat-jalan',
                  'title': 'Rawat Jalan',
                  'path': '/RawatJalan',
                },
              ],
              'menu': [
                {
                  'id': 'tempat-tidur',
                  'title': 'Tempat Tidur',
                  'path': '/PelayananBedInfo',
                },
              ],
            }),
            200,
          );
        }
        if (request.url.path == '/api/me') {
          expect(request.headers['Authorization'], 'Bearer test-token');
          return http.Response(
            jsonEncode({
              'id': 7,
              'firstname': 'Siti',
              'lastname': 'Rahma',
              'email': 'user@rsud.local',
              'locationname': 'Poli Umum',
              'locationcode': 'PU',
              'nowa': '08123456789',
              'level': 2,
            }),
            200,
          );
        }
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['username'], 'user@rsud.local');
        expect(body['password'], 'secret1');
        return http.Response(
          jsonEncode({
            'berhasil': true,
            'pesan': 'Anda Berhasil Masuk Ke Aplikasi Simrs',
            'token': 'test-token',
            'token_type': 'Bearer',
          }),
          200,
        );
      }),
    );

    await tester.pumpWidget(MyApp(authApi: api, biometrics: _IdleBiometrics()));
    await tester.enterText(
      find.byKey(const Key('username-field')),
      'user@rsud.local',
    );
    await tester.enterText(find.byKey(const Key('password-field')), 'secret1');
    await tester.tap(find.byKey(const Key('sign-in-button')));
    await tester.pumpAndSettle();

    expect(find.text('Selamat datang'), findsOneWidget);
    expect(find.text('Siti'), findsOneWidget);
    expect(find.text('Sign in'), findsNothing);
    expect(find.byType(BackButton), findsNothing);
    expect(find.text('RAWAT JALAN'), findsOneWidget);
    expect(find.text('Poli Umum'), findsOneWidget);
    expect(find.text('Tempat Tidur'), findsOneWidget);
    expect(find.text('Rawat Jalan'), findsNothing);

    await tester.tap(find.byKey(const Key('menu-tempat-tidur')));
    await tester.pumpAndSettle();

    expect(find.text('Anggrek'), findsOneWidget);
    expect(find.text('Kelas 1'), findsOneWidget);
    expect(find.text('Back'), findsOneWidget);
    expect(find.byType(BackButton), findsNothing);

    await tester.tap(find.byKey(const Key('ios-back-button')));
    await tester.pumpAndSettle();

    expect(find.text('Selamat datang'), findsOneWidget);
    expect(find.text('Siti'), findsOneWidget);
    expect(find.text('Anggrek'), findsNothing);

    await tester.tap(find.byKey(const Key('sign-out-button')));
    await tester.pumpAndSettle();

    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('Selamat datang'), findsNothing);
  });

  testWidgets('Login view shows biometrics after they are enabled', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: LoginView(biometrics: _EnabledBiometrics())),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('sign-in-button')), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.byIcon(Icons.fingerprint), findsOneWidget);
    expect(find.byKey(const Key('password-field')), findsNothing);
    expect(find.byKey(const Key('forgot-password-button')), findsNothing);
  });
}
