import 'package:flutter/material.dart';
import 'package:simrs_mobile/services/auth_api.dart';
import 'package:simrs_mobile/widgets/ios_pull_sheet.dart';

/// Opens radiologi clip modal; returns selected expertise snippets to append.
Future<List<String>> showClipRadiologiSheet({
  required BuildContext context,
  required AuthApi authApi,
  required String token,
  required String referenceNumber,
}) {
  return _showClipExpertiseSheet(
    context: context,
    authApi: authApi,
    token: token,
    referenceNumber: referenceNumber,
    title: 'Radiologi',
    emptyLabel: 'Belum ada data radiologi.',
    loader: (api, tok, ref) => api.clipRadiologi(tok, referenceNumber: ref),
  );
}

/// Opens Patologi Anatomi clip modal.
Future<List<String>> showClipPatologiAnatomiSheet({
  required BuildContext context,
  required AuthApi authApi,
  required String token,
  required String referenceNumber,
}) {
  return _showClipExpertiseSheet(
    context: context,
    authApi: authApi,
    token: token,
    referenceNumber: referenceNumber,
    title: 'Patologi Anatomi',
    emptyLabel: 'Belum ada data Patologi Anatomi.',
    loader: (api, tok, ref) =>
        api.clipPatologiAnatomi(tok, referenceNumber: ref),
  );
}

/// Opens Lab PK clip modal; returns selected `flag=hasil unit` snippets.
Future<List<String>> showClipLabPkSheet({
  required BuildContext context,
  required AuthApi authApi,
  required String token,
  required String referenceNumber,
}) {
  return _showClipLabSheet(
    context: context,
    authApi: authApi,
    token: token,
    referenceNumber: referenceNumber,
    title: 'Lab PK',
    emptyLabel: 'Belum ada hasil Lab PK.',
    loader: (api, tok, ref) => api.clipLabPk(tok, referenceNumber: ref),
  );
}

/// Opens Lab Mikrobiologi / MK clip modal.
Future<List<String>> showClipLabMikSheet({
  required BuildContext context,
  required AuthApi authApi,
  required String token,
  required String referenceNumber,
}) {
  return _showClipLabSheet(
    context: context,
    authApi: authApi,
    token: token,
    referenceNumber: referenceNumber,
    title: 'Lab Mikrobiologi / MK',
    emptyLabel: 'Belum ada hasil Lab Mikrobiologi.',
    loader: (api, tok, ref) => api.clipLabMik(tok, referenceNumber: ref),
  );
}

typedef _ClipRadLoader = Future<ClipRadLoad> Function(
  AuthApi api,
  String token,
  String referenceNumber,
);

typedef _ClipLabLoader = Future<ClipLpkLoad> Function(
  AuthApi api,
  String token,
  String referenceNumber,
);

Future<List<String>> _showClipExpertiseSheet({
  required BuildContext context,
  required AuthApi authApi,
  required String token,
  required String referenceNumber,
  required String title,
  required String emptyLabel,
  required _ClipRadLoader loader,
}) async {
  final result = await showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) {
      return _ClipRadiologiSheet(
        authApi: authApi,
        token: token,
        referenceNumber: referenceNumber,
        title: title,
        emptyLabel: emptyLabel,
        loader: loader,
      );
    },
  );
  return result ?? const [];
}

Future<List<String>> _showClipLabSheet({
  required BuildContext context,
  required AuthApi authApi,
  required String token,
  required String referenceNumber,
  required String title,
  required String emptyLabel,
  required _ClipLabLoader loader,
}) async {
  final result = await showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) {
      return _ClipLabPkSheet(
        authApi: authApi,
        token: token,
        referenceNumber: referenceNumber,
        title: title,
        emptyLabel: emptyLabel,
        loader: loader,
      );
    },
  );
  return result ?? const [];
}

class _ClipRadiologiSheet extends StatefulWidget {
  const _ClipRadiologiSheet({
    required this.authApi,
    required this.token,
    required this.referenceNumber,
    required this.title,
    required this.emptyLabel,
    required this.loader,
  });

  final AuthApi authApi;
  final String token;
  final String referenceNumber;
  final String title;
  final String emptyLabel;
  final _ClipRadLoader loader;

  @override
  State<_ClipRadiologiSheet> createState() => _ClipRadiologiSheetState();
}

