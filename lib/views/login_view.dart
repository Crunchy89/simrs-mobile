import 'package:flutter/material.dart';
import 'package:simrs_mobile/widgets/app_page_route.dart';
import 'package:simrs_mobile/services/app_env.dart';
import 'package:simrs_mobile/services/auth_api.dart';
import 'package:simrs_mobile/services/biometric_unlock.dart';
import 'package:simrs_mobile/views/dashboard_view.dart';
import 'package:simrs_mobile/views/forgot_password_view.dart';
import 'package:simrs_mobile/views/help_view.dart';

class LoginView extends StatefulWidget {
  const LoginView({super.key, this.authApi, this.biometrics, this.onSignedIn});

  final AuthApi? authApi;
  final BiometricUnlock? biometrics;
  final ValueChanged<String>? onSignedIn;

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isLoading = false;
  DeviceSignIn _signInMethod = DeviceSignIn.password;

  @override
  void initState() {
    super.initState();
    _refreshBiometric();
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
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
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

    setState(() => _isLoading = true);
    final api = widget.authApi ?? AuthApi();
    final outcome = await api.login(
      username: _usernameController.text.trim(),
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
      await _offerBiometric(token);
      if (!mounted) {
        return;
      }
      await _enterHome(token, api);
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
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              colorScheme.primaryContainer.withValues(alpha: 0.45),
              const Color(0xFFF4F6F5),
              const Color(0xFFF4F6F5),
            ],
            stops: const [0, 0.42, 1],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              Center(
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
                      decoration: BoxDecoration(
                        color: colorScheme.surface,
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(
                          color: colorScheme.outlineVariant.withValues(
                            alpha: 0.7,
                          ),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF143633)
                                .withValues(alpha: 0.08),
                            blurRadius: 40,
                            offset: const Offset(0, 18),
                          ),
                        ],
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(28, 36, 28, 28),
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
                                    hintText: 'name@rsud.local',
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
                                    hintText: 'At least 6 characters',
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
                                    if (value.length < 6) {
                                      return 'Password must be at least 6 characters';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 28),
                              ],
                              FilledButton.icon(
                                key: const Key('sign-in-button'),
                                onPressed: _isLoading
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
                                  _isLoading ? 'Signing in' : 'Sign in',
                                ),
                              ),
                              if (_signInMethod == DeviceSignIn.password)
                                Align(
                                  alignment: Alignment.center,
                                  child: TextButton(
                                    key: const Key('forgot-password-button'),
                                    onPressed: _isLoading
                                        ? null
                                        : () {
                                            final api =
                                                widget.authApi ?? AuthApi();
                                            Navigator.of(context).push(
                                              AppPageRoute<void>(
                                                builder: (context) =>
                                                    ForgotPasswordView(
                                                      authApi: api,
                                                    ),
                                              ),
                                            );
                                          },
                                    child: const Text('Forgot password?'),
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
              Positioned(
                top: 4,
                right: 4,
                child: IconButton(
                  key: const Key('help-button'),
                  tooltip: 'Help',
                  onPressed: _isLoading
                      ? null
                      : () {
                          final api = widget.authApi ?? AuthApi();
                          Navigator.of(context).push(
                            AppPageRoute<void>(
                              builder: (context) => HelpView(authApi: api),
                            ),
                          );
                        },
                  icon: const Icon(Icons.help_outline_rounded),
                ),
              ),
            ],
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

    final logoUrl = envLoginLogoUrl();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (logoUrl == null)
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: colorScheme.primary,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.add_rounded,
              color: colorScheme.onPrimary,
              size: 28,
            ),
          )
        else
          ClipOval(
            child: Image.network(
              logoUrl,
              width: 64,
              height: 64,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: colorScheme.primary,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.add_rounded,
                  color: colorScheme.onPrimary,
                  size: 28,
                ),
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
    final logos = envLoginSponsorLogos();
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
            _SponsorMark(url: logos[index], index: index, total: logos.length),
          ],
        ],
      ),
    );
  }
}

class _SponsorMark extends StatelessWidget {
  const _SponsorMark({
    required this.url,
    required this.index,
    required this.total,
  });

  final String url;
  final int index;
  final int total;

  @override
  Widget build(BuildContext context) {
    final wordmark = total == 4 && index == total - 1;
    final size = switch (index) {
      0 => 40.0,
      1 => 60.0,
      2 => 30.0,
      _ => 40.0,
    };
    final image = Image.network(
      url,
      width: wordmark ? null : size,
      height: wordmark ? 35 : size,
      fit: wordmark ? BoxFit.contain : BoxFit.cover,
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
