import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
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

    expect(find.text('SIMRS Praya'), findsOneWidget);

    await tester.tap(find.byKey(const Key('sign-in-button')));
    await tester.pump();

    expect(find.text('Enter your email'), findsOneWidget);
    expect(find.text('Enter your password'), findsOneWidget);
  });

  testWidgets('Login view shows the API result', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);

    final api = AuthApi(
      baseUrl: 'http://localhost:4444',
      client: MockClient((request) async {
        if (request.url.path == '/api/v1/logout') {
          expect(request.headers['Authorization'], 'Bearer test-token');
          return http.Response(
            jsonEncode({
              'success': true,
              'message': 'Anda telah keluar',
              'data': null,
            }),
            200,
          );
        }
        if (request.url.path == '/api/v1/doctor/patients') {
          expect(request.headers['Authorization'], 'Bearer test-token');
          expect(request.url.queryParameters['area'], 'igd');
          return http.Response(
            jsonEncode({
              'success': true,
              'message': 'OK',
              'data': {
                'area': 'igd',
                'page': 1,
                'limit': 20,
                'total': 1,
                'items': [
                  {
                    'id': 1,
                    'patientname': 'Andi',
                    'pasienid': 'RM001',
                    'gender': 'L',
                    'place': 'IGD',
                    'payment': 'BPJS',
                    'status': 'BARU',
                    'at': '2026-10-13',
                    'area': 'igd',
                  },
                ],
              },
            }),
            200,
          );
        }
        if (request.url.path == '/api/v1/home') {
          expect(request.headers['Authorization'], 'Bearer test-token');
          return http.Response(
            jsonEncode({
              'success': true,
              'message': 'OK',
              'data': {
                'level': 110,
                'role': 'RME DOKTER',
                'kind': 'dpjp',
                'firstname': 'Siti',
                'lastname': 'Rahma',
                'email': 'user@rsud.local',
                'locationname': 'Poli Umum',
                'locationcode': 'PU',
                'modules': [],
                'menu': [
                  {'id': 'igd', 'title': 'IGD', 'path': '/doctor/igd'},
                  {
                    'id': 'rajal',
                    'title': 'Rawat Jalan',
                    'path': '/doctor/rajal',
                  },
                  {
                    'id': 'ranap',
                    'title': 'Rawat Inap',
                    'path': '/doctor/ranap',
                  },
                  {
                    'id': 'pulang',
                    'title': 'Pasien Pulang',
                    'path': '/doctor/pulang',
                  },
                ],
                'patients': {'igd': 0, 'rajal': 2, 'ranap': 1, 'active': 3},
              },
            }),
            200,
          );
        }
        if (request.url.path == '/api/v1/me') {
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
                'locationname': 'Poli Umum',
                'locationcode': 'PU',
                'nowa': '08123456789',
                'level': 110,
              },
            }),
            200,
          );
        }
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['username'], 'user@rsud.local');
        expect(body['password'], 'secret12');
        return http.Response(
          jsonEncode({
            'success': true,
            'message': 'Anda Berhasil Masuk Ke Aplikasi Simrs',
            'data': {
              'token': 'test-token',
              'token_type': 'Bearer',
              'expires_at': '2026-10-18T00:00:00Z',
            },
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
    await tester.enterText(find.byKey(const Key('password-field')), 'secret12');
    await tester.tap(find.byKey(const Key('sign-in-button')));
    await tester.pumpAndSettle();

    expect(find.text('Selamat datang'), findsOneWidget);
    expect(find.text('Siti'), findsOneWidget);
    expect(find.text('Sign in'), findsNothing);
    expect(find.byType(BackButton), findsNothing);
    expect(find.text('Pasien'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('IGD'), findsWidgets);
    expect(find.text('Rawat Jalan'), findsOneWidget);
    expect(find.text('Rawat Inap'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const Key('menu-igd')),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('menu-igd')));
    await tester.pumpAndSettle();

    expect(find.text('Andi'), findsOneWidget);
    expect(find.textContaining('RM001'), findsOneWidget);
    expect(find.byKey(const Key('ios-back-button')), findsOneWidget);
    expect(find.byType(BackButton), findsNothing);

    await tester.tap(find.byKey(const Key('ios-back-button')));
    await tester.pumpAndSettle();

    expect(find.text('Selamat datang'), findsOneWidget);
    expect(find.text('Siti'), findsOneWidget);
    expect(find.text('Andi'), findsNothing);

    await tester.tap(find.byKey(const Key('sign-out-button')));
    await tester.pumpAndSettle();
    expect(find.text('Sign out?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('sign-out-confirm')));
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
