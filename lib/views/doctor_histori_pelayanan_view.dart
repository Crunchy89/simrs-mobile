import 'package:flutter/material.dart';
import 'package:simrs_mobile/services/auth_api.dart';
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

  Future<void> _openHasilLpk(HistoriLine line) async {
    final order = line.order.trim();
    if (order.isEmpty) {
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return _HasilLpkSheet(
          token: widget.token,
          authApi: widget.authApi,
          order: order,
          title: line.text,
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
        backgroundColor: const Color(0xFFF3F5F7),
        body: SafeArea(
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
                    'No. RM ${widget.patientId} · hanya melihat data',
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
                    : RefreshIndicator(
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
                                  4,
                                  16,
                                  28,
                                ),
                                itemCount: _items.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 12),
                                itemBuilder: (context, index) {
                                  return _VisitCard(
                                    visit: _items[index],
                                    onOpenHasilLpk: _openHasilLpk,
                                  );
                                },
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

class _VisitCard extends StatelessWidget {
  const _VisitCard({
    required this.visit,
    required this.onOpenHasilLpk,
  });

  final HistoriVisit visit;
  final Future<void> Function(HistoriLine line) onOpenHasilLpk;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final sections = <(String, List<HistoriLine>, Color, bool)>[
      ('Diagnosa', visit.diagnosa, const Color(0xFF1565C0), false),
      ('Resep', visit.resep, const Color(0xFF2E7D32), false),
      ('Tindakan', visit.tindakan, const Color(0xFF6A1B9A), false),
      ('Operasi', visit.operasi, const Color(0xFFAD1457), false),
      ('Radiologi', visit.radiologi, const Color(0xFF00838F), false),
      ('Patologi Klinik', visit.patologiKlinik, const Color(0xFFC62828), true),
      ('Patologi Anatomi', visit.patologiAnatomi, const Color(0xFFEF6C00), false),
    ];

    return Material(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colorScheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.fromLTRB(16, 4, 12, 4),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          title: Text(
            visit.room.isEmpty ? 'Pelayanan' : visit.room,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          subtitle: Text(
            [
              if (visit.at.isNotEmpty) visit.at,
              if (visit.types.isNotEmpty) visit.types,
              if (visit.doctor.isNotEmpty) visit.doctor,
            ].join(' · '),
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          children: [
            for (final section in sections)
              if (section.$2.isNotEmpty) ...[
                const SizedBox(height: 10),
                _Section(
                  title: section.$1,
                  color: section.$3,
                  lines: section.$2,
                  openable: section.$4,
                  onOpen: section.$4 ? onOpenHasilLpk : null,
                ),
              ],
            if (sections.every((section) => section.$2.isEmpty))
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Tidak ada detail pelayanan pada kunjungan ini.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.color,
    required this.lines,
    this.openable = false,
    this.onOpen,
  });

  final String title;
  final Color color;
  final List<HistoriLine> lines;
  final bool openable;
  final Future<void> Function(HistoriLine line)? onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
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
        const SizedBox(height: 6),
        for (var i = 0; i < lines.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6, left: 2),
            child: InkWell(
              onTap: openable &&
                      onOpen != null &&
                      lines[i].order.trim().isNotEmpty
                  ? () => onOpen!(lines[i])
                  : null,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${i + 1}.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 6),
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
                                color: theme.colorScheme.onSurfaceVariant,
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
                    if (openable && lines[i].order.trim().isNotEmpty)
                      Icon(
                        Icons.visibility_outlined,
                        size: 18,
                        color: color,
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
                        const SizedBox(height: 2),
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
                                _HasilMeta(
                                  label: 'Hasil',
                                  value: row.hasil.isEmpty ? '—' : row.hasil,
                                  emphasize: true,
                                  color: accent,
                                ),
                                _HasilMeta(
                                  label: 'Flag',
                                  value: row.flag.isEmpty ? '—' : row.flag,
                                  color: accent,
                                ),
                                _HasilMeta(
                                  label: 'Satuan',
                                  value: row.unit.isEmpty ? '—' : row.unit,
                                ),
                                _HasilMeta(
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

class _HasilMeta extends StatelessWidget {
  const _HasilMeta({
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
