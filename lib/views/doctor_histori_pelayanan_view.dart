import 'package:flutter/material.dart';
import 'package:simrs_mobile/services/auth_api.dart';
import 'package:simrs_mobile/widgets/app_page.dart';
import 'package:simrs_mobile/widgets/ios_back_button.dart';
import 'package:simrs_mobile/widgets/swipe_back_scope.dart';

class DoctorHistoriPelayananView extends StatefulWidget {
  const DoctorHistoriPelayananView({
    super.key,
    required this.token,
    required this.authApi,
    required this.patientId,
    this.patientName = '',
  });

  final String token;
  final AuthApi authApi;
  final String patientId;
  final String patientName;

  @override
  State<DoctorHistoriPelayananView> createState() =>
      _DoctorHistoriPelayananViewState();
}

class _DoctorHistoriPelayananViewState
    extends State<DoctorHistoriPelayananView> {
  List<HistoriVisit> _items = const [];
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await widget.authApi.historiPelayanan(
      widget.token,
      patientId: widget.patientId,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _loading = false;
      _items = result.items;
      _error = result.message;
    });
  }

  Future<void> _openVisit(HistoriVisit visit) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return _VisitDetailSheet(
          visit: visit,
          token: widget.token,
          authApi: widget.authApi,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final title = widget.patientName.isEmpty
        ? 'Histori Pelayanan'
        : widget.patientName;

    return SwipeBackScope(
      child: Scaffold(
        body: AppPage(
          child: Column(
            children: [
              SizedBox(
                height: 48,
                child: NavigationToolbar(
                  leading: const IosBackButton(),
                  middle: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'No. RM ${widget.patientId} · ketuk kunjungan untuk detail',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(_error!, textAlign: TextAlign.center),
                              const SizedBox(height: 16),
                              FilledButton(
                                onPressed: _load,
                                child: const Text('Try again'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : FadeScroll(
                        child: RefreshIndicator(
                          onRefresh: _load,
                          child: _items.isEmpty
                              ? ListView(
                                  children: const [
                                    SizedBox(height: 80),
                                    Center(child: Text('Belum ada histori.')),
                                  ],
                                )
                              : ListView.separated(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    FadeScroll.edgePadding,
                                    16,
                                    FadeScroll.edgePadding + 8,
                                  ),
                                  itemCount: _items.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(height: 10),
                                  itemBuilder: (context, index) {
                                    return _VisitMenuTile(
                                      visit: _items[index],
                                      onTap: () => _openVisit(_items[index]),
                                    );
                                  },
                                ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VisitMenuTile extends StatelessWidget {
  const _VisitMenuTile({required this.visit, required this.onTap});

  final HistoriVisit visit;
  final VoidCallback onTap;

  int get _sectionCount {
    var n = 0;
    if (visit.diagnosa.isNotEmpty) n++;
    if (visit.resep.isNotEmpty) n++;
    if (visit.tindakan.isNotEmpty) n++;
    if (visit.operasi.isNotEmpty) n++;
    if (visit.radiologi.isNotEmpty) n++;
    if (visit.patologiKlinik.isNotEmpty) n++;
    if (visit.patologiAnatomi.isNotEmpty) n++;
    return n;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: colorScheme.outlineVariant.withValues(alpha: 0.55),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.local_hospital_outlined,
                  color: colorScheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      visit.room.isEmpty ? 'Pelayanan' : visit.room,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (visit.at.isNotEmpty) visit.at,
                        if (visit.types.isNotEmpty) visit.types,
                        if (visit.doctor.isNotEmpty) visit.doctor,
                      ].join(' · '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (_sectionCount > 0) ...[
                      const SizedBox(height: 4),
                      Text(
                        '$_sectionCount kelompok data',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: colorScheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

class _VisitDetailSheet extends StatelessWidget {
  const _VisitDetailSheet({
    required this.visit,
    required this.token,
    required this.authApi,
  });

  final HistoriVisit visit;
  final String token;
  final AuthApi authApi;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final sections = <(String, List<HistoriLine>, Color, String)>[
      ('Diagnosa', visit.diagnosa, const Color(0xFF1565C0), 'diagnosa'),
      ('Resep', visit.resep, const Color(0xFF2E7D32), 'resep'),
      ('Tindakan', visit.tindakan, const Color(0xFF6A1B9A), 'tindakan'),
      ('Operasi', visit.operasi, const Color(0xFFAD1457), 'operasi'),
      ('Radiologi', visit.radiologi, const Color(0xFF00838F), 'radiologi'),
      (
        'Patologi Klinik',
        visit.patologiKlinik,
        const Color(0xFFC62828),
        'lpk',
      ),
      (
        'Patologi Anatomi',
        visit.patologiAnatomi,
        const Color(0xFFEF6C00),
        'lpa',
      ),
    ].where((s) => s.$2.isNotEmpty).toList();

    return SafeArea(
      top: false,
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.82,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 10),
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          visit.room.isEmpty ? 'Pelayanan' : visit.room,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          [
                            if (visit.at.isNotEmpty) visit.at,
                            if (visit.types.isNotEmpty) visit.types,
                          ].join(' · '),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: sections.isEmpty
                  ? const Center(
                      child: Text('Tidak ada detail pelayanan.'),
                    )
                  : ListView(
                      padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + bottom),
                      children: [
                        for (final section in sections) ...[
                          _SectionMenuCard(
                            title: section.$1,
                            color: section.$3,
                            lines: section.$2,
                            kind: section.$4,
                            token: token,
                            authApi: authApi,
                          ),
                          const SizedBox(height: 10),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionMenuCard extends StatelessWidget {
  const _SectionMenuCard({
    required this.title,
    required this.color,
    required this.lines,
    required this.kind,
    required this.token,
    required this.authApi,
  });

  final String title;
  final Color color;
  final List<HistoriLine> lines;
  final String kind;
  final String token;
  final AuthApi authApi;

  Future<void> _openLine(BuildContext context, HistoriLine line) async {
    if (kind == 'lpk' && line.order.trim().isNotEmpty) {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (_) => _HasilLpkSheet(
          token: token,
          authApi: authApi,
          order: line.order,
          title: line.text,
        ),
      );
      return;
    }
    if (kind == 'radiologi' && line.detailId.trim().isNotEmpty) {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (_) => _HasilRadSheet(
          token: token,
          authApi: authApi,
          detailId: line.detailId,
          title: line.text,
        ),
      );
    }
  }

  bool _canOpen(HistoriLine line) {
    if (kind == 'lpk') {
      return line.order.trim().isNotEmpty;
    }
    if (kind == 'radiologi') {
      return line.detailId.trim().isNotEmpty;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: const Color(0xFFF7F8FA),
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                title,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < lines.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: _canOpen(lines[i])
                        ? () => _openLine(context, lines[i])
                        : null,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 10, 8, 10),
                      child: Row(
                        children: [
                          Text(
                            '${i + 1}.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  lines[i].text,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: lines[i].critical
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: lines[i].critical
                                        ? const Color(0xFFB42318)
                                        : null,
                                  ),
                                ),
                                if (lines[i].at.isNotEmpty)
                                  Text(
                                    lines[i].at,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color:
                                          theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                if (lines[i].critical)
                                  Text(
                                    lines[i].hasOrder
                                        ? (lines[i].received
                                              ? 'Nilai kritis · sudah diterima'
                                              : 'Nilai kritis · belum diterima')
                                        : 'Nilai kritis',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: const Color(0xFFB42318),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (_canOpen(lines[i]))
                            Icon(Icons.visibility_outlined, size: 18, color: color)
                          else if (kind == 'radiologi')
                            Icon(
                              Icons.lock_outline,
                              size: 16,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                        ],
                      ),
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

class _HasilLpkSheet extends StatefulWidget {
  const _HasilLpkSheet({
    required this.token,
    required this.authApi,
    required this.order,
    required this.title,
  });

  final String token;
  final AuthApi authApi;
  final String order;
  final String title;

  @override
  State<_HasilLpkSheet> createState() => _HasilLpkSheetState();
}

class _HasilLpkSheetState extends State<_HasilLpkSheet> {
  bool _loading = true;
  String? _error;
  List<HasilLpkRow> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await widget.authApi.hasilLpk(
      widget.token,
      order: widget.order,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _loading = false;
      _items = result.items;
      _error = result.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final bottom = MediaQuery.paddingOf(context).bottom;

    return SafeArea(
      top: false,
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.78,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 10),
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Hasil Patologi Klinik',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          widget.title,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_error!, textAlign: TextAlign.center),
                            const SizedBox(height: 12),
                            FilledButton(
                              onPressed: _load,
                              child: const Text('Try again'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : _items.isEmpty
                  ? const Center(child: Text('Belum ada hasil laboratorium.'))
                  : ListView.separated(
                      padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + bottom),
                      itemCount: _items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final row = _items[index];
                        final accent = row.critical
                            ? const Color(0xFFB42318)
                            : colorScheme.onSurface;
                        return Material(
                          color: row.critical
                              ? const Color(0xFFFFF1F0)
                              : const Color(0xFFF7F8FA),
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${index + 1}. ${row.name}',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: accent,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                _Meta(
                                  label: 'Hasil',
                                  value: row.hasil.isEmpty ? '—' : row.hasil,
                                  emphasize: true,
                                  color: accent,
                                ),
                                _Meta(
                                  label: 'Flag',
                                  value: row.flag.isEmpty ? '—' : row.flag,
                                  color: accent,
                                ),
                                _Meta(
                                  label: 'Satuan',
                                  value: row.unit.isEmpty ? '—' : row.unit,
                                ),
                                _Meta(
                                  label: 'Nilai rujukan',
                                  value: row.normal.isEmpty ? '—' : row.normal,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HasilRadSheet extends StatefulWidget {
  const _HasilRadSheet({
    required this.token,
    required this.authApi,
    required this.detailId,
    required this.title,
  });

  final String token;
  final AuthApi authApi;
  final String detailId;
  final String title;

  @override
  State<_HasilRadSheet> createState() => _HasilRadSheetState();
}

class _HasilRadSheetState extends State<_HasilRadSheet> {
  bool _loading = true;
  String? _error;
  HasilRadData? _data;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _imageUrl(String path) {
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return path;
    }
    final base = widget.authApi.baseUrl.endsWith('/')
        ? widget.authApi.baseUrl.substring(0, widget.authApi.baseUrl.length - 1)
        : widget.authApi.baseUrl;
    return path.startsWith('/') ? '$base$path' : '$base/$path';
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await widget.authApi.hasilRad(
      widget.token,
      id: widget.detailId,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _loading = false;
      _data = result.data;
      _error = result.message ??
          (result.data?.ready == false ? result.data?.message : null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final data = _data;

    return SafeArea(
      top: false,
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.82,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 10),
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Radiologi Expertise',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          widget.title,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null && data?.ready != true
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_error!, textAlign: TextAlign.center),
                            const SizedBox(height: 12),
                            FilledButton(
                              onPressed: _load,
                              child: const Text('Try again'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView(
                      padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + bottom),
                      children: [
                        if ((data?.expertise ?? '').isNotEmpty)
                          Material(
                            color: const Color(0xFFF7F8FA),
                            borderRadius: BorderRadius.circular(12),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Text(
                                data!.expertise,
                                style: theme.textTheme.bodyMedium,
                              ),
                            ),
                          )
                        else
                          Text(
                            'Tidak ada teks expertise.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        if (data != null)
                          for (final image in data.images) ...[
                            const SizedBox(height: 12),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.network(
                                _imageUrl(image),
                                fit: BoxFit.contain,
                                headers: {
                                  'Authorization': 'Bearer ${widget.token}',
                                },
                                errorBuilder: (_, _, _) => Container(
                                  height: 120,
                                  alignment: Alignment.center,
                                  color: const Color(0xFFF7F8FA),
                                  child: const Text('Gambar gagal dimuat'),
                                ),
                              ),
                            ),
                          ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({
    required this.label,
    required this.value,
    this.emphasize = false,
    this.color,
  });

  final String label;
  final String value;
  final bool emphasize;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: emphasize ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