class _ClipRadiologiSheetState extends State<_ClipRadiologiSheet> {
  bool _loading = true;
  String? _error;
  List<ClipRadItem> _items = const [];
  final Set<int> _selected = {};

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
    final result = await widget.loader(
      widget.authApi,
      widget.token,
      widget.referenceNumber,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _loading = false;
      _items = result.items;
      _error = result.message;
    });
  }

  void _toggle(ClipRadItem item) {
    if (item.clipText.isEmpty) {
      return;
    }
    setState(() {
      if (_selected.contains(item.id)) {
        _selected.remove(item.id);
      } else {
        _selected.add(item.id);
      }
    });
  }

  void _apply() {
    final clips = <String>[
      for (final item in _items)
        if (_selected.contains(item.id) && item.clipText.isNotEmpty)
          item.clipText,
    ];
    Navigator.of(context).pop(clips);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return IosPullSheet(
      title: widget.title,
      subtitle: 'Pilih hasil untuk Background',
      initialSize: 0.88,
      buildBody: (context, bottomInset) {
        if (_loading) {
          return const [
            Padding(
              padding: EdgeInsets.fromLTRB(24, 48, 24, 24),
              child: Center(child: CircularProgressIndicator()),
            ),
          ];
        }
        if (_error != null) {
          return [
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Text(_error!, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: _load, child: const Text('Coba lagi')),
                ],
              ),
            ),
          ];
        }
        if (_items.isEmpty) {
          return [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
              child: Center(child: Text(widget.emptyLabel)),
            ),
          ];
        }
        return [
          for (final item in _items)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Material(
                color: const Color(0xFFF7F8FA),
                borderRadius: BorderRadius.circular(12),
                child: CheckboxListTile(
                  value: _selected.contains(item.id),
                  onChanged: item.clipText.isEmpty
                      ? null
                      : (_) => _toggle(item),
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(
                    item.name.isEmpty ? widget.title : item.name,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (item.at.isNotEmpty || item.doctor.isNotEmpty)
                        Text(
                          [
                            if (item.at.isNotEmpty) item.at,
                            if (item.room.isNotEmpty) item.room,
                            if (item.doctor.isNotEmpty) item.doctor,
                          ].join(' · '),
                          style: theme.textTheme.bodySmall,
                        ),
                      const SizedBox(height: 4),
                      Text(
                        item.clipText.isEmpty
                            ? '(Belum ada expertise)'
                            : item.clipText,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 16 + bottomInset),
            child: FilledButton(
              onPressed: _selected.isEmpty ? null : _apply,
              child: Text(
                _selected.isEmpty
                    ? 'Pilih hasil'
                    : 'Sisipkan (${_selected.length})',
              ),
            ),
          ),
        ];
      },
    );
  }
}

class _ClipLabPkSheet extends StatefulWidget {
  const _ClipLabPkSheet({
    required this.authApi,
    required this.token,
    required this.referenceNumber,
    required this.title,
    required this.emptyLabel,
    required this.loader,
  });

  final AuthApi authApi;
  final String token;
  final String referenceNumber;
  final String title;
  final String emptyLabel;
  final _ClipLabLoader loader;

  @override
  State<_ClipLabPkSheet> createState() => _ClipLabPkSheetState();
}

class _ClipLabPkSheetState extends State<_ClipLabPkSheet> {
  bool _loading = true;
  String? _error;
  List<ClipLpkOrder> _orders = const [];
  final Set<int> _selected = {};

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
    final result = await widget.loader(
      widget.authApi,
      widget.token,
      widget.referenceNumber,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _loading = false;
      _orders = result.items;
      _error = result.message;
    });
  }

  void _toggle(ClipLpkResult row) {
    if (row.clipText.isEmpty) {
      return;
    }
    setState(() {
      if (_selected.contains(row.id)) {
        _selected.remove(row.id);
      } else {
        _selected.add(row.id);
      }
    });
  }

  void _apply() {
    final clips = <String>[];
    for (final order in _orders) {
      for (final row in order.results) {
        if (_selected.contains(row.id) && row.clipText.isNotEmpty) {
          clips.add(row.clipText);
        }
      }
    }
    Navigator.of(context).pop(clips);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasResults = _orders.any((o) => o.results.isNotEmpty);
    return IosPullSheet(
      title: widget.title,
      subtitle: 'Pilih hasil untuk Background',
      initialSize: 0.9,
      buildBody: (context, bottomInset) {
        if (_loading) {
          return const [
            Padding(
              padding: EdgeInsets.fromLTRB(24, 48, 24, 24),
              child: Center(child: CircularProgressIndicator()),
            ),
          ];
        }
        if (_error != null) {
          return [
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Text(_error!, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: _load, child: const Text('Coba lagi')),
                ],
              ),
            ),
          ];
        }
        if (!hasResults) {
          return [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
              child: Center(child: Text(widget.emptyLabel)),
            ),
          ];
        }
        return [
          for (final order in _orders) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
              child: Text(
                [
                  if (order.at.isNotEmpty) order.at,
                  if (order.room.isNotEmpty) order.room,
                  if (order.doctor.isNotEmpty) order.doctor,
                ].join(' · '),
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            for (final row in order.results)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                child: Material(
                  color: const Color(0xFFF7F8FA),
                  borderRadius: BorderRadius.circular(12),
                  child: CheckboxListTile(
                    value: _selected.contains(row.id),
                    onChanged: row.clipText.isEmpty
                        ? null
                        : (_) => _toggle(row),
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(
                      row.name.isEmpty ? 'Pemeriksaan' : row.name,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      [
                        if (row.hasil.isNotEmpty) 'Hasil ${row.hasil}',
                        if (row.flag.isNotEmpty) 'Flag ${row.flag}',
                        if (row.unit.isNotEmpty) row.unit,
                        if (row.normal.isNotEmpty) 'Rujukan ${row.normal}',
                      ].join(' · '),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ),
              ),
          ],
          Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 16 + bottomInset),
            child: FilledButton(
              onPressed: _selected.isEmpty ? null : _apply,
              child: Text(
                _selected.isEmpty
                    ? 'Pilih hasil'
                    : 'Sisipkan (${_selected.length})',
              ),
            ),
          ),
        ];
      },
    );
  }
}
