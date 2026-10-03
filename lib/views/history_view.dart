import 'package:flutter/material.dart';
import 'package:simrs_mobile/services/auth_api.dart';
import 'package:simrs_mobile/widgets/form_card_page.dart';

enum HistoryKind { login, activity }

class HistoryView extends StatefulWidget {
  const HistoryView({
    super.key,
    required this.token,
    required this.authApi,
    required this.kind,
  });

  final String token;
  final AuthApi authApi;
  final HistoryKind kind;

  @override
  State<HistoryView> createState() => _HistoryViewState();
}

class _HistoryViewState extends State<HistoryView> {
  List<HistoryEntry> _items = const [];
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = widget.kind == HistoryKind.login
        ? await widget.authApi.loginHistory(widget.token)
        : await widget.authApi.activityHistory(widget.token);
    if (!mounted) {
      return;
    }
    setState(() {
      _loading = false;
      _items = result.items;
      _error = result.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.kind == HistoryKind.login
        ? 'Histori Login'
        : 'Catatan Aktifitas';
    final theme = Theme.of(context);
    return FormCardPage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 20),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            Column(
              children: [
                Text(_error!, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton(onPressed: _load, child: const Text('Try again')),
              ],
            )
          else if (_items.isEmpty)
            Text(
              'Belum ada catatan.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            )
          else
            for (final item in _items) ...[
              _HistoryTile(
                item: item,
                showActivity: widget.kind == HistoryKind.activity,
              ),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.item, required this.showActivity});

  final HistoryEntry item;
  final bool showActivity;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final lines = <String>[
      if (item.at.isNotEmpty) item.at,
      if (showActivity && item.menu.isNotEmpty) item.menu,
      if (showActivity && item.activity.isNotEmpty) item.activity,
      if (item.locationName.isNotEmpty) item.locationName,
      if (item.ip.isNotEmpty) item.ip,
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final line in lines)
              Text(
                line,
                style: line == lines.first
                    ? theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      )
                    : theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
              ),
          ],
        ),
      ),
    );
  }
}
