import 'package:flutter/material.dart';
import 'package:simrs_mobile/services/auth_api.dart';
import 'package:simrs_mobile/views/doctor_sbar_clip_sheets.dart';
import 'package:simrs_mobile/widgets/ios_pull_sheet.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

/// SBAR form matching website modalcreate_sbar_ranap + simpanSBARRanap.
Future<bool> showSbarSheet({
  required BuildContext context,
  required AuthApi authApi,
  required String token,
  required DoctorPatient patient,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) {
      return IosPullSheet(
        title: 'Form SBAR',
        subtitle: patient.patientName.isEmpty
            ? 'Situation · Background · Assessment · Recommendation'
            : patient.patientName,
        initialSize: 0.94,
        buildBody: (context, bottomInset) {
          return [
            _SbarForm(
              authApi: authApi,
              token: token,
              patient: patient,
              bottomInset: bottomInset,
            ),
          ];
        },
      );
    },
  );
  return result == true;
}

String _formatWebsite(DateTime value) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(value.day)}-${two(value.month)}-${value.year} '
      '${two(value.hour)}:${two(value.minute)}:${two(value.second)}';
}

String _groupsForArea(String area) {
  switch (area.toLowerCase()) {
    case 'igd':
      return 'IGD';
    case 'rajal':
      return 'IRJ';
    case 'ranap':
    case 'pulang':
      return 'IRI';
    default:
      return 'IRI';
  }
}

void _appendClips(TextEditingController controller, List<String> clips) {
  if (clips.isEmpty) {
    return;
  }
  final suffix = clips.map((c) => c.trim()).where((c) => c.isNotEmpty).join(', ');
  if (suffix.isEmpty) {
    return;
  }
  final current = controller.text.trimRight();
  controller.text = current.isEmpty ? '$suffix, ' : '$current $suffix, ';
  controller.selection = TextSelection.collapsed(offset: controller.text.length);
}

class _SbarForm extends StatefulWidget {
  const _SbarForm({
    required this.authApi,
    required this.token,
    required this.patient,
    required this.bottomInset,
  });

  final AuthApi authApi;
  final String token;
  final DoctorPatient patient;
  final double bottomInset;

  @override
  State<_SbarForm> createState() => _SbarFormState();
}

class _SbarFormState extends State<_SbarForm> {
  late DateTime _at;
  final _situation = TextEditingController();
  final _background = TextEditingController();
  final _assessment = TextEditingController();
  final _recommendation = TextEditingController();
  final _instruksi = TextEditingController();
  bool _saving = false;

  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _speechReady = false;
  String? _listeningField;
  String _baseBeforeListen = '';

