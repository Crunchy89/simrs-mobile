import 'package:flutter/material.dart';
import 'package:simrs_mobile/services/auth_api.dart';

/// Modern summary for total patients + jalur daftar / cara bayar breakdowns.
class PatientStatsPanel extends StatelessWidget {
  const PatientStatsPanel({
    super.key,
    required this.total,
    this.subtitle,
    this.jalurDaftar = const [],
    this.caraBayar = const [],
  });

  final int total;
  final String? subtitle;
  final List<NamedCount> jalurDaftar;
  final List<NamedCount> caraBayar;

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
    final hasBreakdown = jalurDaftar.isNotEmpty || caraBayar.isNotEmpty;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colorScheme.primary.withValues(alpha: 0.12),
            colorScheme.primaryContainer.withValues(alpha: 0.35),
            colorScheme.surface,
          ],
        ),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: colorScheme.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.groups_rounded,
                    color: colorScheme.primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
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
                      if (subtitle != null && subtitle!.isNotEmpty)
                        Text(
                          subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                Text(
                  '$total',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.8,
                    color: colorScheme.primary,
                    height: 1,
                  ),
                ),
              ],
            ),
            if (hasBreakdown) ...[
              const SizedBox(height: 14),
              Divider(
                height: 1,
                color: colorScheme.outlineVariant.withValues(alpha: 0.5),
              ),
              if (jalurDaftar.isNotEmpty) ...[
                const SizedBox(height: 12),
                _BreakdownSection(
                  title: 'Jalur daftar',
                  icon: Icons.route_rounded,
                  items: jalurDaftar,
                  palette: _palette,
                ),
              ],
              if (caraBayar.isNotEmpty) ...[
                const SizedBox(height: 12),
                _BreakdownSection(
                  title: 'Cara bayar',
                  icon: Icons.payments_outlined,
                  items: caraBayar,
                  palette: _palette.reversed.toList(),
                ),
              ],
            ],
          ],
        ),
      ),
    );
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
            constraints: const BoxConstraints(maxWidth: 120),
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
class HomePatientSummaryCard extends StatelessWidget {
  const HomePatientSummaryCard({super.key, required this.counts});

  final PatientCounts counts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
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
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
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
                        'Aktif hari ini',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: colorScheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    Icons.insights_rounded,
                    color: colorScheme.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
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
