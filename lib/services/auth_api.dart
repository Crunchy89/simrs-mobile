import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:simrs_mobile/services/api_base_url.dart';
import 'package:simrs_mobile/services/logging_http_client.dart';

/// Matches flutter-api `registerV1` — all HTTP APIs are under `/api/v1`.
const kApiRoot = '/api/v1';

/// Max wait for API calls (home counts / large histori can be slow).
const Duration apiRequestTimeout = Duration(minutes: 5);

Uri apiUri(String baseUrl, String path, [Map<String, String>? query]) {
  final base = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
  var normalized = path.trim();
  if (normalized.startsWith(kApiRoot)) {
    normalized = normalized.substring(kApiRoot.length);
  } else if (normalized == '/api' || normalized.startsWith('/api/')) {
    // Strip accidental legacy `/api` prefix so callers stay on v1.
    normalized = normalized.substring('/api'.length);
  }
  if (!normalized.startsWith('/')) {
    normalized = '/$normalized';
  }
  final uri = Uri.parse('$base$kApiRoot$normalized');
  if (query == null || query.isEmpty) {
    return uri;
  }
  return uri.replace(queryParameters: query);
}

class StaffProfile {
  const StaffProfile({
    required this.id,
    required this.firstname,
    required this.lastname,
    required this.email,
    required this.locationName,
    required this.locationCode,
    required this.phone,
    this.level,
    this.role = '',
    this.foto = '',
  });

  factory StaffProfile.fromJson(Map<String, dynamic> json) {
    return StaffProfile(
      id: json['id'] is num ? (json['id'] as num).toInt() : 0,
      firstname: _text(json['firstname']),
      lastname: _personName(json['lastname']),
      email: _text(json['email']),
      locationName: _text(json['locationname']),
      locationCode: _text(json['locationcode']),
      phone: _text(json['nowa']),
      level: json['level'] is num ? (json['level'] as num).toDouble() : null,
      role: _text(json['role']),
      foto: _text(json['foto']),
    );
  }

  final int id;
  final String firstname;
  final String lastname;
  final String email;
  final String locationName;
  final String locationCode;
  final String phone;
  final double? level;
  final String role;
  final String foto;

  /// SIMRS stores the filename in users.foto and the file under
  /// assets/images/users_simrs. Empty means no photo.
  String? photoUrl(String baseUrl) => profilePhotoUrl(baseUrl, foto);

  StaffProfile copyWith({String? firstname, String? lastname, String? foto}) {
    return StaffProfile(
      id: id,
      firstname: firstname ?? this.firstname,
      lastname: lastname ?? this.lastname,
      email: email,
      locationName: locationName,
      locationCode: locationCode,
      phone: phone,
      level: level,
      role: role,
      foto: foto ?? this.foto,
    );
  }

  String get fullName {
    final name = '$firstname $lastname'.trim();
    return name.isEmpty ? email : name;
  }

  /// Phone app: DPJP (109, 110, 555) or admin (level 0).
  bool get isDoctorAccount {
    final code = level?.round();
    return code == 0 || code == 109 || code == 110 || code == 555;
  }

  String get initials {
    final parts = fullName
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase());
    final letters = parts.join();
    return letters.isEmpty ? '?' : letters;
  }
}

/// API envelope: `{success, message, data}` / `{success: false, message, error, data}`.
bool _isSuccess(Object? decoded) =>
    decoded is Map && decoded['success'] == true;

String _messageOf(Object? decoded, [String fallback = '']) {
  if (decoded is! Map) {
    return fallback;
  }
  final m = decoded['message'];
  if (m is String && m.trim().isNotEmpty) {
    return m.trim();
  }
  final e = decoded['error'];
  if (e is String && e.trim().isNotEmpty) {
    return e.trim();
  }
  return fallback;
}

Object? _dataOf(Object? decoded) => decoded is Map ? decoded['data'] : null;

Map<String, dynamic>? _mapData(Object? decoded) {
  final d = _dataOf(decoded);
  if (d is Map<String, dynamic>) {
    return d;
  }
  if (d is Map) {
    return Map<String, dynamic>.from(d);
  }
  return null;
}

/// Lockout fields live in `data` (`terkunci`, `kunci`, `retry_after`);
/// top-level is still read for safety.
Object? _lockField(Object? decoded, String key) {
  final fromData = _mapData(decoded)?[key];
  if (fromData != null) {
    return fromData;
  }
  return decoded is Map ? decoded[key] : null;
}

String _text(Object? value) => value is String ? value.trim() : '';

String _personName(Object? value) {
  final text = _text(value);
  if (text.toLowerCase() == 'none') {
    return '';
  }
  return text;
}

class BedRoom {
  const BedRoom({
    required this.name,
    required this.classroom,
    required this.total,
    required this.empty,
    required this.filled,
  });

  factory BedRoom.fromJson(Map<String, dynamic> json) {
    return BedRoom(
      name: _text(json['name']),
      classroom: _text(json['classroom']),
      total: _count(json['total']),
      empty: _count(json['empty']),
      filled: _count(json['filled']),
    );
  }

  final String name;
  final String classroom;
  final int total;
  final int empty;
  final int filled;
}

class BedLoad {
  const BedLoad({this.rooms = const [], this.message});

  final List<BedRoom> rooms;
  final String? message;
}

int _count(Object? value) => value is num ? value.toInt() : 0;

double _money(Object? value) => value is num ? value.toDouble() : 0;

class HomeEntry {
  const HomeEntry({
    required this.id,
    required this.title,
    required this.path,
    this.icon = '',
    this.children = const [],
  });

  factory HomeEntry.fromJson(Map<String, dynamic> json) {
    return HomeEntry(
      id: _text(json['id']),
      title: _text(json['title']),
      path: _text(json['path']),
      icon: _text(json['icon']),
      children: _entries(json['children']),
    );
  }

  final String id;
  final String title;
  final String path;
  final String icon;
  final List<HomeEntry> children;
}

String? profilePhotoUrl(String baseUrl, String foto) {
  final name = foto.trim();
  if (name.isEmpty ||
      name.contains('..') ||
      name.contains('/') ||
      name.contains('\\')) {
    return null;
  }
  return menuIconUrl(baseUrl, '/assets/images/users_simrs/$name');
}

String menuIconUrl(String baseUrl, String icon) {
  if (icon.isEmpty) {
    return '';
  }
  if (icon.startsWith('http://') || icon.startsWith('https://')) {
    return icon;
  }
  final base = baseUrl.endsWith('/')
      ? baseUrl.substring(0, baseUrl.length - 1)
      : baseUrl;
  final path = icon.startsWith('/') ? icon : '/$icon';
  return '$base$path';
}

class PatientCounts {
  const PatientCounts({
    this.igd = 0,
    this.rajal = 0,
    this.ranap = 0,
    this.active = 0,
    this.missingAsesmenPulang = 0,
  });

  factory PatientCounts.fromJson(Map<String, dynamic> json) {
    return PatientCounts(
      igd: _count(json['igd']),
      rajal: _count(json['rajal']),
      ranap: _count(json['ranap']),
      active: _count(json['active']),
      missingAsesmenPulang: _count(json['missing_asesmen_pulang']),
    );
  }

  final int igd;
  final int rajal;
  final int ranap;
  final int active;

  /// Discharged patients without asesmen pulang (all dates, doctor-scoped).
  final int missingAsesmenPulang;
}

class NamedCount {
  const NamedCount({required this.name, required this.total});

  factory NamedCount.fromJson(Map<String, dynamic> json) {
    return NamedCount(name: _text(json['name']), total: _count(json['total']));
  }

  final String name;
  final int total;
}

class DoctorPatient {
  const DoctorPatient({
    required this.id,
    required this.patientName,
    required this.patientId,
    required this.gender,
    required this.place,
    required this.payment,
    required this.status,
    required this.at,
    this.journal = '',
    this.reference = '',
    required this.area,
    this.hasResume = false,
  });

  factory DoctorPatient.fromJson(Map<String, dynamic> json) {
    return DoctorPatient(
      id: json['id'] is num ? (json['id'] as num).toInt() : 0,
      patientName: _text(json['patientname']),
      patientId: _text(json['pasienid']),
      gender: _text(json['gender']),
      place: _text(json['place']),
      payment: _text(json['payment']),
      status: _text(json['status']),
      at: _text(json['at']),
      journal: _text(json['journalnumber']),
      reference: _text(json['referencenumber']),
      area: _text(json['area']),
      hasResume: json['has_resume'] == true,
    );
  }

  final int id;
  final String patientName;
  final String patientId;
  final String gender;
  final String place;
  final String payment;
  final String status;
  final String at;
  final String journal;

  /// Visit key for RME CPPT/files (website readCPPT). Prefer over [journal]
  /// for ranap — journalnumber is often a room-transfer id.
  final String reference;
  final String area;
  final bool hasResume;

  /// Key used by Histori CPPT Terintegrasi / History File (matches website).
  String get visitReference => reference.isNotEmpty ? reference : journal;
}

class DoctorPatientLoad {
  const DoctorPatientLoad({
    this.items = const [],
    this.page = 1,
    this.limit = 20,
    this.total = 0,
    this.jalurMasuk = const [],
    this.caraBayar = const [],
    this.ruangan = const [],
    this.message,
  });

  final List<DoctorPatient> items;
  final int page;
  final int limit;
  final int total;

  /// Jalur masuk: Online (MJKN) / Offline (offsite).
  final List<NamedCount> jalurMasuk;
  final List<NamedCount> caraBayar;

  /// Ranap header: counts by roomname.
  final List<NamedCount> ruangan;
  final String? message;

  /// Alias for older call sites.
  List<NamedCount> get jalurDaftar => jalurMasuk;

  bool get hasMore => page * limit < total;
}

