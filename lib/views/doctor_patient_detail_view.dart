import 'package:flutter/material.dart';
import 'package:simrs_mobile/widgets/app_page_route.dart';
import 'package:simrs_mobile/services/auth_api.dart';
import 'package:simrs_mobile/views/doctor_asesmen_pulang_view.dart';
import 'package:simrs_mobile/views/doctor_histori_pelayanan_view.dart';
import 'package:simrs_mobile/views/doctor_patient_records_view.dart';
import 'package:simrs_mobile/views/doctor_eresep_view.dart';
import 'package:simrs_mobile/widgets/app_page.dart';
import 'package:simrs_mobile/widgets/ios_back_button.dart';

class DoctorPatientDetailView extends StatelessWidget {
  const DoctorPatientDetailView({
    super.key,
    required this.token,
    required this.authApi,
    required this.patient,
  });

  final String token;
  final AuthApi authApi;
  final DoctorPatient patient;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final menus = _menusFor(patient.area, hasResume: patient.hasResume);
    final initials = _initials(patient.patientName);

    return Scaffold(
        body: AppPage(
          child: Column(
            children: [
              SizedBox(
                height: 48,
                child: NavigationToolbar(
                  leading: const IosBackButton(),
                  middle: Text(
                    'Detail Pasien',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: FadeScroll(
                  child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    16,
                    FadeScroll.edgePadding,
                    16,
                    FadeScroll.edgePadding + 8,
                  ),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: colorScheme.outlineVariant.withValues(
                            alpha: 0.55,
                          ),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            radius: 26,
                            backgroundColor: colorScheme.primaryContainer,
                            foregroundColor: colorScheme.onPrimaryContainer,
                            child: Text(
                              initials,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  patient.patientName.isEmpty
                                      ? 'Pasien'
                                      : patient.patientName,
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    if (patient.patientId.isNotEmpty)
                                      _Chip(label: 'RM ${patient.patientId}'),
                                    if (patient.gender.isNotEmpty)
                                      _Chip(label: patient.gender),
                                    if (patient.place.isNotEmpty)
                                      _Chip(label: patient.place),
                                    if (patient.status.isNotEmpty)
                                      _Chip(label: patient.status),
                                    if (patient.at.isNotEmpty)
                                      _Chip(label: patient.at),
                                  ],
                                ),
                                if (patient.payment.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    patient.payment,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    for (final section in menus) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 10, bottom: 8),
                        child: Text(
                          section.title,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      for (final item in section.items)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Material(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => _open(context, item),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 13,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: colorScheme.outlineVariant
                                        .withValues(alpha: 0.55),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 36,
                                      height: 36,
                                      decoration: BoxDecoration(
                                        color: colorScheme.primaryContainer
                                            .withValues(alpha: 0.7),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Icon(
                                        item.icon,
                                        size: 20,
                                        color: colorScheme.primary,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        item.title,
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    ),
                                    Icon(
                                      Icons.chevron_right,
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
                ),
              ),
            ],
          ),
        ),
      );
  }

  Future<void> _open(BuildContext context, _MenuItem item) async {
    if (item.kind == 'eresep') {
      await Navigator.of(context).push<void>(
        AppPageRoute<void>(
          builder: (_) => DoctorEresepView(
            authApi: authApi,
            token: token,
            patient: patient,
          ),
        ),
      );
      return;
    }
    if (item.kind == 'asesmen_pulang') {
      await Navigator.of(context).push<bool>(
        AppPageRoute<bool>(
          builder: (_) => DoctorAsesmenPulangView(
            authApi: authApi,
            token: token,
            patient: patient,
          ),
        ),
      );
      return;
    }
    if (item.kind == 'visits') {
      Navigator.of(context).push(
        AppPageRoute<void>(
          builder: (_) => DoctorHistoriPelayananView(
            token: token,
            authApi: authApi,
            patientId: patient.patientId,
            patientName: patient.patientName,
          ),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      AppPageRoute<void>(
        builder: (_) => DoctorPatientRecordsView(
          token: token,
          authApi: authApi,
          title: item.title,
          kind: item.kind,
          patientId: patient.patientId,
          journal: item.useJournal ? patient.visitReference : '',
          katarak: item.katarak,
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFEEF2F6),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

String _initials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.isEmpty) {
    return 'P';
  }
  if (parts.length == 1) {
    return parts.first.substring(0, 1).toUpperCase();
  }
  return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
      .toUpperCase();
}

class _MenuSection {
  const _MenuSection(this.title, this.items);
  final String title;
  final List<_MenuItem> items;
}

class _MenuItem {
  const _MenuItem({
    required this.title,
    required this.kind,
    required this.icon,
    this.useJournal = false,
    this.katarak = 0,
  });

  final String title;
  final String kind;
  final IconData icon;
  final bool useJournal;
  final int katarak;
}

List<_MenuSection> _menusFor(String area, {bool hasResume = false}) {
  // Website RME menus differ by area:
  // IGD/Ranap/Pulang: Terintegrasi (by visit) + asesmen awal (by pasienid)
  // Rajal poli: Asesmen Awal + all-visit CPPT by pasienid (no Terintegrasi)
  final historiCpptItems = switch (area) {
    'rajal' => const [
      _MenuItem(
        title: 'Histori CPPT Asesmen Awal',
        kind: 'cppt_asesmen',
        icon: Icons.history,
      ),
      _MenuItem(
        title: 'Histori CPPT',
        kind: 'cppt_pasien',
        icon: Icons.laptop_mac_outlined,
      ),
    ],
    'igd' => const [
      _MenuItem(
        title: 'Histori CPPT Terintegrasi',
        kind: 'cppt',
        icon: Icons.laptop_mac_outlined,
        useJournal: true,
      ),
      _MenuItem(
        title: 'Histori CPPT IGD / IRJ',
        kind: 'cppt_asesmen',
        icon: Icons.history,
      ),
    ],
    _ => const [
      // ranap / pulang
      _MenuItem(
        title: 'Histori CPPT Terintegrasi',
        kind: 'cppt',
        icon: Icons.laptop_mac_outlined,
        useJournal: true,
      ),
      _MenuItem(
        title: 'Histori CPPT Rajal',
        kind: 'cppt_asesmen',
        icon: Icons.history,
      ),
    ],
  };

  final inputItems = <_MenuItem>[
    const _MenuItem(
      title: 'E-Resep',
      kind: 'eresep',
      icon: Icons.medication_outlined,
    ),
    if (area == 'pulang')
      _MenuItem(
        title: hasResume
            ? 'Update Asesmen Pulang'
            : 'Isi Asesmen Pulang',
        kind: 'asesmen_pulang',
        icon: Icons.assignment_outlined,
      ),
  ];

  return [
    _MenuSection('Input RME', inputItems),
    _MenuSection('Histori Pasien', [
      ...historiCpptItems,
      _MenuItem(
        title: area == 'igd' ? 'Histori Pelayanan Pasien' : 'Histori Pelayanan',
        kind: 'visits',
        icon: Icons.local_hospital_outlined,
      ),
    ]),
    _MenuSection('Riwayat Medis', [
      const _MenuItem(
        title: 'Riwayat Anestesi',
        kind: 'anestesi',
        icon: Icons.airline_seat_flat_outlined,
      ),
      const _MenuItem(
        title: 'Riwayat Operasi General',
        kind: 'operasi',
        icon: Icons.medical_services_outlined,
        katarak: 0,
      ),
      const _MenuItem(
        title: 'Riwayat Operasi Katarak',
        kind: 'operasi',
        icon: Icons.visibility_outlined,
        katarak: 1,
      ),
    ]),
    _MenuSection('Arsip', [
      _MenuItem(
        title: 'History File',
        kind: 'files',
        icon: Icons.folder_open_outlined,
        useJournal: true,
      ),
      const _MenuItem(
        title: 'Riwayat Surat',
        kind: 'surat',
        icon: Icons.mail_outline,
      ),
    ]),
  ];
}
