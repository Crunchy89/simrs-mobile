import 'dart:async';

import 'package:flutter/material.dart';
import 'package:simrs_mobile/services/auth_api.dart';
import 'package:simrs_mobile/widgets/app_page.dart';
import 'package:simrs_mobile/widgets/ios_back_button.dart';
import 'package:simrs_mobile/widgets/app_skeleton.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

/// E-Resep full page for doctor patient detail.
class DoctorEresepView extends StatefulWidget {
  const DoctorEresepView({
    super.key,
    required this.authApi,
    required this.token,
    required this.patient,
  });

  final AuthApi authApi;
  final String token;
  final DoctorPatient patient;

  @override
  State<DoctorEresepView> createState() => _DoctorEresepViewState();
}

class _DoctorEresepViewState extends State<DoctorEresepView> {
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

  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _speechReady = false;
  bool _keepListening = false;
  int _listenSession = 0;
  String? _listeningField;
  String _baseBeforeListen = '';

  bool get _editing => _editingId != null;

  @override
  void initState() {
    super.initState();
    _boot();
    _initSpeech();
  }

  @override
  void dispose() {
    _keepListening = false;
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
        if (!mounted || !_keepListening) {
          return;
        }
      },
      onStatus: (status) {
        if (!mounted || !_keepListening) {
          return;
        }
        if (status == 'done' || status == 'notListening') {
          final session = _listenSession;
          _baseBeforeListen = _cara.text;
          Future<void>.delayed(const Duration(milliseconds: 180), () {
            if (!mounted || !_keepListening || session != _listenSession) {
              return;
            }
            _startListenSession(session);
          });
        }
      },
    );
    if (!mounted) {
      return;
    }
    setState(() => _speechReady = ok);
  }

  Future<void> _stopVoice() async {
    _keepListening = false;
    _listenSession++;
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
      await _stopVoice();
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
    if (_listeningField != null || _speech.isListening) {
      _keepListening = false;
      _listenSession++;
      if (_speech.isListening) {
        await _speech.stop();
      }
      await Future<void>.delayed(const Duration(milliseconds: 160));
      if (!mounted) {
        return;
      }
    }
    final session = ++_listenSession;
    _baseBeforeListen = _cara.text;
    _keepListening = true;
    setState(() => _listeningField = field);
    await _startListenSession(session);
  }

  Future<void> _startListenSession([int? session]) async {
    final active = session ?? _listenSession;
    if (!_keepListening || active != _listenSession || !mounted) {
      return;
    }
    const field = 'cara';
    _baseBeforeListen = _cara.text;
    try {
      await _speech.listen(
        listenOptions: stt.SpeechListenOptions(
          localeId: 'id_ID',
          partialResults: true,
          listenMode: stt.ListenMode.dictation,
          cancelOnError: false,
          listenFor: const Duration(minutes: 30),
          pauseFor: const Duration(seconds: 8),
        ),
        onResult: (result) {
          if (!mounted ||
              !_keepListening ||
              active != _listenSession ||
              _listeningField != field) {
            return;
          }
          final spoken = result.recognizedWords.trim();
          if (spoken.isEmpty) {
            return;
          }
          final base = _baseBeforeListen.trimRight();
          final next = base.isEmpty ? spoken : '$base $spoken';
          _cara.value = TextEditingValue(
            text: next,
            selection: TextSelection.collapsed(offset: next.length),
          );
          if (result.finalResult) {
            _baseBeforeListen = next;
          }
        },
      );
    } on Object {
      if (_keepListening && mounted && active == _listenSession) {
        Future<void>.delayed(const Duration(milliseconds: 300), () {
          if (_keepListening && mounted && active == _listenSession) {
            _startListenSession(active);
          }
        });
      }
    }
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
    final wasEditing = _editing;
    _showToast(
      result.message.trim().isNotEmpty
          ? result.message
          : (result.success
                ? (wasEditing ? 'Obat berhasil diubah' : 'Obat berhasil ditambah')
                : 'Gagal menyimpan obat'),
      kind: result.success
          ? (wasEditing ? _EresepToastKind.update : _EresepToastKind.create)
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
      result.message.trim().isNotEmpty
          ? result.message
          : (result.success ? 'Obat berhasil dihapus' : 'Gagal menghapus obat'),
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

  InputDecoration _fieldDecoration({
    required String label,
    String? hint,
    Widget? suffixIcon,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(
          color: colorScheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      suffixIcon: suffixIcon,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final toast = _toastMessage;
    final session = _session;

    final Widget content;
    if (_loading) {
      content = const AppSkeletonList(itemCount: 4);
    } else if (_error != null) {
      content = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(onPressed: _boot, child: const Text('Coba lagi')),
            ],
          ),
        ),
      );
    } else {
      content = FadeScroll(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            16,
            FadeScroll.edgePadding,
            16,
            FadeScroll.edgePadding + 8,
          ),
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: colorScheme.outlineVariant.withValues(alpha: 0.55),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.patient.patientName.isEmpty
                        ? 'Pasien'
                        : widget.patient.patientName,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    [
                      if (widget.patient.patientId.isNotEmpty)
                        'RM ${widget.patient.patientId}',
                      if (session?.journalNumber.isNotEmpty == true)
                        session!.journalNumber,
                      if (session?.locationName.isNotEmpty == true)
                        session!.locationName,
                    ].join(' · '),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (_editing)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Material(
                  color: colorScheme.primaryContainer.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(12),
                  child: ListTile(
                    dense: true,
                    leading: const Icon(Icons.edit_outlined),
                    title: const Text('Mode ubah obat'),
                    subtitle: const Text('Simpan perubahan atau batalkan'),
                    trailing: TextButton(
                      onPressed: () => setState(_clearForm),
                      child: const Text('Batal'),
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                _editing ? 'Ubah obat' : 'Tambah obat',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            TextField(
              controller: _search,
              decoration: _fieldDecoration(
                label: 'Cari obat',
                hint: _selected?.name.isNotEmpty == true
                    ? _selected!.name
                    : 'Ketik minimal 2 huruf',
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
            if (_suggestions.isNotEmpty) ...[
              const SizedBox(height: 8),
              Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: colorScheme.outlineVariant.withValues(alpha: 0.55),
                    ),
                  ),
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
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _qty,
                    keyboardType: TextInputType.number,
                    decoration: _fieldDecoration(label: 'Jumlah'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _signa,
                    textCapitalization: TextCapitalization.characters,
                    decoration: _fieldDecoration(label: 'Aturan (mis. 3X1)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _cara,
              decoration: _fieldDecoration(
                label: 'Cara pakai',
                hint: _listeningField == 'cara' ? 'Mendengarkan…' : null,
                suffixIcon: IconButton(
                  tooltip:
                      _listeningField == 'cara' ? 'Stop' : 'Input suara',
                  onPressed: _toggleVoiceCara,
                  icon: Icon(
                    _listeningField == 'cara'
                        ? Icons.mic
                        : Icons.mic_none_outlined,
                    color: _listeningField == 'cara'
                        ? colorScheme.error
                        : colorScheme.primary,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: (_selected == null || _saving) ? null : _save,
              child: Text(
                _saving
                    ? (_editing ? 'Mengubah…' : 'Menyimpan…')
                    : (_editing ? 'Simpan perubahan' : 'Simpan obat'),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Obat pada resep',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${_lines.length}',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colorScheme.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_lines.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: colorScheme.outlineVariant.withValues(alpha: 0.55),
                  ),
                ),
                child: Text(
                  'Belum ada obat. Cari dan simpan obat di atas.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else
              for (final line in _lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: _editingId == line.id
                        ? colorScheme.primaryContainer.withValues(alpha: 0.45)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: colorScheme.outlineVariant
                              .withValues(alpha: 0.55),
                        ),
                      ),
                      child: ListTile(
                        title: Text(
                          line.name,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          [
                            if (line.qty > 0)
                              'Qty ${line.qty.toStringAsFixed(0)}',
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
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(
                                      minWidth: 36,
                                      minHeight: 36,
                                    ),
                                    onPressed: _saving
                                        ? null
                                        : () => _startEdit(line),
                                    icon: const Icon(Icons.edit_outlined),
                                  ),
                                  IconButton(
                                    tooltip: 'Hapus',
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(
                                      minWidth: 36,
                                      minHeight: 36,
                                    ),
                                    onPressed: _saving
                                        ? null
                                        : () => _delete(line),
                                    icon: Icon(
                                      Icons.delete_outline,
                                      color: colorScheme.error,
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
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
          ],
        ),
      );
    }

    return Scaffold(
      body: AppPage(
        child: Stack(
          children: [
            Column(
              children: [
                SizedBox(
                  height: 48,
                  child: NavigationToolbar(
                    leading: const IosBackButton(),
                    middle: Text(
                      'E-Resep',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Resep farmasi untuk pasien ini',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
                Expanded(child: content),
              ],
            ),
            if (_listeningField != null)
              Positioned(
                left: 16,
                right: 16,
                top: 56,
                child: Material(
                  elevation: 8,
                  borderRadius: BorderRadius.circular(14),
                  color: const Color(0xFFB42318),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                    child: Row(
                      children: [
                        const Icon(Icons.mic, color: Colors.white, size: 20),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Mendengarkan… ketuk Stop untuk selesai',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              height: 1.3,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: _stopVoice,
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                            visualDensity: VisualDensity.compact,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: Size.zero,
                          ),
                          child: const Text('Stop'),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else if (toast != null)
              Positioned(
                left: 16,
                right: 16,
                top: 56,
                child: Material(
                  elevation: 8,
                  borderRadius: BorderRadius.circular(14),
                  color: _toastBackground(_toastKind, colorScheme),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                    child: Row(
                      children: [
                        Icon(
                          _toastIcon(_toastKind),
                          color: Colors.white,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            toast,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              height: 1.3,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 32,
                            minHeight: 32,
                          ),
                          onPressed: () {
                            _toastTimer?.cancel();
                            setState(() => _toastMessage = null);
                          },
                          icon: const Icon(
                            Icons.close,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                      ],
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

enum _EresepToastKind { create, update, delete, error, info }
