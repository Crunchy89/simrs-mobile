import 'dart:async';

import 'package:flutter/material.dart';
import 'package:simrs_mobile/services/auth_api.dart';
import 'package:simrs_mobile/views/doctor_clip_sheets.dart';
import 'package:simrs_mobile/widgets/app_page.dart';
import 'package:simrs_mobile/widgets/app_skeleton.dart';
import 'package:simrs_mobile/widgets/ios_back_button.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

/// Asesmen pulang full page (website AsesmenPulangMedisRanap).
class DoctorAsesmenPulangView extends StatefulWidget {
  const DoctorAsesmenPulangView({
    super.key,
    required this.authApi,
    required this.token,
    required this.patient,
  });

  final AuthApi authApi;
  final String token;
  final DoctorPatient patient;

  @override
  State<DoctorAsesmenPulangView> createState() => _DoctorAsesmenPulangViewState();
}

class _DoctorAsesmenPulangViewState extends State<DoctorAsesmenPulangView> {
  bool _loading = true;
  bool _saving = false;
  String? _error;
  int _id = 0;

  late final TextEditingController _diagnosisMasuk;
  late final TextEditingController _lastRoom;
  late final TextEditingController _dateIn;
  late final TextEditingController _dateOut;
  late final TextEditingController _namaPjb;
  late final TextEditingController _alasanRawat;
  late final TextEditingController _ringkasan;
  late final TextEditingController _fisik;
  late final TextEditingController _penunjang;
  late final TextEditingController _terapi;
  late final TextEditingController _perkembangan;
  late final TextEditingController _alergi;
  late final TextEditingController _kondisi;
  late final TextEditingController _pengobatan;
  late final TextEditingController _tanggalKontrol;
  late final TextEditingController _dxUtama;
  late final TextEditingController _dxSekunder;
  late final TextEditingController _prosedur;

  AsesmenPulangData? _meta;
  ClipAvailability _clips = const ClipAvailability();

  Timer? _toastTimer;
  String? _toastMessage;
  bool _toastError = false;

  String get _reference {
    final meta = _meta;
    if (meta != null && meta.referenceNumber.isNotEmpty) {
      return meta.referenceNumber;
    }
    return widget.patient.visitReference;
  }

  String get _pasienId {
    final meta = _meta;
    if (meta != null && meta.pasienId.isNotEmpty) {
      return meta.pasienId;
    }
    return widget.patient.patientId;
  }


  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _speechReady = false;
  bool _keepListening = false;
  /// Bumped on stop/switch so stale onStatus/onResult callbacks are ignored.
  int _listenSession = 0;
  String? _listeningField;
  String _baseBeforeListen = '';
  TextEditingController? _listeningController;

  @override
  void initState() {
    super.initState();
    _diagnosisMasuk = TextEditingController();
    _lastRoom = TextEditingController();
    _dateIn = TextEditingController();
    _dateOut = TextEditingController();
    _namaPjb = TextEditingController();
    _alasanRawat = TextEditingController();
    _ringkasan = TextEditingController();
    _fisik = TextEditingController();
    _penunjang = TextEditingController();
    _terapi = TextEditingController();
    _perkembangan = TextEditingController();
    _alergi = TextEditingController();
    _kondisi = TextEditingController();
    _pengobatan = TextEditingController();
    _tanggalKontrol = TextEditingController();
    _dxUtama = TextEditingController();
    _dxSekunder = TextEditingController();
    _prosedur = TextEditingController();
    _initSpeech();
    _load();
  }

  @override
  void dispose() {
    _keepListening = false;
    _toastTimer?.cancel();
    _speech.stop();
    _diagnosisMasuk.dispose();
    _lastRoom.dispose();
    _dateIn.dispose();
    _dateOut.dispose();
    _namaPjb.dispose();
    _alasanRawat.dispose();
    _ringkasan.dispose();
    _fisik.dispose();
    _penunjang.dispose();
    _terapi.dispose();
    _perkembangan.dispose();
    _alergi.dispose();
    _kondisi.dispose();
    _pengobatan.dispose();
    _tanggalKontrol.dispose();
    _dxUtama.dispose();
    _dxSekunder.dispose();
    _prosedur.dispose();
    super.dispose();
  }

