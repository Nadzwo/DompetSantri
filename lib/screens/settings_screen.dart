import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/database_helper.dart';
import '../services/export_service.dart';
import '../services/fonnte_service.dart';
import '../services/format_helper.dart';
import '../services/profile_service.dart';
import '../services/security_service.dart';
import '../theme/app_theme.dart';
import 'about_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _loading = true;
  bool _pinEnabled = false;
  bool _biometricEnabled = false;
  bool _canBiometric = false;
  bool _busy = false;
  bool _dataRestored = false;

  final _namaWaliCtrl = TextEditingController();
  final _namaKamarCtrl = TextEditingController();
  final _namaPondokCtrl = TextEditingController();
  final _tokenCtrl = TextEditingController();
  final _waTemplateCtrl = TextEditingController();
  bool _autoWeeklyEnabled = false;
  int _weekday = DateTime.sunday;
  int _hour = 16;
  String _lastSentDate = '';
  String? _batchProgress;

  static const _hariLabels = <int, String>{
    DateTime.monday: 'Senin',
    DateTime.tuesday: 'Selasa',
    DateTime.wednesday: 'Rabu',
    DateTime.thursday: 'Kamis',
    DateTime.friday: 'Jumat',
    DateTime.saturday: 'Sabtu',
    DateTime.sunday: 'Ahad / Minggu',
  };

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _namaWaliCtrl.dispose();
    _namaKamarCtrl.dispose();
    _namaPondokCtrl.dispose();
    _tokenCtrl.dispose();
    _waTemplateCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final pin = await SecurityService.instance.isPinEnabled();
    final bio = await SecurityService.instance.isBiometricEnabled();
    final canBio = await SecurityService.instance.canUseBiometrics();
    final fonnte = await FonnteService.instance.loadSettings();
    final waTemplate = await FormatHelper.loadWaTemplate();
    final profile = await ProfileService.instance.loadProfile();
    if (!mounted) return;
    setState(() {
      _pinEnabled = pin;
      _biometricEnabled = bio;
      _canBiometric = canBio;
      _namaWaliCtrl.text = profile.namaWali;
      _namaKamarCtrl.text = profile.namaKamar;
      _namaPondokCtrl.text = profile.namaPondok;
      _tokenCtrl.text = fonnte.token;
      _waTemplateCtrl.text = waTemplate;
      _autoWeeklyEnabled = fonnte.autoWeeklyEnabled;
      _weekday = fonnte.weekday;
      _hour = fonnte.hour;
      _lastSentDate = fonnte.lastSentDate;
      _loading = false;
    });
  }

  Future<void> _saveProfile() async {
    await _runBusy(() async {
      await ProfileService.instance.saveProfile(
        WaliProfile(
          namaWali: _namaWaliCtrl.text,
          namaKamar: _namaKamarCtrl.text,
          namaPondok: _namaPondokCtrl.text,
        ),
      );
      _dataRestored = true;
    }, successMsg: 'Profil wali kamar disimpan.');
  }

  Future<void> _saveWaTemplate() async {
    await _runBusy(() async {
      await FormatHelper.saveWaTemplate(_waTemplateCtrl.text);
    }, successMsg: 'Template pesan WhatsApp disimpan.');
  }

  Future<void> _resetWaTemplate() async {
    await _runBusy(() async {
      await FormatHelper.resetWaTemplate();
      _waTemplateCtrl.text = FormatHelper.defaultWaTemplate;
    }, successMsg: 'Template pesan dikembalikan ke bawaan.');
  }

  void _insertPlaceholder(String placeholder) {
    final text = _waTemplateCtrl.text;
    final sel = _waTemplateCtrl.selection;
    if (sel.isValid && sel.start >= 0 && sel.end <= text.length) {
      final updated = text.replaceRange(sel.start, sel.end, placeholder);
      _waTemplateCtrl.value = TextEditingValue(
        text: updated,
        selection: TextSelection.collapsed(offset: sel.start + placeholder.length),
      );
    } else {
      _waTemplateCtrl.text = '$text$placeholder';
    }
  }

  Future<void> _saveFonnteSettings() async {
    await _runBusy(() async {
      await FonnteService.instance.saveSettings(
        token: _tokenCtrl.text,
        autoWeeklyEnabled: _autoWeeklyEnabled,
        weekday: _weekday,
        hour: _hour,
      );
      await _loadSettings();
    }, successMsg: 'Pengaturan Fonnte disimpan.');
  }

  Future<void> _sendFonnteNow() async {
    if (_tokenCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Masukkan API Token Fonnte terlebih dahulu.')),
      );
      return;
    }

    await FonnteService.instance.saveSettings(
      token: _tokenCtrl.text,
      autoWeeklyEnabled: _autoWeeklyEnabled,
      weekday: _weekday,
      hour: _hour,
    );

    setState(() {
      _busy = true;
      _batchProgress = 'Menyiapkan pengiriman...';
    });

    try {
      final res = await FonnteService.instance.sendWeeklyBatch(
        onProgress: (current, total, nama) {
          if (!mounted) return;
          setState(() {
            _batchProgress = 'Mengirim $current/$total: $nama...';
          });
        },
      );
      await _loadSettings();
      if (!mounted) return;
      final gagalText = res.failedNames.isEmpty
          ? ''
          : ' Gagal: ${res.failedNames.join(", ")}.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Selesai: ${res.sentCount} terkirim, ${res.skippedNoWa} tanpa No. WA.$gagalText',
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengirim via Fonnte: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _batchProgress = null;
        });
      }
    }
  }

  Future<void> _togglePin(bool enable) async {
    if (enable) {
      final pin = await _askNewPin();
      if (pin != null) {
        await SecurityService.instance.setPin(pin);
        await _loadSettings();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Kunci PIN berhasil diaktifkan.')),
          );
        }
      }
    } else {
      await SecurityService.instance.disablePin();
      await _loadSettings();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Kunci PIN dinonaktifkan.')),
        );
      }
    }
  }

  Future<String?> _askNewPin() async {
    final ctrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Atur PIN Aplikasi'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            obscureText: true,
            maxLength: 6,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: 'PIN (4 sampai 6 angka)',
              hintText: 'Contoh: 1234',
            ),
            validator: (val) {
              if (val == null || val.length < 4) {
                return 'PIN minimal 4 angka';
              }
              return null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.of(ctx).pop(ctrl.text);
              }
            },
            child: const Text('Simpan PIN'),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleBiometric(bool enable) async {
    await SecurityService.instance.setBiometricEnabled(enable);
    await _loadSettings();
  }

  Future<void> _runBusy(Future<void> Function() action, {String? successMsg}) async {
    setState(() => _busy = true);
    try {
      await action();
      if (successMsg != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(successMsg)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreBackup() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore Data Backup?'),
        content: const Text(
          'Data santri dan transaksi saat ini akan diganti dengan isi file backup JSON yang dipilih.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Pilih File Backup'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    await _runBusy(() async {
      final count = await ExportService.instance.restoreBackupJson();
      if (count != null && mounted) {
        _dataRestored = true;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Berhasil memulihkan $count data santri.')),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_dataRestored);
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Pengaturan & Laporan')),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : SafeArea(
                top: false,
                child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Semantics(
                    header: true,
                    child: const Text(
                      'Profil Wali Kamar',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: _namaWaliCtrl,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Nama Wali Kamar',
                              hintText: 'Contoh: Ustadz Maulana',
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _namaKamarCtrl,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Nama Kamar / Asrama',
                              hintText: 'Contoh: Kamar Umar bin Khattab',
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _namaPondokCtrl,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Nama Pondok Pesantren',
                              hintText: 'Contoh: Pondok Pesantren Darussalam',
                            ),
                          ),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: _busy ? null : _saveProfile,
                            child: const Text('Simpan Profil'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Semantics(
                    header: true,
                    child: const Text(
                      'Keamanan',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Column(
                      children: [
                        SwitchListTile(
                          value: _pinEnabled,
                          onChanged: _busy ? null : _togglePin,
                          title: const Text('Kunci PIN Aplikasi'),
                          subtitle: const Text(
                            'Minta PIN saat membuka aplikasi agar catatan kas aman',
                          ),
                        ),
                        if (_pinEnabled) ...[
                          const Divider(),
                          ListTile(
                            leading: const Icon(Icons.password_outlined),
                            title: const Text('Ubah PIN'),
                            onTap: () => _togglePin(true),
                          ),
                          if (_canBiometric) ...[
                            const Divider(),
                            SwitchListTile(
                              value: _biometricEnabled,
                              onChanged: _busy ? null : _toggleBiometric,
                              title: const Text('Buka dengan Sidik Jari'),
                              subtitle: const Text(
                                'Gunakan sensor biometrik perangkat sebagai alternatif PIN',
                              ),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Semantics(
                    header: true,
                    child: const Text(
                      'Template Pesan WhatsApp',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Sesuaikan salam, nama kamar/pondok, atau penutup pesan rekap. Tap kode di bawah untuk menyisipkan data otomatis:',
                            style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondary),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 8,
                            children: FormatHelper.waPlaceholders.map((item) {
                              return ActionChip(
                                label: Text('${item.$1} (${item.$2})'),
                                onPressed: _busy ? null : () => _insertPlaceholder(item.$1),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _waTemplateCtrl,
                            maxLines: 7,
                            decoration: const InputDecoration(
                              labelText: 'Isi Template Pesan',
                              alignLabelWithHint: true,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: _busy ? null : _resetWaTemplate,
                                  child: const Text('Reset Bawaan'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: FilledButton(
                                  onPressed: _busy ? null : _saveWaTemplate,
                                  child: const Text('Simpan Template'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Semantics(
                    header: true,
                    child: const Text(
                      'WhatsApp Otomatis (Fonnte)',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: _tokenCtrl,
                            obscureText: true,
                            decoration: const InputDecoration(
                              labelText: 'API Token Fonnte',
                              hintText: 'Tempel token device dari dashboard Fonnte',
                            ),
                          ),
                          const SizedBox(height: 10),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            value: _autoWeeklyEnabled,
                            onChanged: _busy
                                ? null
                                : (val) => setState(() => _autoWeeklyEnabled = val),
                            title: const Text('Kirim Rekap Otomatis Mingguan'),
                            subtitle: const Text(
                              'Berjalan di latar belakang dengan jeda 5 detik antar pesan',
                            ),
                          ),
                          if (_autoWeeklyEnabled) ...[
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: DropdownButtonFormField<int>(
                                    initialValue: _weekday,
                                    isExpanded: true,
                                    decoration: const InputDecoration(labelText: 'Hari'),
                                    items: _hariLabels.entries
                                        .map(
                                          (e) => DropdownMenuItem(
                                            value: e.key,
                                            child: Text(e.value),
                                          ),
                                        )
                                        .toList(),
                                    onChanged: (val) {
                                      if (val != null) setState(() => _weekday = val);
                                    },
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: DropdownButtonFormField<int>(
                                    initialValue: _hour,
                                    isExpanded: true,
                                    decoration: const InputDecoration(labelText: 'Jam'),
                                    items: List.generate(24, (h) => h)
                                        .map(
                                          (h) => DropdownMenuItem(
                                            value: h,
                                            child: Text('${h.toString().padLeft(2, '0')}:00'),
                                          ),
                                        )
                                        .toList(),
                                    onChanged: (val) {
                                      if (val != null) setState(() => _hour = val);
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ],
                          if (_lastSentDate.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Text(
                              'Terakhir terkirim otomatis: $_lastSentDate',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                          if (_batchProgress != null) ...[
                            const SizedBox(height: 10),
                            Semantics(
                              liveRegion: true,
                              child: Text(
                                _batchProgress!,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.primary,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: _busy ? null : _saveFonnteSettings,
                                  child: const Text('Simpan Jadwal'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: FilledButton(
                                  onPressed: _busy ? null : _sendFonnteNow,
                                  child: const Text('Kirim Sekarang'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Semantics(
                    header: true,
                    child: const Text(
                      'Laporan & Export',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.picture_as_pdf_outlined, color: AppTheme.primary),
                          title: const Text('Export Rekap Semua Santri (PDF)'),
                          subtitle: const Text('Ringkasan saldo, tunai, dan transfer'),
                          onTap: _busy
                              ? null
                              : () => _runBusy(() async {
                                    final kas = await DatabaseHelper.instance.getKasSummary();
                                    final list =
                                        await DatabaseHelper.instance.getAllSantriWithBalance();
                                    await ExportService.instance.shareRekapSemuaPdf(
                                      kas: kas,
                                      santriList: list,
                                    );
                                  }),
                        ),
                        const Divider(),
                        ListTile(
                          leading: const Icon(Icons.table_chart_outlined, color: AppTheme.primary),
                          title: const Text('Export Semua Transaksi (CSV / Excel)'),
                          subtitle: const Text('Cocok untuk dibuka di Excel atau Google Sheets'),
                          onTap: _busy
                              ? null
                              : () => _runBusy(() => ExportService.instance.shareCsvAll()),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Semantics(
                    header: true,
                    child: const Text(
                      'Backup & Restore Data',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.backup_outlined, color: AppTheme.primary),
                          title: const Text('Backup Data ke File (JSON)'),
                          subtitle: const Text('Simpan salinan ke Google Drive atau WhatsApp'),
                          onTap: _busy
                              ? null
                              : () => _runBusy(() => ExportService.instance.shareBackupJson()),
                        ),
                        const Divider(),
                        ListTile(
                          leading: const Icon(Icons.restore_outlined, color: AppTheme.warningAmber),
                          title: const Text('Restore Data dari File Backup'),
                          subtitle: const Text('Pulihkan data dari file JSON backup sebelumnya'),
                          onTap: _busy ? null : _restoreBackup,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Semantics(
                    header: true,
                    child: const Text(
                      'Informasi Aplikasi',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.info_outline, color: AppTheme.primary),
                      title: const Text('Tentang Aplikasi, Credits & Patch Notes'),
                      subtitle: const Text('Dompet Santri v${AboutScreen.appVersion}'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const AboutScreen()),
                        );
                      },
                    ),
                  ),
                ],
              ),
              ),
      ),
    );
  }
}
