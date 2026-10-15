import 'package:flutter/material.dart';
import 'package:simrs_mobile/services/auth_api.dart';
import 'package:simrs_mobile/widgets/app_skeleton.dart';
import 'package:simrs_mobile/widgets/ios_pull_sheet.dart';

/// Asesmen pulang form for Pasien Pulang (website AsesmenPulangMedisRanap).
Future<bool> showAsesmenPulangSheet({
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
        title: 'Asesmen Pulang',
        subtitle: patient.hasResume
            ? 'Update resume medis pasien'
            : 'Isi resume medis pasien',
        initialSize: 0.95,
        buildBody: (context, bottomInset) {
          return [
            _AsesmenPulangForm(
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

class _AsesmenPulangForm extends StatefulWidget {
  const _AsesmenPulangForm({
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
  State<_AsesmenPulangForm> createState() => _AsesmenPulangFormState();
}

class _AsesmenPulangFormState extends State<_AsesmenPulangForm> {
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
    _load();
  }

  @override
  void dispose() {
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
    _dateIn.text = data.dateIn;
    _dateOut.text = data.dateOut.isNotEmpty ? data.dateOut : widget.patient.at;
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
    _tanggalKontrol.text = data.tanggalKontrol;
    _dxUtama.text = data.diagnosisUtama;
    _dxSekunder.text = data.diagnosisSekunder;
    _prosedur.text = data.prosedur;
    setState(() => _loading = false);
  }

  Future<void> _save() async {
    final meta = _meta;
    if (meta == null || _saving) {
      return;
    }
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
      'admissionDate': meta.admissionDate,
      'doktername': meta.dokterName,
      'pasiendateofbirth': meta.pasienDateOfBirth,
      'pasienage': meta.pasienAge,
      'diagnosisMasuk': _diagnosisMasuk.text.trim(),
      'lastRoom': _lastRoom.text.trim(),
      'dateIn': _dateIn.text.trim(),
      'dateOut': _dateOut.text.trim(),
      'namaPjb': _namaPjb.text.trim(),
      'alasanRawat': _alasanRawat.text.trim(),
      'pemeriksaanPenunjang': _penunjang.text.trim(),
      'terapiSelamaRawat': _terapi.text.trim(),
      'perkembanganSetelahPerawatan': _perkembangan.text.trim(),
      'alergiObat': _alergi.text.trim(),
      'kondisiWaktuKeluar': _kondisi.text.trim(),
      'pengobatanDilanjutkan': _pengobatan.text.trim(),
      'tanggalKontrol': _tanggalKontrol.text.trim(),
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
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            result.message?.isNotEmpty == true
                ? result.message!
                : (result.success
                      ? 'Data berhasil disimpan'
                      : 'Gagal menyimpan'),
          ),
        ),
      );
    if (result.success) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: AppSkeletonList(),
      );
    }
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: _load, child: const Text('Coba lagi')),
          ],
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, widget.bottomInset + 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_meta != null) ...[
            Text(
              '${_meta!.pasienName} · RM ${_meta!.pasienId}',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              [
                if (_meta!.pasienAge.isNotEmpty) _meta!.pasienAge,
                if (_meta!.paymentMethodName.isNotEmpty)
                  _meta!.paymentMethodName,
              ].join(' · '),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
          ],
          _field('Diagnosis masuk', _diagnosisMasuk),
          _field('Ruang rawat terakhir', _lastRoom),
          Row(
            children: [
              Expanded(child: _field('Tanggal masuk', _dateIn)),
              const SizedBox(width: 8),
              Expanded(child: _field('Tanggal pulang', _dateOut)),
            ],
          ),
          _field('P. jawab jaminan', _namaPjb),
          _field('Alasan dirawat', _alasanRawat, maxLines: 3),
          _field('Ringkasan riwayat penyakit', _ringkasan, maxLines: 3),
          _field('Hasil pemeriksaan fisik', _fisik, maxLines: 3),
          _field('Pemeriksaan penunjang', _penunjang, maxLines: 3),
          _field('Terapi selama rawat', _terapi, maxLines: 3),
          _field('Perkembangan setelah perawatan', _perkembangan, maxLines: 3),
          _field('Alergi obat', _alergi, maxLines: 2),
          _field('Kondisi waktu keluar', _kondisi, maxLines: 2),
          _field('Pengobatan dilanjutkan', _pengobatan, maxLines: 3),
          _field(
            'Tanggal kontrol poli',
            _tanggalKontrol,
            helper: 'Kosongkan atau isi - jika pasien meninggal',
          ),
          _field('Diagnosis utama (ICD 10)', _dxUtama, maxLines: 2),
          _field('Diagnosis sekunder (ICD 10)', _dxSekunder, maxLines: 2),
          _field('Tindakan/Prosedur (ICD 9)', _prosedur, maxLines: 2),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(_id > 0 ? 'Update asesmen pulang' : 'Simpan asesmen pulang'),
          ),
        ],
      ),
    );
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    int maxLines = 1,
    String? helper,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          helperText: helper,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
      ),
    );
  }
}