  Future<void> _initSpeech() async {
    final ok = await _speech.initialize(
      onError: (_) {
        if (!mounted || !_keepListening) {
          return;
        }
        // Keep going unless user stopped; platform may emit transient errors.
      },
      onStatus: (status) {
        if (!mounted || !_keepListening) {
          return;
        }
        if (status == 'done' || status == 'notListening') {
          final session = _listenSession;
          final live = _listeningController;
          if (live != null) {
            _baseBeforeListen = live.text;
          }
          Future<void>.delayed(const Duration(milliseconds: 180), () {
            if (!mounted ||
                !_keepListening ||
                session != _listenSession ||
                _listeningController == null) {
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
    _listeningController = null;
    if (_speech.isListening) {
      await _speech.stop();
    }
    if (mounted && _listeningField != null) {
      setState(() => _listeningField = null);
    }
  }

  Future<void> _toggleVoice(
    String field,
    TextEditingController controller,
  ) async {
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
        _showFloatingToast(
          'Mikrofon / speech recognition tidak tersedia di perangkat ini',
          error: true,
        );
        return;
      }
    }
    // Switch from another field: invalidate old session, stop cleanly, then start.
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
    _baseBeforeListen = controller.text;
    _listeningController = controller;
    _keepListening = true;
    setState(() => _listeningField = field);
    await _startListenSession(session);
  }

  void _showFloatingToast(String message, {bool error = false}) {
    _toastTimer?.cancel();
    setState(() {
      _toastMessage = message;
      _toastError = error;
    });
    _toastTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted) {
        return;
      }
      setState(() => _toastMessage = null);
    });
  }

  Future<void> _startListenSession([int? session]) async {
    final active = session ?? _listenSession;
    if (!_keepListening ||
        active != _listenSession ||
        _listeningController == null ||
        !mounted) {
      return;
    }
    final controller = _listeningController!;
    final field = _listeningField;
    // Always append to whatever is already in the field.
    _baseBeforeListen = controller.text;
    try {
      await _speech.listen(
        listenOptions: stt.SpeechListenOptions(
          localeId: 'id_ID',
          partialResults: true,
          listenMode: stt.ListenMode.dictation,
          cancelOnError: false,
          listenFor: const Duration(minutes: 30),
          // Longer pause before OS ends the session; we still restart on done.
          pauseFor: const Duration(seconds: 8),
        ),
        onResult: (result) {
          if (!mounted ||
              !_keepListening ||
              active != _listenSession ||
              _listeningField != field ||
              !identical(_listeningController, controller)) {
            return;
          }
          final spoken = result.recognizedWords.trim();
          if (spoken.isEmpty) {
            return;
          }
          final base = _baseBeforeListen.trimRight();
          final next = base.isEmpty ? spoken : '$base $spoken';
          controller.value = TextEditingValue(
            text: next,
            selection: TextSelection.collapsed(offset: next.length),
          );
          if (result.finalResult) {
            // Commit segment; keep mic open via onStatus restart.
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

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await widget.authApi.getAsesmenPulang(
      widget.token,
      referenceNumber: widget.patient.visitReference,
    );
    if (!mounted) {
      return;
    }
    if (!result.success || result.data == null) {
      setState(() {
        _loading = false;
        _error = result.message ?? 'Asesmen pulang gagal dimuat';
      });
      return;
    }
    final data = result.data!;
    _id = data.id;
    _meta = data;
    _diagnosisMasuk.text = data.diagnosisMasuk;
    _lastRoom.text = data.lastRoom.isNotEmpty
        ? data.lastRoom
        : widget.patient.place;
    final inApi = _toApiDate(data.dateIn) ??
        _toApiDate(data.admissionDate) ??
        _formatApi(DateTime.now());
    _dateIn.text = _toDisplayDate(inApi);
    final outApi = _toApiDate(data.dateOut) ??
        _toApiDate(widget.patient.at) ??
        _formatApi(DateTime.now());
    _dateOut.text = _toDisplayDate(outApi);
    _namaPjb.text = data.namaPjb;
    _alasanRawat.text = data.alasanRawat;
    _ringkasan.text = data.ringkasanRiwayatPenyakit;
    _fisik.text = data.hasilPemeriksaanFisik;
    _penunjang.text = data.pemeriksaanPenunjang;
    _terapi.text = data.terapiSelamaRawat;
    _perkembangan.text = data.perkembanganSetelahPerawatan;
    _alergi.text = data.alergiObat;
    _kondisi.text = data.kondisiWaktuKeluar;
    _pengobatan.text = data.pengobatanDilanjutkan;
    _tanggalKontrol.text = _kontrolToDisplay(data.tanggalKontrol);
    _dxUtama.text = data.diagnosisUtama;
    _dxSekunder.text = data.diagnosisSekunder;
    _prosedur.text = data.prosedur;
    final clips = await widget.authApi.clipAvailability(
      widget.token,
      referenceNumber: data.referenceNumber.isNotEmpty
          ? data.referenceNumber
          : widget.patient.visitReference,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _clips = clips;
      _loading = false;
    });
  }

  Future<void> _save() async {
    final meta = _meta;
    if (meta == null || _saving) {
      return;
    }
    // Resolve yyyy-MM-dd from field, then API defaults, then today.
    final dateInApi = _toApiDate(_dateIn.text) ??
        _toApiDate(meta.dateIn) ??
        _toApiDate(meta.admissionDate) ??
        _formatApi(DateTime.now());
    final dateOutApi = _toApiDate(_dateOut.text) ??
        _toApiDate(meta.dateOut) ??
        _toApiDate(widget.patient.at) ??
        _formatApi(DateTime.now());
    final admissionApi = _toApiDate(meta.admissionDate) ?? dateInApi;
    await _stopVoice();
    setState(() => _saving = true);
    final body = <String, dynamic>{
      'id': _id,
      'referencenumber': meta.referenceNumber.isNotEmpty
          ? meta.referenceNumber
          : widget.patient.visitReference,
      'pasienid': meta.pasienId.isNotEmpty
          ? meta.pasienId
          : widget.patient.patientId,
      'pasienname': meta.pasienName.isNotEmpty
          ? meta.pasienName
          : widget.patient.patientName,
      'paymentmethodname': meta.paymentMethodName.isNotEmpty
          ? meta.paymentMethodName
          : widget.patient.payment,
      'poliklinikname': meta.poliklinikName.isNotEmpty
          ? meta.poliklinikName
          : _lastRoom.text.trim(),
      'admissionDate': admissionApi,
      'doktername': meta.dokterName,
      'pasiendateofbirth': _toApiDate(meta.pasienDateOfBirth) ??
          meta.pasienDateOfBirth,
      'pasienage': meta.pasienAge,
      'diagnosisMasuk': _diagnosisMasuk.text.trim(),
      'lastRoom': _lastRoom.text.trim(),
      'dateIn': dateInApi,
      'dateOut': dateOutApi,
      'namaPjb': _namaPjb.text.trim(),
      'alasanRawat': _alasanRawat.text.trim(),
      'pemeriksaanPenunjang': _penunjang.text.trim(),
      'terapiSelamaRawat': _terapi.text.trim(),
      'perkembanganSetelahPerawatan': _perkembangan.text.trim(),
      'alergiObat': _alergi.text.trim(),
      'kondisiWaktuKeluar': _kondisi.text.trim(),
      'pengobatanDilanjutkan': _pengobatan.text.trim(),
      'tanggalKontrol': _kontrolToApi(_tanggalKontrol.text),
      'diagnosisUtama': _dxUtama.text.trim(),
      'diagnosisSekunder': _dxSekunder.text.trim(),
      'prosedur': _prosedur.text.trim(),
      'ringkasanRiwayatPenyakit': _ringkasan.text.trim(),
      'hasilPemeriksaanFisik': _fisik.text.trim(),
    };
    final result = await widget.authApi.saveAsesmenPulang(widget.token, body);
    if (!mounted) {
      return;
    }
    setState(() => _saving = false);
    final message = result.message?.isNotEmpty == true
        ? result.message!
        : (result.success
              ? (_id > 0
                    ? 'Asesmen pulang berhasil diupdate'
                    : 'Asesmen pulang berhasil disimpan')
              : 'Gagal menyimpan');
    _showFloatingToast(message, error: !result.success);
    if (result.success) {
      if (result.data != null && result.data!.id > 0) {
        _id = result.data!.id;
      }
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    }
  }

  Future<void> _pickDate(
    TextEditingController controller, {
    required bool required,
  }) async {
    final now = DateTime.now();
    final current = _parseDate(controller.text) ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(now.year - 20),
      lastDate: DateTime(now.year + 2),
      helpText: required ? 'Pilih tanggal' : 'Pilih tanggal (opsional)',
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() {
      controller.text = _formatDisplay(picked);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final subtitle = widget.patient.hasResume
        ? 'Update resume medis pasien'
        : 'Isi resume medis pasien';

    final Widget content;
    if (_loading) {
      content = const AppSkeletonList();
    } else if (_error != null) {
      content = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(onPressed: _load, child: const Text('Coba lagi')),
            ],
          ),
        ),
      );
    } else {
      content = Column(
        children: [
          Expanded(
            child: FadeScroll(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  16,
                  FadeScroll.edgePadding,
                  16,
                  12,
                ),
                children: [
          _patientHeader(theme, colorScheme),
          _sectionLabel(theme, colorScheme, 'Identitas & rawat'),
          _field('Diagnosis masuk', _diagnosisMasuk, voiceKey: 'diagnosisMasuk'),
          _field('Ruang rawat terakhir', _lastRoom),
          _dateField(
            'Tanggal masuk',
            _dateIn,
            required: true,
          ),
          _dateField(
            'Tanggal pulang',
            _dateOut,
            required: true,
          ),
          _field('P. jawab jaminan', _namaPjb),
          _sectionLabel(theme, colorScheme, 'Ringkasan klinis'),
          _field(
            'Alasan dirawat',
            _alasanRawat,
            maxLines: 3,
            voiceKey: 'alasanRawat',
          ),
          _field(
            'Ringkasan riwayat penyakit',
            _ringkasan,
            maxLines: 3,
            voiceKey: 'ringkasan',
            clipActions: [
              _ClipAction(
                label: 'Clip CPPT',
                icon: Icons.attach_file,
                onTap: () => showClipTextPicker(
                  context: context,
                  title: 'Ringkasan riwayat (subjektif)',
                  target: _ringkasan,
                  loader: () => widget.authApi.clipRiwayatPenyakit(
                    widget.token,
                    referenceNumber: _reference,
                  ),
                ),
              ),
            ],
          ),
          _field(
            'Hasil pemeriksaan fisik',
            _fisik,
            maxLines: 3,
            voiceKey: 'fisik',
            clipActions: [
              _ClipAction(
                label: 'Clip CPPT',
                icon: Icons.attach_file,
                onTap: () => showClipTextPicker(
                  context: context,
                  title: 'Objektif CPPT',
                  target: _fisik,
                  loader: () => widget.authApi.clipObjektif(
                    widget.token,
                    referenceNumber: _reference,
                  ),
                ),
              ),
            ],
          ),
          _sectionLabel(theme, colorScheme, 'Pemeriksaan penunjang'),
          _field(
            'Hasil penunjang',
            _penunjang,
            maxLines: 3,
            voiceKey: 'penunjang',
            clipActions: [
              if (_clips.radiologi)
                _ClipAction(
                  label: 'RAD',
                  icon: Icons.attach_file,
                  onTap: () => showClipRadPicker(
                    context: context,
                    authApi: widget.authApi,
                    token: widget.token,
                    referenceNumber: _reference,
                    target: _penunjang,
                    title: 'Radiologi',
                    loader: () => widget.authApi.clipRadiologi(
                      widget.token,
                      referenceNumber: _reference,
                    ),
                  ),
                ),
              if (_clips.labPk)
                _ClipAction(
                  label: 'Lab PK',
                  icon: Icons.attach_file,
                  onTap: () => showClipLabPicker(
                    context: context,
                    authApi: widget.authApi,
                    token: widget.token,
                    referenceNumber: _reference,
                    target: _penunjang,
                    title: 'Lab PK',
                    loader: () => widget.authApi.clipLabPk(
                      widget.token,
                      referenceNumber: _reference,
                    ),
                  ),
                ),
              if (_clips.endoskopi)
                _ClipAction(
                  label: 'Endoskopi',
                  icon: Icons.attach_file,
                  onTap: () => showClipRadPicker(
                    context: context,
                    authApi: widget.authApi,
                    token: widget.token,
                    referenceNumber: _reference,
                    target: _penunjang,
                    title: 'Endoskopi',
                    loader: () => widget.authApi.clipEndoskopi(
                      widget.token,
                      referenceNumber: _reference,
                    ),
                  ),
                ),
              if (_clips.labMik)
                _ClipAction(
                  label: 'Mik',
                  icon: Icons.attach_file,
                  onTap: () => showClipLabPicker(
                    context: context,
                    authApi: widget.authApi,
                    token: widget.token,
                    referenceNumber: _reference,
                    target: _penunjang,
                    title: 'Mikrobiologi',
                    loader: () => widget.authApi.clipLabMik(
                      widget.token,
                      referenceNumber: _reference,
                    ),
                  ),
                ),
            ],
          ),
          _sectionLabel(theme, colorScheme, 'Terapi & keluar'),
          _field(
            'Terapi selama rawat',
            _terapi,
            maxLines: 3,
            voiceKey: 'terapi',
            clipActions: [
              _ClipAction(
                label: 'Resep',
                icon: Icons.attach_file,
                onTap: () => showClipFarmakologisPicker(
                  context: context,
                  target: _terapi,
                  loader: () => widget.authApi.clipFarmakologis(
                    widget.token,
                    pasienId: _pasienId,
                  ),
                ),
              ),
            ],
          ),
          _field(
            'Perkembangan setelah perawatan',
            _perkembangan,
            maxLines: 3,
            voiceKey: 'perkembangan',
          ),
          _field('Alergi obat', _alergi, maxLines: 2, voiceKey: 'alergi'),
          _field(
            'Kondisi waktu keluar',
            _kondisi,
            maxLines: 2,
            voiceKey: 'kondisi',
          ),
          _field(
            'Pengobatan dilanjutkan',
            _pengobatan,
            maxLines: 3,
            voiceKey: 'pengobatan',
            clipActions: [
              _ClipAction(
                label: 'Resep',
                icon: Icons.attach_file,
                onTap: () => showClipFarmakologisPicker(
                  context: context,
                  target: _pengobatan,
                  loader: () => widget.authApi.clipFarmakologis(
                    widget.token,
                    pasienId: _pasienId,
                  ),
                ),
              ),
            ],
          ),
          _sectionLabel(theme, colorScheme, 'Kontrol & ICD'),
          _dateField(
            'Tanggal kontrol poli',
            _tanggalKontrol,
            required: false,
            helper: 'Kosongkan atau isi - jika pasien meninggal',
            allowClear: true,
            allowDash: true,
          ),
          _field(
            'Diagnosis utama (ICD 10)',
            _dxUtama,
            maxLines: 2,
            voiceKey: 'dxUtama',
          ),
          _field(
            'Diagnosis sekunder (ICD 10)',
            _dxSekunder,
            maxLines: 2,
            voiceKey: 'dxSekunder',
          ),
          _field(
            'Tindakan/Prosedur (ICD 9)',
            _prosedur,
            maxLines: 2,
            voiceKey: 'prosedur',
          ),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        _id > 0
                            ? 'Update asesmen pulang'
                            : 'Simpan asesmen pulang',
                      ),
              ),
            ),
          ),
        ],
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
                      'Asesmen Pulang',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
                      '${widget.patient.patientName} · $subtitle',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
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
                child: _FloatingBanner(
                  color: const Color(0xFFB42318),
                  icon: Icons.mic,
                  message: 'Mendengarkan… ketuk Stop untuk selesai',
                  actionLabel: 'Stop',
                  onAction: _stopVoice,
                ),
              )
            else if (_toastMessage != null)
              Positioned(
                left: 16,
                right: 16,
                top: 56,
                child: _FloatingBanner(
                  color: _toastError
                      ? colorScheme.error
                      : const Color(0xFF1B7F4E),
                  icon: _toastError
                      ? Icons.error_outline
                      : Icons.check_circle_outline,
                  message: _toastMessage!,
                  actionLabel: null,
                  onDismiss: () {
                    _toastTimer?.cancel();
                    setState(() => _toastMessage = null);
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _patientHeader(ThemeData theme, ColorScheme colorScheme) {
    final meta = _meta;
    final name = meta?.pasienName.isNotEmpty == true
        ? meta!.pasienName
        : widget.patient.patientName;
    final rm = meta?.pasienId.isNotEmpty == true
        ? meta!.pasienId
        : widget.patient.patientId;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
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
            name.isEmpty ? 'Pasien' : name,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            [
              if (rm.isNotEmpty) 'RM $rm',
              if (meta?.pasienAge.isNotEmpty == true) meta!.pasienAge,
              if (meta?.paymentMethodName.isNotEmpty == true)
                meta!.paymentMethodName,
              if (meta?.dokterName.isNotEmpty == true)
                'DPJP ${meta!.dokterName}',
              if (_id > 0) 'Resume tersimpan',
            ].join(' · '),
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(ThemeData theme, ColorScheme colorScheme, String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 10, 2, 8),
      child: Text(
        title,
        style: theme.textTheme.labelLarge?.copyWith(
          color: colorScheme.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _fieldLabel(String label, {bool required = false}) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text.rich(
        TextSpan(
          text: label,
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w600,
            color: theme.colorScheme.onSurface,
            height: 1.25,
          ),
          children: [
            if (required)
              TextSpan(
                text: ' *',
                style: TextStyle(color: theme.colorScheme.error),
              ),
          ],
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    String? hint,
    String? helper,
    Widget? suffixIcon,
    BoxConstraints? suffixIconConstraints,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return InputDecoration(
      hintText: hint,
      helperText: helper,
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(
          color: colorScheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      isDense: true,
      suffixIcon: suffixIcon,
      suffixIconConstraints: suffixIconConstraints,
    );
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    int maxLines = 1,
    String? helper,
    String? voiceKey,
    List<_ClipAction> clipActions = const [],
  }) {
    final listening = voiceKey != null && _listeningField == voiceKey;
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _fieldLabel(label),
          if (clipActions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final action in clipActions)
                    ActionChip(
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      avatar: Icon(action.icon, size: 15),
                      label: Text(
                        action.label,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onPressed: action.onTap,
                    ),
                ],
              ),
            ),
          TextField(
            controller: controller,
            maxLines: maxLines,
            textCapitalization: TextCapitalization.sentences,
            decoration: _inputDecoration(
              helper: helper,
              hint: listening ? 'Mendengarkan…' : null,
              suffixIcon: voiceKey == null
                  ? null
                  : IconButton(
                      tooltip: listening ? 'Stop suara' : 'Input suara',
                      onPressed: () => _toggleVoice(voiceKey, controller),
                      icon: Icon(
                        listening ? Icons.mic : Icons.mic_none_outlined,
                        color: listening
                            ? colorScheme.error
                            : colorScheme.primary,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dateField(
    String label,
    TextEditingController controller, {
    required bool required,
    String? helper,
    bool allowClear = false,
    bool allowDash = false,
  }) {
    Widget iconBtn({
      required String tooltip,
      required VoidCallback onPressed,
      required IconData icon,
    }) {
      return IconButton(
        tooltip: tooltip,
        visualDensity: VisualDensity.compact,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints.tightFor(width: 32, height: 40),
        onPressed: onPressed,
        icon: Icon(icon, size: 18),
      );
    }

    final actions = <Widget>[
      if (allowDash)
        iconBtn(
          tooltip: 'Isi - (meninggal)',
          onPressed: () => setState(() => controller.text = '-'),
          icon: Icons.remove,
        ),
      if (allowClear && controller.text.trim().isNotEmpty)
        iconBtn(
          tooltip: 'Kosongkan',
          onPressed: () => setState(() => controller.clear()),
          icon: Icons.clear,
        ),
      iconBtn(
        tooltip: 'Pilih tanggal',
        onPressed: () => _pickDate(controller, required: required),
        icon: Icons.calendar_today_outlined,
      ),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _fieldLabel(label, required: required),
          TextField(
            controller: controller,
            readOnly: true,
            onTap: () => _pickDate(controller, required: required),
            decoration: _inputDecoration(
              helper: helper,
              hint: required ? 'dd-mm-yyyy' : 'Opsional · dd-mm-yyyy',
              suffixIconConstraints: BoxConstraints(
                minWidth: 32.0 * actions.length,
                maxWidth: 32.0 * actions.length,
                minHeight: 40,
              ),
              suffixIcon: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  for (final action in actions)
                    SizedBox(width: 32, height: 40, child: action),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FloatingBanner extends StatelessWidget {
  const _FloatingBanner({
    required this.color,
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.onDismiss,
  });

  final Color color;
  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 8,
      borderRadius: BorderRadius.circular(14),
      color: color,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
        child: Row(
          children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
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
            if (actionLabel != null)
              TextButton(
                onPressed: onAction,
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: Size.zero,
                ),
                child: Text(actionLabel!),
              )
            else if (onDismiss != null)
              IconButton(
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                onPressed: onDismiss,
                icon: const Icon(Icons.close, color: Colors.white, size: 18),
              ),
          ],
        ),
      ),
    );
  }
}

DateTime? _parseDate(String raw) {
  var v = raw.trim();
  if (v.isEmpty || v == '-') {
    return null;
  }
  // Normalize common separators / locale dots.
  v = v.replaceAll('.', '-').replaceAll('/', '-');
  // Strip time / timezone if present (e.g. 2024-10-17 00:00:00).
  final datePart = v.split(RegExp(r'[ T]')).first;
  for (final layout in const [
    'yyyy-MM-dd',
    'dd-MM-yyyy',
  ]) {
    try {
      final d = _parseStrict(datePart, layout);
      if (d.year <= 1900) {
        return null;
      }
      return d;
    } on FormatException {
      // try next
    }
  }
  final iso = DateTime.tryParse(raw.trim());
  if (iso != null && iso.year > 1900) {
    return DateTime(iso.year, iso.month, iso.day);
  }
  return null;
}

DateTime _parseStrict(String value, String pattern) {
  final p = value.split('-');
  if (p.length != 3) {
    throw const FormatException('bad');
  }
  final a = int.parse(p[0]);
  final b = int.parse(p[1]);
  final c = int.parse(p[2]);
  if (pattern == 'yyyy-MM-dd') {
    return DateTime(a, b, c);
  }
  if (pattern == 'dd-MM-yyyy') {
    return DateTime(c, b, a);
  }
  throw const FormatException('bad');
}

String _formatDisplay(DateTime d) {
  final dd = d.day.toString().padLeft(2, '0');
  final mm = d.month.toString().padLeft(2, '0');
  final yyyy = d.year.toString();
  return '$dd-$mm-$yyyy';
}

String _formatApi(DateTime d) {
  final dd = d.day.toString().padLeft(2, '0');
  final mm = d.month.toString().padLeft(2, '0');
  final yyyy = d.year.toString();
  return '$yyyy-$mm-$dd';
}

String _toDisplayDate(String raw) {
  final parsed = _parseDate(raw);
  if (parsed == null) {
    return '';
  }
  return _formatDisplay(parsed);
}

String? _toApiDate(String raw) {
  final parsed = _parseDate(raw);
  if (parsed == null) {
    return null;
  }
  return _formatApi(parsed);
}

String _kontrolToDisplay(String raw) {
  final v = raw.trim();
  if (v.isEmpty || v == '-') {
    return v;
  }
  return _toDisplayDate(v);
}

/// Empty / "-" kept; otherwise yyyy-MM-dd for API (website allows empty/-).
String _kontrolToApi(String raw) {
  final v = raw.trim();
  if (v.isEmpty || v == '-') {
    return v;
  }
  return _toApiDate(v) ?? v;
}


class _ClipAction {
  const _ClipAction({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
}
