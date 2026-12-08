import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../data/database_helper.dart';
import '../models/ringkasan.dart';
import '../models/santri.dart';
import '../models/transaksi.dart';
import '../services/export_service.dart';
import '../services/fonnte_service.dart';
import '../services/format_helper.dart';
import '../services/profile_service.dart';
import '../theme/app_theme.dart';
import 'santri_form_sheet.dart';
import 'transaksi_form_sheet.dart';

class SantriDetailScreen extends StatefulWidget {
  const SantriDetailScreen({super.key, required this.santriId});

  final int santriId;

  @override
  State<SantriDetailScreen> createState() => _SantriDetailScreenState();
}

class _SantriDetailScreenState extends State<SantriDetailScreen> {
  bool _loading = true;
  String? _error;
  SantriWithBalance? _info;
  List<Transaksi> _transaksi = [];
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final info = await DatabaseHelper.instance.getSantriWithBalance(widget.santriId);
      if (info == null) {
        if (!mounted) return;
        setState(() {
          _error = 'Data santri tidak ditemukan.';
          _loading = false;
        });
        return;
      }
      final list = await DatabaseHelper.instance.getTransaksiBySantri(widget.santriId);
      if (!mounted) return;
      setState(() {
        _info = info;
        _transaksi = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat detail santri: $e';
        _loading = false;
      });
    }
  }

  Future<void> _openTransaksi(TipeTransaksi tipe, {Transaksi? existing}) async {
    if (_info == null) return;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => TransaksiFormSheet(
        info: _info!,
        initialTipe: tipe,
        existing: existing,
      ),
    );
    if (ok == true) {
      _changed = true;
      await _loadData();
    }
  }

  Future<void> _editSantri() async {
    if (_info == null) return;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => SantriFormSheet(existing: _info!.santri),
    );
    if (ok == true) {
      _changed = true;
      await _loadData();
    }
  }

  Future<void> _deleteSantri() async {
    if (_info == null) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Data Santri?'),
        content: Text(
          'Semua riwayat transaksi milik ${_info!.santri.nama} juga akan ikut terhapus permanen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.expenseRed),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await DatabaseHelper.instance.deleteSantri(widget.santriId);
      if (mounted) Navigator.of(context).pop(true);
    }
  }

  Future<void> _deleteTransaksi(Transaksi tx) async {
    if (tx.id == null) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Transaksi?'),
        content: Text(
          'Hapus catatan ${tx.tipe.label} sebesar ${FormatHelper.rupiah(tx.nominal)}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.expenseRed),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await DatabaseHelper.instance.deleteTransaksi(tx.id!);
      _changed = true;
      await _loadData();
    }
  }

  Future<void> _kirimWhatsApp() async {
    if (_info == null) return;
    final fonnteSettings = await FonnteService.instance.loadSettings();
    if (fonnteSettings.token.isNotEmpty && _info!.santri.noWaOrtu.trim().isNotEmpty) {
      if (!mounted) return;
      final useFonnte = await showModalBottomSheet<String>(
        context: context,
        backgroundColor: AppTheme.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Pilih Cara Kirim Rekap WA',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => Navigator.of(ctx).pop('fonnte'),
                  icon: const Icon(Icons.send_rounded),
                  label: const Text('Kirim Otomatis via Fonnte'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(ctx).pop('wa'),
                  icon: const Icon(Icons.chat_outlined),
                  label: const Text('Buka Aplikasi WhatsApp'),
                ),
              ],
            ),
          ),
        ),
      );

      if (useFonnte == 'fonnte') {
        final (ok, msg) = await FonnteService.instance.sendToSantri(
          info: _info!,
          transaksiList: _transaksi,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(ok ? 'Rekap berhasil dikirim via Fonnte.' : 'Gagal: $msg')),
          );
        }
        return;
      } else if (useFonnte != 'wa') {
        return;
      }
    }

    final customTemplate = await FormatHelper.loadWaTemplate();
    final profile = await ProfileService.instance.loadProfile();
    final text = FormatHelper.buatRekapWhatsApp(
      info: _info!,
      transaksiTerbaru: _transaksi,
      customTemplate: customTemplate,
      profile: profile,
    );
    final waNumber = FormatHelper.normalisasiWa(_info!.santri.noWaOrtu);
    final encoded = Uri.encodeComponent(text);
    final uri = Uri.parse(
      waNumber.isNotEmpty
          ? 'https://wa.me/$waNumber?text=$encoded'
          : 'https://wa.me/?text=$encoded',
    );

    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      await Clipboard.setData(ClipboardData(text: text));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'WhatsApp tidak dapat dibuka langsung. Teks rekap sudah disalin ke clipboard.',
          ),
        ),
      );
    }
  }

  Future<void> _exportPdf() async {
    if (_info == null) return;
    try {
      await ExportService.instance.shareSantriPdf(
        info: _info!,
        transaksiList: _transaksi,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal membuat PDF: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          Navigator.of(context).pop(_changed);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_info?.santri.nama ?? 'Detail Santri'),
          actions: [
            if (_info != null) ...[
              IconButton(
                onPressed: _editSantri,
                tooltip: 'Edit data santri',
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                onPressed: _deleteSantri,
                tooltip: 'Hapus santri',
                icon: const Icon(Icons.delete_outline, color: AppTheme.expenseRed),
              ),
            ],
          ],
        ),
        body: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('Memuat catatan santri...', style: TextStyle(color: AppTheme.textSecondary)),
          ],
        ),
      );
    }

    if (_error != null || _info == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 40, color: AppTheme.expenseRed),
              const SizedBox(height: 12),
              Text(_error ?? 'Terjadi kesalahan.', textAlign: TextAlign.center),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: _loadData,
                child: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    final info = _info!;
    final santri = info.santri;

    return SafeArea(
      top: false,
      child: RefreshIndicator(
        onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Text(
                        'Sisa Saldo Titipan',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                      if (info.isMinus)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppTheme.expenseBg,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'Talangan / Kasbon',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.expenseRed,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    FormatHelper.rupiah(info.saldo),
                    style: AppTheme.tabularNumber.copyWith(
                      fontSize: 28,
                      color: info.isMinus ? AppTheme.expenseRed : AppTheme.textPrimary,
                    ),
                  ),
                  if (santri.limitType != LimitType.none && santri.limitAmount > 0) ...[
                    const SizedBox(height: 12),
                    const Divider(),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        Text(
                          'Batas Jajan ${santri.limitType.label}',
                          style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
                        ),
                        Text(
                          '${FormatHelper.rupiah(info.pemakaianPeriodeLimit)} / ${FormatHelper.rupiah(santri.limitAmount)}',
                          style: AppTheme.tabularNumber.copyWith(
                            fontSize: 13,
                            color: info.isOverLimit
                                ? AppTheme.warningAmber
                                : AppTheme.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: (info.pemakaianPeriodeLimit / santri.limitAmount).clamp(0.0, 1.0),
                        minHeight: 6,
                        backgroundColor: AppTheme.border,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          info.isOverLimit ? AppTheme.warningAmber : AppTheme.primary,
                        ),
                      ),
                    ),
                  ],
                  if (santri.namaOrtu.isNotEmpty ||
                      santri.noWaOrtu.isNotEmpty ||
                      santri.catatan.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    const Divider(),
                    const SizedBox(height: 10),
                    if (santri.namaOrtu.isNotEmpty)
                      Text(
                        'Orangtua: ${santri.namaOrtu}',
                        style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
                      ),
                    if (santri.noWaOrtu.isNotEmpty)
                      Text(
                        'No. WA: ${santri.noWaOrtu}',
                        style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
                      ),
                    if (santri.catatan.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Catatan: ${santri.catatan}',
                          style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _openTransaksi(TipeTransaksi.titip),
                  style: FilledButton.styleFrom(backgroundColor: AppTheme.incomeGreen),
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: const Text('Titip Masuk'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _openTransaksi(TipeTransaksi.ambil),
                  icon: const Icon(Icons.remove_rounded, size: 20),
                  label: const Text('Ambil Jajan'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _kirimWhatsApp,
                  icon: const Icon(Icons.chat_outlined, size: 18),
                  label: const Text('Kirim Rekap WA'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _exportPdf,
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                  label: const Text('Export PDF'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Semantics(
            header: true,
            child: const Text(
              'Riwayat Transaksi',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (_transaksi.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const Icon(
                      Icons.receipt_long_outlined,
                      size: 36,
                      color: AppTheme.textSecondary,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Belum ada transaksi tercatat',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Tekan Titip Masuk saat orangtua menitipkan uang, atau Ambil Jajan saat santri mengambil uang.',
                      style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          else
            Card(
              child: Column(
                children: [
                  for (var i = 0; i < _transaksi.length; i++) ...[
                    _TransaksiTile(
                      tx: _transaksi[i],
                      onTap: () => _openTransaksi(_transaksi[i].tipe, existing: _transaksi[i]),
                      onDelete: () => _deleteTransaksi(_transaksi[i]),
                    ),
                    if (i < _transaksi.length - 1) const Divider(),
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

class _TransaksiTile extends StatelessWidget {
  const _TransaksiTile({
    required this.tx,
    required this.onTap,
    required this.onDelete,
  });

  final Transaksi tx;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final isTitip = tx.tipe == TipeTransaksi.titip;
    final amountText = FormatHelper.rupiah(tx.signedAmount, showPlus: isTitip);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            ExcludeSemantics(
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isTitip ? AppTheme.incomeBg : AppTheme.expenseBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  isTitip ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
                  color: isTitip ? AppTheme.incomeGreen : AppTheme.expenseRed,
                  size: 20,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tx.keterangan.isNotEmpty ? tx.keterangan : tx.tipe.label,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${FormatHelper.tanggalPendek(tx.tanggal)} · ${tx.metode.label}',
                    style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              amountText,
              style: AppTheme.tabularNumber.copyWith(
                fontSize: 14,
                color: isTitip ? AppTheme.incomeGreen : AppTheme.expenseRed,
              ),
            ),
            IconButton(
              onPressed: onDelete,
              tooltip: 'Hapus ${tx.tipe.label} ${FormatHelper.rupiah(tx.nominal)}',
              icon: const Icon(Icons.delete_outline, size: 18, color: AppTheme.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
