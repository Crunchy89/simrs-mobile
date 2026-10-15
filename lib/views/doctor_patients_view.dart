import 'package:flutter/material.dart';
import 'package:simrs_mobile/widgets/app_page_route.dart';
import 'package:flutter/services.dart';
import 'package:simrs_mobile/services/auth_api.dart';
import 'package:simrs_mobile/views/doctor_patient_detail_view.dart';
import 'package:simrs_mobile/widgets/app_page.dart';
import 'package:simrs_mobile/widgets/app_skeleton.dart';
import 'package:simrs_mobile/widgets/ios_back_button.dart';

class DoctorPatientsView extends StatefulWidget {
  const DoctorPatientsView({
    super.key,
    required this.token,
    required this.authApi,
    required this.area,
    required this.title,
  });

  final String token;
  final AuthApi authApi;
  final String area;
  final String title;

  @override
  State<DoctorPatientsView> createState() => _DoctorPatientsViewState();
}

class _DoctorPatientsViewState extends State<DoctorPatientsView> {
  final _scroll = ScrollController();
  final List<DoctorPatient> _items = [];
  List<NamedCount> _jalurDaftar = const [];
  List<NamedCount> _caraBayar = const [];
  String? _error;
  bool _loading = true;
  bool _loadingMore = false;
  int _page = 0;
  int _total = 0;
  bool _hasMore = true;

  String _norm = '';
  String _patientName = '';
  String _ruangan = '';
  List<String> _rooms = const [];
  DateTimeRange? _dateRange;

  static const _pageSize = 20;

  /// RME IGD/Rajal default to today. Ranap/Pulang load all (still paginated).
  bool get _defaultsToToday =>
      widget.area == 'igd' || widget.area == 'rajal';

  bool get _supportsRoomFilter => widget.area == 'pulang';

