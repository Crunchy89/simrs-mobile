import 'dart:async';

import 'package:flutter/material.dart';
import 'package:simrs_mobile/services/auth_api.dart';
import 'package:simrs_mobile/services/critical_lab_socket.dart';
import 'package:simrs_mobile/widgets/ios_pull_sheet.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

Future<void> showEresepSheet({
  required BuildContext context,
  required AuthApi authApi,
  required String token,
  required DoctorPatient patient,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) {
      return _EresepSheet(
        authApi: authApi,
        token: token,
        patient: patient,
      );
    },
  );
}

class _EresepSheet extends StatefulWidget {
  const _EresepSheet({
    required this.authApi,
    required this.token,
    required this.patient,
  });

  final AuthApi authApi;
  final String token;
  final DoctorPatient patient;

  @override
  State<_EresepSheet> createState() => _EresepSheetState();
}

class _EresepSheetState extends State<_EresepSheet> {
  bool _loading = true;
  String? _error;
  EresepSession? _session;
  List<EresepLineItem> _lines = const [];
  List<ObatSearchItem> _suggestions = const [];
  ObatSearchItem? _selected;
  int? _editingId;
  final _search = TextEditingController();
  final _qty = TextEditingController(text: '1');
  final _signa = TextEditingController(text: '1X1');
  final _cara = TextEditingController();
  Timer? _debounce;
  Timer? _toastTimer;
  bool _saving = false;
  String? _toastMessage;
  _EresepToastKind _toastKind = _EresepToastKind.info;
  StreamSubscription<Map<String, dynamic>>? _wsSub;

  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _speechReady = false;
  String? _listeningField;
  String _baseBeforeListen = '';

  bool get _editing => _editingId != null;

  @override
  void initState() {
    super.initState();
    _boot();
    _initSpeech();
    _wsSub = RealtimeEvents.stream.listen(_onRealtime);
  }

  @override
  void dispose() {
    _wsSub?.cancel();
    _debounce?.cancel();
    _toastTimer?.cancel();
    _speech.stop();
    _search.dispose();
    _qty.dispose();
    _signa.dispose();
    _cara.dispose();
    super.dispose();
  }

  Future<void> _initSpeech() async {
    final ok = await _speech.initialize(
      onError: (_) {
        if (!mounted) {
          return;
        }
        setState(() => _listeningField = null);
      },
      onStatus: (status) {
        if (!mounted) {
          return;
        }
        if (status == 'done' || status == 'notListening') {
          setState(() => _listeningField = null);
        }
      },
    );
    if (!mounted) {
      return;
    }
    setState(() => _speechReady = ok);
  }

  Future<void> _finishListening() async {
    if (_speech.isListening) {
      await _speech.stop();
    }
    if (mounted && _listeningField != null) {
      setState(() => _listeningField = null);
    }
  }

  Future<void> _toggleVoiceCara() async {
    const field = 'cara';
    if (_listeningField == field) {
      await _finishListening();
      return;
    }
    if (!_speechReady) {
      await _initSpeech();
      if (!_speechReady) {
        if (!mounted) {
          return;
        }
        _showToast(
          'Mikrofon / speech recognition tidak tersedia di perangkat ini',
          kind: _EresepToastKind.error,
        );
        return;
      }
    }
    if (_speech.isListening) {
      await _speech.stop();
    }
    _baseBeforeListen = _cara.text;
    setState(() => _listeningField = field);
    await _speech.listen(
      listenOptions: stt.SpeechListenOptions(
        localeId: 'id_ID',
        partialResults: true,
        listenMode: stt.ListenMode.dictation,
        cancelOnError: true,
        listenFor: const Duration(minutes: 1),
        pauseFor: const Duration(seconds: 2),
      ),
      onResult: (result) {
        if (!mounted || _listeningField != field) {
          return;
        }
        final spoken = result.recognizedWords.trim();
        final next = _baseBeforeListen.trimRight().isEmpty
            ? spoken
            : '${_baseBeforeListen.trimRight()} $spoken';
        _cara.value = TextEditingValue(
          text: next,
          selection: TextSelection.collapsed(offset: next.length),
        );
        if (result.finalResult) {
          _baseBeforeListen = next;
          _finishListening();
        }
      },
    );
  }

