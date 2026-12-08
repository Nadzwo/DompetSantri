import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/database_helper.dart';
import '../models/santri.dart';
import '../theme/app_theme.dart';

class SantriFormSheet extends StatefulWidget {
  const SantriFormSheet({super.key, this.existing});

  final Santri? existing;

  @override
  State<SantriFormSheet> createState() => _SantriFormSheetState();
}

class _SantriFormSheetState extends State<SantriFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _namaCtrl;
  late final TextEditingController _ortuCtrl;
  late final TextEditingController _waCtrl;
  late final TextEditingController _limitCtrl;
  late final TextEditingController _catatanCtrl;
  late LimitType _limitType;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final s = widget.existing;
    _namaCtrl = TextEditingController(text: s?.nama ?? '');
    _ortuCtrl = TextEditingController(text: s?.namaOrtu ?? '');
    _waCtrl = TextEditingController(text: s?.noWaOrtu ?? '');
    _limitType = s?.limitType ?? LimitType.none;
    _limitCtrl = TextEditingController(
      text: (s != null && s.limitAmount > 0) ? s.limitAmount.toString() : '',
    );
    _catatanCtrl = TextEditingController(text: s?.catatan ?? '');
  }

  @override
  void dispose() {
    _namaCtrl.dispose();
    _ortuCtrl.dispose();
    _waCtrl.dispose();
    _limitCtrl.dispose();
    _catatanCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    try {
      final limitAmount = _limitType == LimitType.none
          ? 0
          : (int.tryParse(_limitCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0);

      final santri = Santri(
        id: widget.existing?.id,
        nama: _namaCtrl.text.trim(),
        namaOrtu: _ortuCtrl.text.trim(),
        noWaOrtu: _waCtrl.text.trim(),
        limitType: _limitType,
        limitAmount: limitAmount,
        catatan: _catatanCtrl.text.trim(),
        createdAt: widget.existing?.createdAt ?? DateTime.now(),
      );

      if (widget.existing == null) {
        await DatabaseHelper.instance.insertSantri(santri);
      } else {
        await DatabaseHelper.instance.updateSantri(santri);
      }

      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menyimpan data santri: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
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
                    child: Text(
                      isEdit ? 'Edit Data Santri' : 'Tambah Santri Baru',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    tooltip: 'Tutup formulir',
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _namaCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nama Santri *',
                  hintText: 'Contoh: Ahmad Fauzan',
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Nama santri wajib diisi';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _ortuCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nama Orangtua / Wali',
                  hintText: 'Contoh: Bapak Hendra',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _waCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'No. WhatsApp Orangtua',
                  hintText: 'Contoh: 081234567890',
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Batas Jajan (Opsional)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              SegmentedButton<LimitType>(
                showSelectedIcon: false,
                segments: LimitType.values
                    .map(
                      (t) => ButtonSegment<LimitType>(
                        value: t,
                        label: Text(
                          t.label,
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                      ),
                    )
                    .toList(),
                selected: {_limitType},
                onSelectionChanged: (selected) {
                  setState(() => _limitType = selected.first);
                },
              ),
              if (_limitType != LimitType.none) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _limitCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    labelText: 'Maksimal Jajan ${_limitType.label} (Rp)',
                    hintText: 'Contoh: 15000',
                    prefixText: 'Rp ',
                  ),
                  validator: (val) {
                    if (_limitType == LimitType.none) return null;
                    final numVal = int.tryParse(val ?? '') ?? 0;
                    if (numVal <= 0) {
                      return 'Masukkan nominal batas jajan lebih dari 0';
                    }
                    return null;
                  },
                ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: _catatanCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Catatan Khusus (Opsional)',
                  hintText: 'Misal: Tidak boleh jajan minuman dingin',
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(_saving ? 'Menyimpan...' : (isEdit ? 'Simpan Perubahan' : 'Simpan Santri')),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}
