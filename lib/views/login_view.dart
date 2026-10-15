import 'dart:async';

import 'package:flutter/material.dart';
import 'package:simrs_mobile/widgets/app_page.dart';
import 'package:simrs_mobile/widgets/app_page_route.dart';
import 'package:simrs_mobile/services/app_env.dart';
import 'package:simrs_mobile/services/auth_api.dart';
import 'package:simrs_mobile/services/biometric_unlock.dart';
import 'package:simrs_mobile/services/login_lockout.dart';
import 'package:simrs_mobile/views/dashboard_view.dart';

class LoginView extends StatefulWidget {
  const LoginView({
    super.key,
    this.authApi,
    this.biometrics,
    this.onSignedIn,
    this.lockout,
  });

  final AuthApi? authApi;
  final BiometricUnlock? biometrics;
  final ValueChanged<String>? onSignedIn;
  final LoginLockout? lockout;

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  late final LoginLockout _lockout = widget.lockout ?? LoginLockout();

  bool _obscurePassword = true;
  bool _isLoading = false;
  DeviceSignIn _signInMethod = DeviceSignIn.password;
  Duration? _lockRemaining;
  Timer? _lockTicker;

  @override
  void initState() {
    super.initState();
    _refreshBiometric();
    _usernameController.addListener(_onUsernameChanged);
  }

  Future<void> _refreshBiometric() async {
    final gate = widget.biometrics;
    if (gate == null) {
      return;
    }
    final method = await gate.activeSignIn();
    if (mounted) {
      setState(() => _signInMethod = method);
    }
  }

