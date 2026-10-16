import 'package:flutter/material.dart';
import 'package:simrs_mobile/services/auth_api.dart';

/// Appends website-style clip text (`value + ', '`) into [controller].
void appendClipText(TextEditingController controller, String value) {
  final clip = value.trim();
  if (clip.isEmpty) {
    return;
  }
  final chunk = clip.endsWith(',') ? '$clip ' : '$clip, ';
  final current = controller.text;
  controller.text = current.isEmpty ? chunk : '$current$chunk';
  controller.selection = TextSelection.collapsed(offset: controller.text.length);
}

double _clipSheetHeight(BuildContext context) {
  final h = MediaQuery.sizeOf(context).height;
  return (h * 0.52).clamp(320.0, 480.0);
}

Future<void> showClipRadPicker({
  required BuildContext context,
  required AuthApi authApi,
  required String token,
  required String referenceNumber,
  required TextEditingController target,
  required String title,
  required Future<ClipRadLoad> Function() loader,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) {
      return _ClipRadSheet(
        title: title,
        maxHeight: _clipSheetHeight(context),
        loader: loader,
        onPick: (text) {
          appendClipText(target, text);
          Navigator.pop(context);
        },
      );
    },
  );
}

Future<void> showClipLabPicker({
  required BuildContext context,
  required AuthApi authApi,
  required String token,
  required String referenceNumber,
  required TextEditingController target,
  required String title,
  required Future<ClipLpkLoad> Function() loader,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) {
      return _ClipLabSheet(
        title: title,
        maxHeight: _clipSheetHeight(context),
        loader: loader,
        onUseOrder: (text) {
          appendClipText(target, text);
          Navigator.pop(context);
        },
        onConfirmLines: (text) {
          appendClipText(target, text);
          Navigator.pop(context);
        },
      );
    },
  );
}

Future<void> showClipTextPicker({
  required BuildContext context,
  required String title,
  required Future<ClipTextLoad> Function() loader,
  required TextEditingController target,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) {
      return _ClipTextSheet(
        title: title,
        maxHeight: _clipSheetHeight(context),
        loader: loader,
        onPick: (text) {
          appendClipText(target, text);
        },
      );
    },
  );
}

Future<void> showClipFarmakologisPicker({
  required BuildContext context,
  required Future<ClipFarmakologisLoad> Function() loader,
  required TextEditingController target,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) {
      return _ClipFarmakologisSheet(
        maxHeight: _clipSheetHeight(context),
        loader: loader,
        onPick: (text) {
          appendClipText(target, text);
        },
      );
    },
  );
}

class _ClipRadSheet extends StatefulWidget {
  const _ClipRadSheet({
    required this.title,
    required this.maxHeight,
    required this.loader,
    required this.onPick,
  });

  final String title;
  final double maxHeight;
  final Future<ClipRadLoad> Function() loader;
  final ValueChanged<String> onPick;

  @override
  State<_ClipRadSheet> createState() => _ClipRadSheetState();
}

