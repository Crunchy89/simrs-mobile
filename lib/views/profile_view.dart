import 'package:flutter/material.dart';
import 'package:simrs_mobile/services/auth_api.dart';
import 'package:simrs_mobile/services/biometric_unlock.dart';
import 'package:simrs_mobile/widgets/ios_back_button.dart';

class ProfileView extends StatefulWidget {
  const ProfileView({
    super.key,
    required this.token,
    required this.authApi,
    this.biometrics,
  });

  final String token;
  final AuthApi authApi;
  final BiometricUnlock? biometrics;

  @override
  State<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<ProfileView> {
  StaffProfile? _profile;
  String? _error;
  bool _loading = true;
  bool _signingOut = false;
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
      reason:
          'Confirm your fingerprint, face, PIN, or pattern to enable sign-in',
    );
    if (!mounted) {
      return;
    }
    if (!confirmed) {
      setState(() => _updatingBiometric = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Device lock was not confirmed')),
        );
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

  Future<void> _signOut() async {
    if (_signingOut) {
      return;
    }
    setState(() => _signingOut = true);
    await widget.authApi.logout(widget.token);
    if (!mounted) {
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final profile = _profile;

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
                              : _ProfileCard(
                                  profile: profile,
                                  signingOut: _signingOut,
                                  onSignOut: _signOut,
                                  showBiometric: _biometricAvailable,
                                  biometricEnabled: _biometricEnabled,
                                  biometricBusy: _updatingBiometric,
                                  onBiometricChanged: _setBiometric,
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
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.profile,
    required this.signingOut,
    required this.onSignOut,
    required this.showBiometric,
    required this.biometricEnabled,
    required this.biometricBusy,
    required this.onBiometricChanged,
  });

  final StaffProfile profile;
  final bool signingOut;
  final VoidCallback onSignOut;
  final bool showBiometric;
  final bool biometricEnabled;
  final bool biometricBusy;
  final ValueChanged<bool> onBiometricChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final details = <_ProfileDetail>[
      if (profile.role.isNotEmpty)
        _ProfileDetail(Icons.badge_outlined, 'Role', profile.role)
      else if (profile.level != null)
        _ProfileDetail(
          Icons.badge_outlined,
          'Role',
          _levelLabel(profile.level!),
        ),
      if (profile.locationName.isNotEmpty)
        _ProfileDetail(
          Icons.location_on_outlined,
          'Location name',
          profile.locationName,
        ),
      if (profile.locationCode.isNotEmpty)
        _ProfileDetail(
          Icons.tag_outlined,
          'Location code',
          profile.locationCode,
        ),
      if (profile.phone.isNotEmpty)
        _ProfileDetail(Icons.phone_outlined, 'WhatsApp', profile.phone),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: CircleAvatar(
            radius: 36,
            backgroundColor: colorScheme.primary,
            child: Text(
              profile.initials,
              style: theme.textTheme.titleLarge?.copyWith(
                color: colorScheme.onPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          profile.fullName,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
          ),
        ),
        if (profile.email.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            profile.email,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        const SizedBox(height: 28),
        for (final detail in details) ...[
          _DetailRow(detail: detail),
          if (detail != details.last) const SizedBox(height: 12),
        ],
        const SizedBox(height: 28),
        if (showBiometric) ...[
          SwitchListTile(
            key: const Key('biometric-switch'),
            contentPadding: EdgeInsets.zero,
            secondary: Icon(Icons.fingerprint, color: colorScheme.primary),
            title: const Text('Biometric sign-in'),
            subtitle: const Text(
              'Asks for your fingerprint, face, PIN, or pattern.',
            ),
            value: biometricEnabled,
            onChanged: biometricBusy ? null : onBiometricChanged,
          ),
          const SizedBox(height: 12),
        ],
        OutlinedButton(
          key: const Key('sign-out-button'),
          onPressed: signingOut ? null : onSignOut,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: const Text('Sign out'),
        ),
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

String _levelLabel(double level) {
  if (level == level.roundToDouble()) {
    return level.toInt().toString();
  }
  return level.toString();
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
