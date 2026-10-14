import 'dart:async';

import 'package:flutter/material.dart';
import 'package:simrs_mobile/services/auth_api.dart';
import 'package:simrs_mobile/widgets/ios_pull_sheet.dart';

Future<void> showTindakanSheet({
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
      return _TindakanSheet(
        authApi: authApi,
        token: token,
        patient: patient,
      );
    },
  );
}

class _TindakanSheet extends StatefulWidget {
  const _TindakanSheet({
    required this.authApi,
    required this.token,
    required this.patient,
  });

  final AuthApi authApi;
  final String token;
  final DoctorPatient patient;

  @override
  State<_TindakanSheet> createState() => _TindakanSheetState();
}

class _TindakanSheetState extends State<_TindakanSheet> {
  bool _loading = true;
  String? _error;
  TindakanSession? _session;
  List<TindakanLineItem> _lines = const [];
  List<TindakanSearchItem> _suggestions = const [];
  TindakanSearchItem? _selected;
  final _search = TextEditingController();
  final _qty = TextEditingController(text: '1');
  Timer? _debounce;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _qty.dispose();
    super.dispose();
  }

  Future<void> _boot() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final ref = widget.patient.visitReference;
    final session = await widget.authApi.startTindakanSession(
      widget.token,
      area: widget.patient.area,
      referenceNumber: ref,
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
    final lines = await widget.authApi.listTindakan(
      widget.token,
      area: widget.patient.area,
      referenceNumber: session.referenceNumber.isNotEmpty
          ? session.referenceNumber
          : ref,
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
      final items = await widget.authApi.searchTindakan(
        widget.token,
        area: widget.patient.area,
        query: value.trim(),
        classroom: session.classroom,
      );
      if (!mounted) {
        return;
      }
      setState(() => _suggestions = items);
    });
  }

  Future<void> _save() async {
    final session = _session;
    final item = _selected;
    if (session == null || item == null || _saving) {
      return;
    }
    final qty = double.tryParse(_qty.text.trim()) ?? 1;
    setState(() => _saving = true);
    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    final at =
        '${two(now.day)}-${two(now.month)}-${now.year} ${two(now.hour)}:${two(now.minute)}:${two(now.second)}';
    final result = await widget.authApi.storeTindakanDetail(
      widget.token,
      body: {
        'area': session.area.isNotEmpty ? session.area : widget.patient.area,
        'journalnumber': session.journalNumber,
        'referencenumber': session.referenceNumber,
        'pasienid': session.pasienId,
        'pasienname': session.pasienName,
        'paymentmethod': session.paymentMethod,
        'paymentmethodname': session.paymentMethodName,
        'poliklinik': session.poliklinik,
        'poliklinikname': session.poliklinikName,
        'room': session.room,
        'roomname': session.roomName,
        'classroom': session.classroom,
        'classroomname': session.classroomName,
        'dokter': session.dokter,
        'doktername': session.dokterName,
        'smf': session.smf,
        'smfname': session.smfName,
        'code': item.code,
        'name': item.name,
        'groups': item.groups,
        'groupname': item.groupName,
        'price': item.price,
        'share1': item.share1,
        'share2': item.share2,
        'qty': qty,
        'documentdate': at,
      },
    );
    if (!mounted) {
      return;
    }
    setState(() => _saving = false);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(result.message)));
    if (result.success) {
      _search.clear();
      _qty.text = '1';
      _selected = null;
      _suggestions = const [];
      final lines = await widget.authApi.listTindakan(
        widget.token,
        area: widget.patient.area,
        referenceNumber: session.referenceNumber,
      );
      if (mounted) {
        setState(() => _lines = lines);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return IosPullSheet(
      title: 'Input Tindakan',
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
                TextField(
                  controller: _search,
                  decoration: InputDecoration(
                    labelText: 'Cari tindakan',
                    hintText: _selected?.name.isNotEmpty == true
                        ? _selected!.name
                        : 'Ketik nama tindakan',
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
                              '${item.code} · ${item.price.toStringAsFixed(0)}',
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
                TextField(
                  controller: _qty,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Jumlah'),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: (_selected == null || _saving) ? null : _save,
                  child: Text(_saving ? 'Menyimpan…' : 'Tambah'),
                ),
                const SizedBox(height: 18),
                Text(
                  'Daftar tindakan',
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
              child: Center(child: Text('Belum ada tindakan pada kunjungan ini.')),
            )
          else
            for (final line in _lines)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Material(
                  color: const Color(0xFFF7F8FA),
                  borderRadius: BorderRadius.circular(12),
                  child: ListTile(
                    title: Text(line.name),
                    subtitle: Text(
                      [
                        if (line.qty > 0) 'Qty ${line.qty.toStringAsFixed(0)}',
                        if (line.dokterName.isNotEmpty) line.dokterName,
                        if (line.at.isNotEmpty) line.at,
                      ].join(' · '),
                    ),
                  ),
                ),
              ),
          SizedBox(height: 16 + bottomInset),
        ];
      },
    );
  }
}