class _ClipRadSheetState extends State<_ClipRadSheet> {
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
    final result = await widget.loader();
    if (!mounted) {
      return;
    }
    setState(() {
      _loading = false;
      _error = result.message;
      _items = result.items;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, bottom + 12),
        child: SizedBox(
          height: widget.maxHeight,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              if (_loading)
                const Expanded(child: Center(child: CircularProgressIndicator()))
              else if (_error != null)
                Expanded(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 8),
                        FilledButton(
                          onPressed: _load,
                          child: const Text('Coba lagi'),
                        ),
                      ],
                    ),
                  ),
                )
              else if (_items.isEmpty)
                const Expanded(child: Center(child: Text('Tidak ada data')))
              else
                Expanded(
                  child: ListView.separated(
                    itemCount: _items.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final item = _items[index];
                      final checked = _selected.contains(item.id);
                      return CheckboxListTile(
                        value: checked,
                        onChanged: (v) {
                          setState(() {
                            if (v == true) {
                              _selected.add(item.id);
                            } else {
                              _selected.remove(item.id);
                            }
                          });
                        },
                        title: Text(
                          item.name.isEmpty ? 'Pemeriksaan' : item.name,
                        ),
                        subtitle: Text(
                          [
                            if (item.at.isNotEmpty) item.at,
                            if (item.room.isNotEmpty) item.room,
                            if (item.doctor.isNotEmpty) item.doctor,
                            if (item.clipText.isNotEmpty) item.clipText,
                          ].join('\n'),
                        ),
                        controlAffinity: ListTileControlAffinity.leading,
                      );
                    },
                  ),
                ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: _selected.isEmpty
                    ? null
                    : () {
                        final texts = [
                          for (final item in _items)
                            if (_selected.contains(item.id) &&
                                item.clipText.isNotEmpty)
                              item.clipText,
                        ];
                        widget.onPick(texts.join(', '));
                      },
                child: Text(
                  _selected.isEmpty
                      ? 'Pilih hasil'
                      : 'Masukkan ${_selected.length} hasil',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ClipLabSheet extends StatefulWidget {
  const _ClipLabSheet({
    required this.title,
    required this.maxHeight,
    required this.loader,
    required this.onUseOrder,
    required this.onConfirmLines,
  });

  final String title;
  final double maxHeight;
  final Future<ClipLpkLoad> Function() loader;
  final ValueChanged<String> onUseOrder;
  final ValueChanged<String> onConfirmLines;

  @override
  State<_ClipLabSheet> createState() => _ClipLabSheetState();
}

class _ClipLabSheetState extends State<_ClipLabSheet> {
  bool _loading = true;
  String? _error;
  List<ClipLpkOrder> _items = const [];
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
    final result = await widget.loader();
    if (!mounted) {
      return;
    }
    setState(() {
      _loading = false;
      _error = result.message;
      _items = result.items;
    });
  }

  String _orderClip(ClipLpkOrder order) {
    final flags = [
      for (final r in order.results)
        if (r.clipText.isNotEmpty) r.clipText,
    ].join(', ');
    final at = order.at.isEmpty ? '' : '${order.at} dengan hasil: ';
    return '$at$flags';
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, bottom + 12),
        child: SizedBox(
          height: widget.maxHeight,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              if (_loading)
                const Expanded(child: Center(child: CircularProgressIndicator()))
              else if (_error != null)
                Expanded(child: Center(child: Text(_error!)))
              else if (_items.isEmpty)
                const Expanded(
                  child: Center(child: Text('Tidak ada data lab')),
                )
              else
                Expanded(
                  child: ListView.builder(
                    itemCount: _items.length,
                    itemBuilder: (context, index) {
                      final order = _items[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                [
                                  if (order.at.isNotEmpty) order.at,
                                  if (order.room.isNotEmpty) order.room,
                                  if (order.doctor.isNotEmpty) order.doctor,
                                ].join(' · '),
                                style: Theme.of(context).textTheme.labelLarge,
                              ),
                              const SizedBox(height: 8),
                              OutlinedButton(
                                onPressed: () =>
                                    widget.onUseOrder(_orderClip(order)),
                                child: const Text('Gunakan riwayat'),
                              ),
                              const SizedBox(height: 4),
                              for (final row in order.results)
                                CheckboxListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  value: _selected.contains(row.id),
                                  onChanged: (v) {
                                    setState(() {
                                      if (v == true) {
                                        _selected.add(row.id);
                                      } else {
                                        _selected.remove(row.id);
                                      }
                                    });
                                  },
                                  title: Text(
                                    row.name.isEmpty
                                        ? row.clipText
                                        : row.name,
                                  ),
                                  subtitle: row.clipText.isEmpty ||
                                          row.clipText == row.name
                                      ? null
                                      : Text(row.clipText),
                                  controlAffinity:
                                      ListTileControlAffinity.leading,
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: _selected.isEmpty
                    ? null
                    : () {
                        final texts = [
                          for (final order in _items)
                            for (final row in order.results)
                              if (_selected.contains(row.id) &&
                                  row.clipText.isNotEmpty)
                                row.clipText,
                        ];
                        widget.onConfirmLines(texts.join(', '));
                      },
                child: Text(
                  _selected.isEmpty
                      ? 'Pilih hasil'
                      : 'Masukkan ${_selected.length} hasil',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ClipTextSheet extends StatefulWidget {
  const _ClipTextSheet({
    required this.title,
    required this.maxHeight,
    required this.loader,
    required this.onPick,
  });

  final String title;
  final double maxHeight;
  final Future<ClipTextLoad> Function() loader;
  final ValueChanged<String> onPick;

  @override
  State<_ClipTextSheet> createState() => _ClipTextSheetState();
}

class _ClipTextSheetState extends State<_ClipTextSheet> {
  bool _loading = true;
  String? _error;
  List<ClipTextItem> _items = const [];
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
    final result = await widget.loader();
    if (!mounted) {
      return;
    }
    setState(() {
      _loading = false;
      _error = result.message;
      _items = result.items;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, bottom + 12),
        child: SizedBox(
          height: widget.maxHeight,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              if (_loading)
                const Expanded(child: Center(child: CircularProgressIndicator()))
              else if (_error != null)
                Expanded(child: Center(child: Text(_error!)))
              else if (_items.isEmpty)
                const Expanded(child: Center(child: Text('Tidak ada data')))
              else
                Expanded(
                  child: ListView.separated(
                    itemCount: _items.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final item = _items[index];
                      final checked = _selected.contains(item.id);
                      return CheckboxListTile(
                        value: checked,
                        onChanged: (v) {
                          setState(() {
                            if (v == true) {
                              _selected.add(item.id);
                              widget.onPick(item.text);
                            } else {
                              _selected.remove(item.id);
                            }
                          });
                        },
                        title: Text(item.at),
                        subtitle: Text(item.text),
                        controlAffinity: ListTileControlAffinity.leading,
                      );
                    },
                  ),
                ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Selesai'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ClipFarmakologisSheet extends StatefulWidget {
  const _ClipFarmakologisSheet({
    required this.maxHeight,
    required this.loader,
    required this.onPick,
  });

  final double maxHeight;
  final Future<ClipFarmakologisLoad> Function() loader;
  final ValueChanged<String> onPick;

  @override
  State<_ClipFarmakologisSheet> createState() => _ClipFarmakologisSheetState();
}

class _ClipFarmakologisSheetState extends State<_ClipFarmakologisSheet> {
  bool _loading = true;
  String? _error;
  List<ClipFarmakologisOrder> _items = const [];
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
    final result = await widget.loader();
    if (!mounted) {
      return;
    }
    setState(() {
      _loading = false;
      _error = result.message;
      _items = result.items;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, bottom + 12),
        child: SizedBox(
          height: widget.maxHeight,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Data e-resep',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              if (_loading)
                const Expanded(child: Center(child: CircularProgressIndicator()))
              else if (_error != null)
                Expanded(child: Center(child: Text(_error!)))
              else if (_items.isEmpty)
                const Expanded(child: Center(child: Text('Tidak ada resep')))
              else
                Expanded(
                  child: ListView.builder(
                    itemCount: _items.length,
                    itemBuilder: (context, index) {
                      final order = _items[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                [
                                  if (order.at.isNotEmpty) order.at,
                                  if (order.room.isNotEmpty) order.room,
                                  if (order.doctor.isNotEmpty) order.doctor,
                                ].join(' · '),
                              ),
                              for (final line in order.lines)
                                CheckboxListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  value: _selected.contains(line.id),
                                  onChanged: (v) {
                                    setState(() {
                                      if (v == true) {
                                        _selected.add(line.id);
                                        widget.onPick(line.clip);
                                      } else {
                                        _selected.remove(line.id);
                                      }
                                    });
                                  },
                                  title: Text(line.clip),
                                  controlAffinity:
                                      ListTileControlAffinity.leading,
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Selesai'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
