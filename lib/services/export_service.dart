import 'dart:io';
import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import '../data/database_helper.dart';
import '../models/ringkasan.dart';
import '../models/transaksi.dart';
import 'format_helper.dart';
import 'profile_service.dart';

class ExportService {
  ExportService._();
  static final ExportService instance = ExportService._();

  Future<void> shareSantriPdf({
    required SantriWithBalance info,
    required List<Transaksi> transaksiList,
  }) async {
    final doc = pw.Document();
    final santri = info.santri;
    final profile = await ProfileService.instance.loadProfile();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          if (profile.namaPondok.isNotEmpty)
            pw.Text(
              profile.namaPondok,
              style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
            ),
          pw.Text(
            'Laporan Uang Titipan Santri',
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          if (profile.namaKamar.isNotEmpty || profile.namaWali.isNotEmpty)
            pw.Text(
              [
                if (profile.namaKamar.isNotEmpty) 'Kamar: ${profile.namaKamar}',
                if (profile.namaWali.isNotEmpty) 'Wali Kamar: ${profile.namaWali}',
              ].join('  |  '),
            ),
          pw.Text('Dicetak: ${FormatHelper.tanggalPendek(DateTime.now())}'),
          pw.Divider(),
          pw.SizedBox(height: 8),
          pw.Text('Nama Santri : ${santri.nama}'),
          if (santri.namaOrtu.isNotEmpty)
            pw.Text('Orangtua    : ${santri.namaOrtu}'),
          if (santri.noWaOrtu.isNotEmpty)
            pw.Text('No. WA      : ${santri.noWaOrtu}'),
          pw.SizedBox(height: 8),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey400),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Text(
              info.saldo < 0
                  ? 'Saldo Saat Ini: ${FormatHelper.rupiah(info.saldo)} (Talangan/Kasbon)'
                  : 'Sisa Saldo Saat Ini: ${FormatHelper.rupiah(info.saldo)}',
              style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.SizedBox(height: 16),
          pw.Text(
            'Riwayat Transaksi',
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          if (transaksiList.isEmpty)
            pw.Text('Belum ada transaksi tercatat.')
          else
            pw.TableHelper.fromTextArray(
              headers: ['Tanggal', 'Jenis', 'Metode', 'Nominal', 'Keterangan'],
              data: transaksiList.map((tx) {
                return [
                  FormatHelper.tanggalPendek(tx.tanggal),
                  tx.tipe.label,
                  tx.metode.label,
                  FormatHelper.rupiah(
                    tx.signedAmount,
                    showPlus: tx.tipe == TipeTransaksi.titip,
                  ),
                  tx.keterangan.isEmpty ? '-' : tx.keterangan,
                ];
              }).toList(),
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
              cellStyle: const pw.TextStyle(fontSize: 9),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
            ),
        ],
      ),
    );

    final bytes = await doc.save();
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'rekap_${santri.nama.toLowerCase().replaceAll(' ', '_')}.pdf',
    );
  }

  Future<void> shareRekapSemuaPdf({
    required KasSummary kas,
    required List<SantriWithBalance> santriList,
  }) async {
    final doc = pw.Document();
    final profile = await ProfileService.instance.loadProfile();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          if (profile.namaPondok.isNotEmpty)
            pw.Text(
              profile.namaPondok,
              style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
            ),
          pw.Text(
            'Rekapitulasi Kas Titipan Santri',
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          if (profile.namaKamar.isNotEmpty || profile.namaWali.isNotEmpty)
            pw.Text(
              [
                if (profile.namaKamar.isNotEmpty) 'Kamar: ${profile.namaKamar}',
                if (profile.namaWali.isNotEmpty) 'Wali Kamar: ${profile.namaWali}',
              ].join('  |  '),
            ),
          pw.Text('Dicetak: ${FormatHelper.tanggalPendek(DateTime.now())}'),
          pw.Divider(),
          pw.SizedBox(height: 8),
          pw.Text('Total Saldo Semua Santri : ${FormatHelper.rupiah(kas.totalSaldo)}'),
          pw.Text('Total Tunai (Cash)       : ${FormatHelper.rupiah(kas.totalTunai)}'),
          pw.Text('Total Transfer           : ${FormatHelper.rupiah(kas.totalTransfer)}'),
          pw.Text('Jumlah Santri            : ${kas.jumlahSantri}'),
          pw.SizedBox(height: 16),
          pw.TableHelper.fromTextArray(
            headers: ['Nama Santri', 'Orangtua', 'No. WA', 'Saldo'],
            data: santriList.map((item) {
              return [
                item.santri.nama,
                item.santri.namaOrtu.isEmpty ? '-' : item.santri.namaOrtu,
                item.santri.noWaOrtu.isEmpty ? '-' : item.santri.noWaOrtu,
                FormatHelper.rupiah(item.saldo),
              ];
            }).toList(),
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
            cellStyle: const pw.TextStyle(fontSize: 9),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
          ),
        ],
      ),
    );

    final bytes = await doc.save();
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'rekap_kas_santri.pdf',
    );
  }

  Future<void> shareCsvAll() async {
    final db = DatabaseHelper.instance;
    final santriList = await db.getAllSantriWithBalance();
    final santriMap = {for (final s in santriList) s.santri.id: s.santri.nama};
    final transaksiList = await db.getAllTransaksi();

    final rows = <List<dynamic>>[
      ['Tanggal', 'Nama Santri', 'Jenis', 'Metode', 'Nominal', 'Keterangan'],
      for (final tx in transaksiList)
        [
          FormatHelper.tanggalPendek(tx.tanggal),
          santriMap[tx.santriId] ?? 'Santri #${tx.santriId}',
          tx.tipe.label,
          tx.metode.label,
          tx.signedAmount,
          tx.keterangan,
        ],
    ];

    final csvData = const CsvEncoder().convert(rows);
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, 'transaksi_dompet_santri.csv'));
    await file.writeAsString(csvData);
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path)], text: 'Export CSV Dompet Santri'),
    );
  }

  Future<void> shareBackupJson() async {
    final jsonText = await DatabaseHelper.instance.exportBackupJson();
    final dir = await getTemporaryDirectory();
    final stamp = DateTime.now().toIso8601String().split('T').first;
    final file = File(p.join(dir.path, 'backup_dompet_santri_$stamp.json'));
    await file.writeAsString(jsonText);
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path)], text: 'Backup Data Dompet Santri'),
    );
  }

  Future<int?> restoreBackupJson() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (result.isEmpty) return null;
    final path = result.single.path;
    if (path == null) return null;
    final content = await File(path).readAsString();
    return DatabaseHelper.instance.importBackupJson(content);
  }
}
