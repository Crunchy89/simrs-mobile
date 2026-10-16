import 'package:flutter/material.dart';
import 'package:simrs_mobile/services/auth_api.dart';
import 'package:simrs_mobile/views/doctor_patient_detail_view.dart';
import 'package:simrs_mobile/widgets/app_page_route.dart';
import 'package:simrs_mobile/widgets/app_skeleton.dart';

/// Paginated list of pasien pulang without asesmen pulang.
Future<void> showMissingAsesmenSheet({
  required BuildContext context,
  required String token,
  required AuthApi authApi,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) {
      return _MissingAsesmenSheet(token: token, authApi: authApi);
    },
  );
}

class _MissingAsesmenSheet extends StatefulWidget {
  const _MissingAsesmenSheet({required this.token, required this.authApi});

  final String token;
  final AuthApi authApi;

  @override
  State<_MissingAsesmenSheet> createState() => _MissingAsesmenSheetState();
}

class _MissingAsesmenSheetState extends State<_MissingAsesmenSheet> {
  final _scroll = ScrollController();
  final _items = <DoctorPatient>[];
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  int _page = 0;
  int _total = 0;
  bool _hasMore = true;

  static const _pageSize = 20;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _load(reset: true);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_hasMore || _loadingMore || _loading) {
      return;
    }
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 160) {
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
      });
    } else {
      if (!_hasMore || _loadingMore) {
        return;
      }
      setState(() => _loadingMore = true);
    }

    final next = _page + 1;
    final result = await widget.authApi.missingAsesmenPulang(
      widget.token,
      page: next,
      limit: _pageSize,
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
      _items.addAll(result.items);
    });
  }

  Future<void> _openDetail(DoctorPatient patient) async {
    await Navigator.of(context).push(
      AppPageRoute<void>(
        builder: (_) => DoctorPatientDetailView(
          token: widget.token,
          authApi: widget.authApi,
          patient: patient,
        ),
      ),
    );
    if (!mounted) {
      return;
    }
    await _load(reset: true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final height = MediaQuery.sizeOf(context).height * 0.78;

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
                    'Asesmen pulang belum diisi',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _total > 0
                        ? '$_total pasien pulang tanpa asesmen (bulan ini)'
                        : 'Semua pasien pulang bulan ini sudah punya asesmen',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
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
                            const SizedBox(height: 12),
                            FilledButton(
                              onPressed: () => _load(reset: true),
                              child: const Text('Coba lagi'),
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
                                Center(
                                  child: Text('Tidak ada notifikasi.'),
                                ),
                              ],
                            )
                          : ListView.separated(
                              controller: _scroll,
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                              itemCount: _items.length + (_hasMore ? 1 : 0),
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, index) {
                                if (index >= _items.length) {
                                  return const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 16),
                                    child: Center(
                                      child: CircularProgressIndicator(),
                                    ),
                                  );
                                }
                                final patient = _items[index];
                                final name = patient.patientName.isEmpty
                                    ? 'Pasien'
                                    : patient.patientName;
                                return Material(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(14),
                                    onTap: () => _openDetail(patient),
                                    child: Container(
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: colorScheme.outlineVariant
                                              .withValues(alpha: 0.55),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          CircleAvatar(
                                            radius: 20,
                                            backgroundColor: colorScheme.error
                                                .withValues(alpha: 0.12),
                                            child: Icon(
                                              Icons.assignment_late_outlined,
                                              color: colorScheme.error,
                                              size: 20,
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
                                                      .textTheme.titleSmall
                                                      ?.copyWith(
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  [
                                                    if (patient.patientId
                                                        .isNotEmpty)
                                                      'RM ${patient.patientId}',
                                                    if (patient.place
                                                        .isNotEmpty)
                                                      patient.place,
                                                    if (patient.at.isNotEmpty)
                                                      patient.at,
                                                  ].join(' · '),
                                                  style: theme
                                                      .textTheme.bodySmall
                                                      ?.copyWith(
                                                        color: colorScheme
                                                            .onSurfaceVariant,
                                                      ),
                                                ),
                                                if (patient.status
                                                    .isNotEmpty) ...[
                                                  const SizedBox(height: 6),
                                                  Container(
                                                    padding:
                                                        const EdgeInsets
                                                            .symmetric(
                                                      horizontal: 8,
                                                      vertical: 3,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: colorScheme
                                                          .secondaryContainer
                                                          .withValues(
                                                        alpha: 0.65,
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        999,
                                                      ),
                                                    ),
                                                    child: Text(
                                                      'Status pulang: ${patient.status}',
                                                      style: theme
                                                          .textTheme.labelSmall
                                                          ?.copyWith(
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                          Icon(
                                            Icons.chevron_right_rounded,
                                            color: colorScheme.onSurfaceVariant,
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
          ],
        ),
      ),
    );
  }
}
