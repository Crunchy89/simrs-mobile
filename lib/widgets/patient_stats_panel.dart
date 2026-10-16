import 'package:flutter/material.dart';
import 'package:simrs_mobile/services/auth_api.dart';

/// Compact expandable summary. Expand shows menus; tap opens a scrollable table.
class PatientStatsPanel extends StatefulWidget {
  const PatientStatsPanel({
    super.key,
    required this.total,
    this.subtitle,
    this.jalurMasuk = const [],
    List<NamedCount>? jalurDaftar,
    this.caraBayar = const [],
    this.ruangan = const [],
    this.initiallyExpanded = false,
  }) : jalurDaftar = jalurDaftar ?? jalurMasuk;

  final int total;
  final String? subtitle;

  /// Jalur masuk (Online / Offline).
  final List<NamedCount> jalurMasuk;

  /// Alias of [jalurMasuk] for older call sites.
  final List<NamedCount> jalurDaftar;
  final List<NamedCount> caraBayar;

  /// Ranap: jumlah pasien per ruangan.
  final List<NamedCount> ruangan;
  final bool initiallyExpanded;

  @override
  State<PatientStatsPanel> createState() => _PatientStatsPanelState();
}

class _PatientStatsPanelState extends State<PatientStatsPanel> {
  late bool _expanded = widget.initiallyExpanded;

  List<NamedCount> get _jalur =>
      widget.jalurMasuk.isNotEmpty ? widget.jalurMasuk : widget.jalurDaftar;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final menus = <_StatsMenu>[
      if (widget.ruangan.isNotEmpty)
        _StatsMenu(
          title: 'Ruangan',
          icon: Icons.meeting_room_outlined,
          items: widget.ruangan,
          columnLabel: 'Ruangan',
        ),
      if (_jalur.isNotEmpty)
        _StatsMenu(
          title: 'Jalur masuk',
          icon: Icons.login_rounded,
          items: _jalur,
          columnLabel: 'Jalur',
        ),
      if (widget.caraBayar.isNotEmpty)
        _StatsMenu(
          title: 'Cara bayar',
          icon: Icons.payments_outlined,
          items: widget.caraBayar,
          columnLabel: 'Cara bayar',
        ),
    ];
    final hasBreakdown = menus.isNotEmpty;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colorScheme.primary.withValues(alpha: 0.10),
            colorScheme.primaryContainer.withValues(alpha: 0.28),
            colorScheme.surface,
          ],
        ),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: hasBreakdown
                ? () => setState(() => _expanded = !_expanded)
                : null,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: colorScheme.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      Icons.groups_rounded,
                      color: colorScheme.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Jumlah pasien',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (widget.subtitle != null &&
                            widget.subtitle!.isNotEmpty)
                          Text(
                            widget.subtitle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        if (!_expanded && hasBreakdown)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              _collapsedHint(menus),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colorScheme.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Text(
                    '${widget.total}',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8,
                      color: colorScheme.primary,
                      height: 1,
                    ),
                  ),
                  if (hasBreakdown) ...[
                    const SizedBox(width: 4),
                    AnimatedRotation(
                      turns: _expanded ? 0.5 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: Icon(
                        Icons.expand_more_rounded,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            firstChild: const SizedBox.shrink(),
            secondChild: Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Divider(
                    height: 1,
                    color: colorScheme.outlineVariant.withValues(alpha: 0.5),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Lihat rincian',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (var i = 0; i < menus.length; i++) ...[
                    if (i > 0) const SizedBox(height: 8),
                    _StatsMenuTile(
                      menu: menus[i],
                      onTap: () => _openStatsTable(context, menus[i]),
                    ),
                  ],
                ],
              ),
            ),
            crossFadeState: _expanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 220),
            sizeCurve: Curves.easeOutCubic,
          ),
        ],
      ),
    );
  }

  String _collapsedHint(List<_StatsMenu> menus) {
    return menus.map((m) => '${m.title} (${m.items.length})').join(' · ');
  }

  Future<void> _openStatsTable(BuildContext context, _StatsMenu menu) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _StatsTableSheet(menu: menu),
    );
  }
}

class _StatsMenu {
  const _StatsMenu({
    required this.title,
    required this.icon,
    required this.items,
    required this.columnLabel,
  });

  final String title;
  final IconData icon;
  final List<NamedCount> items;
  final String columnLabel;
}

class _StatsMenuTile extends StatelessWidget {
  const _StatsMenuTile({required this.menu, required this.onTap});

  final _StatsMenu menu;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final sum = menu.items.fold<int>(0, (a, b) => a + b.total);