  @override
  void initState() {
    super.initState();
    _at = DateTime.now();
    _initSpeech();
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

  @override
  void dispose() {
    _speech.stop();
    _situation.dispose();
    _background.dispose();
    _assessment.dispose();
    _recommendation.dispose();
    _instruksi.dispose();
    super.dispose();
  }

  TextEditingController _controllerFor(String field) {
    return switch (field) {
      'situation' => _situation,
      'background' => _background,
      'assessment' => _assessment,
      'recommendation' => _recommendation,
      _ => _situation,
    };
  }

  Future<void> _finishListening() async {
    if (_speech.isListening) {
      await _speech.stop();
    }
    if (mounted && _listeningField != null) {
      setState(() => _listeningField = null);
    }
  }

  Future<void> _toggleVoice(String field) async {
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
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Mikrofon / speech recognition tidak tersedia di perangkat ini',
              ),
            ),
          );
        return;
      }
    }
    if (_speech.isListening) {
      await _speech.stop();
    }
    final controller = _controllerFor(field);
    _baseBeforeListen = controller.text;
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
        controller.value = TextEditingValue(
          text: next,
          selection: TextSelection.collapsed(offset: next.length),
        );
        if (result.finalResult) {
          _baseBeforeListen = next;
          // Stop so mic is ready for the next tap without a manual deactivate.
          _finishListening();
        }
      },
    );
  }

  Future<void> _pickDateTime() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _at,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 1),
    );
    if (date == null || !mounted) {
      return;
    }
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_at),
    );
    if (time == null || !mounted) {
      return;
    }
    setState(() {
      _at = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<void> _openRadiologi() async {
    final ref = widget.patient.visitReference.trim();
    if (ref.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Nomor referensi kunjungan kosong')),
        );
      return;
    }
    final clips = await showClipRadiologiSheet(
      context: context,
      authApi: widget.authApi,
      token: widget.token,
      referenceNumber: ref,
    );
    if (!mounted || clips.isEmpty) {
      return;
    }
    setState(() => _appendClips(_background, clips));
  }

  Future<void> _openLabPk() async {
    final ref = widget.patient.visitReference.trim();
    if (ref.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Nomor referensi kunjungan kosong')),
        );
      return;
    }
    if (!mounted) {
      return;
    }
    final clips = await showClipLabPkSheet(
      context: context,
      authApi: widget.authApi,
      token: widget.token,
      referenceNumber: ref,
    );
    if (!mounted || clips.isEmpty) {
      return;
    }
    setState(() => _appendClips(_background, clips));
  }

  Future<void> _save() async {
    if (_saving) {
      return;
    }
    if (_speech.isListening) {
      await _speech.stop();
    }
    if (!mounted) {
      return;
    }
    final ref = widget.patient.visitReference.trim();
    if (ref.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Nomor referensi kunjungan kosong')),
        );
      return;
    }
    setState(() => _saving = true);
    final result = await widget.authApi.storeSbar(
      widget.token,
      groups: _groupsForArea(widget.patient.area),
      referenceNumber: ref,
      pasienId: widget.patient.patientId,
      pasienName: widget.patient.patientName,
      paymentMethodName: widget.patient.payment,
      poliklinikName: widget.patient.place,
      admissionDateTime: _formatWebsite(_at),
      situation: _situation.text,
      background: _background.text,
      asesmen: _assessment.text,
      recommendation: _recommendation.text,
      instruksiPpa: _instruksi.text,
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
          Text('Tanggal Jam', style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _pickDateTime,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(_formatWebsite(_at)),
            ),
          ),
          const SizedBox(height: 16),
          _VoiceField(
            label: 'Situation',
            controller: _situation,
            listening: _listeningField == 'situation',
            onMic: () => _toggleVoice('situation'),
          ),
          const SizedBox(height: 14),
          _VoiceField(
            label: 'Background',
            controller: _background,
            listening: _listeningField == 'background',
            onMic: () => _toggleVoice('background'),
            trailing: [
              TextButton.icon(
                onPressed: _openRadiologi,
                icon: const Icon(Icons.image_outlined, size: 18),
                label: const Text('Radiologi'),
              ),
              TextButton.icon(
                onPressed: _openLabPk,
                icon: const Icon(Icons.science_outlined, size: 18),
                label: const Text('Lab PK'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _VoiceField(
            label: 'Assessment',
            controller: _assessment,
            listening: _listeningField == 'assessment',
            onMic: () => _toggleVoice('assessment'),
          ),
          const SizedBox(height: 14),
          _VoiceField(
            label: 'Recommendation',
            controller: _recommendation,
            listening: _listeningField == 'recommendation',
            onMic: () => _toggleVoice('recommendation'),
          ),
          const SizedBox(height: 14),
          _Field(
            label: 'Instruksi PPA Termasuk Pasca Bedah',
            controller: _instruksi,
            minLines: 3,
          ),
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

class _VoiceField extends StatelessWidget {
  const _VoiceField({
    required this.label,
    required this.controller,
    required this.listening,
    required this.onMic,
    this.trailing = const [],
  });

  final String label;
  final TextEditingController controller;
  final bool listening;
  final VoidCallback onMic;
  final List<Widget> trailing;
  static const int minLines = 3;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(label, style: theme.textTheme.labelLarge),
            ),
            IconButton(
              tooltip: listening ? 'Stop' : 'Input suara',
              onPressed: onMic,
              icon: Icon(
                listening ? Icons.mic : Icons.mic_none_outlined,
                color: listening ? colorScheme.error : colorScheme.primary,
              ),
            ),
          ],
        ),
        if (trailing.isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: 4,
              runSpacing: 0,
              children: trailing,
            ),
          ),
        const SizedBox(height: 4),
        TextField(
          controller: controller,
          minLines: minLines,
          maxLines: minLines + 4,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            alignLabelWithHint: true,
            hintText: listening ? 'Mendengarkan…' : null,
          ),
        ),
      ],
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.controller,
    this.minLines = 2,
  });

  final String label;
  final TextEditingController controller;
  final int minLines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: theme.textTheme.labelLarge),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          minLines: minLines,
          maxLines: minLines + 4,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            alignLabelWithHint: true,
          ),
        ),
      ],
    );
  }
}