class AsesmenPulangData {
  const AsesmenPulangData({
    this.id = 0,
    this.hasResume = false,
    this.referenceNumber = '',
    this.pasienId = '',
    this.pasienName = '',
    this.paymentMethodName = '',
    this.poliklinikName = '',
    this.admissionDate = '',
    this.dokterName = '',
    this.pasienDateOfBirth = '',
    this.pasienAge = '',
    this.diagnosisMasuk = '',
    this.lastRoom = '',
    this.dateIn = '',
    this.dateOut = '',
    this.namaPjb = '',
    this.alasanRawat = '',
    this.pemeriksaanPenunjang = '',
    this.terapiSelamaRawat = '',
    this.perkembanganSetelahPerawatan = '',
    this.alergiObat = '',
    this.kondisiWaktuKeluar = '',
    this.pengobatanDilanjutkan = '',
    this.tanggalKontrol = '',
    this.diagnosisUtama = '',
    this.diagnosisSekunder = '',
    this.prosedur = '',
    this.ringkasanRiwayatPenyakit = '',
    this.hasilPemeriksaanFisik = '',
  });

  factory AsesmenPulangData.fromJson(Map<String, dynamic> json) {
    return AsesmenPulangData(
      id: json['id'] is num ? (json['id'] as num).toInt() : 0,
      hasResume: json['has_resume'] == true,
      referenceNumber: _text(json['referencenumber']),
      pasienId: _text(json['pasienid']),
      pasienName: _text(json['pasienname']),
      paymentMethodName: _text(json['paymentmethodname']),
      poliklinikName: _text(json['poliklinikname']),
      admissionDate: _text(json['admissionDate']),
      dokterName: _text(json['doktername']),
      pasienDateOfBirth: _text(json['pasiendateofbirth']),
      pasienAge: _text(json['pasienage']),
      diagnosisMasuk: _text(json['diagnosisMasuk']),
      lastRoom: _text(json['lastRoom']),
      dateIn: _text(json['dateIn']),
      dateOut: _text(json['dateOut']),
      namaPjb: _text(json['namaPjb']),
      alasanRawat: _text(json['alasanRawat']),
      pemeriksaanPenunjang: _text(json['pemeriksaanPenunjang']),
      terapiSelamaRawat: _text(json['terapiSelamaRawat']),
      perkembanganSetelahPerawatan: _text(json['perkembanganSetelahPerawatan']),
      alergiObat: _text(json['alergiObat']),
      kondisiWaktuKeluar: _text(json['kondisiWaktuKeluar']),
      pengobatanDilanjutkan: _text(json['pengobatanDilanjutkan']),
      tanggalKontrol: _text(json['tanggalKontrol']),
      diagnosisUtama: _text(json['diagnosisUtama']),
      diagnosisSekunder: _text(json['diagnosisSekunder']),
      prosedur: _text(json['prosedur']),
      ringkasanRiwayatPenyakit: _text(json['ringkasanRiwayatPenyakit']),
      hasilPemeriksaanFisik: _text(json['hasilPemeriksaanFisik']),
    );
  }

  final int id;
  final bool hasResume;
  final String referenceNumber;
  final String pasienId;
  final String pasienName;
  final String paymentMethodName;
  final String poliklinikName;
  final String admissionDate;
  final String dokterName;
  final String pasienDateOfBirth;
  final String pasienAge;
  final String diagnosisMasuk;
  final String lastRoom;
  final String dateIn;
  final String dateOut;
  final String namaPjb;
  final String alasanRawat;
  final String pemeriksaanPenunjang;
  final String terapiSelamaRawat;
  final String perkembanganSetelahPerawatan;
  final String alergiObat;
  final String kondisiWaktuKeluar;
  final String pengobatanDilanjutkan;
  final String tanggalKontrol;
  final String diagnosisUtama;
  final String diagnosisSekunder;
  final String prosedur;
  final String ringkasanRiwayatPenyakit;
  final String hasilPemeriksaanFisik;
}

class AsesmenPulangResult {
  const AsesmenPulangResult({this.data, this.message, this.success = false});

  final AsesmenPulangData? data;
  final String? message;
  final bool success;
}

class DoctorTbak {
  const DoctorTbak({
    this.pemberiAt = '',
    this.pemberi = '',
    this.penerimaAt = '',
    this.penerima = '',
  });

  factory DoctorTbak.fromJson(Map<String, dynamic>? json) {
    if (json == null) {
      return const DoctorTbak();
    }
    return DoctorTbak(
      pemberiAt: _text(json['pemberi_at']),
      pemberi: _text(json['pemberi']),
      penerimaAt: _text(json['penerima_at']),
      penerima: _text(json['penerima']),
    );
  }

  final String pemberiAt;
  final String pemberi;
  final String penerimaAt;
  final String penerima;

  bool get isEmpty =>
      pemberiAt.isEmpty &&
      pemberi.isEmpty &&
      penerimaAt.isEmpty &&
      penerima.isEmpty;
}

class DoctorRecord {
  const DoctorRecord({
    required this.id,
    required this.title,
    this.subtitle = '',
    this.at = '',
    this.body = '',
    this.meta = '',
    this.url = '',
    this.format = '',
    this.form = '',
    this.verified = false,
    this.verifikator = '',
    this.verifiedAt = '',
    this.tbak,
  });

  factory DoctorRecord.fromJson(Map<String, dynamic> json) {
    final tbakRaw = json['tbak'];
    return DoctorRecord(
      id: json['id'] is num ? (json['id'] as num).toInt() : 0,
      title: _text(json['title']),
      subtitle: _text(json['subtitle']),
      at: _text(json['at']),
      body: _text(json['body']),
      meta: _text(json['meta']),
      url: _text(json['url']),
      format: _text(json['format']),
      form: _text(json['form']),
      verified: json['verified'] == true,
      verifikator: _text(json['verifikator']),
      verifiedAt: _text(json['verified_at']),
      tbak: tbakRaw is Map<String, dynamic>
          ? DoctorTbak.fromJson(tbakRaw)
          : tbakRaw is Map
          ? DoctorTbak.fromJson(Map<String, dynamic>.from(tbakRaw))
          : null,
    );
  }

  final int id;
  final String title;
  final String subtitle;
  final String at;
  final String body;
  final String meta;
  final String url;
  final String format;
  final String form;
  final bool verified;
  final String verifikator;
  final String verifiedAt;
  final DoctorTbak? tbak;

  bool get isImage => format == 'image';
  bool get isPdf => format == 'pdf';
}

class DoctorRecordLoad {
  const DoctorRecordLoad({this.items = const [], this.kind = '', this.message});

  final List<DoctorRecord> items;
  final String kind;
  final String? message;
}

class HistoriLine {
  const HistoriLine({
    required this.text,
    this.at = '',
    this.critical = false,
    this.received = false,
    this.hasOrder = false,
    this.order = '',
    this.detailId = '',
  });

  factory HistoriLine.fromJson(Map<String, dynamic> json) {
    return HistoriLine(
      text: _text(json['text']),
      at: _text(json['at']),
      critical: json['critical'] == true,
      received: json['received'] == true,
      hasOrder: json['has_order'] == true,
      order: _text(json['order']),
      detailId: _text(json['detail_id']),
    );
  }

  final String text;
  final String at;
  final bool critical;
  final bool received;
  final bool hasOrder;
  final String order;
  final String detailId;
}

class HasilRadData {
  const HasilRadData({
    this.id = '',
    this.expertise = '',
    this.images = const [],
    this.ready = false,
    this.message = '',
  });

  factory HasilRadData.fromJson(Map<String, dynamic> json) {
    return HasilRadData(
      id: _text(json['id']),
      expertise: _text(json['expertise']),
      images: [
        if (json['images'] is List)
          for (final item in json['images'] as List)
            if (item is String && item.trim().isNotEmpty) item.trim(),
      ],
      ready: json['ready'] == true,
      message: _text(json['message']),
    );
  }

  final String id;
  final String expertise;
  final List<String> images;
  final bool ready;
  final String message;
}

class HasilRadLoad {
  const HasilRadLoad({this.data, this.message});

  final HasilRadData? data;
  final String? message;
}

class HistoriVisit {
  const HistoriVisit({
    required this.at,
    required this.room,
    required this.doctor,
    required this.types,
    required this.reference,
    this.diagnosa = const [],
    this.resep = const [],
    this.tindakan = const [],
    this.operasi = const [],
    this.radiologi = const [],
    this.patologiKlinik = const [],
    this.patologiAnatomi = const [],
  });

  factory HistoriVisit.fromJson(Map<String, dynamic> json) {
    List<HistoriLine> lines(Object? raw) => [
      if (raw is List)
        for (final item in raw)
          if (item is Map<String, dynamic>)
            HistoriLine.fromJson(item)
          else if (item is Map)
            HistoriLine.fromJson(Map<String, dynamic>.from(item)),
    ];
    return HistoriVisit(
      at: _text(json['at']),
      room: _text(json['room']),
      doctor: _text(json['doctor']),
      types: _text(json['types']),
      reference: _text(json['referencenumber']),
      diagnosa: lines(json['diagnosa']),
      resep: lines(json['resep']),
      tindakan: lines(json['tindakan']),
      operasi: lines(json['operasi']),
      radiologi: lines(json['radiologi']),
      patologiKlinik: lines(json['patologi_klinik']),
      patologiAnatomi: lines(json['patologi_anatomi']),
    );
  }

  final String at;
  final String room;
  final String doctor;
  final String types;
  final String reference;
  final List<HistoriLine> diagnosa;
  final List<HistoriLine> resep;
  final List<HistoriLine> tindakan;
  final List<HistoriLine> operasi;
  final List<HistoriLine> radiologi;
  final List<HistoriLine> patologiKlinik;
  final List<HistoriLine> patologiAnatomi;
}

class HasilLpkRow {
  const HasilLpkRow({
    required this.name,
    this.flag = '',
    this.unit = '',
    this.normal = '',
    this.hasil = '',
    this.critical = false,
  });

  factory HasilLpkRow.fromJson(Map<String, dynamic> json) {
    return HasilLpkRow(
      name: _text(json['name']),
      flag: _text(json['flag']),
      unit: _text(json['unit']),
      normal: _text(json['normal']),
      hasil: _text(json['hasil']),
      critical: json['critical'] == true,
    );
  }

  final String name;
  final String flag;
  final String unit;
  final String normal;
  final String hasil;
  final bool critical;
}

class HasilLpkLoad {
  const HasilLpkLoad({this.items = const [], this.order = '', this.message});

  final List<HasilLpkRow> items;
  final String order;
  final String? message;
}

class ClipAvailability {
  const ClipAvailability({
    this.radiologi = false,
    this.labPk = false,
    this.labMik = false,
    this.patologiAnatomi = false,
    this.endoskopi = false,
    this.message,
  });

