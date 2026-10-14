import 'package:flutter/material.dart';
import 'package:simrs_mobile/services/auth_api.dart';
import 'package:simrs_mobile/widgets/ios_pull_sheet.dart';

/// TBAK form matching website Utility/tbak + storeTbak.
Future<bool> showTbakSheet({
  required BuildContext context,
  required AuthApi authApi,
  required String token,
  required DoctorRecord record,
}) async {
  final staff = await authApi.tbakStaff(token);
  if (!context.mounted) {
    return false;
  }
  if (staff.message != null && staff.items.isEmpty) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(staff.message!)));
    return false;
  }

  final existing = record.tbak;
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) {
      return IosPullSheet(
        title: 'TBAK',
        subtitle: 'Tulis Baca Konfirmasi Kembali',
        initialSize: 0.92,
        buildBody: (context, bottomInset) {
          return [
            _TbakForm(
              authApi: authApi,
              token: token,
              idCppt: record.id,
              staffNames: staff.items,
              defaultPenerima: existing?.penerima.isNotEmpty == true
                  ? existing!.penerima
                  : staff.defaultPenerima,
              initialPemberi: existing?.pemberi ?? '',
              initialPemberiAt: _parseDisplay(existing?.pemberiAt),
              initialPenerimaAt: _parseDisplay(existing?.penerimaAt),
              bottomInset: bottomInset,
            ),
          ];
        },
      );
    },
  );
  return result == true;
}

DateTime? _parseDisplay(String? raw) {
  final text = (raw ?? '').trim();
  if (text.isEmpty) {
    return null;
  }
  // API formatDateTime is typically "yyyy-MM-dd HH:mm" or similar.
  final normalized = text.contains('T') ? text : text.replaceFirst(' ', 'T');
  return DateTime.tryParse(normalized) ?? DateTime.tryParse(text);
}

String _formatWebsite(DateTime? value) {
  if (value == null) {
    return '';
  }
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(value.day)}-${two(value.month)}-${value.year} '
      '${two(value.hour)}:${two(value.minute)}:${two(value.second)}';
}

class _TbakForm extends StatefulWidget {
  const _TbakForm({
    required this.authApi,
    required this.token,
    required this.idCppt,
    required this.staffNames,
    required this.defaultPenerima,
    required this.initialPemberi,
    required this.initialPemberiAt,
    required this.initialPenerimaAt,
    required this.bottomInset,
  });

  final AuthApi authApi;
  final String token;
  final int idCppt;
  final List<String> staffNames;
  final String defaultPenerima;
  final String initialPemberi;
  final DateTime? initialPemberiAt;
  final DateTime? initialPenerimaAt;
  final double bottomInset;

  @override
  State<_TbakForm> createState() => _TbakFormState();
}

class _TbakFormState extends State<_TbakForm> {
  late final TextEditingController _pemberi;
  late final TextEditingController _penerima;
  DateTime? _pemberiAt;
  DateTime? _penerimaAt;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _pemberi = TextEditingController(text: widget.initialPemberi);
    _penerima = TextEditingController(text: widget.defaultPenerima);
    _pemberiAt = widget.initialPemberiAt;
    _penerimaAt = widget.initialPenerimaAt;
  }

  @override
  void dispose() {
    _pemberi.dispose();
    _penerima.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime({required bool pemberi}) async {
    final now = DateTime.now();
    final initial = (pemberi ? _pemberiAt : _penerimaAt) ?? now;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 1),
    );
    if (date == null || !mounted) {
      return;
    }
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null || !mounted) {
      return;
    }
    final value = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    setState(() {
      if (pemberi) {
        _pemberiAt = value;
      } else {
        _penerimaAt = value;
      }
    });
  }

  Future<void> _save() async {
    if (_saving) {
      return;
    }
    setState(() => _saving = true);
    final result = await widget.authApi.storeTbak(
      widget.token,
      idCppt: widget.idCppt,
      tanggalJamPemberi: _formatWebsite(_pemberiAt),
      pemberi: _pemberi.text.trim(),
      tanggalJamPenerima: _formatWebsite(_penerimaAt),
      penerima: _penerima.text.trim(),
    );
    if (!mounted) {
      return;
    }
    setState(() => _saving = false);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(result.message)));
    if (result.success) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 8, 20, 20 + widget.bottomInset),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Tanggal Jam Pemberi Instruksi',
            style: theme.textTheme.labelLarge,
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => _pickDateTime(pemberi: true),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _pemberiAt == null
                    ? 'Pilih tanggal & jam'
                    : _formatWebsite(_pemberiAt),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('Pemberi Instruksi', style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
          _StaffField(controller: _pemberi, options: widget.staffNames),
          const SizedBox(height: 16),
          Text(
            'Tanggal Jam Penerima Instruksi',
            style: theme.textTheme.labelLarge,
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => _pickDateTime(pemberi: false),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _penerimaAt == null
                    ? 'Pilih tanggal & jam'
                    : _formatWebsite(_penerimaAt),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('Penerima Instruksi', style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
          _StaffField(controller: _penerima, options: widget.staffNames),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Menyimpan…' : 'Simpan'),
          ),
        ],
      ),
    );
  }
}

class _StaffField extends StatefulWidget {
  const _StaffField({required this.controller, required this.options});

  final TextEditingController controller;
  final List<String> options;

  @override
  State<_StaffField> createState() => _StaffFieldState();
}

class _StaffFieldState extends State<_StaffField> {
  late final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RawAutocomplete<String>(
      textEditingController: widget.controller,
      focusNode: _focusNode,
      optionsBuilder: (textEditingValue) {
        final q = textEditingValue.text.trim().toLowerCase();
        if (q.isEmpty) {
          return widget.options.take(20);
        }
        return widget.options
            .where((name) => name.toLowerCase().contains(q))
            .take(30);
      },
      fieldViewBuilder: (context, textController, focusNode, onFieldSubmitted) {
        return TextField(
          controller: textController,
          focusNode: focusNode,
          decoration: const InputDecoration(hintText: 'Nama'),
          onSubmitted: (_) => onFieldSubmitted(),
        );
      },
      optionsViewBuilder: (context, onSelected, options) {
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 4,
            borderRadius: BorderRadius.circular(12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220, maxWidth: 420),
              child: ListView.builder(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                itemCount: options.length,
                itemBuilder: (context, index) {
                  final option = options.elementAt(index);
                  return ListTile(
                    dense: true,
                    title: Text(option),
                    onTap: () => onSelected(option),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}
