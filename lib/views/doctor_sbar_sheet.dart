import 'dart:async';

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
      return _SbarSheet(
        authApi: authApi,
        token: token,
        patient: patient,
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

class _SbarSheet extends StatefulWidget {
  const _SbarSheet({
    required this.authApi,
    required this.token,
    required this.patient,
  });

  final AuthApi authApi;
  final String token;
  final DoctorPatient patient;

  @override
  State<_SbarSheet> createState() => _SbarSheetState();
}

class _SbarSheetState extends State<_SbarSheet> {
  late DateTime _at;
  final _situation = TextEditingController();
  final _background = TextEditingController();
  final _assessment = TextEditingController();
  final _recommendation = TextEditingController();
  final _instruksi = TextEditingController();
  bool _saving = false;
  Timer? _toastTimer;
  String? _toastMessage;
  _SbarToastKind _toastKind = _SbarToastKind.info;

  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _speechReady = false;
  String? _listeningField;
  String _baseBeforeListen = '';
  ClipAvailability _clips = const ClipAvailability();

  @override
  void initState() {
    super.initState();
    _at = DateTime.now();
    _initSpeech();
    _loadClipAvailability();
  }

  void _showToast(
    String message, {
    required _SbarToastKind kind,
    Duration hideAfter = const Duration(seconds: 3),
  }) {
    _toastTimer?.cancel();
    setState(() {
      _toastMessage = message;
      _toastKind = kind;
    });
    _toastTimer = Timer(hideAfter, () {
      if (!mounted) {
        return;
      }
      setState(() => _toastMessage = null);
    });
  }

  Color _toastBackground(_SbarToastKind kind, ColorScheme colors) {
    return switch (kind) {
      _SbarToastKind.create => const Color(0xFF1B7F4E),
      _SbarToastKind.error => colors.error,
      _SbarToastKind.info => const Color(0xFF3F4A5A),
    };
  }

  IconData _toastIcon(_SbarToastKind kind) {
    return switch (kind) {
      _SbarToastKind.create => Icons.check_circle_outline,
      _SbarToastKind.error => Icons.error_outline,
      _SbarToastKind.info => Icons.info_outline,
    };
  }

  Future<void> _loadClipAvailability() async {
    final ref = widget.patient.visitReference.trim();
    if (ref.isEmpty) {
      return;
    }
    final result = await widget.authApi.clipAvailability(
      widget.token,
      referenceNumber: ref,
    );
    if (!mounted) {
      return;
    }
    setState(() => _clips = result);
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
    _toastTimer?.cancel();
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
        _showToast(
          'Mikrofon / speech recognition tidak tersedia di perangkat ini',
          kind: _SbarToastKind.error,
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
      _showToast(
        'Nomor referensi kunjungan kosong',
        kind: _SbarToastKind.error,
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
      _showToast(
        'Nomor referensi kunjungan kosong',
        kind: _SbarToastKind.error,
      );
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

  Future<void> _openLabMik() async {
    final ref = widget.patient.visitReference.trim();
    if (ref.isEmpty) {
      return;
    }
    final clips = await showClipLabMikSheet(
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

  Future<void> _openPatologiAnatomi() async {
    final ref = widget.patient.visitReference.trim();
    if (ref.isEmpty) {
      return;
    }
    final clips = await showClipPatologiAnatomiSheet(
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
      _showToast(
        'Nomor referensi kunjungan kosong',
        kind: _SbarToastKind.error,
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
    if (result.success) {
      _showToast(
        result.message,
        kind: _SbarToastKind.create,
        hideAfter: const Duration(milliseconds: 1400),
      );
      await Future<void>.delayed(const Duration(milliseconds: 1400));
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(true);
      return;
    }
    _showToast(result.message, kind: _SbarToastKind.error);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final toast = _toastMessage;
    return Stack(
      children: [
        IosPullSheet(
          title: 'Form SBAR',
          subtitle: widget.patient.patientName.isEmpty
              ? 'Situation · Background · Assessment · Recommendation'
              : widget.patient.patientName,
          initialSize: 0.94,
          buildBody: (context, bottomInset) {
            final theme = Theme.of(context);
            return [
              Padding(
                padding: EdgeInsets.fromLTRB(20, 8, 20, 20 + bottomInset),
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
                        if (_clips.radiologi)
                          TextButton.icon(
                            onPressed: _openRadiologi,
                            icon: const Icon(Icons.image_outlined, size: 18),
                            label: const Text('Radiologi'),
                          ),
                        if (_clips.labPk)
                          TextButton.icon(
                            onPressed: _openLabPk,
                            icon: const Icon(Icons.science_outlined, size: 18),
                            label: const Text('Lab PK'),
                          ),
                        if (_clips.labMik)
                          TextButton.icon(
                            onPressed: _openLabMik,
                            icon: const Icon(Icons.biotech_outlined, size: 18),
                            label: const Text('Lab Mikrobiologi / MK'),
                          ),
                        if (_clips.patologiAnatomi)
                          TextButton.icon(
                            onPressed: _openPatologiAnatomi,
                            icon: const Icon(
                              Icons.coronavirus_outlined,
                              size: 18,
                            ),
                            label: const Text('Patologi Anatomi'),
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
              ),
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
    );
  }
}

enum _SbarToastKind { create, error, info }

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