  factory ClipAvailability.fromJson(Map<String, dynamic> json) {
    return ClipAvailability(
      radiologi: json['radiologi'] == true,
      labPk: json['lab_pk'] == true,
      labMik: json['lab_mik'] == true,
      patologiAnatomi: json['patologi_anatomi'] == true,
      endoskopi: json['endoskopi'] == true,
    );
  }

  final bool radiologi;
  final bool labPk;
  final bool labMik;
  final bool patologiAnatomi;
  final bool endoskopi;
  final String? message;

  bool get any =>
      radiologi || labPk || labMik || patologiAnatomi || endoskopi;
}

class ClipRadItem {
  const ClipRadItem({
    required this.id,
    this.at = '',
    this.room = '',
    this.doctor = '',
    this.name = '',
    this.expertise = '',
  });

  factory ClipRadItem.fromJson(Map<String, dynamic> json) {
    return ClipRadItem(
      id: json['id'] is num ? (json['id'] as num).toInt() : 0,
      at: _text(json['at']),
      room: _text(json['room']),
      doctor: _text(json['dokter']),
      name: _text(json['name']),
      expertise: _text(json['expertise']),
    );
  }

  final int id;
  final String at;
  final String room;
  final String doctor;
  final String name;
  final String expertise;

  /// Website appends strip_tags(expertise) when checked.
  String get clipText => expertise.trim();
}

class ClipRadLoad {
  const ClipRadLoad({this.items = const [], this.message});

  final List<ClipRadItem> items;
  final String? message;
}

class ClipLpkResult {
  const ClipLpkResult({
    required this.id,
    this.name = '',
    this.flag = '',
    this.unit = '',
    this.normal = '',
    this.hasil = '',
    this.clip = '',
  });

  factory ClipLpkResult.fromJson(Map<String, dynamic> json) {
    return ClipLpkResult(
      id: json['id'] is num ? (json['id'] as num).toInt() : 0,
      name: _text(json['name']),
      flag: _text(json['flag']),
      unit: _text(json['unit']),
      normal: _text(json['normal']),
      hasil: _text(json['hasil']),
      clip: _text(json['clip']),
    );
  }

  final int id;
  final String name;
  final String flag;
  final String unit;
  final String normal;
  final String hasil;
  final String clip;

  String get clipText =>
      clip.trim().isNotEmpty ? clip.trim() : '$flag=$hasil $unit'.trim();
}

class ClipLpkOrder {
  const ClipLpkOrder({
    this.journal = '',
    this.at = '',
    this.room = '',
    this.doctor = '',
    this.results = const [],
  });

  factory ClipLpkOrder.fromJson(Map<String, dynamic> json) {
    final raw = json['results'];
    return ClipLpkOrder(
      journal: _text(json['journalnumber']),
      at: _text(json['at']),
      room: _text(json['room']),
      doctor: _text(json['dokter']),
      results: [
        if (raw is List)
          for (final item in raw)
            if (item is Map<String, dynamic>)
              ClipLpkResult.fromJson(item)
            else if (item is Map)
              ClipLpkResult.fromJson(Map<String, dynamic>.from(item)),
      ],
    );
  }

  final String journal;
  final String at;
  final String room;
  final String doctor;
  final List<ClipLpkResult> results;
}

class ClipLpkLoad {
  const ClipLpkLoad({this.items = const [], this.message});

  final List<ClipLpkOrder> items;
  final String? message;
}

class ClipTextItem {
  const ClipTextItem({required this.id, this.at = '', this.text = ''});

  factory ClipTextItem.fromJson(Map<String, dynamic> json) {
    return ClipTextItem(
      id: json['id'] is num ? (json['id'] as num).toInt() : 0,
      at: _text(json['at']),
      text: _text(json['text']),
    );
  }

  final int id;
  final String at;
  final String text;
}

class ClipTextLoad {
  const ClipTextLoad({this.items = const [], this.message});

  final List<ClipTextItem> items;
  final String? message;
}

class ClipFarmakologisLine {
  const ClipFarmakologisLine({
    required this.id,
    this.name = '',
    this.clip = '',
  });

  factory ClipFarmakologisLine.fromJson(Map<String, dynamic> json) {
    return ClipFarmakologisLine(
      id: json['id'] is num ? (json['id'] as num).toInt() : 0,
      name: _text(json['name']),
      clip: _text(json['clip']),
    );
  }

  final int id;
  final String name;
  final String clip;
}

class ClipFarmakologisOrder {
  const ClipFarmakologisOrder({
    this.journal = '',
    this.at = '',
    this.room = '',
    this.doctor = '',
    this.lines = const [],
  });

  factory ClipFarmakologisOrder.fromJson(Map<String, dynamic> json) {
    final raw = json['lines'];
    return ClipFarmakologisOrder(
      journal: _text(json['journalnumber']),
      at: _text(json['at']),
      room: _text(json['room']),
      doctor: _text(json['dokter']),
      lines: [
        if (raw is List)
          for (final item in raw)
            if (item is Map<String, dynamic>)
              ClipFarmakologisLine.fromJson(item)
            else if (item is Map)
              ClipFarmakologisLine.fromJson(Map<String, dynamic>.from(item)),
      ],
    );
  }

  final String journal;
  final String at;
  final String room;
  final String doctor;
  final List<ClipFarmakologisLine> lines;
}

class ClipFarmakologisLoad {
  const ClipFarmakologisLoad({this.items = const [], this.message});

  final List<ClipFarmakologisOrder> items;
  final String? message;
}

class TindakanSession {
  const TindakanSession({
    this.journalNumber = '',
    this.referenceNumber = '',
    this.pasienId = '',
    this.pasienName = '',
    this.paymentMethod = '',
    this.paymentMethodName = '',
    this.poliklinik = '',
    this.poliklinikName = '',
    this.room = '',
    this.roomName = '',
    this.classroom = '',
    this.classroomName = '',
    this.dokter = '',
    this.dokterName = '',
    this.smf = '',
    this.smfName = '',
    this.area = '',
    this.message,
  });

  factory TindakanSession.fromJson(Map<String, dynamic> json) {
    return TindakanSession(
      journalNumber: _text(json['journalnumber']),
      referenceNumber: _text(json['referencenumber']),
      pasienId: _text(json['pasienid']),
      pasienName: _text(json['pasienname']),
      paymentMethod: _text(json['paymentmethod']),
      paymentMethodName: _text(json['paymentmethodname']),
      poliklinik: _text(json['poliklinik']),
      poliklinikName: _text(json['poliklinikname']),
      room: _text(json['room']),
      roomName: _text(json['roomname']),
      classroom: _text(json['classroom']),
      classroomName: _text(json['classroomname']),
      dokter: _text(json['dokter']),
      dokterName: _text(json['doktername']),
      smf: _text(json['smf']),
      smfName: _text(json['smfname']),
      area: _text(json['area']),
    );
  }

  final String journalNumber;
  final String referenceNumber;
  final String pasienId;
  final String pasienName;
  final String paymentMethod;
  final String paymentMethodName;
  final String poliklinik;
  final String poliklinikName;
  final String room;
  final String roomName;
  final String classroom;
  final String classroomName;
  final String dokter;
  final String dokterName;
  final String smf;
  final String smfName;
  final String area;
  final String? message;
}

class TindakanSearchItem {
  const TindakanSearchItem({
    this.code = '',
    this.name = '',
    this.groupName = '',
    this.groups = '',
    this.category = '',
    this.price = 0,
    this.share1 = 0,
    this.share2 = 0,
  });

  factory TindakanSearchItem.fromJson(Map<String, dynamic> json) {
    return TindakanSearchItem(
      code: _text(json['code']),
      name: _text(json['name']),
      groupName: _text(json['groupname']),
      groups: _text(json['groups']),
      category: _text(json['category']),
      price: json['price'] is num ? (json['price'] as num).toDouble() : 0,
      share1: json['share1'] is num ? (json['share1'] as num).toDouble() : 0,
      share2: json['share2'] is num ? (json['share2'] as num).toDouble() : 0,
    );
  }

  final String code;
  final String name;
  final String groupName;
  final String groups;
  final String category;
  final double price;
  final double share1;
  final double share2;
}

class TindakanLineItem {
  const TindakanLineItem({
    required this.id,
    this.name = '',
    this.qty = 0,
    this.price = 0,
    this.dokterName = '',
    this.at = '',
  });

  factory TindakanLineItem.fromJson(Map<String, dynamic> json) {
    return TindakanLineItem(
      id: json['id'] is num ? (json['id'] as num).toInt() : 0,
      name: _text(json['name']),
      qty: json['qty'] is num ? (json['qty'] as num).toDouble() : 0,
      price: json['price'] is num ? (json['price'] as num).toDouble() : 0,
      dokterName: _text(json['doktername']),
      at: _text(json['at']),
    );
  }

  final int id;
  final String name;
  final double qty;
  final double price;
  final String dokterName;
  final String at;
}

class EresepSession {
  const EresepSession({
    this.journalNumber = '',
    this.referenceNumber = '',
    this.pasienId = '',
    this.pasienName = '',
    this.paymentMethod = '',
    this.paymentMethodName = '',
    this.poliklinik = '',
    this.poliklinikName = '',
    this.dokter = '',
    this.dokterName = '',
    this.locationCode = '',
    this.locationName = '',
    this.area = '',
    this.status = 'pending',
    this.message,
  });

  factory EresepSession.fromJson(Map<String, dynamic> json) {
    return EresepSession(
      journalNumber: _text(json['journalnumber']),
      referenceNumber: _text(json['referencenumber']),
      pasienId: _text(json['pasienid']),
      pasienName: _text(json['pasienname']),
      paymentMethod: _text(json['paymentmethod']),
      paymentMethodName: _text(json['paymentmethodname']),
      poliklinik: _text(json['poliklinik']),
      poliklinikName: _text(json['poliklinikname']),
      dokter: _text(json['dokter']),
      dokterName: _text(json['doktername']),
      locationCode: _text(json['locationcode']),
      locationName: _text(json['locationname']),
      area: _text(json['area']),
      status: _text(json['status']).isEmpty ? 'pending' : _text(json['status']),
    );
  }