  void _onRealtime(Map<String, dynamic> event) {
    if (event['event'] != 'eresep') {
      return;
    }
    final session = _session;
    if (session == null) {
      return;
    }
    final journal = '${event['journalnumber'] ?? ''}';
    final reference = '${event['referencenumber'] ?? ''}';
    final matches = journal == session.journalNumber ||
        (reference.isNotEmpty && reference == session.referenceNumber);
    if (!matches || _saving) {
      return;
    }
    _reloadLines();
  }

  void _showToast(
    String message, {
    required _EresepToastKind kind,
  }) {
    _toastTimer?.cancel();
    setState(() {
      _toastMessage = message;
      _toastKind = kind;
    });
    _toastTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted) {
        return;
      }
      setState(() => _toastMessage = null);
    });
  }

  Color _toastBackground(_EresepToastKind kind, ColorScheme colors) {
    return switch (kind) {
      _EresepToastKind.create => const Color(0xFF1B7F4E),
      _EresepToastKind.update => const Color(0xFF1D4E89),
      _EresepToastKind.delete => const Color(0xFFB42318),
      _EresepToastKind.error => colors.error,
      _EresepToastKind.info => const Color(0xFF3F4A5A),
    };
  }

  IconData _toastIcon(_EresepToastKind kind) {
    return switch (kind) {
      _EresepToastKind.create => Icons.check_circle_outline,
      _EresepToastKind.update => Icons.edit_outlined,
      _EresepToastKind.delete => Icons.delete_outline,
      _EresepToastKind.error => Icons.error_outline,
      _EresepToastKind.info => Icons.info_outline,
    };
  }

  Future<void> _boot() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final session = await widget.authApi.startEresepSession(
      widget.token,
      area: widget.patient.area,
      referenceNumber: widget.patient.visitReference,
    );
    if (!mounted) {
      return;
    }
    if (session.message != null) {
      setState(() {
        _loading = false;
        _error = session.message;
      });
      return;
    }
    final lines = await widget.authApi.listEresep(
      widget.token,
      journalNumber: session.journalNumber,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _loading = false;
      _session = session;
      _lines = lines;
    });
  }

  Future<void> _reloadLines() async {
    final session = _session;
    if (session == null) {
      return;
    }
    final lines = await widget.authApi.listEresep(
      widget.token,
      journalNumber: session.journalNumber,
    );
    if (mounted) {
      setState(() => _lines = lines);
    }
  }

  void _clearForm({bool keepSigna = false}) {
    _search.clear();
    _qty.text = '1';
    if (!keepSigna) {
      _signa.text = '1X1';
    }
    _cara.clear();
    _selected = null;
    _suggestions = const [];
    _editingId = null;
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      final session = _session;
      if (session == null || value.trim().length < 2) {
        if (mounted) {
          setState(() => _suggestions = const []);
        }
        return;
      }
      final items = await widget.authApi.searchObat(
        widget.token,
        query: value.trim(),
        locationCode: session.locationCode,
      );
      if (!mounted) {
        return;
      }
      setState(() => _suggestions = items);
    });
  }

  void _startEdit(EresepLineItem line) {
    if (!line.canEdit) {
      _showToast(
        'Resep sudah diberikan, tidak dapat diubah',
        kind: _EresepToastKind.error,
      );
      return;
    }
    setState(() {
      _editingId = line.id;
      _selected = ObatSearchItem(
        code: line.code,
        name: line.name,
        salesPrice: line.price,
        uom: line.uom,
        batchNumber: line.batchNumber,
        expiredDate: line.expiredDate,
      );
      _search.text = line.name;
      _qty.text = line.qty > 0 ? line.qty.toStringAsFixed(0) : '1';
      _signa.text = line.signa.isNotEmpty ? line.signa : '1X1';
      _cara.text = line.caraPakai;
      _suggestions = const [];
    });
  }

  Future<void> _save() async {
    final session = _session;
    final item = _selected;
    if (session == null || item == null || _saving) {
      return;
    }
    final qty = double.tryParse(_qty.text.trim()) ?? 1;
    final body = <String, dynamic>{
      'area': session.area.isNotEmpty ? session.area : widget.patient.area,
      'journalnumber': session.journalNumber,
      'referencenumber': session.referenceNumber,
      'pasienid': session.pasienId,
      'pasienname': session.pasienName,
      'paymentmethod': session.paymentMethod,
      'paymentmethodname': session.paymentMethodName,
      'poliklinik': session.poliklinik,
      'poliklinikname': session.poliklinikName,
      'dokter': session.dokter,
      'doktername': session.dokterName,
      'locationcode': session.locationCode,
      'locationname': session.locationName,
      'code': item.code,
      'name': item.name,
      'batchnumber': item.batchNumber,
      'expireddate': item.expiredDate,
      'uom': item.uom,
      'price': item.salesPrice,
      'qtystock': item.balance,
      'qty': qty,
      'signa': _signa.text.trim().toUpperCase(),
      'carapakai': _cara.text.trim(),
    };
    setState(() => _saving = true);
    final result = _editing
        ? await widget.authApi.updateEresepDetail(
            widget.token,
            body: {...body, 'id': _editingId},
          )
        : await widget.authApi.storeEresepDetail(widget.token, body: body);
    if (!mounted) {
      return;
    }
    setState(() => _saving = false);
    _showToast(
      result.message,
      kind: result.success
          ? (_editing ? _EresepToastKind.update : _EresepToastKind.create)
          : _EresepToastKind.error,
    );
    if (result.success) {
      setState(_clearForm);
      await _reloadLines();
    }
  }

  Future<void> _delete(EresepLineItem line) async {
    if (!line.canEdit) {
      _showToast(
        'Resep sudah diberikan, tidak dapat dihapus',
        kind: _EresepToastKind.error,
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        final theme = Theme.of(context);
        final colorScheme = theme.colorScheme;
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Hapus obat',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Hapus ${line.name} dari e-resep ini?',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Batal'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: colorScheme.error,
                          foregroundColor: colorScheme.onError,
                        ),
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Hapus'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    if (confirmed != true || !mounted) {
      return;
    }
    final result = await widget.authApi.deleteEresepDetail(
      widget.token,
      id: line.id,
    );
    if (!mounted) {
      return;
    }
    _showToast(
      result.message,
      kind: result.success
          ? _EresepToastKind.delete
          : _EresepToastKind.error,
    );
    if (result.success) {
      if (_editingId == line.id) {
        setState(_clearForm);
      }
      await _reloadLines();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final toast = _toastMessage;
    return Stack(
      children: [
        IosPullSheet(
          title: 'E-Resep',
          subtitle: widget.patient.patientName,
          initialSize: 0.94,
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
                  FilledButton(onPressed: _boot, child: const Text('Coba lagi')),
                ],
              ),
            ),
          ];
        }
        final theme = Theme.of(context);
        return [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_editing)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: theme.colorScheme.primaryContainer
                          .withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(10),
                      child: ListTile(
                        dense: true,
                        leading: const Icon(Icons.edit_outlined),
                        title: const Text('Mode ubah obat'),
                        trailing: TextButton(
                          onPressed: () => setState(_clearForm),
                          child: const Text('Batal'),
                        ),
                      ),
                    ),
                  ),
                TextField(
                  controller: _search,
                  decoration: InputDecoration(
                    labelText: 'Cari obat',
                    hintText: _selected?.name.isNotEmpty == true
                        ? _selected!.name
                        : 'Ketik nama obat',
                    suffixIcon: _selected != null
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              setState(() {
                                _selected = null;
                                _search.clear();
                                _suggestions = const [];
                              });
                            },
                          )
                        : const Icon(Icons.search),
                  ),
                  onChanged: _onSearchChanged,
                ),
                if (_suggestions.isNotEmpty)
                  Material(
                    color: const Color(0xFFF7F8FA),
                    borderRadius: BorderRadius.circular(12),
                    child: Column(
                      children: [
                        for (final item in _suggestions.take(8))
                          ListTile(
                            dense: true,
                            title: Text(item.name),
                            subtitle: Text(
                              'Stok ${item.balance.toStringAsFixed(0)} · ${item.uom}'
                              '${item.batchNumber.isNotEmpty ? ' · ${item.batchNumber}' : ''}',
                            ),
                            onTap: () {
                              setState(() {
                                _selected = item;
                                _search.text = item.name;
                                _suggestions = const [];
                              });
                            },
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _qty,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Jumlah'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _signa,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(
                          labelText: 'Aturan (mis. 3X1)',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _cara,
                  decoration: InputDecoration(
                    labelText: 'Cara pakai',
                    hintText:
                        _listeningField == 'cara' ? 'Mendengarkan…' : null,
                    suffixIcon: IconButton(
                      tooltip:
                          _listeningField == 'cara' ? 'Stop' : 'Input suara',
                      onPressed: _toggleVoiceCara,
                      icon: Icon(
                        _listeningField == 'cara'
                            ? Icons.mic
                            : Icons.mic_none_outlined,
                        color: _listeningField == 'cara'
                            ? Theme.of(context).colorScheme.error
                            : Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: (_selected == null || _saving) ? null : _save,
                  child: Text(
                    _saving
                        ? (_editing ? 'Mengubah…' : 'Menyimpan…')
                        : (_editing ? 'Simpan perubahan' : 'Simpan obat'),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Obat pada resep ini',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          if (_lines.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('Belum ada obat pada resep ini.')),
            )
          else
            for (final line in _lines)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Material(
                  color: _editingId == line.id
                      ? theme.colorScheme.primaryContainer.withValues(alpha: 0.4)
                      : const Color(0xFFF7F8FA),
                  borderRadius: BorderRadius.circular(12),
                  child: ListTile(
                    title: Text(line.name),
                    subtitle: Text(
                      [
                        if (line.qty > 0) 'Qty ${line.qty.toStringAsFixed(0)}',
                        if (line.signa.isNotEmpty) line.signa,
                        if (line.uom.isNotEmpty) line.uom,
                        if (line.caraPakai.isNotEmpty) line.caraPakai,
                        if (!line.canEdit && line.status.isNotEmpty)
                          line.status,
                      ].join(' · '),
                    ),
                    trailing: line.canEdit
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Ubah',
                                onPressed:
                                    _saving ? null : () => _startEdit(line),
                                icon: const Icon(Icons.edit_outlined),
                              ),
                              IconButton(
                                tooltip: 'Hapus',
                                onPressed:
                                    _saving ? null : () => _delete(line),
                                icon: Icon(
                                  Icons.delete_outline,
                                  color: theme.colorScheme.error,
                                ),
                              ),
                            ],
                          )
                        : Tooltip(
                            message: line.status.isEmpty
                                ? 'Sudah diberikan'
                                : line.status,
                            child: Icon(
                              Icons.lock_outline,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                  ),
                ),
              ),
          SizedBox(height: 16 + bottomInset),
        ];
          },
        ),
        if (toast != null)
          Positioned(
            left: 20,
            right: 20,
            top: MediaQuery.paddingOf(context).top + 72,
            child: Material(
              elevation: 8,
              borderRadius: BorderRadius.circular(14),
              color: _toastBackground(_toastKind, colorScheme),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                child: Row(
                  children: [
                    Icon(
                      _toastIcon(_toastKind),
                      color: Colors.white,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        toast,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          height: 1.3,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        _toastTimer?.cancel();
                        setState(() => _toastMessage = null);
                      },
                      icon: const Icon(Icons.close, color: Colors.white, size: 18),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

enum _EresepToastKind { create, update, delete, error, info }
