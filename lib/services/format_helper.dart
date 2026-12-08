import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/ringkasan.dart';
import '../models/santri.dart';
import '../models/transaksi.dart';
import 'profile_service.dart';

class FormatHelper {
  static const String _waTemplateKey = 'custom_wa_template';

  static const String defaultWaTemplate =
      'Assalamu\'alaikum Bapak/Ibu {ortu},\n'
      'Berikut rekap uang titipan *{santri}* per {tanggal}:\n\n'
      '{saldo}\n'
      '{batas}\n\n'
      '{riwayat}\n\n'
      'Terima kasih. Salam hangat, Wali Kamar.';

  static const List<(String placeholder, String label)> waPlaceholders = [
    ('{ortu}', 'Nama Ortu'),
    ('{santri}', 'Nama Santri'),
    ('{tanggal}', 'Tanggal'),
    ('{saldo}', 'Sisa Saldo'),
    ('{batas}', 'Batas Jajan'),
    ('{riwayat}', '5 Riwayat'),
    ('{wali}', 'Wali Kamar'),
    ('{kamar}', 'Nama Kamar'),
    ('{pondok}', 'Nama Pondok'),
  ];

  static final NumberFormat _rupiahFormatter = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  static String rupiah(int amount, {bool showPlus = false}) {
    if (amount < 0) {
      return '-${_rupiahFormatter.format(amount.abs())}';
    }
    final formatted = _rupiahFormatter.format(amount);
    if (showPlus && amount > 0) {
      return '+$formatted';
    }
    return formatted;
  }

  static String tanggalPendek(DateTime date) {
    return DateFormat('dd/MM/yyyy HH:mm').format(date);
  }

  static String tanggalSaja(DateTime date) {
    return DateFormat('dd/MM/yyyy').format(date);
  }

  static String normalisasiWa(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return '';
    if (digits.startsWith('0')) {
      return '62${digits.substring(1)}';
    }
    if (digits.startsWith('8')) {
      return '62$digits';
    }
    return digits;
  }

  static Future<String> loadWaTemplate() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_waTemplateKey);
    if (saved == null || saved.trim().isEmpty) {
      return defaultWaTemplate;
    }
    return saved;
  }

  static Future<void> saveWaTemplate(String template) async {
    final prefs = await SharedPreferences.getInstance();
    if (template.trim().isEmpty) {
      await prefs.remove(_waTemplateKey);
    } else {
      await prefs.setString(_waTemplateKey, template);
    }
  }

  static Future<void> resetWaTemplate() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_waTemplateKey);
  }

  static String buatRekapWhatsApp({
    required SantriWithBalance info,
    required List<Transaksi> transaksiTerbaru,
    String? customTemplate,
    WaliProfile? profile,
  }) {
    final santri = info.santri;
    final ortuName = santri.namaOrtu.isNotEmpty ? santri.namaOrtu : 'Wali Santri';
    final tanggalText = tanggalSaja(DateTime.now());
    final waliName = (profile?.namaWali.trim().isNotEmpty ?? false)
        ? profile!.namaWali.trim()
        : 'Wali Kamar';
    final kamarName = profile?.namaKamar.trim() ?? '';
    final pondokName = profile?.namaPondok.trim() ?? '';

    final saldoText = info.saldo < 0
        ? 'Saldo saat ini: *${rupiah(info.saldo)}* (Talangan/Kasbon)'
        : 'Sisa saldo: *${rupiah(info.saldo)}*';

    final batasText = (santri.limitType != LimitType.none && santri.limitAmount > 0)
        ? 'Batas jajan (${santri.limitType.label}): ${rupiah(santri.limitAmount)}'
        : '';

    final riwayatBuf = StringBuffer();
    if (transaksiTerbaru.isNotEmpty) {
      riwayatBuf.writeln('Riwayat transaksi terakhir:');
      for (final tx in transaksiTerbaru.take(5)) {
        final tanda = tx.tipe == TipeTransaksi.titip ? '+' : '-';
        final ket = tx.keterangan.isNotEmpty ? ' (${tx.keterangan})' : '';
        riwayatBuf.writeln(
          '- ${tanggalSaja(tx.tanggal)}: $tanda${rupiah(tx.nominal)} [${tx.metode.label}]$ket',
        );
      }
    }

    final template = (customTemplate != null && customTemplate.trim().isNotEmpty)
        ? customTemplate
        : defaultWaTemplate;

    var result = template
        .replaceAll('{ortu}', ortuName)
        .replaceAll('{santri}', santri.nama)
        .replaceAll('{tanggal}', tanggalText)
        .replaceAll('{saldo}', saldoText)
        .replaceAll('{batas}', batasText)
        .replaceAll('{riwayat}', riwayatBuf.toString().trimRight())
        .replaceAll('{wali}', waliName)
        .replaceAll('{kamar}', kamarName)
        .replaceAll('{pondok}', pondokName);

    // Rapikan baris kosong berlebih akibat placeholder opsional yang kosong
    result = result.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
    return result;
  }
}