  @override
  void dispose() {
    _lockTicker?.cancel();
    _usernameController.removeListener(_onUsernameChanged);
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _onUsernameChanged() {
    unawaited(_refreshLockout());
  }

  Future<void> _refreshLockout() async {
    final email = _usernameController.text.trim();
    final remaining = email.isEmpty ? null : await _lockout.remainingLock(email);
    if (!mounted) {
      return;
    }
    setState(() => _lockRemaining = remaining);
    _lockTicker?.cancel();
    if (remaining == null) {
      return;
    }
    _lockTicker = Timer.periodic(const Duration(seconds: 1), (_) async {
      final left = await _lockout.remainingLock(email);
      if (!mounted) {
        return;
      }
      setState(() => _lockRemaining = left);
      if (left == null) {
        _lockTicker?.cancel();
      }
    });
  }

  String _lockMessage(Duration remaining) {
    final seconds = remaining.inSeconds.clamp(1, 120);
    final minutes = seconds ~/ 60;
    final secs = seconds % 60;
    final wait = minutes > 0
        ? '$minutes menit ${secs.toString().padLeft(2, '0')} detik'
        : '$secs detik';
    return 'Terlalu banyak percobaan gagal. Coba lagi dalam $wait.';
  }

  Future<void> _offerBiometric(String token) async {
    final gate = widget.biometrics;
    if (gate == null || !await gate.isEnabled()) {
      return;
    }
    await gate.saveToken(token);
  }

  Future<void> _signInWithBiometrics() async {
    final gate = widget.biometrics;
    if (gate == null || _isLoading) {
      return;
    }
    final confirmed = await gate.confirm(reason: 'Sign in to SIMRS');
    if (!mounted) {
      return;
    }
    if (confirmed == UnlockResult.needsSetup) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Turn on a fingerprint, face recognition, or PIN in your phone settings',
            ),
          ),
        );
      return;
    }
    if (confirmed != UnlockResult.success) {
      return;
    }
    final token = await gate.readToken();
    if (token == null || token.isEmpty || !mounted) {
      return;
    }

    setState(() => _isLoading = true);
    final api = widget.authApi ?? AuthApi();
    final profile = await api.currentUser(token);
    if (!mounted) {
      return;
    }
    setState(() => _isLoading = false);
    if (profile.profile == null) {
      await gate.clear();
      if (!mounted) {
        return;
      }
      setState(() => _signInMethod = DeviceSignIn.password);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(profile.message ?? 'Sign in with your password'),
          ),
        );
      return;
    }
    await _enterHome(token, api);
  }

  Future<void> _enterHome(String token, AuthApi api) async {
    final onSignedIn = widget.onSignedIn;
    if (onSignedIn != null) {
      onSignedIn(token);
      return;
    }
    await Navigator.of(context).push(
      AppPageRoute<void>(
        builder: (context) => DashboardView(
          token: token,
          authApi: api,
          biometrics: widget.biometrics,
        ),
      ),
    );
    await _refreshBiometric();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate() || _isLoading) {
      return;
    }

    final email = _usernameController.text.trim();
    final lockedFor = await _lockout.remainingLock(email);
    if (lockedFor != null) {
      if (!mounted) {
        return;
      }
      setState(() => _lockRemaining = lockedFor);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(_lockMessage(lockedFor))));
      await _refreshLockout();
      return;
    }

    setState(() => _isLoading = true);
    final api = widget.authApi ?? AuthApi();
    final outcome = await api.login(
      username: email,
      password: _passwordController.text,
    );
    if (!mounted) {
      return;
    }
    setState(() => _isLoading = false);
    final token = outcome.token;
    final user = outcome.user;
    if (outcome.success &&
        token != null &&
        token.isNotEmpty &&
        user != null &&
        !user.isDoctorAccount) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Aplikasi mobile hanya untuk akun dokter atau admin.',
            ),
          ),
        );
      return;
    }
    if (outcome.success && token != null && token.isNotEmpty) {
      await _lockout.clear(email);
      if (!mounted) {
        return;
      }
      setState(() => _lockRemaining = null);
      await _offerBiometric(token);
      if (!mounted) {
        return;
      }
      await _enterHome(token, api);
      return;
    }

    // Network / server unreachable: never count toward lockout.
    if (outcome.unreachable) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(outcome.message)));
      return;
    }

    // Server locked after wrong passwords — mirror wait, do not add another fail.
    if (outcome.credentialLock) {
      final wait = outcome.retryAfter ?? LoginLockout.lockDuration;
      await _lockout.applyServerLock(email, wait);
      if (!mounted) {
        return;
      }
      await _refreshLockout();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(_lockMessage(wait))));
      return;
    }

    // IP flood / other 429: show API message only (not a password lockout).
    if (outcome.rateLimited) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(outcome.message)));
      return;
    }

    // Only wrong email/password (401) counts toward 3-strike lockout.
    if (outcome.wrongCredentials) {
      final wait = await _lockout.registerFailure(email);
      if (!mounted) {
        return;
      }
      if (wait != null) {
        await _refreshLockout();
        if (!mounted) {
          return;
        }
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(_lockMessage(wait))));
        return;
      }
    }

    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(outcome.message)));
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: AppPage(
        child: Center(
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 32,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: DecoratedBox(
                      decoration: AppPage.cardDecoration(colorScheme),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
                        child: Form(
                          key: _formKey,
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const _LoginHeader(),
                              const SizedBox(height: 32),
                              if (_signInMethod != DeviceSignIn.password) ...[
                                Text(
                                  _deviceSignInHint(_signInMethod),
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(
                                        color: colorScheme.onSurfaceVariant,
                                        height: 1.4,
                                      ),
                                ),
                                const SizedBox(height: 24),
                              ] else ...[
                                const _FieldLabel('Email'),
                                const SizedBox(height: 8),
                                TextFormField(
                                  key: const Key('username-field'),
                                  controller: _usernameController,
                                  textInputAction: TextInputAction.next,
                                  keyboardType: TextInputType.emailAddress,
                                  autocorrect: true,
                                  enableSuggestions: true,
                                  smartDashesType: SmartDashesType.disabled,
                                  smartQuotesType: SmartQuotesType.disabled,
                                  autofillHints: const [AutofillHints.email],
                                  decoration: const InputDecoration(
                                    hintText: 'name@gmail.com',
                                  ),
                                  validator: (value) {
                                    final email = value?.trim() ?? '';
                                    if (email.isEmpty) {
                                      return 'Enter your email';
                                    }
                                    final looksLikeEmail = RegExp(
                                      r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                                    ).hasMatch(email);
                                    if (!looksLikeEmail ||
                                        email.length < 6 ||
                                        email.length > 50) {
                                      return 'Enter a valid email';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 18),
                                const _FieldLabel('Password'),
                                const SizedBox(height: 8),
                                TextFormField(
                                  key: const Key('password-field'),
                                  controller: _passwordController,
                                  obscureText: _obscurePassword,
                                  textInputAction: TextInputAction.done,
                                  autofillHints: const [AutofillHints.password],
                                  onFieldSubmitted: (_) => _submit(),
                                  decoration: InputDecoration(
                                    hintText: 'At least 8 characters',
                                    suffixIcon: IconButton(
                                      tooltip: _obscurePassword
                                          ? 'Show password'
                                          : 'Hide password',
                                      onPressed: () {
                                        setState(() {
                                          _obscurePassword = !_obscurePassword;
                                        });
                                      },
                                      icon: Icon(
                                        _obscurePassword
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                      ),
                                    ),
                                  ),
                                  validator: (value) {
                                    if (value == null || value.isEmpty) {
                                      return 'Enter your password';
                                    }
                                    if (value.length < 8) {
                                      return 'Password must be at least 8 characters';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 28),
                              ],
                              if (_lockRemaining != null) ...[
                                Text(
                                  _lockMessage(_lockRemaining!),
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(
                                        color: colorScheme.error,
                                        height: 1.4,
                                      ),
                                ),
                                const SizedBox(height: 16),
                              ],
                              FilledButton.icon(
                                key: const Key('sign-in-button'),
                                onPressed:
                                    _isLoading ||
                                        (_signInMethod ==
                                                DeviceSignIn.password &&
                                            _lockRemaining != null)
                                    ? null
                                    : (_signInMethod == DeviceSignIn.password
                                          ? _submit
                                          : _signInWithBiometrics),
                                icon: _isLoading
                                    ? const SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : Icon(_deviceSignInIcon(_signInMethod)),
                                label: Text(
                                  _isLoading
                                      ? 'Signing in'
                                      : (_lockRemaining != null
                                            ? 'Terkunci sementara'
                                            : 'Sign in'),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'For authorized hospital staff. Ask your administrator if you need an account.',
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                      height: 1.4,
                                    ),
                              ),
                              const _SponsorLogos(),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

class _LoginHeader extends StatelessWidget {
  const _LoginHeader();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final logoAsset = envLoginLogoAsset();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Image.asset(
          logoAsset,
          width: 112,
          height: 112,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) => Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              color: colorScheme.primary,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.add_rounded,
              color: colorScheme.onPrimary,
              size: 36,
            ),
          ),
        ),
        const SizedBox(height: 22),
        Text(
          'SIMRS Praya',
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.6,
            height: 1.1,
            color: colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Hospital Management System',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Sign in with your staff account.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

IconData _deviceSignInIcon(DeviceSignIn method) {
  return switch (method) {
    DeviceSignIn.fingerprint => Icons.fingerprint,
    DeviceSignIn.face => Icons.face_retouching_natural_outlined,
    DeviceSignIn.pin => Icons.pin_outlined,
    DeviceSignIn.password => Icons.login_rounded,
  };
}

String _deviceSignInHint(DeviceSignIn method) {
  return switch (method) {
    DeviceSignIn.fingerprint => 'Sign in uses the fingerprint on this phone.',
    DeviceSignIn.face => 'Sign in uses face recognition on this phone.',
    DeviceSignIn.pin => 'Sign in uses the PIN on this phone.',
    DeviceSignIn.password => '',
  };
}

class _SponsorLogos extends StatelessWidget {
  const _SponsorLogos();

  @override
  Widget build(BuildContext context) {
    final logos = envLoginSponsorAssets();
    if (logos.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var index = 0; index < logos.length; index++) ...[
            if (index > 0) const SizedBox(width: 10),
            _SponsorMark(
              asset: logos[index],
              index: index,
              total: logos.length,
            ),
          ],
        ],
      ),
    );
  }
}

class _SponsorMark extends StatelessWidget {
  const _SponsorMark({
    required this.asset,
    required this.index,
    required this.total,
  });

  final String asset;
  final int index;
  final int total;

  @override
  Widget build(BuildContext context) {
    final wordmark = total == 4 && index == total - 1;
    final praya = asset.contains('logo_rsudp');
    final size = switch (index) {
      0 => 40.0,
      1 => 60.0,
      2 => praya ? 44.0 : 30.0,
      _ => 40.0,
    };
    final image = Image.asset(
      asset,
      width: wordmark ? null : size,
      height: wordmark ? 35 : size,
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
    );
    if (wordmark) {
      return image;
    }
    return ClipOval(child: image);
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.labelLarge
          ?.copyWith(fontWeight: FontWeight.w600),
    );
  }
}
