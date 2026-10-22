import 'package:flutter/material.dart';
import 'package:simrs_mobile/services/auth_api.dart';
import 'package:simrs_mobile/widgets/app_page.dart';
import 'package:simrs_mobile/widgets/app_skeleton.dart';
import 'package:simrs_mobile/widgets/ios_back_button.dart';

String _rupiah(num value) {
  final digits = value.round().abs().toString();
  final buf = StringBuffer(value < 0 ? '-Rp ' : 'Rp ');
  for (var i = 0; i < digits.length; i++) {
    final fromEnd = digits.length - i;
    buf.write(digits[i]);
    if (fromEnd > 1 && fromEnd % 3 == 1) {
      buf.write('.');
    }
  }
  return buf.toString();
}

const _monthLabels = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// Doctor remuneration report: posted SPJ plus the jasa medis recap.
class DoctorRemunerasiView extends StatefulWidget {
  const DoctorRemunerasiView({
    super.key,
    required this.token,
    required this.authApi,
  });

  final String token;
  final AuthApi authApi;

  @override
  State<DoctorRemunerasiView> createState() => _DoctorRemunerasiViewState();
}

class _DoctorRemunerasiViewState extends State<DoctorRemunerasiView> {
  List<String> _months = _monthLabels;
  List<int> _years = const [];
  String? _bulan;
  int? _tahun;
  RemunerasiData? _data;
  String? _error;
  bool _loading = false;
  bool _bootstrapping = true;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final now = DateTime.now();
    final periods = await widget.authApi.remunerasiPeriods(widget.token);
    if (!mounted) {
      return;
    }
    final months = periods.months.isEmpty ? _monthLabels : periods.months;
    final years = periods.years.isEmpty
        ? [now.year, now.year - 1, now.year - 2]
        : periods.years;
    final current = _monthLabels[now.month - 1];
    final bulan = months.contains(current) ? current : months.first;
    final tahun = years.contains(now.year) ? now.year : years.first;
    setState(() {
      _months = months;
      _years = years;
      _bulan = bulan;
      _tahun = tahun;
      _bootstrapping = false;
      _error = periods.message;
    });
    await _load();
  }

  Future<void> _load() async {
    final bulan = _bulan;
    final tahun = _tahun;
    if (bulan == null || tahun == null) {
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await widget.authApi.doctorRemunerasi(
      widget.token,
      bulan: bulan,
      tahun: tahun,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _loading = false;
      _data = result.data;
      _error =
          result.message ??
          (result.data?.available == false ? result.data?.message : null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final data = _data;

    return Scaffold(
      body: AppPage(
        child: Column(
          children: [
            SizedBox(
              height: 48,
              child: NavigationToolbar(
                leading: const IosBackButton(),
                middle: Text(
                  'Remunerasi',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      key: ValueKey('remunerasi-bulan-$_bulan'),
                      initialValue: _bulan,
                      decoration: const InputDecoration(
                        labelText: 'Bulan',
                        isDense: true,
                      ),
                      items: [
                        for (final m in _months)
                          DropdownMenuItem(value: m, child: Text(m)),
                      ],
                      onChanged: _loading
                          ? null
                          : (value) {
                              if (value == null || value == _bulan) {
                                return;
                              }
                              setState(() => _bulan = value);
                              _load();
                            },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      key: ValueKey('remunerasi-tahun-$_tahun'),
                      initialValue: _tahun,
                      decoration: const InputDecoration(
                        labelText: 'Tahun',
                        isDense: true,
                      ),
                      items: [
                        for (final y in _years)
                          DropdownMenuItem(value: y, child: Text('$y')),
                      ],
                      onChanged: _loading
                          ? null
                          : (value) {
                              if (value == null || value == _tahun) {
                                return;
                              }
                              setState(() => _tahun = value);
                              _load();
                            },
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _bootstrapping || _loading
                  ? const AppSkeletonList()
                  : FadeScroll(
                      child: RefreshIndicator(
                        onRefresh: _load,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(
                            16,
                            FadeScroll.edgePadding,
                            16,
                            FadeScroll.edgePadding + 8,
                          ),
                          children: [
                            if (data?.note.isNotEmpty == true)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Text(
                                  data!.note,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            if (_error != null && data?.available != true)
                              _EmptyCard(message: _error!, onRetry: _load)
                            else if (data != null && data.available) ...[
                              _SummaryCard(data: data),
                              const SizedBox(height: 12),
                              _LinesCard(data: data),
                              if (data.categories.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                _CategoriesCard(data: data),
                              ],
                            ] else
                              _EmptyCard(
                                message: _error ?? 'Belum ada data remunerasi.',
                                onRetry: _load,
                              ),
                          ],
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

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.data});

  final RemunerasiData data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final period = [
      if (data.month.isNotEmpty) data.month,
      if (data.year > 0) '${data.year}',
    ].join(' ');
    return Material(
      color: colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    data.name.isEmpty ? 'Dokter' : data.name,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (period.isNotEmpty)
                  Text(
                    period,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              [
                if (data.lokasi.isNotEmpty) 'Lokasi: ${data.lokasi}',
                'Score: ${data.totalScore}',
                'Pajak: ${data.pajakPct.toStringAsFixed(0)}%',
                if (data.paramedis) 'Paramedis',
              ].join(' · '),
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Total Netto',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            Text(
              _rupiah(data.netto),
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Bruto ${_rupiah(data.bruto)}',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                Text(
                  'Pajak −${_rupiah(data.pajak)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: const Color(0xFFB42318),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LinesCard extends StatelessWidget {
  const _LinesCard({required this.data});

  final RemunerasiData data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Rincian SPJ',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            for (final line in data.lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        line.label.isEmpty ? '—' : line.label,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                    Text(
                      _rupiah(line.bruto),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CategoriesCard extends StatelessWidget {
  const _CategoriesCard({required this.data});

  final RemunerasiData data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Rekap Jasa Medis',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Proporsi klaim (JasaMedisRvu) yang sudah diposting Remunerasi RS.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            for (final cat in data.categories)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(cat.name, style: theme.textTheme.bodyMedium),
                          if (cat.note.isNotEmpty)
                            Text(
                              cat.note,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: const Color(0xFFB42318),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Text(
                      _rupiah(cat.amount),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.only(bottom: 8, top: 2),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Total jasa',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    _rupiah(data.jasaTotal),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onRetry, child: const Text('Coba lagi')),
          ],
        ),
      ),
    );
  }
}
