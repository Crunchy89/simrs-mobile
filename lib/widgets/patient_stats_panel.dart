import 'package:flutter/material.dart';
import 'package:simrs_mobile/services/auth_api.dart';

/// Compact, expandable summary: jumlah pasien + jalur masuk + cara bayar.
class PatientStatsPanel extends StatefulWidget {
  const PatientStatsPanel({
    super.key,
    required this.total,
    this.subtitle,
    this.jalurMasuk = const [],
    List<NamedCount>? jalurDaftar,
    this.caraBayar = const [],
    this.initiallyExpanded = false,
  }) : jalurDaftar = jalurDaftar ?? jalurMasuk;

  final int total;
  final String? subtitle;

  /// Jalur masuk (Datang ke RSUD / Rujuk dari RS lain).
  final List<NamedCount> jalurMasuk;

  /// Alias of [jalurMasuk] for older call sites.
  final List<NamedCount> jalurDaftar;
  final List<NamedCount> caraBayar;
  final bool initiallyExpanded;

  @override
  State<PatientStatsPanel> createState() => _PatientStatsPanelState();
}

class _PatientStatsPanelState extends State<PatientStatsPanel> {
  late bool _expanded = widget.initiallyExpanded;

  static const _palette = <Color>[
    Color(0xFF1A4F4C),
    Color(0xFF2E7D6F),
    Color(0xFF4CAF93),
    Color(0xFF81C7B5),
    Color(0xFFB2DFDB),
    Color(0xFF5C6BC0),
    Color(0xFF78909C),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final hasBreakdown =
        widget.jalurDaftar.isNotEmpty || widget.caraBayar.isNotEmpty;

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
                              _collapsedHint(),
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Divider(
                    height: 1,
                    color: colorScheme.outlineVariant.withValues(alpha: 0.5),
                  ),
                  if (widget.jalurDaftar.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    _BreakdownSection(
                      title: 'Jalur masuk',
                      icon: Icons.login_rounded,
                      items: widget.jalurDaftar,
                      palette: _palette,
                    ),
                  ],
                  if (widget.caraBayar.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    _BreakdownSection(
                      title: 'Cara bayar',
                      icon: Icons.payments_outlined,
                      items: widget.caraBayar,
                      palette: _palette.reversed.toList(),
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

  String _collapsedHint() {
    final jalur = widget.jalurMasuk.isNotEmpty
        ? widget.jalurMasuk
        : widget.jalurDaftar;
    if (jalur.isNotEmpty) {
      final bits = [
        for (final item in jalur.take(2))
          '${_shortJalurLabel(item.name)} ${item.total}',
      ];
      return bits.join(' · ');
    }
    if (widget.caraBayar.isNotEmpty) {
      return 'Ketuk untuk lihat cara bayar';
    }
    return 'Ketuk untuk detail';
  }

  String _shortJalurLabel(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('rujuk')) {
      return 'Rujuk';
    }
    if (lower.contains('rsud') || lower.contains('datang')) {
      return 'RSUD';
    }
    return name;
  }
}

class _BreakdownSection extends StatelessWidget {
  const _BreakdownSection({
    required this.title,
    required this.icon,
    required this.items,
    required this.palette,
  });

  final String title;
  final IconData icon;
  final List<NamedCount> items;
  final List<Color> palette;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final sum = items.fold<int>(0, (a, b) => a + b.total);
    final safeTotal = sum <= 0 ? 1 : sum;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: colorScheme.primary),
            const SizedBox(width: 6),
            Text(
              title,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: SizedBox(
            height: 8,
            child: Row(
              children: [
                for (var i = 0; i < items.length; i++)
                  if (items[i].total > 0)
                    Expanded(
                      flex: items[i].total,
                      child: ColoredBox(color: palette[i % palette.length]),
                    ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < items.length; i++)
              _StatChip(
                name: items[i].name.isEmpty ? '-' : items[i].name,
                total: items[i].total,
                percent: (items[i].total / safeTotal * 100).round(),
                color: palette[i % palette.length],
              ),
          ],
        ),
      ],
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({
    required this.name,
    required this.total,
    required this.percent,
    required this.color,
  });

  final String name;
  final int total;
  final int percent;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 140),
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$total',
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            '$percent%',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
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
        label: 'IGD',
        value: counts.igd,
        color: const Color(0xFFE53935),
        icon: Icons.local_hospital_outlined,
      ),
      (
        label: 'Rajal',
        value: counts.rajal,
        color: const Color(0xFF1A4F4C),
        icon: Icons.medical_services_outlined,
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
                              : 'IGD ${counts.igd} · Rajal ${counts.rajal} · Ranap ${counts.ranap}',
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