  final String journalNumber;
  final String referenceNumber;
  final String pasienId;
  final String pasienName;
  final String paymentMethod;
  final String paymentMethodName;
  final String poliklinik;
  final String poliklinikName;
  final String dokter;
  final String dokterName;
  final String locationCode;
  final String locationName;
  final String area;
  final String status;
  final String? message;

  bool get canEdit =>
      status.trim().toLowerCase().isEmpty ||
      status.trim().toLowerCase() == 'pending';
}

class ObatSearchItem {
  const ObatSearchItem({
    this.code = '',
    this.name = '',
    this.salesPrice = 0,
    this.uom = '',
    this.balance = 0,
    this.batchNumber = '',
    this.expiredDate = '',
  });

  factory ObatSearchItem.fromJson(Map<String, dynamic> json) {
    return ObatSearchItem(
      code: _text(json['code']),
      name: _text(json['name']),
      salesPrice: json['salesprice'] is num
          ? (json['salesprice'] as num).toDouble()
          : 0,
      uom: _text(json['uom']),
      balance: json['balance'] is num ? (json['balance'] as num).toDouble() : 0,
      batchNumber: _text(json['batchnumber']),
      expiredDate: _text(json['expireddate']),
    );
  }

  final String code;
  final String name;
  final double salesPrice;
  final String uom;
  final double balance;
  final String batchNumber;
  final String expiredDate;
}

class EresepLineItem {
  const EresepLineItem({
    required this.id,
    this.code = '',
    this.name = '',
    this.qty = 0,
    this.signa = '',
    this.uom = '',
    this.caraPakai = '',
    this.price = 0,
    this.batchNumber = '',
    this.expiredDate = '',
    this.at = '',
    this.status = 'pending',
  });

  factory EresepLineItem.fromJson(Map<String, dynamic> json) {
    return EresepLineItem(
      id: json['id'] is num ? (json['id'] as num).toInt() : 0,
      code: _text(json['code']),
      name: _text(json['name']),
      qty: json['qty'] is num ? (json['qty'] as num).toDouble() : 0,
      signa: _text(json['signa']),
      uom: _text(json['uom']),
      caraPakai: _text(json['carapakai']),
      price: json['price'] is num ? (json['price'] as num).toDouble() : 0,
      batchNumber: _text(json['batchnumber']),
      expiredDate: _text(json['expireddate']),
      at: _text(json['at']),
      status: _text(json['status']).isEmpty ? 'pending' : _text(json['status']),
    );
  }

  final int id;
  final String code;
  final String name;
  final double qty;
  final String signa;
  final String uom;
  final String caraPakai;
  final double price;
  final String batchNumber;
  final String expiredDate;
  final String at;
  final String status;

  /// Matches website: edit/delete only when header status is pending.
  bool get canEdit =>
      status.trim().toLowerCase().isEmpty ||
      status.trim().toLowerCase() == 'pending';
}

class RemunerasiLine {
  const RemunerasiLine({required this.label, this.bruto = 0});

  factory RemunerasiLine.fromJson(Map<String, dynamic> json) {
    return RemunerasiLine(
      label: _text(json['label']),
      bruto: _money(json['bruto']),
    );
  }

  final String label;
  final double bruto;
}

class RemunerasiCategory {
  const RemunerasiCategory({
    required this.name,
    this.amount = 0,
    this.note = '',
  });

  factory RemunerasiCategory.fromJson(Map<String, dynamic> json) {
    return RemunerasiCategory(
      name: _text(json['name']),
      amount: _money(json['amount']),
      note: _text(json['note']),
    );
  }

  final String name;
  final double amount;
  final String note;
}

class RemunerasiData {
  const RemunerasiData({
    this.month = '',
    this.year = 0,
    this.name = '',
    this.lokasi = '',
    this.paramedis = false,
    this.totalScore = 0,
    this.pajakPct = 0,
    this.lines = const [],
    this.bruto = 0,
    this.pajak = 0,
    this.netto = 0,
    this.categories = const [],
    this.jasaTotal = 0,
    this.available = false,
    this.message = '',
    this.note = '',
  });

  factory RemunerasiData.fromJson(Map<String, dynamic> json) {
    return RemunerasiData(
      month: _text(json['month']),
      year: _count(json['year']),
      name: _text(json['name']),
      lokasi: _text(json['lokasi']),
      paramedis: json['paramedis'] == true,
      totalScore: _count(json['total_score']),
      pajakPct: _money(json['pajak_pct']),
      lines: [
        if (json['lines'] is List)
          for (final item in json['lines'] as List)
            if (item is Map<String, dynamic>)
              RemunerasiLine.fromJson(item)
            else if (item is Map)
              RemunerasiLine.fromJson(Map<String, dynamic>.from(item)),
      ],
      bruto: _money(json['bruto']),
      pajak: _money(json['pajak']),
      netto: _money(json['netto']),
      categories: [
        if (json['categories'] is List)
          for (final item in json['categories'] as List)
            if (item is Map<String, dynamic>)
              RemunerasiCategory.fromJson(item)
            else if (item is Map)
              RemunerasiCategory.fromJson(Map<String, dynamic>.from(item)),
      ],
      jasaTotal: _money(json['jasa_total']),
      available: json['available'] == true,
      message: _text(json['message']),
      note: _text(json['note']),
    );
  }

  final String month;
  final int year;
  final String name;
  final String lokasi;
  final bool paramedis;
  final int totalScore;
  final double pajakPct;
  final List<RemunerasiLine> lines;
  final double bruto;
  final double pajak;
  final double netto;
  final List<RemunerasiCategory> categories;
  final double jasaTotal;
  final bool available;
  final String message;
  final String note;
}

class RemunerasiLoad {
  const RemunerasiLoad({this.data, this.message});

  final RemunerasiData? data;
  final String? message;
}

class RemunerasiPeriodsLoad {
  const RemunerasiPeriodsLoad({
    this.months = const [],
    this.years = const [],
    this.message,
  });

  final List<String> months;
  final List<int> years;
  final String? message;
}

class HistoriPelayananLoad {
  const HistoriPelayananLoad({
    this.items = const [],
    this.pasienId = '',
    this.message,
  });

  final List<HistoriVisit> items;
  final String pasienId;
  final String? message;
}

class HomeScreen {
  const HomeScreen({
    required this.level,
    required this.role,
    required this.kind,
    required this.firstname,
    required this.lastname,
    required this.email,
    required this.locationName,
    required this.locationCode,
    this.foto = '',
    required this.modules,
    required this.menu,
    this.patients,
  });

  factory HomeScreen.fromJson(Map<String, dynamic> json) {
    PatientCounts? patients;
    final raw = json['patients'];
    if (raw is Map<String, dynamic>) {
      patients = PatientCounts.fromJson(raw);
    } else if (raw is Map) {
      patients = PatientCounts.fromJson(Map<String, dynamic>.from(raw));
    }
    return HomeScreen(
      level: json['level'] is num ? (json['level'] as num).toInt() : -1,
      role: _text(json['role']),
      kind: _text(json['kind']),
      firstname: _text(json['firstname']),
      lastname: _personName(json['lastname']),
      email: _text(json['email']),
      locationName: _text(json['locationname']),
      locationCode: _text(json['locationcode']),
      foto: _text(json['foto']),
      modules: _entries(json['modules']),
      menu: _entries(json['menu']),
      patients: patients,
    );
  }

  final int level;
  final String role;
  final String kind;
  final String firstname;
  final String lastname;
  final String email;
  final String locationName;
  final String locationCode;
  final String foto;
  final List<HomeEntry> modules;
  final List<HomeEntry> menu;
  final PatientCounts? patients;

  String get fullName {
    final name = '$firstname $lastname'.trim();
    return name.isEmpty ? email : name;
  }

  bool get isDoctorDashboard => kind == 'dpjp';

  bool get isDoctorAccount =>
      isDoctorDashboard ||
      level == 0 ||
      level == 109 ||
      level == 110 ||
      level == 555;
}

class HomeLoad {
  const HomeLoad({this.home, this.message});

  final HomeScreen? home;
  final String? message;
}

List<HomeEntry> _entries(Object? value) {
  if (value is! List) {
    return const [];
  }
  return [
    for (final item in value)
      if (item is Map<String, dynamic>)
        HomeEntry.fromJson(item)
      else if (item is Map)
        HomeEntry.fromJson(Map<String, dynamic>.from(item)),
  ];
}

class LoginOutcome {
  const LoginOutcome({
    required this.success,
    required this.message,
    this.token,
    this.user,
    this.retryAfter,
    this.rateLimited = false,
    this.wrongCredentials = false,
    this.unreachable = false,
    this.credentialLock = false,
  });

  final bool success;
  final String message;
  final String? token;
  final StaffProfile? user;

  /// Present when the API asks the user to wait (Retry-After / terkunci).
  final Duration? retryAfter;

  /// HTTP 429 or API `terkunci` (IP flood or credential lock).
  final bool rateLimited;

  /// True only for HTTP 401 wrong email/password — counts toward client lockout.
  final bool wrongCredentials;

  /// Timeout / socket / unreachable host — must not count toward lockout.
  final bool unreachable;

  /// Server locked this email after failed passwords (`kunci: login`).
  final bool credentialLock;
}

class ProfileLoad {
  const ProfileLoad({this.profile, this.message});

  final StaffProfile? profile;
  final String? message;
}

class PhotoUpload {
  const PhotoUpload({this.foto, this.message});

  final String? foto;
  final String? message;
}

class HistoryEntry {
  const HistoryEntry({
    required this.at,
    required this.locationName,
    required this.ip,
    this.menu = '',
    this.activity = '',
  });

  factory HistoryEntry.fromJson(Map<String, dynamic> json) {
    return HistoryEntry(
      at: _text(json['at']),
      locationName: _text(json['locationname']),
      ip: _text(json['ip']),
      menu: _text(json['menu']),
      activity: _text(json['activity']),
    );
  }

  final String at;
  final String locationName;
  final String ip;
  final String menu;
  final String activity;
}

class HistoryLoad {
  const HistoryLoad({this.items = const [], this.message});

  final List<HistoryEntry> items;
  final String? message;
}

class PasswordChange {
  const PasswordChange({required this.success, required this.message});

  final bool success;
  final String message;
}

class AuthApi {
  /// Pass [client] in tests. Production/debug uses [createApiHttpClient].
  AuthApi({http.Client? client, String? baseUrl})
    : _client = client ?? createApiHttpClient(),
      baseUrl = baseUrl ?? apiBaseUrl();

