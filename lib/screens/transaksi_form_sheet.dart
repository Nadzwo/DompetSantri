import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/database_helper.dart';
import '../models/ringkasan.dart';
import '../models/transaksi.dart';
import '../services/format_helper.dart';
import '../theme/app_theme.dart';

class TransaksiFormSheet extends StatefulWidget {
  const TransaksiFormSheet({
    super.key,
    required this.info,
    this.initialTipe = TipeTransaksi.ambil,
    this.existing,
  });

  final SantriWithBalance info;
  final TipeTransaksi initialTipe;
  final Transaksi? existing;

  @override
  State<TransaksiFormSheet> createState() => _TransaksiFormSheetState();
}

class _TransaksiFormSheetState extends State<TransaksiFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nominalCtrl = TextEditingController();
  final _ketCtrl = TextEditingController();

  late TipeTransaksi _tipe;
  MetodePembayaran _metode = MetodePembayaran.tunai;
  DateTime _tanggal = DateTime.now();
  bool _saving = false;

  static const _quickNominals = [5000, 10000, 20000, 50000, 100000];

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    if (ex != null) {
      _tipe = ex.tipe;
      _metode = ex.metode;
      _nominalCtrl.text = ex.nominal.toString();
      _ketCtrl.text = ex.keterangan;
      _tanggal = ex.tanggal;
    } else {
      _tipe = widget.initialTipe;
    }
    _nominalCtrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _nominalCtrl.dispose();
    _ketCtrl.dispose();
    super.dispose();
  }

  int get _nominal =>
      int.tryParse(_nominalCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

  int get _baseSaldoWithoutExisting {
    final ex = widget.existing;
    if (ex == null) return widget.info.saldo;
    return widget.info.saldo - ex.signedAmount;
  }

  bool get _willExceedLimit {
    if (_tipe != TipeTransaksi.ambil || _nominal <= 0) return false;
    final ex = widget.existing;
    final previousSpend = (ex != null && ex.tipe == TipeTransaksi.ambil) ? ex.nominal : 0;
    final netAdditional = _nominal - previousSpend;
    if (netAdditional <= 0) return false;
    return widget.info.willExceedLimit(netAdditional);
  }

  bool get _willBecomeNegative {
    if (_tipe != TipeTransaksi.ambil || _nominal <= 0) return false;
    return (_baseSaldoWithoutExisting - _nominal) < 0;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _tanggal,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null && mounted) {
      setState(() {
        _tanggal = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _tanggal.hour,
          _tanggal.minute,
        );
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (widget.info.santri.id == null) return;

    setState(() => _saving = true);
    try {
      final ex = widget.existing;
      final tx = Transaksi(
        id: ex?.id,
        santriId: widget.info.santri.id!,
        tipe: _tipe,
        metode: _metode,
        nominal: _nominal,
        keterangan: _ketCtrl.text.trim(),
        tanggal: _tanggal,
        createdAt: ex?.createdAt ?? DateTime.now(),
      );
      if (ex == null) {
        await DatabaseHelper.instance.insertTransaksi(tx);
      } else {
        await DatabaseHelper.instance.updateTransaksi(tx);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mencatat transaksi: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final santri = widget.info.santri;
    final projectedBalance = _tipe == TipeTransaksi.titip
        ? _baseSaldoWithoutExisting + _nominal
        : _baseSaldoWithoutExisting - _nominal;
    final isEdit = widget.existing != null;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          santri.nama,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Saldo saat ini: ${FormatHelper.rupiah(widget.info.saldo)}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    tooltip: 'Tutup formulir transaksi',
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SegmentedButton<TipeTransaksi>(
                segments: const [
                  ButtonSegment(
                    value: TipeTransaksi.ambil,
                    icon: Icon(Icons.arrow_upward_rounded, size: 18),
                    label: Text('Ambil Jajan'),
                  ),
                  ButtonSegment(
                    value: TipeTransaksi.titip,
                    icon: Icon(Icons.arrow_downward_rounded, size: 18),
                    label: Text('Titip Masuk'),
                  ),
                ],
                selected: {_tipe},
                onSelectionChanged: (sel) => setState(() => _tipe = sel.first),
              ),
              const SizedBox(height: 12),
              SegmentedButton<MetodePembayaran>(
                segments: const [
                  ButtonSegment(
                    value: MetodePembayaran.tunai,
                    icon: Icon(Icons.payments_outlined, size: 18),
                    label: Text('Tunai'),
                  ),
                  ButtonSegment(
                    value: MetodePembayaran.transfer,
                    icon: Icon(Icons.account_balance_outlined, size: 18),
                    label: Text('Transfer'),
                  ),
                ],
                selected: {_metode},
                onSelectionChanged: (sel) => setState(() => _metode = sel.first),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nominalCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: AppTheme.tabularNumber.copyWith(fontSize: 20),
                decoration: const InputDecoration(
                  labelText: 'Nominal (Rp) *',
                  prefixText: 'Rp ',
                  hintText: '0',
                ),
                validator: (val) {
                  final n = int.tryParse(val ?? '') ?? 0;
                  if (n <= 0) return 'Masukkan nominal lebih dari Rp 0';
                  return null;
                },
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 10,
                children: _quickNominals.map((amount) {
                  final selected = _nominal == amount;
                  return ActionChip(
                    label: Text(FormatHelper.rupiah(amount)),
                    backgroundColor:
                        selected ? AppTheme.primaryLight : AppTheme.surface,
                    side: BorderSide(
                      color: selected ? AppTheme.primary : AppTheme.border,
                    ),
                    onPressed: () {
                      _nominalCtrl.text = amount.toString();
                    },
                  );
                }).toList(),
              ),
              if (_willExceedLimit) ...[
                const SizedBox(height: 12),
                _WarningBanner(
                  message:
                      'Melebihi batas jajan ${santri.limitType.label} '
                      '(${FormatHelper.rupiah(widget.info.pemakaianPeriodeLimit + _nominal)} '
                      'dari batas ${FormatHelper.rupiah(santri.limitAmount)}). '
                      'Tetap bisa dicatat jika darurat.',
                ),
              ],
              if (_willBecomeNegative) ...[
                const SizedBox(height: 10),
                _WarningBanner(
                  message:
                      'Saldo tidak mencukupi. Setelah transaksi ini saldo menjadi '
                      '${FormatHelper.rupiah(projectedBalance)} (Talangan/Kasbon).',
                ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: _ketCtrl,
                decoration: InputDecoration(
                  labelText: 'Keterangan (Opsional)',
                  hintText: _tipe == TipeTransaksi.titip
                      ? 'Misal: Titipan bulanan dari Ibu'
                      : 'Misal: Jajan sore / beli buku',
                ),
              ),
              const SizedBox(height: 12),
              Semantics(
                button: true,
                label: 'Pilih tanggal transaksi, saat ini ${FormatHelper.tanggalSaja(_tanggal)}',
                child: InkWell(
                  onTap: _pickDate,
                  borderRadius: BorderRadius.circular(10),
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Tanggal Transaksi',
                      suffixIcon: Icon(Icons.calendar_today_outlined, size: 18),
                    ),
                    child: Text(
                      FormatHelper.tanggalSaja(_tanggal),
                      style: const TextStyle(fontSize: 15, color: AppTheme.textPrimary),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _tipe == TipeTransaksi.titip
                      ? AppTheme.incomeGreen
                      : AppTheme.primary,
                ),
                onPressed: _saving ? null : _save,
                child: Text(
                  _saving
                      ? 'Menyimpan...'
                      : (isEdit
                          ? 'Simpan Perubahan'
                          : (_tipe == TipeTransaksi.titip
                              ? 'Catat Titipan Masuk'
                              : 'Catat Pengambilan')),
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

class _WarningBanner extends StatelessWidget {
  const _WarningBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.warningBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.warningBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            color: AppTheme.warningAmber,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 13,
                color: AppTheme.warningAmber,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}
