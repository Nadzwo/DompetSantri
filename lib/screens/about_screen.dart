import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme/app_theme.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const String appVersion = '1.1.0';
  static const String developerName = 'Maulana Hafidz Wibowo';
  static const String developerEmail = 'maulanahafidzwibowo@gmail.com';
  static const String developerInstagram = '@maulhdz';

  Future<void> _openUrl(BuildContext context, String url, String fallbackCopy) async {
    final uri = Uri.parse(url);
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      await Clipboard.setData(ClipboardData(text: fallbackCopy));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$fallbackCopy disalin ke clipboard.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tentang Aplikasi')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image.asset(
                        'assets/icon/app_icon_full.png',
                        width: 72,
                        height: 72,
                        excludeFromSemantics: true,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Dompet Santri',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryLight,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'Versi $appVersion',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Aplikasi offline untuk wali kamar pesantren dalam mencatat uang titipan orangtua santri, batas jajan, talangan, dan laporan ke wali santri.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13.5, color: AppTheme.textSecondary),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Semantics(
              header: true,
              child: const Text(
                'Credits & Kontak',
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
                  const ListTile(
                    leading: Icon(Icons.person_outline, color: AppTheme.primary),
                    title: Text('Pengembang'),
                    subtitle: Text(developerName),
                  ),
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.email_outlined, color: AppTheme.primary),
                    title: const Text('Email'),
                    subtitle: const Text(developerEmail),
                    onTap: () => _openUrl(
                      context,
                      'mailto:$developerEmail',
                      developerEmail,
                    ),
                  ),
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.alternate_email, color: AppTheme.primary),
                    title: const Text('Instagram'),
                    subtitle: const Text(developerInstagram),
                    onTap: () => _openUrl(
                      context,
                      'https://instagram.com/maulhdz',
                      developerInstagram,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Semantics(
              header: true,
              child: const Text(
                'Catatan Pembaruan (Patch Notes)',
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
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    _PatchNoteBlock(
                      version: 'v1.1.0',
                      items: [
                        'Profil Wali Kamar (Nama Wali, Kamar, Pondok) yang tampil di Beranda, kop PDF, dan template WA.',
                        'Custom Template Pesan WhatsApp dengan kode sisipan otomatis.',
                        'Fitur Edit Transaksi langsung dari halaman Detail Santri.',
                        'Halaman Tentang Aplikasi, informasi versi, credits, dan patch notes.',
                        'Perbaikan SafeArea bottom sheet, kontras border, dan layar kunci PIN.',
                      ],
                    ),
                    SizedBox(height: 16),
                    Divider(),
                    SizedBox(height: 16),
                    _PatchNoteBlock(
                      version: 'v1.0.0',
                      items: [
                        'Pencatatan uang titipan & jajan santri berbasis SQLite offline.',
                        'Ringkasan kas Tunai vs Transfer.',
                        'Peringatan lembut batas jajan harian/mingguan dan talangan (saldo minus).',
                        'Kirim rekap ke WhatsApp, Export PDF/CSV, Backup/Restore JSON, dan Kunci PIN/Sidik Jari.',
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PatchNoteBlock extends StatelessWidget {
  const _PatchNoteBlock({
    required this.version,
    required this.items,
  });

  final String version;
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          version,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: AppTheme.primary,
          ),
        ),
        const SizedBox(height: 8),
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '• ',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textSecondary,
                  ),
                ),
                Expanded(
                  child: Text(
                    item,
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
