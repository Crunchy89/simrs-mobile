import 'package:flutter/material.dart';
import 'package:simrs_mobile/services/auth_api.dart';
import 'package:simrs_mobile/services/biometric_unlock.dart';
import 'package:simrs_mobile/views/dashboard_view.dart';
import 'package:simrs_mobile/views/login_view.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key, this.authApi, this.biometrics});

  final AuthApi? authApi;
  final BiometricUnlock? biometrics;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  String? _token;

  late final AuthApi _authApi = widget.authApi ?? AuthApi();
  late final BiometricUnlock _biometrics =
      widget.biometrics ?? BiometricUnlock();

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF1A4F4C);
    final colorScheme = ColorScheme.fromSeed(
      seedColor: seed,
      surface: const Color(0xFFF4F6F5),
    );

    final roundedField = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: colorScheme.outlineVariant),
    );

    return MaterialApp(
      title: 'SIMRS',
      theme: ThemeData(
        colorScheme: colorScheme,
        scaffoldBackgroundColor: const Color(0xFFF4F6F5),
        splashFactory: InkSparkle.splashFactory,
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          elevation: 0,
          backgroundColor: colorScheme.inverseSurface,
          contentTextStyle: TextStyle(color: colorScheme.onInverseSurface),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            elevation: 0,
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.1,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: colorScheme.surface,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 18,
          ),
          hintStyle: TextStyle(color: colorScheme.onSurfaceVariant),
          border: roundedField,
          enabledBorder: roundedField,
          focusedBorder: roundedField.copyWith(
            borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
          ),
          errorBorder: roundedField.copyWith(
            borderSide: BorderSide(color: colorScheme.error),
          ),
          focusedErrorBorder: roundedField.copyWith(
            borderSide: BorderSide(color: colorScheme.error, width: 1.5),
          ),
        ),
      ),
      home: _token == null
          ? LoginView(
              authApi: _authApi,
              biometrics: _biometrics,
              onSignedIn: (token) => setState(() => _token = token),
            )
          : DashboardView(
              token: _token!,
              authApi: _authApi,
              biometrics: _biometrics,
              onSignedOut: () => setState(() => _token = null),
            ),
    );
  }
}