    return Material(
      color: Colors.white.withValues(alpha: 0.72),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: colorScheme.outlineVariant.withValues(alpha: 0.55),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(menu.icon, size: 18, color: colorScheme.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      menu.title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${menu.items.length} kategori · $sum pasien',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.table_rows_outlined,
                size: 18,
                color: colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                color: colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatsTableSheet extends StatelessWidget {
  const _StatsTableSheet({required this.menu});

  final _StatsMenu menu;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final items = menu.items;
    final sum = items.fold<int>(0, (a, b) => a + b.total);
    final safeTotal = sum <= 0 ? 1 : sum;
    final height = MediaQuery.sizeOf(context).height * 0.7;

    return SafeArea(
      child: SizedBox(
        height: height,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    menu.title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${items.length} baris · total $sum pasien',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.08),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(12),
                  ),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 36,
                      child: Text(
                        'No',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        menu.columnLabel,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 56,
                      child: Text(
                        'Jumlah',
                        textAlign: TextAlign.right,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 48,
                      child: Text(
                        '%',
                        textAlign: TextAlign.right,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: items.isEmpty
                  ? const Center(child: Text('Tidak ada data.'))
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => Divider(
                        height: 1,
                        color: colorScheme.outlineVariant.withValues(
                          alpha: 0.45,
                        ),
                      ),
                      itemBuilder: (context, index) {
                        final item = items[index];
                        final name =
                            item.name.trim().isEmpty ? '-' : item.name.trim();
                        final percent =
                            (item.total / safeTotal * 100).round();
                        final stripe = index.isEven
                            ? Colors.white
                            : colorScheme.surfaceContainerHighest.withValues(
                                alpha: 0.35,
                              );
                        return ColoredBox(
                          color: stripe,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 36,
                                  child: Text(
                                    '${index + 1}',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    name,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: 56,
                                  child: Text(
                                    '${item.total}',
                                    textAlign: TextAlign.right,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: colorScheme.primary,
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: 48,
                                  child: Text(
                                    '$percent%',
                                    textAlign: TextAlign.right,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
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

/// Compact home dashboard summary (jumlah pasien by unit).
class HomePatientSummaryCard extends StatefulWidget {
  const HomePatientSummaryCard({super.key, required this.counts});

  final PatientCounts counts;

  @override
  State<HomePatientSummaryCard> createState() => _HomePatientSummaryCardState();
}

class _HomePatientSummaryCardState extends State<HomePatientSummaryCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final counts = widget.counts;
    final units = <({String label, int value, Color color, IconData icon})>[
      (
        label: 'Rajal',
        value: counts.rajal,
        color: const Color(0xFF1A4F4C),
        icon: Icons.medical_services_outlined,
      ),
      (
        label: 'IGD',
        value: counts.igd,
        color: const Color(0xFFE53935),
        icon: Icons.local_hospital_outlined,
      ),
      (
        label: 'Ranap',
        value: counts.ranap,
        color: const Color(0xFF5C6BC0),
        icon: Icons.hotel_outlined,
      ),
    ];
    final barTotal = units.fold<int>(0, (a, b) => a + b.value);
    final safeBar = barTotal <= 0 ? 1 : barTotal;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: colorScheme.surface,
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
        boxShadow: [
          BoxShadow(
            color: colorScheme.primary.withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Jumlah pasien',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${counts.active}',
                          style: theme.textTheme.displaySmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1.2,
                            color: colorScheme.primary,
                            height: 1.05,
                          ),
                        ),
                        Text(
                          _expanded
                              ? 'Aktif hari ini'
                              : 'Rajal ${counts.rajal} · IGD ${counts.igd} · Ranap ${counts.ranap}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    turns: _expanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(
                      Icons.expand_more_rounded,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            firstChild: const SizedBox.shrink(),
            secondChild: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: SizedBox(
                      height: 8,
                      child: Row(
                        children: [
                          for (final unit in units)
                            if (unit.value > 0)
                              Expanded(
                                flex: unit.value,
                                child: ColoredBox(color: unit.color),
                              ),
                          if (barTotal == 0)
                            const Expanded(
                              child: ColoredBox(color: Color(0xFFE0E0E0)),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      for (var i = 0; i < units.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: _UnitTile(
                            label: units[i].label,
                            value: units[i].value,
                            percent: (units[i].value / safeBar * 100).round(),
                            color: units[i].color,
                            icon: units[i].icon,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            crossFadeState: _expanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 220),
            sizeCurve: Curves.easeOutCubic,
          ),
        ],
      ),
    );
  }
}

class _UnitTile extends StatelessWidget {
  const _UnitTile({
    required this.label,
    required this.value,
    required this.percent,
    required this.color,
    required this.icon,
  });

  final String label;
  final int value;
  final int percent;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(height: 8),
          Text(
            '$value',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: color,
              height: 1,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            '$percent%',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
