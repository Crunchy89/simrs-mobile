import 'package:flutter/material.dart';
import 'package:simrs_mobile/services/auth_api.dart';
import 'package:simrs_mobile/views/doctor_tbak_sheet.dart';
import 'package:simrs_mobile/widgets/app_page.dart';
import 'package:simrs_mobile/widgets/app_skeleton.dart';
import 'package:simrs_mobile/widgets/ios_back_button.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

class DoctorPatientRecordsView extends StatefulWidget {
  const DoctorPatientRecordsView({
    super.key,
    required this.token,
    required this.authApi,
    required this.title,
    required this.kind,
    required this.patientId,
    this.journal = '',
    this.katarak = 0,
  });

  final String token;
  final AuthApi authApi;
  final String title;
  final String kind;
  final String patientId;
  final String journal;
  final int katarak;

  @override
  State<DoctorPatientRecordsView> createState() =>
      _DoctorPatientRecordsViewState();
}

class _DoctorPatientRecordsViewState extends State<DoctorPatientRecordsView> {
  List<DoctorRecord> _items = const [];
  String? _error;
  bool _loading = true;
  final Set<int> _previewOpen = {};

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
    final result = await widget.authApi.doctorRecords(
      widget.token,
      kind: widget.kind,
      patientId: widget.patientId,
      journal: widget.journal,
      katarak: widget.katarak,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _loading = false;
      _items = result.items;
      _error = result.message;
      _previewOpen.clear();
    });
  }

  String _fileUrl(DoctorRecord item) {
    final path = item.url.trim();
    if (path.isEmpty) {
      return '';
    }
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return path;
    }
    final base = widget.authApi.baseUrl.endsWith('/')
        ? widget.authApi.baseUrl.substring(0, widget.authApi.baseUrl.length - 1)
        : widget.authApi.baseUrl;
    return path.startsWith('/') ? '$base$path' : '$base/$path';
  }

  Future<bool> _confirmAction({
    required String title,
    required String message,
    required String confirmLabel,
    bool destructive = false,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) {
        final theme = Theme.of(context);
        final colorScheme = theme.colorScheme;
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Tidak'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        style: destructive
                            ? FilledButton.styleFrom(
                                backgroundColor: colorScheme.error,
                                foregroundColor: colorScheme.onError,
                              )
                            : null,
                        onPressed: () => Navigator.pop(context, true),
                        child: Text(confirmLabel),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    return result == true;
  }

  Future<void> _verifyCppt(DoctorRecord item) async {
    final ok = await _confirmAction(
      title: 'Verifikasi CPPT',
      message: 'Apakah anda yakin akan Verifikasi CPPT ini Selesai?',
      confirmLabel: 'Ya',
    );
    if (!ok || !mounted) {
      return;
    }
    final result = await widget.authApi.verifyCppt(widget.token, id: item.id);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(result.message)));
    if (result.success) {
      await _load();
    }
  }

  Future<void> _unverifyCppt(DoctorRecord item) async {
    final ok = await _confirmAction(
      title: 'Batal Verifikasi',
      message: 'Apakah anda yakin akan Membatalkan Verifikasi CPPT ini?',
      confirmLabel: 'Ya',
      destructive: true,
    );
    if (!ok || !mounted) {
      return;
    }
    final result = await widget.authApi.unverifyCppt(widget.token, id: item.id);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(result.message)));
    if (result.success) {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isFiles = widget.kind == 'files';
    final isCppt = widget.kind == 'cppt' ||
        widget.kind == 'cppt_asesmen' ||
        widget.kind == 'cppt_pasien';
    // TBAK / verifikasi only for Terintegrasi (visit-scoped resume_cppt_rme).
    final canActOnCppt =
        widget.kind == 'cppt' && widget.journal.trim().isNotEmpty;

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
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: FadeScroll(
                child: _loading
                    ? const AppSkeletonList()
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
                                  Center(child: Text('Belum ada data.')),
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
                                separatorBuilder: (context, index) =>
                                    const SizedBox(height: 12),
                                itemBuilder: (context, index) {
                                  final item = _items[index];
                                  if (isFiles) {
                                    return _FileCard(
                                      item: item,
                                      url: _fileUrl(item),
                                      previewOpen: _previewOpen.contains(
                                        item.id,
                                      ),
                                      onTogglePreview: () {
                                        setState(() {
                                          if (_previewOpen.contains(item.id)) {
                                            _previewOpen.remove(item.id);
                                          } else {
                                            _previewOpen.add(item.id);
                                          }
                                        });
                                      },
                                    );
                                  }
                                  return Material(
                                    color: colorScheme.surface,
                                    borderRadius: BorderRadius.circular(18),
                                    child: Padding(
                                      padding: const EdgeInsets.all(16),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.title.isEmpty
                                                ? 'Data'
                                                : item.title,
                                            style: theme.textTheme.titleMedium
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                          if (item.subtitle.isNotEmpty ||
                                              item.at.isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              [
                                                if (item.at.isNotEmpty)
                                                  item.at,
                                                if (item.subtitle.isNotEmpty)
                                                  item.subtitle,
                                              ].join(' · '),
                                              style: theme.textTheme.bodyMedium
                                                  ?.copyWith(
                                                    color: colorScheme
                                                        .onSurfaceVariant,
                                                  ),
                                            ),
                                          ],
                                          if (item.meta.isNotEmpty) ...[
                                            const SizedBox(height: 6),
                                            Text(
                                              item.meta,
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                    color: colorScheme
                                                        .onSurfaceVariant,
                                                  ),
                                            ),
                                          ],
                                          if (item.body.isNotEmpty) ...[
                                            const SizedBox(height: 10),
                                            Text(
                                              item.body,
                                              style: theme.textTheme.bodyMedium,
                                            ),
                                          ],
                                          if (isCppt) ...[
                                            const SizedBox(height: 12),
                                            _CpptVerifikasiBlock(item: item),
                                            if (canActOnCppt) ...[
                                              const SizedBox(height: 12),
                                              Wrap(
                                                spacing: 8,
                                                runSpacing: 8,
                                                children: [
                                                  FilledButton.tonal(
                                                    onPressed: () async {
                                                      final saved =
                                                          await showTbakSheet(
                                                        context: context,
                                                        authApi: widget.authApi,
                                                        token: widget.token,
                                                        record: item,
                                                      );
                                                      if (saved && mounted) {
                                                        await _load();
                                                      }
                                                    },
                                                    child: const Text('TBAK'),
                                                  ),
                                                  if (!item.verified)
                                                    FilledButton(
                                                      onPressed: () =>
                                                          _verifyCppt(item),
                                                      child: const Text(
                                                        'Selesai Verifikasi',
                                                      ),
                                                    )
                                                  else
                                                    FilledButton(
                                                      style: FilledButton
                                                          .styleFrom(
                                                        backgroundColor:
                                                            colorScheme.error,
                                                        foregroundColor:
                                                            colorScheme
                                                                .onError,
                                                      ),
                                                      onPressed: () =>
                                                          _unverifyCppt(item),
                                                      child: const Text(
                                                        'Batal Verifikasi',
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ],
                                            if (item.tbak != null &&
                                                !item.tbak!.isEmpty) ...[
                                              const SizedBox(height: 12),
                                              _TbakSummary(tbak: item.tbak!),
                                            ],
                                          ],
                                        ],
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

class _FileCard extends StatelessWidget {
  const _FileCard({
    required this.item,
    required this.url,
    required this.previewOpen,
    required this.onTogglePreview,
  });

  final DoctorRecord item;
  final String url;
  final bool previewOpen;
  final VoidCallback onTogglePreview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final canPreview = url.isNotEmpty && (item.isImage || item.isPdf);
    final formatLabel = item.isPdf
        ? 'PDF'
        : item.isImage
        ? 'Gambar'
        : (item.meta.isEmpty ? 'File' : item.meta);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: colorScheme.outlineVariant.withValues(alpha: 0.55),
          ),
        ),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: item.isPdf
                        ? const Color(0xFFFFEBEE)
                        : colorScheme.primaryContainer.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    item.isPdf
                        ? Icons.picture_as_pdf_outlined
                        : item.isImage
                        ? Icons.image_outlined
                        : Icons.insert_drive_file_outlined,
                    color: item.isPdf
                        ? const Color(0xFFC62828)
                        : colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title.isEmpty ? 'File' : item.title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        [
                          formatLabel,
                          if (item.subtitle.isNotEmpty &&
                              item.subtitle.toUpperCase() != formatLabel)
                            item.subtitle,
                          if (item.at.isNotEmpty) item.at,
                        ].join(' · '),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (item.body.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(item.body, style: theme.textTheme.bodySmall),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  tooltip: previewOpen ? 'Sembunyikan preview' : 'Lihat preview',
                  onPressed: canPreview ? onTogglePreview : null,
                  icon: Icon(
                    previewOpen ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  ),
                ),
              ],
            ),
            if (previewOpen && canPreview) ...[
              const SizedBox(height: 12),
              if (item.isImage)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: AspectRatio(
                    aspectRatio: 4 / 3,
                    child: Image.network(
                      url,
                      fit: BoxFit.contain,
                      loadingBuilder: (context, child, progress) {
                        if (progress == null) {
                          return child;
                        }
                        return const Center(child: CircularProgressIndicator());
                      },
                      errorBuilder: (context, error, stackTrace) {
                        return _PreviewError(
                          message: 'Gambar gagal dimuat',
                          onOpen: () => _openExternal(url),
                        );
                      },
                    ),
                  ),
                )
              else if (item.isPdf)
                _PdfPreview(url: url),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _openExternal(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) {
      return;
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

class _PdfPreview extends StatefulWidget {
  const _PdfPreview({required this.url});

  final String url;

  @override
  State<_PdfPreview> createState() => _PdfPreviewState();
}

class _PdfPreviewState extends State<_PdfPreview> {
  late final WebViewController _controller;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) {
              setState(() {
                _loading = true;
                _failed = false;
              });
            }
          },
          onPageFinished: (_) {
            if (mounted) {
              setState(() => _loading = false);
            }
          },
          onWebResourceError: (_) {
            if (mounted) {
              setState(() {
                _loading = false;
                _failed = true;
              });
            }
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            height: 360,
            child: Stack(
              children: [
                if (_failed)
                  _PreviewError(
                    message: 'Preview PDF tidak tersedia di perangkat ini',
                    onOpen: () => launchUrl(
                      Uri.parse(widget.url),
                      mode: LaunchMode.externalApplication,
                    ),
                  )
                else
                  WebViewWidget(controller: _controller),
                if (_loading)
                  const ColoredBox(
                    color: Color(0x66FFFFFF),
                    child: Center(child: CircularProgressIndicator()),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: () => launchUrl(
              Uri.parse(widget.url),
              mode: LaunchMode.externalApplication,
            ),
            icon: const Icon(Icons.open_in_new, size: 18),
            label: const Text('Buka PDF'),
          ),
        ),
      ],
    );
  }
}

class _PreviewError extends StatelessWidget {
  const _PreviewError({required this.message, required this.onOpen});

  final String message;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFFF5F7FA),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: onOpen,
                icon: const Icon(Icons.open_in_new),
                label: const Text('Buka file'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CpptVerifikasiBlock extends StatelessWidget {
  const _CpptVerifikasiBlock({required this.item});

  final DoctorRecord item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final verified = item.verified;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: verified
            ? colorScheme.primaryContainer.withValues(alpha: 0.45)
            : colorScheme.surfaceContainerHighest.withValues(alpha: 0.55),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Verifikasi DPJP',
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          if (!verified)
            Text(
              'Belum verifikasi',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            )
          else ...[
            Text(
              item.verifikator.isEmpty
                  ? 'Diverifikasi'
                  : 'Diverifikasi oleh: ${item.verifikator}',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            if (item.verifiedAt.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                'Pada tanggal: ${item.verifiedAt}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _TbakSummary extends StatelessWidget {
  const _TbakSummary({required this.tbak});

  final DoctorTbak tbak;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'TBAK (Tulis Baca Konfirmasi Kembali)',
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _TbakColumn(
                  title: 'Pemberi instruksi',
                  at: tbak.pemberiAt,
                  name: tbak.pemberi,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _TbakColumn(
                  title: 'Penerima instruksi',
                  at: tbak.penerimaAt,
                  name: tbak.penerima,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TbakColumn extends StatelessWidget {
  const _TbakColumn({
    required this.title,
    required this.at,
    required this.name,
  });

  final String title;
  final String at;
  final String name;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          at.isEmpty ? '—' : at,
          style: theme.textTheme.bodySmall?.copyWith(color: muted),
        ),
        const SizedBox(height: 2),
        Text(
          name.isEmpty ? '—' : name,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