  final http.Client _client;
  final String baseUrl;

  Future<LoginOutcome> login({
    required String username,
    required String password,
  }) async {
    try {
      final response = await _client
          .post(
            apiUri(baseUrl, '/login'),
            headers: const {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'username': username, 'password': password}),
          )
          .timeout(apiRequestTimeout);

      Object? decoded;
      try {
        decoded = jsonDecode(response.body);
      } on Object {
        decoded = null;
      }
      final message = _messageOf(
        decoded,
        (response.statusCode == 0
            ? 'Could not reach the server'
            : 'Login failed'),
      );
      final success = response.statusCode == 200 && _isSuccess(decoded);
      final data = _mapData(decoded);
      final userJson = data?['user'];
      final token = data != null && data['token'] is String
          ? data['token'] as String
          : null;
      final retryAfter = _loginRetryAfter(response, decoded);
      final terkunci = _lockField(decoded, 'terkunci') == true;
      final rateLimited = response.statusCode == 429 || terkunci;
      final kunci = _text(_lockField(decoded, 'kunci')).toLowerCase();
      // Credential lock from LoginGuard; IP flood limiter uses kunci=rate.
      final credentialLock =
          rateLimited &&
          (kunci == 'login' ||
              (kunci.isEmpty &&
                  message.toLowerCase().contains('percobaan gagal')));
      final wrongCredentials = response.statusCode == 401;

      return LoginOutcome(
        success: success,
        message: message,
        token: token,
        user: _profileFrom(userJson),
        retryAfter: retryAfter,
        rateLimited: rateLimited,
        wrongCredentials: wrongCredentials,
        credentialLock: credentialLock,
      );
    } on TimeoutException {
      return const LoginOutcome(
        success: false,
        message: 'Could not reach the server',
        unreachable: true,
      );
    } on http.ClientException {
      return const LoginOutcome(
        success: false,
        message: 'Could not reach the server',
        unreachable: true,
      );
    } on Object {
      return const LoginOutcome(
        success: false,
        message: 'Could not reach the server',
        unreachable: true,
      );
    }
  }

  Future<ProfileLoad> currentUser(String token) async {
    try {
      final response = await _client
          .get(
            apiUri(baseUrl, '/me'),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(apiRequestTimeout);

      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || !_isSuccess(decoded)) {
        final message = _messageOf(decoded, 'Could not load profile');
        return ProfileLoad(message: message);
      }

      return ProfileLoad(profile: _profileFrom(_mapData(decoded)));
    } on TimeoutException {
      return const ProfileLoad(message: 'Could not reach the server');
    } on Object {
      return const ProfileLoad(message: 'Could not reach the server');
    }
  }

  Future<HomeLoad> home(String token) async {
    try {
      final response = await _client
          .get(
            apiUri(baseUrl, '/home'),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(apiRequestTimeout);

      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || !_isSuccess(decoded)) {
        final message = _messageOf(decoded, 'Could not load the dashboard');
        return HomeLoad(message: message);
      }
      final data = _mapData(decoded) ?? const <String, dynamic>{};

      final json = data;
      return HomeLoad(home: HomeScreen.fromJson(json));
    } on TimeoutException {
      return const HomeLoad(message: 'Could not reach the server');
    } on Object {
      return const HomeLoad(message: 'Could not reach the server');
    }
  }

  Future<PhotoUpload> uploadPhoto(
    String token,
    List<int> bytes,
    String filename,
  ) async {
    final request = http.MultipartRequest('POST', apiUri(baseUrl, '/me/foto'));
    request.headers['Authorization'] = 'Bearer $token';
    request.files.add(
      http.MultipartFile.fromBytes('file', bytes, filename: filename),
    );
    try {
      final streamed = await _client.send(request).timeout(apiRequestTimeout);
      final response = await http.Response.fromStream(streamed);
      final decoded = jsonDecode(response.body);
      final foto = _mapData(decoded)?['foto'];
      if (response.statusCode == 200 &&
          _isSuccess(decoded) &&
          foto is String &&
          foto.isNotEmpty) {
        return PhotoUpload(foto: foto);
      }
      final message = _messageOf(decoded, 'Foto gagal diupload');
      return PhotoUpload(message: message);
    } on TimeoutException {
      return const PhotoUpload(message: 'Could not reach the server');
    } on Object {
      return const PhotoUpload(message: 'Could not reach the server');
    }
  }

  Future<PasswordChange> requestPasswordReset({required String email}) async {
    try {
      final response = await _client
          .post(
            apiUri(baseUrl, '/forgot-password'),
            headers: const {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'email': email}),
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      final message = _messageOf(decoded, 'Reset email gagal dikirim');
      final success = response.statusCode == 200 && _isSuccess(decoded);
      return PasswordChange(success: success, message: message);
    } on TimeoutException {
      return const PasswordChange(
        success: false,
        message: 'Could not reach the server',
      );
    } on Object {
      return const PasswordChange(
        success: false,
        message: 'Could not reach the server',
      );
    }
  }

  Future<PasswordChange> sendHelp({
    String? token,
    required String name,
    required String email,
    required String message,
  }) async {
    try {
      final headers = <String, String>{
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      };
      final response = await _client
          .post(
            apiUri(baseUrl, '/help'),
            headers: headers,
            body: jsonEncode({
              'name': name,
              'email': email,
              'message': message,
            }),
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      final text = _messageOf(decoded, 'Pesan gagal dikirim');
      final success = response.statusCode == 200 && _isSuccess(decoded);
      return PasswordChange(success: success, message: text);
    } on TimeoutException {
      return const PasswordChange(
        success: false,
        message: 'Could not reach the server',
      );
    } on Object {
      return const PasswordChange(
        success: false,
        message: 'Could not reach the server',
      );
    }
  }

  Future<PasswordChange> resetPassword({
    required String token,
    required String password,
    required String passwordConfirm,
  }) async {
    try {
      final response = await _client
          .post(
            apiUri(baseUrl, '/reset-password'),
            headers: const {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'token': token,
              'password': password,
              'password_confirm': passwordConfirm,
            }),
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      final message = _messageOf(decoded, 'Password gagal diubah');
      final success = response.statusCode == 200 && _isSuccess(decoded);
      return PasswordChange(success: success, message: message);
    } on TimeoutException {
      return const PasswordChange(
        success: false,
        message: 'Could not reach the server',
      );
    } on Object {
      return const PasswordChange(
        success: false,
        message: 'Could not reach the server',
      );
    }
  }

  Future<PasswordChange> updateProfile(
    String token, {
    required String firstname,
    required String lastname,
    required String password,
    required String passwordConfirm,
  }) async {
    try {
      final response = await _client
          .post(
            apiUri(baseUrl, '/me/profile'),
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'firstname': firstname,
              'lastname': lastname,
              'password': password,
              'password_confirm': passwordConfirm,
            }),
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      final message = _messageOf(decoded, 'Data gagal diubah');
      final success = response.statusCode == 200 && _isSuccess(decoded);
      return PasswordChange(success: success, message: message);
    } on TimeoutException {
      return const PasswordChange(
        success: false,
        message: 'Could not reach the server',
      );
    } on Object {
      return const PasswordChange(
        success: false,
        message: 'Could not reach the server',
      );
    }
  }

  Future<List<String>> doctorRooms(String token) async {
    try {
      final response = await _client
          .get(
            apiUri(baseUrl, '/doctor/rooms'),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || !_isSuccess(decoded)) {
        return const [];
      }
      final data = _mapData(decoded) ?? const <String, dynamic>{};
      final raw = data['items'];
      if (raw is! List) {
        return const [];
      }
      return [
        for (final item in raw)
          if (item is String && item.trim().isNotEmpty) item.trim(),
      ];
    } on Object {
      return const [];
    }
  }

  Future<DoctorPatientLoad> doctorPatients(
    String token,
    String area, {
    int page = 1,
    int limit = 20,
    String norm = '',
    String patientName = '',
    String dateFrom = '',
    String dateTo = '',
    String ruangan = '',
  }) async {
    try {
      final query = <String, String>{
        'area': area,
        'page': '$page',
        'limit': '$limit',
        if (norm.trim().isNotEmpty) 'norm': norm.trim(),
        if (patientName.trim().isNotEmpty) 'patientname': patientName.trim(),
        if (dateFrom.trim().isNotEmpty) 'date_from': dateFrom.trim(),
        if (dateTo.trim().isNotEmpty) 'date_to': dateTo.trim(),
        if (ruangan.trim().isNotEmpty) 'ruangan': ruangan.trim(),
      };
      final response = await _client
          .get(
            apiUri(baseUrl, '/doctor/patients', query),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || !_isSuccess(decoded)) {
        final message = _messageOf(decoded, 'Pasien gagal dimuat');
        return DoctorPatientLoad(message: message);
      }
      final data = _mapData(decoded) ?? const <String, dynamic>{};
      final raw = data['items'];
      final items = <DoctorPatient>[
        if (raw is List)
          for (final item in raw)
            if (item is Map<String, dynamic>)
              DoctorPatient.fromJson(item)
            else if (item is Map)
              DoctorPatient.fromJson(Map<String, dynamic>.from(item)),
      ];
      List<NamedCount> parseCounts(dynamic raw) {
        if (raw is! List) {
          return const [];
        }
        return [
          for (final item in raw)
            if (item is Map<String, dynamic>)
              NamedCount.fromJson(item)
            else if (item is Map)
              NamedCount.fromJson(Map<String, dynamic>.from(item)),
        ];
      }

      final jalurMasuk = parseCounts(data['jalur_masuk']);
      return DoctorPatientLoad(
        items: items,
        page: _count(data['page']).clamp(1, 999999),
        limit: _count(data['limit']).clamp(1, 100),
        total: _count(data['total']),
        jalurMasuk: jalurMasuk.isNotEmpty
            ? jalurMasuk
            : parseCounts(data['jalur_daftar']),
        caraBayar: parseCounts(data['cara_bayar']),
        ruangan: parseCounts(data['ruangan']),
      );
    } on TimeoutException {
      return const DoctorPatientLoad(message: 'Could not reach the server');
    } on Object {
      return const DoctorPatientLoad(message: 'Could not reach the server');
    }
  }

  Future<DoctorPatientLoad> missingAsesmenPulang(
    String token, {
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final response = await _client
          .get(
            apiUri(baseUrl, '/doctor/pulang-missing-asesmen', {
              'page': '$page',
              'limit': '$limit',
            }),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || !_isSuccess(decoded)) {
        final message = _messageOf(decoded, 'Notifikasi gagal dimuat');
        return DoctorPatientLoad(message: message);
      }
      final data = _mapData(decoded) ?? const <String, dynamic>{};
      final raw = data['items'];
      final items = <DoctorPatient>[
        if (raw is List)
          for (final item in raw)
            if (item is Map<String, dynamic>)
              DoctorPatient.fromJson(item)
            else if (item is Map)
              DoctorPatient.fromJson(Map<String, dynamic>.from(item)),
      ];
      return DoctorPatientLoad(
        items: items,
        page: _count(data['page']).clamp(1, 999999),
        limit: _count(data['limit']).clamp(1, 100),
        total: _count(data['total']),
      );
    } on TimeoutException {
      return const DoctorPatientLoad(message: 'Could not reach the server');
    } on Object {
      return const DoctorPatientLoad(message: 'Could not reach the server');
    }
  }

  Future<AsesmenPulangResult> getAsesmenPulang(
    String token, {
    required String referenceNumber,
  }) async {
    try {
      final response = await _client
          .get(
            apiUri(baseUrl, '/doctor/asesmen-pulang').replace(
              queryParameters: {'referencenumber': referenceNumber.trim()},
            ),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || !_isSuccess(decoded)) {
        final message = _messageOf(decoded, 'Asesmen pulang gagal dimuat');
        return AsesmenPulangResult(message: message);
      }
      final data = _mapData(decoded) ?? const <String, dynamic>{};
      final map = data;
      return AsesmenPulangResult(
        success: true,
        data: AsesmenPulangData.fromJson(map),
      );
    } on TimeoutException {
      return const AsesmenPulangResult(message: 'Could not reach the server');
    } on Object {
      return const AsesmenPulangResult(message: 'Could not reach the server');
    }
  }

  Future<AsesmenPulangResult> saveAsesmenPulang(
    String token,
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await _client
          .post(
            apiUri(baseUrl, '/doctor/asesmen-pulang'),
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode(body),
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || !_isSuccess(decoded)) {
        final message = _messageOf(decoded, 'Asesmen pulang gagal disimpan');
        return AsesmenPulangResult(message: message);
      }
      final payload = _mapData(decoded);
      // Accept both `data: {...}` and a legacy nested `data: {data: {...}}`.
      final raw = payload?['data'] ?? payload;
      AsesmenPulangData? data;
      if (raw is Map<String, dynamic>) {
        data = AsesmenPulangData.fromJson(raw);
      } else if (raw is Map) {
        data = AsesmenPulangData.fromJson(Map<String, dynamic>.from(raw));
      }
      return AsesmenPulangResult(
        success: true,
        message: _messageOf(decoded),
        data: data,
      );
    } on TimeoutException {
      return const AsesmenPulangResult(message: 'Could not reach the server');
    } on Object {
      return const AsesmenPulangResult(message: 'Could not reach the server');
    }
  }

  Future<HasilRadLoad> hasilRad(String token, {required String id}) async {
    try {
      final response = await _client
          .get(
            apiUri(
              baseUrl,
              '/doctor/hasil-rad',
            ).replace(queryParameters: {'id': id.trim()}),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || !_isSuccess(decoded)) {
        final message = _messageOf(decoded, 'Hasil radiologi gagal dimuat');
        return HasilRadLoad(message: message);
      }
      final data = _mapData(decoded) ?? const <String, dynamic>{};
      return HasilRadLoad(data: HasilRadData.fromJson(data));
    } on TimeoutException {
      return const HasilRadLoad(message: 'Could not reach the server');
    } on Object {
      return const HasilRadLoad(message: 'Could not reach the server');
    }
  }

  Future<HasilLpkLoad> hasilLpk(String token, {required String order}) async {
    try {
      final response = await _client
          .get(
            apiUri(
              baseUrl,
              '/doctor/hasil-lpk',
            ).replace(queryParameters: {'order': order.trim()}),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || !_isSuccess(decoded)) {
        final message = _messageOf(decoded, 'Hasil laboratorium gagal dimuat');
        return HasilLpkLoad(message: message);
      }
      final data = _mapData(decoded) ?? const <String, dynamic>{};
      final raw = data['items'];
      final items = <HasilLpkRow>[
        if (raw is List)
          for (final item in raw)
            if (item is Map<String, dynamic>)
              HasilLpkRow.fromJson(item)
            else if (item is Map)
              HasilLpkRow.fromJson(Map<String, dynamic>.from(item)),
      ];
      return HasilLpkLoad(items: items, order: _text(data['order']));
    } on TimeoutException {
      return const HasilLpkLoad(message: 'Could not reach the server');
    } on Object {
      return const HasilLpkLoad(message: 'Could not reach the server');
    }
  }

  Future<RemunerasiPeriodsLoad> remunerasiPeriods(String token) async {
    try {
      final response = await _client
          .get(
            apiUri(baseUrl, '/doctor/remunerasi/periods'),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || !_isSuccess(decoded)) {
        final message = _messageOf(decoded, 'Periode remunerasi gagal dimuat');
        return RemunerasiPeriodsLoad(message: message);
      }
      final data = _mapData(decoded) ?? const <String, dynamic>{};
      final months = <String>[
        if (data['months'] is List)
          for (final item in data['months'] as List)
            if (item is String && item.trim().isNotEmpty) item.trim(),
      ];
      final years = <int>[
        if (data['years'] is List)
          for (final item in data['years'] as List)
            if (item is num) item.toInt(),
      ];
      return RemunerasiPeriodsLoad(months: months, years: years);
    } on TimeoutException {
      return const RemunerasiPeriodsLoad(message: 'Could not reach the server');
    } on Object {
      return const RemunerasiPeriodsLoad(message: 'Could not reach the server');
    }
  }

  Future<RemunerasiLoad> doctorRemunerasi(
    String token, {
    required String bulan,
    required int tahun,
  }) async {
    try {
      final response = await _client
          .get(
            apiUri(baseUrl, '/doctor/remunerasi', {
              'bulan': bulan.trim(),
              'tahun': '$tahun',
            }),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || !_isSuccess(decoded)) {
        final message = _messageOf(decoded, 'Remunerasi gagal dimuat');
        return RemunerasiLoad(message: message);
      }
      final data = _mapData(decoded) ?? const <String, dynamic>{};
      return RemunerasiLoad(data: RemunerasiData.fromJson(data));
    } on TimeoutException {
      return const RemunerasiLoad(message: 'Could not reach the server');
    } on Object {
      return const RemunerasiLoad(message: 'Could not reach the server');
    }
  }

  Future<HistoriPelayananLoad> historiPelayanan(
    String token, {
    required String patientId,
  }) async {
    try {
      final response = await _client
          .get(
            apiUri(
              baseUrl,
              '/doctor/histori-pelayanan',
            ).replace(queryParameters: {'pasienid': patientId.trim()}),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || !_isSuccess(decoded)) {
        final message = _messageOf(decoded, 'Histori pelayanan gagal dimuat');
        return HistoriPelayananLoad(message: message);
      }
      final data = _mapData(decoded) ?? const <String, dynamic>{};
      final raw = data['items'];
      final items = <HistoriVisit>[
        if (raw is List)
          for (final item in raw)
            if (item is Map<String, dynamic>)
              HistoriVisit.fromJson(item)
            else if (item is Map)
              HistoriVisit.fromJson(Map<String, dynamic>.from(item)),
      ];
      return HistoriPelayananLoad(
        items: items,
        pasienId: _text(data['pasienid']),
      );
    } on TimeoutException {
      return const HistoriPelayananLoad(message: 'Could not reach the server');
    } on Object {
      return const HistoriPelayananLoad(message: 'Could not reach the server');
    }
  }

  Future<DoctorRecordLoad> doctorRecords(
    String token, {
    required String kind,
    String patientId = '',
    String journal = '',
    int katarak = 0,
  }) async {
    try {
      final query = <String, String>{
        'kind': kind,
        if (patientId.trim().isNotEmpty) 'pasienid': patientId.trim(),
        if (journal.trim().isNotEmpty) 'journal': journal.trim(),
        if (kind == 'operasi') 'katarak': '$katarak',
      };
      final response = await _client
          .get(
            apiUri(baseUrl, '/doctor/records', query),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || !_isSuccess(decoded)) {
        final message = _messageOf(decoded, 'Data gagal dimuat');
        return DoctorRecordLoad(message: message);
      }
      final data = _mapData(decoded) ?? const <String, dynamic>{};
      final raw = data['items'];
      final items = <DoctorRecord>[
        if (raw is List)
          for (final item in raw)
            if (item is Map<String, dynamic>)
              DoctorRecord.fromJson(item)
            else if (item is Map)
              DoctorRecord.fromJson(Map<String, dynamic>.from(item)),
      ];
      return DoctorRecordLoad(items: items, kind: _text(data['kind']));
    } on TimeoutException {
      return const DoctorRecordLoad(message: 'Could not reach the server');
    } on Object {
      return const DoctorRecordLoad(message: 'Could not reach the server');
    }
  }

  Future<({List<String> items, String defaultPenerima, String? message})>
  tbakStaff(String token) async {
    try {
      final response = await _client
          .get(
            apiUri(baseUrl, '/doctor/tbak/staff'),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || !_isSuccess(decoded)) {
        final message = _messageOf(decoded, 'Daftar staf gagal dimuat');
        return (items: const <String>[], defaultPenerima: '', message: message);
      }
      final data = _mapData(decoded) ?? const <String, dynamic>{};
      final raw = data['items'];
      final items = <String>[
        if (raw is List)
          for (final item in raw)
            if (item is String && item.trim().isNotEmpty) item.trim(),
      ];
      return (
        items: items,
        defaultPenerima: _text(data['default_penerima']),
        message: null,
      );
    } on TimeoutException {
      return (
        items: const <String>[],
        defaultPenerima: '',
        message: 'Could not reach the server',
      );
    } on Exception {
      return (
        items: const <String>[],
        defaultPenerima: '',
        message: 'Could not reach the server',
      );
    }
  }

  Future<({bool success, String message})> storeTbak(
    String token, {
    required int idCppt,
    required String tanggalJamPemberi,
    required String pemberi,
    required String tanggalJamPenerima,
    required String penerima,
  }) async {
    try {
      final response = await _client
          .post(
            apiUri(baseUrl, '/doctor/cppt/tbak'),
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'id_cppt': idCppt,
              'tanggal_jam_pemberi_instruksi': tanggalJamPemberi,
              'pemberi_instruksi': pemberi,
              'tanggal_jam_penerima_instruksi': tanggalJamPenerima,
              'penerima_instruksi': penerima,
            }),
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || !_isSuccess(decoded)) {
        final message = _messageOf(decoded, 'Gagal simpan TBAK');
        return (success: false, message: message);
      }
      return (
        success: true,
        message: _messageOf(decoded, 'Berhasil simpan data'),
      );
    } on TimeoutException {
      return (success: false, message: 'Could not reach the server');
    } on Exception {
      return (success: false, message: 'Could not reach the server');
    }
  }

  Future<({bool success, String message})> verifyCppt(
    String token, {
    required int id,
  }) {
    return _cpptVerifikasi(
      token,
      path: '/doctor/cppt/verifikasi',
      id: id,
      fallbackError: 'Gagal Verifikasi !',
      fallbackSuccess: 'Verifikasi Selesai',
    );
  }

  Future<({bool success, String message})> unverifyCppt(
    String token, {
    required int id,
  }) {
    return _cpptVerifikasi(
      token,
      path: '/doctor/cppt/batal-verifikasi',
      id: id,
      fallbackError: 'Gagal batalkan verifikasi',
      fallbackSuccess: 'Verifikasi dibatalkan',
    );
  }

  Future<({bool success, String message})> _cpptVerifikasi(
    String token, {
    required String path,
    required int id,
    required String fallbackError,
    required String fallbackSuccess,
  }) async {
    try {
      final response = await _client
          .post(
            apiUri(baseUrl, path),
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'id': id}),
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || !_isSuccess(decoded)) {
        final message = _messageOf(decoded, fallbackError);
        return (success: false, message: message);
      }
      return (success: true, message: _messageOf(decoded, fallbackSuccess));
    } on TimeoutException {
      return (success: false, message: 'Could not reach the server');
    } on Exception {
      return (success: false, message: 'Could not reach the server');
    }
  }

  Future<ClipAvailability> clipAvailability(
    String token, {
    required String referenceNumber,
  }) async {
    try {
      final uri = apiUri(
        baseUrl,
        '/doctor/clip/availability',
      ).replace(queryParameters: {'referencenumber': referenceNumber});
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || !_isSuccess(decoded)) {
        final message = _messageOf(decoded, 'Cek data penunjang gagal');
        return ClipAvailability(message: message);
      }
      final data = _mapData(decoded) ?? const <String, dynamic>{};
      return ClipAvailability.fromJson(data);
    } on TimeoutException {
      return const ClipAvailability(message: 'Could not reach the server');
    } on Exception {
      return const ClipAvailability(message: 'Could not reach the server');
    }
  }

  Future<ClipRadLoad> clipRadiologi(
    String token, {
    required String referenceNumber,
  }) {
    return _clipRad(
      token,
      path: '/doctor/clip/radiologi',
      referenceNumber: referenceNumber,
      fallbackError: 'Data radiologi gagal dimuat',
    );
  }

  Future<ClipLpkLoad> clipLabPk(
    String token, {
    required String referenceNumber,
  }) {
    return _clipLab(
      token,
      path: '/doctor/clip/lab-pk',
      referenceNumber: referenceNumber,
      fallbackError: 'Data Lab PK gagal dimuat',
    );
  }

  Future<ClipLpkLoad> clipLabMik(
    String token, {
    required String referenceNumber,
  }) {
    return _clipLab(
      token,
      path: '/doctor/clip/lab-mik',
      referenceNumber: referenceNumber,
      fallbackError: 'Data Lab Mikrobiologi gagal dimuat',
    );
  }

  Future<ClipRadLoad> clipPatologiAnatomi(
    String token, {
    required String referenceNumber,
  }) {
    return _clipRad(
      token,
      path: '/doctor/clip/patologi-anatomi',
      referenceNumber: referenceNumber,
      fallbackError: 'Data Patologi Anatomi gagal dimuat',
    );
  }

  Future<ClipRadLoad> clipEndoskopi(
    String token, {
    required String referenceNumber,
  }) {
    return _clipRad(
      token,
      path: '/doctor/clip/endoskopi',
      referenceNumber: referenceNumber,
      fallbackError: 'Data endoskopi gagal dimuat',
    );
  }

  Future<ClipRadLoad> _clipRad(
    String token, {
    required String path,
    required String referenceNumber,
    required String fallbackError,
  }) async {
    try {
      final uri = apiUri(
        baseUrl,
        path,
      ).replace(queryParameters: {'referencenumber': referenceNumber});
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || !_isSuccess(decoded)) {
        return ClipRadLoad(message: _messageOf(decoded, fallbackError));
      }
      final data = _mapData(decoded) ?? const <String, dynamic>{};
      final raw = data['items'];
      final items = <ClipRadItem>[
        if (raw is List)
          for (final item in raw)
            if (item is Map<String, dynamic>)
              ClipRadItem.fromJson(item)
            else if (item is Map)
              ClipRadItem.fromJson(Map<String, dynamic>.from(item)),
      ];
      return ClipRadLoad(items: items);
    } on TimeoutException {
      return const ClipRadLoad(message: 'Could not reach the server');
    } on Exception {
      return const ClipRadLoad(message: 'Could not reach the server');
    }
  }

  Future<ClipTextLoad> clipRiwayatPenyakit(
    String token, {
    required String referenceNumber,
  }) {
    return _clipText(
      token,
      path: '/doctor/clip/riwayat-penyakit',
      query: {'referencenumber': referenceNumber},
      fallbackError: 'Data riwayat penyakit gagal dimuat',
    );
  }

  Future<ClipTextLoad> clipObjektif(
    String token, {
    required String referenceNumber,
  }) {
    return _clipText(
      token,
      path: '/doctor/clip/objektif',
      query: {'referencenumber': referenceNumber},
      fallbackError: 'Data objektif gagal dimuat',
    );
  }

  Future<ClipTextLoad> _clipText(
    String token, {
    required String path,
    required Map<String, String> query,
    required String fallbackError,
  }) async {
    try {
      final uri = apiUri(baseUrl, path).replace(queryParameters: query);
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || !_isSuccess(decoded)) {
        return ClipTextLoad(message: _messageOf(decoded, fallbackError));
      }
      final data = _mapData(decoded) ?? const <String, dynamic>{};
      final raw = data['items'];
      final items = <ClipTextItem>[
        if (raw is List)
          for (final item in raw)
            if (item is Map<String, dynamic>)
              ClipTextItem.fromJson(item)
            else if (item is Map)
              ClipTextItem.fromJson(Map<String, dynamic>.from(item)),
      ];
      return ClipTextLoad(items: items);
    } on TimeoutException {
      return const ClipTextLoad(message: 'Could not reach the server');
    } on Exception {
      return const ClipTextLoad(message: 'Could not reach the server');
    }
  }

  Future<ClipFarmakologisLoad> clipFarmakologis(
    String token, {
    required String pasienId,
  }) async {
    try {
      final uri = apiUri(baseUrl, '/doctor/clip/farmakologis').replace(
        queryParameters: {'pasienid': pasienId},
      );
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || !_isSuccess(decoded)) {
        return ClipFarmakologisLoad(
          message: _messageOf(decoded, 'Data resep gagal dimuat'),
        );
      }
      final data = _mapData(decoded) ?? const <String, dynamic>{};
      final raw = data['items'];
      final items = <ClipFarmakologisOrder>[
        if (raw is List)
          for (final item in raw)
            if (item is Map<String, dynamic>)
              ClipFarmakologisOrder.fromJson(item)
            else if (item is Map)
              ClipFarmakologisOrder.fromJson(Map<String, dynamic>.from(item)),
      ];
      return ClipFarmakologisLoad(items: items);
    } on TimeoutException {
      return const ClipFarmakologisLoad(message: 'Could not reach the server');
    } on Exception {
      return const ClipFarmakologisLoad(message: 'Could not reach the server');
    }
  }

  Future<ClipLpkLoad> _clipLab(
    String token, {
    required String path,
    required String referenceNumber,
    required String fallbackError,
  }) async {
    try {
      final uri = apiUri(baseUrl, path, {'referencenumber': referenceNumber});
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || !_isSuccess(decoded)) {
        final message = _messageOf(decoded, fallbackError);
        return ClipLpkLoad(message: message);
      }
      final data = _mapData(decoded) ?? const <String, dynamic>{};
      final raw = data['items'];
      final items = <ClipLpkOrder>[
        if (raw is List)
          for (final item in raw)
            if (item is Map<String, dynamic>)
              ClipLpkOrder.fromJson(item)
            else if (item is Map)
              ClipLpkOrder.fromJson(Map<String, dynamic>.from(item)),
      ];
      return ClipLpkLoad(items: items);
    } on TimeoutException {
      return const ClipLpkLoad(message: 'Could not reach the server');
    } on Exception {
      return const ClipLpkLoad(message: 'Could not reach the server');
    }
  }

  Future<TindakanSession> startTindakanSession(
    String token, {
    required String area,
    required String referenceNumber,
  }) async {
    try {
      final uri = apiUri(baseUrl, '/doctor/tindakan/session').replace(
        queryParameters: {'area': area, 'referencenumber': referenceNumber},
      );
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || !_isSuccess(decoded)) {
        final message = _messageOf(decoded, 'Gagal membuka form tindakan');
        return TindakanSession(message: message);
      }
      final data = _mapData(decoded) ?? const <String, dynamic>{};
      return TindakanSession.fromJson(data);
    } on TimeoutException {
      return const TindakanSession(message: 'Could not reach the server');
    } on Exception {
      return const TindakanSession(message: 'Could not reach the server');
    }
  }

  Future<List<TindakanSearchItem>> searchTindakan(
    String token, {
    required String area,
    required String query,
    String classroom = '',
  }) async {
    try {
      final uri = apiUri(baseUrl, '/doctor/tindakan/search').replace(
        queryParameters: {
          'area': area,
          'q': query,
          if (classroom.isNotEmpty) 'classroom': classroom,
        },
      );
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || !_isSuccess(decoded)) {
        return const [];
      }
      final data = _mapData(decoded) ?? const <String, dynamic>{};
      final raw = data['items'];
      return [
        if (raw is List)
          for (final item in raw)
            if (item is Map<String, dynamic>)
              TindakanSearchItem.fromJson(item)
            else if (item is Map)
              TindakanSearchItem.fromJson(Map<String, dynamic>.from(item)),
      ];
    } on Exception {
      return const [];
    }
  }

  Future<({bool success, String message})> storeTindakanDetail(
    String token, {
    required Map<String, dynamic> body,
  }) async {
    try {
      final response = await _client
          .post(
            apiUri(baseUrl, '/doctor/tindakan/detail'),
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode(body),
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || !_isSuccess(decoded)) {
        final message = _messageOf(decoded, 'Gagal simpan tindakan');
        return (success: false, message: message);
      }
      return (
        success: true,
        message: _messageOf(decoded, 'Detail Tindakan Berhasil Ditambahkan'),
      );
    } on TimeoutException {
      return (success: false, message: 'Could not reach the server');
    } on Exception {
      return (success: false, message: 'Could not reach the server');
    }
  }

  Future<List<TindakanLineItem>> listTindakan(
    String token, {
    required String area,
    required String referenceNumber,
  }) async {
    try {
      final uri = apiUri(baseUrl, '/doctor/tindakan').replace(
        queryParameters: {'area': area, 'referencenumber': referenceNumber},
      );
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || !_isSuccess(decoded)) {
        return const [];
      }
      final data = _mapData(decoded) ?? const <String, dynamic>{};
      final raw = data['items'];
      return [
        if (raw is List)
          for (final item in raw)
            if (item is Map<String, dynamic>)
              TindakanLineItem.fromJson(item)
            else if (item is Map)
              TindakanLineItem.fromJson(Map<String, dynamic>.from(item)),
      ];
    } on Exception {
      return const [];
    }
  }

  Future<EresepSession> startEresepSession(
    String token, {
    required String area,
    required String referenceNumber,
  }) async {
    try {
      final uri = apiUri(baseUrl, '/doctor/eresep/session').replace(
        queryParameters: {'area': area, 'referencenumber': referenceNumber},
      );
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || !_isSuccess(decoded)) {
        final message = _messageOf(decoded, 'Gagal membuka e-resep');
        return EresepSession(message: message);
      }
      final data = _mapData(decoded) ?? const <String, dynamic>{};
      return EresepSession.fromJson(data);
    } on TimeoutException {
      return const EresepSession(message: 'Could not reach the server');
    } on Exception {
      return const EresepSession(message: 'Could not reach the server');
    }
  }

  Future<List<ObatSearchItem>> searchObat(
    String token, {
    required String query,
    String locationCode = '',
  }) async {
    try {
      final uri = apiUri(baseUrl, '/doctor/eresep/obat').replace(
        queryParameters: {
          'q': query,
          if (locationCode.isNotEmpty) 'locationcode': locationCode,
        },
      );
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || !_isSuccess(decoded)) {
        return const [];
      }
      final data = _mapData(decoded) ?? const <String, dynamic>{};
      final raw = data['items'];
      return [
        if (raw is List)
          for (final item in raw)
            if (item is Map<String, dynamic>)
              ObatSearchItem.fromJson(item)
            else if (item is Map)
              ObatSearchItem.fromJson(Map<String, dynamic>.from(item)),
      ];
    } on Exception {
      return const [];
    }
  }

  Future<({bool success, String message})> storeEresepDetail(
    String token, {
    required Map<String, dynamic> body,
  }) async {
    try {
      final response = await _client
          .post(
            apiUri(baseUrl, '/doctor/eresep/detail'),
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode(body),
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || !_isSuccess(decoded)) {
        final message = _messageOf(decoded, 'Gagal simpan obat');
        return (success: false, message: message);
      }
      return (
        success: true,
        message: _messageOf(decoded, 'Detail obat telah disimpan'),
      );
    } on TimeoutException {
      return (success: false, message: 'Could not reach the server');
    } on Exception {
      return (success: false, message: 'Could not reach the server');
    }
  }

  Future<({bool success, String message})> updateEresepDetail(
    String token, {
    required Map<String, dynamic> body,
  }) async {
    try {
      final response = await _client
          .put(
            apiUri(baseUrl, '/doctor/eresep/detail'),
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode(body),
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || !_isSuccess(decoded)) {
        final message = _messageOf(decoded, 'Gagal ubah obat');
        return (success: false, message: message);
      }
      return (
        success: true,
        message: _messageOf(decoded, 'Detail obat telah diubah'),
      );
    } on TimeoutException {
      return (success: false, message: 'Could not reach the server');
    } on Exception {
      return (success: false, message: 'Could not reach the server');
    }
  }

  Future<({bool success, String message})> deleteEresepDetail(
    String token, {
    required int id,
  }) async {
    try {
      final response = await _client
          .delete(
            apiUri(baseUrl, '/doctor/eresep/detail/$id'),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || !_isSuccess(decoded)) {
        final message = _messageOf(decoded, 'Gagal hapus obat');
        return (success: false, message: message);
      }
      return (
        success: true,
        message: _messageOf(decoded, 'Detail obat telah dihapus'),
      );
    } on TimeoutException {
      return (success: false, message: 'Could not reach the server');
    } on Exception {
      return (success: false, message: 'Could not reach the server');
    }
  }

  Future<List<EresepLineItem>> listEresep(
    String token, {
    String journalNumber = '',
    String referenceNumber = '',
  }) async {
    try {
      final uri = apiUri(baseUrl, '/doctor/eresep').replace(
        queryParameters: {
          if (journalNumber.isNotEmpty) 'journalnumber': journalNumber,
          if (referenceNumber.isNotEmpty) 'referencenumber': referenceNumber,
        },
      );
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || !_isSuccess(decoded)) {
        return const [];
      }
      final data = _mapData(decoded) ?? const <String, dynamic>{};
      final raw = data['items'];
      return [
        if (raw is List)
          for (final item in raw)
            if (item is Map<String, dynamic>)
              EresepLineItem.fromJson(item)
            else if (item is Map)
              EresepLineItem.fromJson(Map<String, dynamic>.from(item)),
      ];
    } on Exception {
      return const [];
    }
  }

  Future<BedLoad> beds(String token) async {
    try {
      final response = await _client
          .get(
            apiUri(baseUrl, '/beds'),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || !_isSuccess(decoded)) {
        final message = _messageOf(decoded, 'Tempat tidur gagal dimuat');
        return BedLoad(message: message);
      }
      final data = _mapData(decoded) ?? const <String, dynamic>{};
      final raw = data['rooms'];
      final rooms = <BedRoom>[
        if (raw is List)
          for (final item in raw)
            if (item is Map<String, dynamic>)
              BedRoom.fromJson(item)
            else if (item is Map)
              BedRoom.fromJson(Map<String, dynamic>.from(item)),
      ];
      return BedLoad(rooms: rooms);
    } on TimeoutException {
      return const BedLoad(message: 'Could not reach the server');
    } on Object {
      return const BedLoad(message: 'Could not reach the server');
    }
  }

  Future<HistoryLoad> loginHistory(String token) {
    return _history(token, '/me/logins');
  }

  Future<HistoryLoad> activityHistory(String token) {
    return _history(token, '/me/activity');
  }

  Future<HistoryLoad> _history(String token, String path) async {
    try {
      final response = await _client
          .get(
            apiUri(baseUrl, path),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || !_isSuccess(decoded)) {
        final message = _messageOf(decoded, 'Could not load history');
        return HistoryLoad(message: message);
      }
      final data = _mapData(decoded) ?? const <String, dynamic>{};
      final raw = data['items'];
      final items = <HistoryEntry>[
        if (raw is List)
          for (final item in raw)
            if (item is Map<String, dynamic>)
              HistoryEntry.fromJson(item)
            else if (item is Map)
              HistoryEntry.fromJson(Map<String, dynamic>.from(item)),
      ];
      return HistoryLoad(items: items);
    } on TimeoutException {
      return const HistoryLoad(message: 'Could not reach the server');
    } on Object {
      return const HistoryLoad(message: 'Could not reach the server');
    }
  }

  Future<PasswordChange> changePassword(
    String token, {
    required String oldPassword,
    required String password,
    required String passwordConfirm,
  }) async {
    try {
      final response = await _client
          .post(
            apiUri(baseUrl, '/me/password'),
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'old_password': oldPassword,
              'password': password,
              'password_confirm': passwordConfirm,
            }),
          )
          .timeout(apiRequestTimeout);
      final decoded = jsonDecode(response.body);
      final message = _messageOf(decoded, 'Password gagal diubah');
      final success = response.statusCode == 200 && _isSuccess(decoded);
      return PasswordChange(success: success, message: message);
    } on TimeoutException {
      return const PasswordChange(
        success: false,
        message: 'Could not reach the server',
      );
    } on Object {
      return const PasswordChange(
        success: false,
        message: 'Could not reach the server',
      );
    }
  }

  Future<void> logout(String token) async {
    try {
      await _client
          .post(
            apiUri(baseUrl, '/logout'),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(apiRequestTimeout);
    } on Object {
      // Leaving the profile still ends the session on this device.
    }
  }
}

Duration? _loginRetryAfter(http.Response response, Object? decoded) {
  final seconds = _lockField(decoded, 'retry_after');
  if (seconds is num && seconds > 0) {
    return Duration(seconds: seconds.round());
  }
  final header = response.headers['retry-after'];
  final fromHeader = int.tryParse(header ?? '');
  if (fromHeader != null && fromHeader > 0) {
    return Duration(seconds: fromHeader);
  }
  return null;
}

StaffProfile? _profileFrom(Object? json) {
  if (json is Map<String, dynamic>) {
    return StaffProfile.fromJson(json);
  }
  if (json is Map) {
    return StaffProfile.fromJson(Map<String, dynamic>.from(json));
  }
  return null;
}