  DateTimeRange get _todayRange {
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day);
    return DateTimeRange(start: day, end: day);
  }

  @override
  void initState() {
    super.initState();
    if (_defaultsToToday) {
      _dateRange = _todayRange;
    }
    _scroll.addListener(_onScroll);
    if (_supportsRoomFilter) {
      _loadRooms();
    }
    _load(reset: true);
  }

  Future<void> _loadRooms() async {
    final rooms = await widget.authApi.doctorRooms(widget.token);
    if (!mounted) {
      return;
    }
    setState(() => _rooms = rooms);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  bool get _isTodayOnly {
    if (_dateRange == null) {
      return false;
    }
    final today = _todayRange;
    return _dateRange!.start == today.start && _dateRange!.end == today.end;
  }

  bool get _hasExtraFilter =>
      _norm.trim().isNotEmpty ||
      _patientName.trim().isNotEmpty ||
      _ruangan.trim().isNotEmpty ||
      (_dateRange != null && !_defaultsToToday) ||
      (_dateRange != null && _defaultsToToday && !_isTodayOnly) ||
      (_dateRange == null && _defaultsToToday);

  String get _dateFrom =>
      _dateRange == null ? '' : _fmt(_dateRange!.start);

  String get _dateTo => _dateRange == null ? '' : _fmt(_dateRange!.end);

  String _fmt(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

  void _resetFilters() {
    setState(() {
      _norm = '';
      _patientName = '';
      _ruangan = '';
      _dateRange = _defaultsToToday ? _todayRange : null;
    });
  }

  void _onScroll() {
    if (!_hasMore || _loadingMore || _loading) {
      return;
    }
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 200) {
      _load();
    }
  }

  Future<void> _load({bool reset = false}) async {
    if (reset) {
      setState(() {
        _loading = true;
        _error = null;
        _page = 0;
        _total = 0;
        _hasMore = true;
        _items.clear();
        _jalurDaftar = const [];
        _caraBayar = const [];
      });
    } else {
      if (!_hasMore || _loadingMore) {
        return;
      }
      setState(() => _loadingMore = true);
    }

    final nextPage = _page + 1;
    final result = await widget.authApi.doctorPatients(
      widget.token,
      widget.area,
      page: nextPage,
      limit: _pageSize,
      norm: _norm,
      patientName: _patientName,
      dateFrom: _dateFrom,
      dateTo: _dateTo,
      ruangan: _ruangan,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _loading = false;
      _loadingMore = false;
      if (result.message != null) {
        _error = result.message;
        return;
      }
      _error = null;
      _page = result.page;
      _total = result.total;
      _hasMore = result.hasMore;
      if (reset || _jalurDaftar.isEmpty) {
        _jalurDaftar = result.jalurDaftar;
        _caraBayar = result.caraBayar;
      }
      _items.addAll(result.items);
    });
  }

  Future<void> _openSearch() async {
    if (_supportsRoomFilter && _rooms.isEmpty) {
      await _loadRooms();
      if (!mounted) {
        return;
      }
    }

    final result = await showModalBottomSheet<_PatientFilterResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) {
        return _PatientFilterSheet(
          area: widget.area,
          supportsRoomFilter: _supportsRoomFilter,
          defaultsToToday: _defaultsToToday,
          todayRange: _todayRange,
          rooms: _rooms,
          initialNorm: _norm,
          initialPatientName: _patientName,
          initialRuangan: _ruangan,
          initialDateRange: _dateRange,
          formatDate: _fmt,
        );
      },
    );

    if (!mounted || result == null) {
      return;
    }

    setState(() {
      if (result.reset) {
        _norm = '';
        _patientName = '';
        _ruangan = '';
        _dateRange = _defaultsToToday ? _todayRange : null;
      } else {
        _norm = result.norm;
        _patientName = result.patientName;
        _ruangan = result.ruangan;
        _dateRange = result.dateRange;
      }
    });
    await _load(reset: true);
  }

  void _openDetail(DoctorPatient patient) {
    Navigator.of(context).push(
      AppPageRoute<void>(
        builder: (_) => DoctorPatientDetailView(
          token: widget.token,
          authApi: widget.authApi,
          patient: patient,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
        body: AppPage(
            child: Column(
              children: [
                SizedBox(
                  height: 48,
                  child: NavigationToolbar(
                    leading: const IosBackButton(),
                    middle: Text(
                      widget.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    trailing: IconButton(
                      key: const Key('doctor-patient-search'),
                      tooltip: 'Pencarian',
                      onPressed: _openSearch,
                      icon: Badge(
                        isLabelVisible: _hasExtraFilter,
                        smallSize: 8,
                        child: const Icon(Icons.search),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              () {
                                final scope = switch (widget.area) {
                                  'ranap' => _dateRange == null
                                      ? 'Pasien aktif (RAWAT)'
                                      : 'Filter tanggal masuk',
                                  'pulang' => _dateRange == null
                                      ? 'Semua pasien pulang'
                                      : 'Filter tanggal pulang',
                                  _ => _isTodayOnly
                                      ? 'Hari ini'
                                      : 'Filter tanggal',
                                };
                                return _hasExtraFilter
                                    ? '$scope · filter aktif · $_total'
                                    : '$scope · $_total pasien';
                              }(),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                          if (_hasExtraFilter)
                            TextButton(
                              onPressed: () {
                                _resetFilters();
                                _load(reset: true);
                              },
                              child: const Text('Reset filter'),
                            ),
                        ],
                      ),
                      if (_jalurDaftar.isNotEmpty || _caraBayar.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        if (_jalurDaftar.isNotEmpty) ...[
                          Text(
                            'Jalur daftar',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final item in _jalurDaftar)
                                _InfoPill('${item.name}: ${item.total}'),
                            ],
                          ),
                        ],
                        if (_caraBayar.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Cara bayar',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final item in _caraBayar)
                                _InfoPill('${item.name}: ${item.total}'),
                            ],
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
                Expanded(
                  child: FadeScroll(
                  child: _loading
                      ? const AppSkeletonList()
                      : _error != null && _items.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(_error!, textAlign: TextAlign.center),
                                const SizedBox(height: 16),
                                FilledButton(
                                  onPressed: () => _load(reset: true),
                                  child: const Text('Try again'),
                                ),
                              ],
                            ),
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: () => _load(reset: true),
                          child: _items.isEmpty
                              ? ListView(
                                  children: const [
                                    SizedBox(height: 80),
                                    Center(child: Text('Belum ada pasien.')),
                                  ],
                                )
                              : ListView.separated(
                                  controller: _scroll,
                                  padding: const EdgeInsets.fromLTRB(
                                    20,
                                    FadeScroll.edgePadding,
                                    20,
                                    FadeScroll.edgePadding + 8,
                                  ),
                                  itemCount: _items.length + (_hasMore ? 1 : 0),
                                  separatorBuilder: (context, index) =>
                                      const SizedBox(height: 12),
                                  itemBuilder: (context, index) {
                                    if (index >= _items.length) {
                                      return const Padding(
                                        padding: EdgeInsets.symmetric(
                                          vertical: 16,
                                        ),
                                        child: Center(
                                          child: CircularProgressIndicator(),
                                        ),
                                      );
                                    }
                                    final patient = _items[index];
                                    final name = patient.patientName.isEmpty
                                        ? 'Pasien'
                                        : patient.patientName;
                                    final parts = name
                                        .trim()
                                        .split(RegExp(r'\s+'))
                                        .where((p) => p.isNotEmpty)
                                        .toList();
                                    final initials = parts.isEmpty
                                        ? 'P'
                                        : parts.length == 1
                                        ? parts.first
                                              .substring(0, 1)
                                              .toUpperCase()
                                        : (parts.first.substring(0, 1) +
                                                  parts.last.substring(0, 1))
                                              .toUpperCase();
                                    return Material(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(16),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(16),
                                        onTap: () => _openDetail(patient),
                                        child: Container(
                                          padding: const EdgeInsets.all(14),
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              16,
                                            ),
                                            border: Border.all(
                                              color: colorScheme.outlineVariant
                                                  .withValues(alpha: 0.55),
                                            ),
                                          ),
                                          child: Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              CircleAvatar(
                                                radius: 22,
                                                backgroundColor: colorScheme
                                                    .primaryContainer,
                                                foregroundColor: colorScheme
                                                    .onPrimaryContainer,
                                                child: Text(
                                                  initials,
                                                  style: theme
                                                      .textTheme
                                                      .titleSmall
                                                      ?.copyWith(
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      name,
                                                      style: theme
                                                          .textTheme
                                                          .titleMedium
                                                          ?.copyWith(
                                                            fontWeight:
                                                                FontWeight.w700,
                                                          ),
                                                    ),
                                                    const SizedBox(height: 4),
                                                    Text(
                                                      [
                                                        if (patient
                                                            .patientId
                                                            .isNotEmpty)
                                                          'RM ${patient.patientId}',
                                                        if (patient
                                                            .place
                                                            .isNotEmpty)
                                                          patient.place,
                                                        if (patient
                                                            .gender
                                                            .isNotEmpty)
                                                          patient.gender,
                                                      ].join(' · '),
                                                      style: theme
                                                          .textTheme
                                                          .bodyMedium
                                                          ?.copyWith(
                                                            color: colorScheme
                                                                .onSurfaceVariant,
                                                          ),
                                                    ),
                                                    if (patient
                                                            .payment
                                                            .isNotEmpty ||
                                                        patient
                                                            .status
                                                            .isNotEmpty ||
                                                        patient
                                                            .at
                                                            .isNotEmpty ||
                                                        widget.area ==
                                                            'pulang') ...[
                                                      const SizedBox(height: 8),
                                                      Wrap(
                                                        spacing: 6,
                                                        runSpacing: 6,
                                                        children: [
                                                          if (widget.area ==
                                                              'pulang')
                                                            _InfoPill(
                                                              patient.hasResume
                                                                  ? 'Resume: ADA'
                                                                  : 'Resume: TIDAK ADA',
                                                              tone: patient
                                                                      .hasResume
                                                                  ? _PillTone
                                                                        .success
                                                                  : _PillTone
                                                                        .danger,
                                                            ),
                                                          if (patient
                                                              .status
                                                              .isNotEmpty)
                                                            _InfoPill(
                                                              patient.status,
                                                            ),
                                                          if (patient
                                                              .payment
                                                              .isNotEmpty)
                                                            _InfoPill(
                                                              patient.payment,
                                                            ),
                                                          if (patient
                                                              .at
                                                              .isNotEmpty)
                                                            _InfoPill(
                                                              patient.at,
                                                            ),
                                                        ],
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                              ),
                                              Icon(
                                                Icons.chevron_right,
                                                color: colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  },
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

enum _PillTone { neutral, success, danger }

class _InfoPill extends StatelessWidget {
  const _InfoPill(this.label, {this.tone = _PillTone.neutral});

  final String label;
  final _PillTone tone;

  @override
  Widget build(BuildContext context) {
    final bg = switch (tone) {
      _PillTone.success => const Color(0xFFE8F5E9),
      _PillTone.danger => const Color(0xFFFFEBEE),
      _PillTone.neutral => const Color(0xFFEEF2F6),
    };
    final fg = switch (tone) {
      _PillTone.success => const Color(0xFF2E7D32),
      _PillTone.danger => const Color(0xFFC62828),
      _PillTone.neutral => null,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: fg,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _PatientFilterResult {
  const _PatientFilterResult({
    required this.norm,
    required this.patientName,
    required this.ruangan,
    required this.dateRange,
    this.reset = false,
  });

  final String norm;
  final String patientName;
  final String ruangan;
  final DateTimeRange? dateRange;
  final bool reset;
}

class _PatientFilterSheet extends StatefulWidget {
  const _PatientFilterSheet({
    required this.area,
    required this.supportsRoomFilter,
    required this.defaultsToToday,
    required this.todayRange,
    required this.rooms,
    required this.initialNorm,
    required this.initialPatientName,
    required this.initialRuangan,
    required this.initialDateRange,
    required this.formatDate,
  });

  final String area;
  final bool supportsRoomFilter;
  final bool defaultsToToday;
  final DateTimeRange todayRange;
  final List<String> rooms;
  final String initialNorm;
  final String initialPatientName;
  final String initialRuangan;
  final DateTimeRange? initialDateRange;
  final String Function(DateTime value) formatDate;

  @override
  State<_PatientFilterSheet> createState() => _PatientFilterSheetState();
}

class _PatientFilterSheetState extends State<_PatientFilterSheet> {
  late final TextEditingController _normCtrl;
  late final TextEditingController _nameCtrl;
  late DateTimeRange? _range;
  late String _selectedRoom;

  @override
  void initState() {
    super.initState();
    _normCtrl = TextEditingController(text: widget.initialNorm);
    _nameCtrl = TextEditingController(text: widget.initialPatientName);
    _range = widget.initialDateRange;
    _selectedRoom = widget.initialRuangan;
  }

  @override
  void dispose() {
    _normCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final roomValue =
        _selectedRoom.isNotEmpty && widget.rooms.contains(_selectedRoom)
            ? _selectedRoom
            : null;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 8, 20, 20 + bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Pencarian Pasien',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            widget.supportsRoomFilter
                ? 'Filter RME: No. RM, nama, ruangan, tanggal pulang'
                : 'Filter RME: No. RM, nama, tanggal pelayanan',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('doctor-patient-norm'),
            controller: _normCtrl,
            decoration: const InputDecoration(
              labelText: 'No. Rekam Medis (NORM)',
              prefixIcon: Icon(Icons.badge_outlined),
            ),
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('doctor-patient-name'),
            controller: _nameCtrl,
            decoration: const InputDecoration(
              labelText: 'Nama Pasien',
              prefixIcon: Icon(Icons.person_outline),
            ),
            textInputAction: TextInputAction.done,
          ),
          if (widget.supportsRoomFilter) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String?>(
              key: ValueKey('doctor-patient-ruangan-$roomValue'),
              initialValue: roomValue,
              decoration: const InputDecoration(
                labelText: 'Ruangan',
                prefixIcon: Icon(Icons.meeting_room_outlined),
              ),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('Semua ruangan'),
                ),
                for (final room in widget.rooms)
                  DropdownMenuItem<String?>(
                    value: room,
                    child: Text(room),
                  ),
              ],
              onChanged: (value) {
                setState(() => _selectedRoom = value ?? '');
              },
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: OutlinedButton.icon(
              key: const Key('doctor-patient-date'),
              style: OutlinedButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () async {
                final now = DateTime.now();
                final picked = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(now.year - 5),
                  lastDate: DateTime(now.year + 1),
                  initialDateRange: _range ?? widget.todayRange,
                );
                if (picked != null) {
                  setState(() => _range = picked);
                }
              },
              icon: const Icon(Icons.calendar_month_outlined),
              label: Text(
                _range == null
                    ? switch (widget.area) {
                        'ranap' => 'Semua tanggal masuk',
                        'pulang' => 'Semua tanggal pulang',
                        _ => 'Pilih Tanggal Pelayanan',
                      }
                    : '${widget.formatDate(_range!.start)} — ${widget.formatDate(_range!.end)}',
              ),
            ),
          ),
          if (_range != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => setState(() {
                  _range = widget.defaultsToToday ? widget.todayRange : null;
                }),
                child: Text(
                  widget.defaultsToToday
                      ? 'Kembali ke hari ini'
                      : 'Hapus tanggal',
                ),
              ),
            ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 52,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () {
                      Navigator.pop(
                        context,
                        const _PatientFilterResult(
                          norm: '',
                          patientName: '',
                          ruangan: '',
                          dateRange: null,
                          reset: true,
                        ),
                      );
                    },
                    child: const Text('Reset'),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 52,
                  child: FilledButton(
                    key: const Key('doctor-patient-search-submit'),
                    style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () {
                      Navigator.pop(
                        context,
                        _PatientFilterResult(
                          norm: _normCtrl.text.trim(),
                          patientName: _nameCtrl.text.trim(),
                          ruangan: _selectedRoom.trim(),
                          dateRange: _range,
                        ),
                      );
                    },
                    child: const Text('Cari'),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
