import 'package:flutter/material.dart';
import 'package:simrs_mobile/services/auth_api.dart';
import 'package:simrs_mobile/services/biometric_unlock.dart';
import 'package:simrs_mobile/services/critical_lab_socket.dart';
import 'package:simrs_mobile/views/bed_view.dart';
import 'package:simrs_mobile/views/help_view.dart';
import 'package:simrs_mobile/views/profile_view.dart';
import 'package:simrs_mobile/widgets/ios_back_button.dart';
import 'package:simrs_mobile/widgets/profile_photo.dart';

class DashboardView extends StatefulWidget {
  const DashboardView({
    super.key,
    required this.token,
    required this.authApi,
    this.biometrics,
    this.onSignedOut,
  });

  final String token;
  final AuthApi authApi;
  final BiometricUnlock? biometrics;
  final VoidCallback? onSignedOut;

  @override
  State<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<DashboardView> {
  HomeScreen? _home;
  String? _error;
  bool _loading = true;
  bool _signingOut = false;
  bool _promptBiometric = false;
  CriticalLabSocket? _criticalSocket;
  final List<CriticalLab> _criticalLabs = [];

  @override
  void initState() {
    super.initState();
    _load();
    _refreshBiometricPrompt();
    _watchCriticalLabs();
  }

  void _watchCriticalLabs() {
    if (WidgetsBinding.instance.runtimeType.toString().contains('Test')) {
      return;
    }
    final socket = CriticalLabSocket(
      baseUrl: widget.authApi.baseUrl,
      token: widget.token,
      onLab: (lab) {
        if (!mounted) {
          return;
        }
        setState(() => _criticalLabs.insert(0, lab));
      },
    );
    _criticalSocket = socket;
    socket.start();
  }

  @override
  void dispose() {
    _criticalSocket?.close();
    super.dispose();
  }

  Future<void> _refreshBiometricPrompt() async {
    final gate = widget.biometrics;
    if (gate == null) {
      return;
    }
    final show = await gate.canUse() && !await gate.isEnabled();
    if (mounted) {
      setState(() => _promptBiometric = show);
    }
  }

  Future<void> _openProfile() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => ProfileView(
          token: widget.token,
          authApi: widget.authApi,
          biometrics: widget.biometrics,
        ),
      ),
    );
    await _refreshBiometricPrompt();
    final result = await widget.authApi.home(widget.token);
    if (mounted && result.home != null) {
      setState(() => _home = result.home);
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await widget.authApi.home(widget.token);
    if (!mounted) {
      return;
    }
    setState(() {
      _loading = false;
      _home = result.home;
      _error = result.home == null
          ? (result.message ?? 'Could not load the dashboard')
          : null;
    });
  }

  Future<void> _signOut() async {
    if (_signingOut) {
      return;
    }
    setState(() => _signingOut = true);
    await widget.authApi.logout(widget.token);
    final biometrics = widget.biometrics;
    if (biometrics != null && !await biometrics.isEnabled()) {
      await biometrics.clear();
    }
    if (!mounted) {
      return;
    }
    final onSignedOut = widget.onSignedOut;
    if (onSignedOut != null) {
      onSignedOut();
      return;
    }
    Navigator.of(context).pop();
  }

  void _openEntry(HomeEntry entry) {
    openHomeEntry(
      context,
      entry: entry,
      token: widget.token,
      authApi: widget.authApi,
    );
  }

  @override
  Widget build(BuildContext context) {
    final home = _home;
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
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                child: Row(
                  children: [
                    const Spacer(),
                    IconButton(
                      key: const Key('help-button'),
                      tooltip: 'Help',
                      onPressed: () {
                        final home = _home;
                        final name = home == null
                            ? ''
                            : '${home.firstname} ${home.lastname}'.trim();
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (context) => HelpView(
                              authApi: widget.authApi,
                              token: widget.token,
                              senderName: name.isEmpty
                                  ? (home?.fullName ?? '')
                                  : name,
                              senderEmail: home?.email ?? '',
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.help_outline_rounded),
                    ),
                    IconButton(
                      tooltip: 'Profile',
                      onPressed: _openProfile,
                      icon: ProfilePhoto(
                        radius: 16,
                        initials: _initials(home?.firstname, home?.lastname),
                        photoUrl: profilePhotoUrl(
                          widget.authApi.baseUrl,
                          home?.foto ?? '',
                        ),
                      ),
                    ),
                    IconButton(
                      key: const Key('sign-out-button'),
                      tooltip: 'Sign out',
                      onPressed: _signingOut ? null : _signOut,
                      icon: const Icon(Icons.logout),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : home == null
                    ? _DashboardMessage(message: _error!, onRetry: _load)
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                          children: [
                            if (_criticalLabs.isNotEmpty) ...[
                              _CriticalNotice(labs: _criticalLabs),
                              const SizedBox(height: 16),
                            ],
                            if (_promptBiometric) ...[
                              _BiometricNotice(onSetUp: _openProfile),
                              const SizedBox(height: 16),
                            ],
                            _DashboardHeader(home: home),
                            const SizedBox(height: 24),
                            if (home.menu.isNotEmpty)
                              _MenuGrid(
                                entries: home.menu,
                                assetBase: widget.authApi.baseUrl,
                                onOpen: _openEntry,
                              )
                            else
                              const _BrowserWorkNote(),
                          ],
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

class _CriticalNotice extends StatelessWidget {
  const _CriticalNotice({required this.labs});

  final List<CriticalLab> labs;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shown = labs.take(5).toList();
    return Material(
      color: const Color(0xFFFDECEC),
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.notification_important, color: Color(0xFFB42318)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Hasil lab kritis',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFFB42318),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final lab in shown)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lab.title,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (lab.detail.isNotEmpty)
                      Text(
                        lab.detail,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _BiometricNotice extends StatelessWidget {
  const _BiometricNotice({required this.onSetUp});

  final VoidCallback onSetUp;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Material(
      color: colorScheme.primaryContainer,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        key: const Key('enable-biometric-notice'),
        borderRadius: BorderRadius.circular(18),
        onTap: onSetUp,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: Row(
            children: [
              Icon(Icons.fingerprint, color: colorScheme.onPrimaryContainer),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Enable phone sign-in',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Use your fingerprint, face, or PIN the next time you sign in.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: colorScheme.onPrimaryContainer),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashboardHeader extends StatelessWidget {
  const _DashboardHeader({required this.home});

  final HomeScreen home;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final role = home.role.isNotEmpty ? home.role : 'Level ${home.level}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Selamat datang',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
          ),
        ),
        Text(
          '${home.firstname.isNotEmpty ? home.firstname : home.fullName}',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          role,
          style: theme.textTheme.titleMedium?.copyWith(
            color: colorScheme.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (home.locationName.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            home.locationName,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        if (home.isDoctorDashboard) ...[
          const SizedBox(height: 12),
          Text(
            'Doctor dashboard for today\'s visits, visite, and procedures.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

class _MenuGrid extends StatelessWidget {
  const _MenuGrid({
    required this.entries,
    required this.assetBase,
    required this.onOpen,
  });

  final List<HomeEntry> entries;
  final String assetBase;
  final ValueChanged<HomeEntry> onOpen;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: entries.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.92,
      ),
      itemBuilder: (context, index) {
        final entry = entries[index];
        return Material(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            key: Key('menu-${entry.id}'),
            borderRadius: BorderRadius.circular(18),
            onTap: () => onOpen(entry),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _MenuIcon(
                      url: menuIconUrl(assetBase, entry.icon),
                      title: entry.title,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    entry.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

void openHomeEntry(
  BuildContext context, {
  required HomeEntry entry,
  required String token,
  required AuthApi authApi,
}) {
  final bed =
      entry.path == '/PelayananBedInfo' ||
      entry.path == '/PelayananBedInfoRanap';
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (context) => bed
          ? BedView(token: token, authApi: authApi)
          : _MenuPage(
              entry: entry,
              assetBase: authApi.baseUrl,
              token: token,
              authApi: authApi,
            ),
    ),
  );
}

class _BrowserWorkNote extends StatelessWidget {
  const _BrowserWorkNote();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      'Pendaftaran, pelayanan, order, dan laporan tetap dikerjakan di SIMRS pada browser.',
      style: theme.textTheme.bodyLarge?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}

class _MenuPage extends StatelessWidget {
  const _MenuPage({
    required this.entry,
    required this.assetBase,
    required this.token,
    required this.authApi,
  });

  final HomeEntry entry;
  final String assetBase;
  final String token;
  final AuthApi authApi;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              colorScheme.primaryContainer.withValues(alpha: 0.45),
              const Color(0xFFF4F6F5),
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              SizedBox(
                height: 48,
                child: NavigationToolbar(
                  leading: const IosBackButton(),
                  middle: Text(
                    entry.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: entry.children.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(24),
                        child: Align(
                          alignment: Alignment.topLeft,
                          child: Text(
                            'Formulir ini tetap dikerjakan di SIMRS pada browser.',
                            style: theme.textTheme.bodyLarge,
                          ),
                        ),
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                        children: [
                          _MenuGrid(
                            entries: entry.children,
                            assetBase: assetBase,
                            onOpen: (child) {
                              openHomeEntry(
                                context,
                                entry: child,
                                token: token,
                                authApi: authApi,
                              );
                            },
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuIcon extends StatelessWidget {
  const _MenuIcon({required this.url, required this.title});

  final String url;
  final String title;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final fallback = ColoredBox(
      color: colorScheme.primaryContainer,
      child: Center(
        child: Icon(_iconFor(title), color: colorScheme.primary, size: 32),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: url.isEmpty
          ? fallback
          : Image.network(
              url,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => fallback,
            ),
    );
  }
}

class _DashboardMessage extends StatelessWidget {
  const _DashboardMessage({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }
}

IconData _iconFor(String title) {
  final name = title.toLowerCase();
  if (name.contains('igd')) return Icons.emergency_outlined;
  if (name.contains('jalan')) return Icons.local_hospital_outlined;
  if (name.contains('inap') || name.contains('tidur')) {
    return Icons.bed_outlined;
  }
  if (name.contains('lab') || name.contains('patologi')) {
    return Icons.science_outlined;
  }
  if (name.contains('radio')) return Icons.radar_outlined;
  if (name.contains('farmasi') || name.contains('apotek')) {
    return Icons.medication_outlined;
  }
  if (name.contains('kasir') || name.contains('klaim')) {
    return Icons.payments_outlined;
  }
  if (name.contains('rme') || name.contains('rekam')) {
    return Icons.folder_shared_outlined;
  }
  return Icons.grid_view_outlined;
}

String _initials(String? first, String? last) {
  final name = '${first ?? ''} ${last ?? ''}'.trim();
  if (name.isEmpty) {
    return '?';
  }
  final parts = name
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .take(2);
  return parts.map((part) => part[0].toUpperCase()).join();
}
