import 'package:flutter/material.dart';
import 'package:simrs_mobile/services/auth_api.dart';
import 'package:simrs_mobile/services/biometric_unlock.dart';
import 'package:simrs_mobile/widgets/app_page.dart';
import 'package:simrs_mobile/widgets/confirm_sign_out.dart';
import 'package:simrs_mobile/widgets/ios_back_button.dart';
import 'package:simrs_mobile/widgets/profile_photo.dart';

class ProfileView extends StatefulWidget {
  const ProfileView({
    super.key,
    required this.token,
    required this.authApi,
    this.biometrics,
    this.onSignOut,
  });

  final String token;
  final AuthApi authApi;
  final BiometricUnlock? biometrics;
  final Future<void> Function()? onSignOut;

  @override
  State<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<ProfileView> {
  StaffProfile? _profile;
  String? _error;
  bool _loading = true;
  bool _biometricAvailable = false;
  bool _biometricEnabled = false;
  bool _updatingBiometric = false;

  @override
  void initState() {
    super.initState();
    _load();
    _loadBiometric();
  }

  Future<void> _loadBiometric() async {
    final gate = widget.biometrics;
    if (gate == null) {
      return;
    }
    final available = await gate.canUse();
    final enabled = available && await gate.isEnabled();
    if (!mounted) {
      return;
    }
    setState(() {
      _biometricAvailable = available;
      _biometricEnabled = enabled;
    });
  }

  Future<void> _setBiometric(bool enabled) async {
    final gate = widget.biometrics;
    if (gate == null || _updatingBiometric) {
      return;
    }
    if (!enabled) {
      setState(() => _updatingBiometric = true);
      await gate.setEnabled(false);
      if (!mounted) {
        return;
      }
      setState(() {
        _updatingBiometric = false;
        _biometricEnabled = false;
      });
      return;
    }

    setState(() => _updatingBiometric = true);
    final confirmed = await gate.confirm(
      reason: 'Confirm your fingerprint, face, or PIN to enable sign-in',
    );
    if (!mounted) {
      return;
    }
    if (confirmed != UnlockResult.success) {
      setState(() => _updatingBiometric = false);
      final message = confirmed == UnlockResult.needsSetup
          ? 'Turn on a fingerprint, face recognition, or PIN in your phone settings, then try again'
          : 'Phone lock was not confirmed';
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
      return;
    }
    await gate.setEnabled(true);
    await gate.saveToken(widget.token);
    if (!mounted) {
      return;
    }
    setState(() {
      _updatingBiometric = false;
      _biometricEnabled = true;
    });
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await widget.authApi.currentUser(widget.token);
    if (!mounted) {
      return;
    }
    setState(() {
      _loading = false;
      _profile = result.profile;
      _error = result.profile == null
          ? (result.message ?? 'Could not load profile')
          : null;
    });
  }

  Future<void> _confirmAndSignOut() async {
    final onSignOut = widget.onSignOut;
    if (onSignOut == null) {
      return;
    }
    final confirmed = await confirmSignOut(context);
    if (!confirmed || !mounted) {
      return;
    }
    await onSignOut();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final profile = _profile;

    return Scaffold(
      body: AppPage(
        child: Column(
          children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: IosBackButton(),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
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
                        child: _loading
                            ? const SizedBox(
                                height: 160,
                                child: Center(
                                  child: CircularProgressIndicator(),
                                ),
                              )
                            : profile == null
                            ? _ProfileError(message: _error!, onRetry: _load)
                            : _ProfileSummary(
                                profile: profile,
                                photoUrl: profile.photoUrl(
                                  widget.authApi.baseUrl,
                                ),
                                showBiometric: _biometricAvailable,
                                biometricEnabled: _biometricEnabled,
                                biometricBusy: _updatingBiometric,
                                onBiometricChanged: _setBiometric,
                                onSignOut: widget.onSignOut == null
                                    ? null
                                    : _confirmAndSignOut,
                              ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileSummary extends StatelessWidget {
  const _ProfileSummary({
    required this.profile,
    required this.photoUrl,
    required this.showBiometric,
    required this.biometricEnabled,
    required this.biometricBusy,
    required this.onBiometricChanged,
    this.onSignOut,
  });

  final StaffProfile profile;
  final String? photoUrl;
  final bool showBiometric;
  final bool biometricEnabled;
  final bool biometricBusy;
  final ValueChanged<bool> onBiometricChanged;
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final details = <_ProfileDetail>[
      _ProfileDetail(Icons.badge_outlined, 'Nama', profile.fullName),
      _ProfileDetail(
        Icons.mail_outline,
        'Email',
        profile.email.isEmpty ? '-' : profile.email,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: ProfilePhoto(
            initials: profile.initials,
            photoUrl: photoUrl,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          profile.fullName,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 24),
        for (final detail in details) ...[
          _DetailRow(detail: detail),
          const SizedBox(height: 12),
        ],
        if (showBiometric) ...[
          const SizedBox(height: 8),
          SwitchListTile(
            key: const Key('biometric-switch'),
            contentPadding: EdgeInsets.zero,
            secondary: Icon(Icons.fingerprint, color: colorScheme.primary),
            title: const Text('Phone sign-in'),
            subtitle: const Text(
              'Uses the fingerprint, face recognition, or PIN on this phone.',
            ),
            value: biometricEnabled,
            onChanged: biometricBusy ? null : onBiometricChanged,
          ),
        ],
        if (onSignOut != null) ...[
          const SizedBox(height: 20),
          OutlinedButton.icon(
            key: const Key('profile-sign-out-button'),
            onPressed: onSignOut,
            icon: const Icon(Icons.logout),
            label: const Text('Sign out'),
            style: OutlinedButton.styleFrom(
              foregroundColor: colorScheme.error,
              side: BorderSide(color: colorScheme.error.withValues(alpha: 0.55)),
              minimumSize: const Size.fromHeight(48),
            ),
          ),
        ],
      ],
    );
  }
}

class _ProfileError extends StatelessWidget {
  const _ProfileError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(message, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        FilledButton(onPressed: onRetry, child: const Text('Try again')),
      ],
    );
  }
}

class _ProfileDetail {
  const _ProfileDetail(this.icon, this.label, this.value);

  final IconData icon;
  final String label;
  final String value;
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.detail});

  final _ProfileDetail detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(detail.icon, size: 20, color: colorScheme.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                detail.label,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                detail.value,
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
