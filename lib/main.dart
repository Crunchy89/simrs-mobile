import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:simrs_mobile/services/api_base_url.dart';
import 'package:simrs_mobile/services/app_env_file.dart';
import 'package:simrs_mobile/services/auth_api.dart';
import 'package:simrs_mobile/services/biometric_unlock.dart';
import 'package:simrs_mobile/services/reset_link.dart';
import 'package:simrs_mobile/views/dashboard_view.dart';
import 'package:simrs_mobile/views/login_view.dart';
import 'package:simrs_mobile/views/reset_password_view.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await hideAndroidNavigationBar();
  final envFile = resolveEnvFileName();
  await dotenv.load(fileName: envFile, isOptional: true);
  debugPrint(
    'SIMRS env: $envFile'
    ' (${isProductionBuild ? 'production' : 'development'})',
  );
  final baseUrl = await resolveApiBaseUrl();
  runApp(MyApp(apiBaseUrl: baseUrl));
}

Future<void> hideAndroidNavigationBar() {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
    return Future<void>.value();
  }
  return SystemChrome.setEnabledSystemUIMode(
    SystemUiMode.manual,
    overlays: const [SystemUiOverlay.top],
  );
}

class MyApp extends StatefulWidget {
  const MyApp({super.key, this.authApi, this.biometrics, this.apiBaseUrl});

  final AuthApi? authApi;
  final BiometricUnlock? biometrics;
  final String? apiBaseUrl;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  String? _token;
  String? _resetToken;
  StreamSubscription<Uri>? _resetLinks;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    hideAndroidNavigationBar();
    _listenForResetLinks();
  }

  @override
  void dispose() {
    _resetLinks?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _listenForResetLinks() async {
    if (kIsWeb) {
      return;
    }
    try {
      final links = AppLinks();
      final initial = await links.getInitialLink();
      if (initial != null) {
        _openResetUri(initial);
      }
      _resetLinks = links.uriLinkStream.listen(_openResetUri, onError: (_) {});
    } on Object {
      // Widget tests have no app-link plugin.
    }
  }

  void _openResetUri(Uri uri) {
    final token = resetTokenFromUri(uri);
    if (token == null || !mounted) {
      return;
    }
    setState(() => _resetToken = token);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      hideAndroidNavigationBar();
    }
  }

  late final AuthApi _authApi =
      widget.authApi ?? AuthApi(baseUrl: widget.apiBaseUrl);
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
      // Rebuild the navigator when auth changes so a pushed Profile (or
      // other) route cannot sit on top of Login after sign-out.
      key: ValueKey<String>(_token == null ? 'logged-out' : 'logged-in'),
      title: 'SIMRS Praya',
      // Tap outside any field / dismiss keyboard → clear focus app-wide.
      builder: (context, child) {
        return GestureDetector(
          onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
          behavior: HitTestBehavior.translucent,
          child: child ?? const SizedBox.shrink(),
        );
      },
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
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            elevation: 0,
            foregroundColor: colorScheme.onSurface,
            side: BorderSide(color: colorScheme.outlineVariant),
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
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            minimumSize: const Size(48, 44),
            foregroundColor: colorScheme.primary,
            textStyle: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.1,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        dialogTheme: DialogThemeData(
          elevation: 0,
          backgroundColor: colorScheme.surface,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          titleTextStyle: TextStyle(
            color: colorScheme.onSurface,
            fontSize: 20,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
          contentTextStyle: TextStyle(
            color: colorScheme.onSurfaceVariant,
            fontSize: 15,
            height: 1.4,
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
      home: _resetToken != null
          ? ResetPasswordView(
              authApi: _authApi,
              resetToken: _resetToken!,
              onBack: () => setState(() => _resetToken = null),
              onFinished: () => setState(() {
                _resetToken = null;
                _token = null;
              }),
            )
          : _token == null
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
