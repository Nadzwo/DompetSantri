import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:dompet_santri/data/database_helper.dart';
import 'package:dompet_santri/models/santri.dart';
import 'package:dompet_santri/models/transaksi.dart';
import 'package:dompet_santri/services/format_helper.dart';
import 'package:dompet_santri/services/profile_service.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late DatabaseHelper db;

  setUp(() async {
    db = DatabaseHelper(customDbPath: inMemoryDatabasePath);
    await db.database;
  });

  tearDown(() async {
    await db.close();
  });

  test('Santri CRUD, Tunai vs Transfer KasSummary, and Talangan offset', () async {
    final now = DateTime(2026, 12, 8, 10, 0);
    final ahmadId = await db.insertSantri(
      Santri(
        nama: 'Ahmad Fauzan',
        namaOrtu: 'Bapak Hendra',
        noWaOrtu: '081234567890',
        limitType: LimitType.daily,
        limitAmount: 15000,
        createdAt: now,
      ),
    );
    final bilalId = await db.insertSantri(
      Santri(
        nama: 'Bilal Ramadhan',
        limitType: LimitType.none,
        createdAt: now,
      ),
    );

    // Ahmad titip transfer 100.000, ambil tunai 20.000 (melebihi limit harian 15.000)
    await db.insertTransaksi(Transaksi(
      santriId: ahmadId,
      tipe: TipeTransaksi.titip,
      metode: MetodePembayaran.transfer,
      nominal: 100000,
      tanggal: now,
      createdAt: now,
    ));
    await db.insertTransaksi(Transaksi(
      santriId: ahmadId,
      tipe: TipeTransaksi.ambil,
      metode: MetodePembayaran.tunai,
      nominal: 20000,
      tanggal: now,
      createdAt: now,
    ));

    // Bilal belum titip, langsung ambil tunai 10.000 (Talangan/minus)
    await db.insertTransaksi(Transaksi(
      santriId: bilalId,
      tipe: TipeTransaksi.ambil,
      metode: MetodePembayaran.tunai,
      nominal: 10000,
      tanggal: now,
      createdAt: now,
    ));

    final kas = await db.getKasSummary();
    expect(kas.totalSaldo, 70000);
    expect(kas.totalTransfer, 100000);
    expect(kas.totalTunai, -30000);
    expect(kas.jumlahSantri, 2);
    expect(kas.jumlahMinus, 1);

    final ahmad = await db.getSantriWithBalance(ahmadId, now: now);
    expect(ahmad, isNotNull);
    expect(ahmad!.saldo, 80000);
    expect(ahmad.isOverLimit, isTrue);

    final bilal = await db.getSantriWithBalance(bilalId, now: now);
    expect(bilal!.saldo, -10000);
    expect(bilal.isMinus, isTrue);

    // Orangtua Bilal titip 50.000 -> saldo otomatis terpotong talangan menjadi 40.000
    await db.insertTransaksi(Transaksi(
      santriId: bilalId,
      tipe: TipeTransaksi.titip,
      metode: MetodePembayaran.tunai,
      nominal: 50000,
      tanggal: now,
      createdAt: now,
    ));

    final bilalAfter = await db.getSantriWithBalance(bilalId, now: now);
    expect(bilalAfter!.saldo, 40000);
    expect(bilalAfter.isMinus, isFalse);
  });

  test('Backup JSON export and restore roundtrip', () async {
    final now = DateTime(2026, 12, 8, 10, 0);
    final id = await db.insertSantri(Santri(nama: 'Zaid', createdAt: now));
    await db.insertTransaksi(Transaksi(
      santriId: id,
      tipe: TipeTransaksi.titip,
      metode: MetodePembayaran.tunai,
      nominal: 50000,
      tanggal: now,
      createdAt: now,
    ));

    final backup = await db.exportBackupJson();
    await db.deleteSantri(id);
    expect((await db.getAllSantriWithBalance()).length, 0);

    final restoredCount = await db.importBackupJson(backup);
    expect(restoredCount, 1);
    final list = await db.getAllSantriWithBalance();
    expect(list.length, 1);
    expect(list.first.saldo, 50000);
  });

  test('updateTransaksi recalculates saldo and kas breakdown', () async {
    final now = DateTime(2026, 12, 8, 10, 0);
    final id = await db.insertSantri(Santri(nama: 'Umar', createdAt: now));
    final txId = await db.insertTransaksi(Transaksi(
      santriId: id,
      tipe: TipeTransaksi.titip,
      metode: MetodePembayaran.tunai,
      nominal: 50000,
      tanggal: now,
      createdAt: now,
    ));

    await db.updateTransaksi(Transaksi(
      id: txId,
      santriId: id,
      tipe: TipeTransaksi.titip,
      metode: MetodePembayaran.transfer,
      nominal: 75000,
      keterangan: 'Koreksi nominal',
      tanggal: now,
      createdAt: now,
    ));

    final kas = await db.getKasSummary();
    expect(kas.totalSaldo, 75000);
    expect(kas.totalTunai, 0);
    expect(kas.totalTransfer, 75000);
  });

  test('importBackupJson rejects invalid backup payload', () async {
    expect(
      () => db.importBackupJson('{"app":"other","santri":[],"transaksi":[]}'),
      throwsFormatException,
    );
  });

  test('FormatHelper normalisasiWa and rupiah', () {
    expect(FormatHelper.normalisasiWa('0812-3456-7890'), '6281234567890');
    expect(FormatHelper.normalisasiWa('+62 812 3456 7890'), '6281234567890');
    expect(FormatHelper.rupiah(-15000), '-Rp 15.000');
  });

  test('FormatHelper buatRekapWhatsApp supports custom template safely', () async {
    final now = DateTime(2026, 12, 8, 10, 0);
    final id = await db.insertSantri(
      Santri(nama: 'Fulan', namaOrtu: 'Bapak Ali', createdAt: now),
    );
    await db.insertTransaksi(Transaksi(
      santriId: id,
      tipe: TipeTransaksi.titip,
      metode: MetodePembayaran.tunai,
      nominal: 50000,
      tanggal: now,
      createdAt: now,
    ));
    final info = await db.getSantriWithBalance(id, now: now);
    final txs = await db.getTransaksiBySantri(id);

    final custom = FormatHelper.buatRekapWhatsApp(
      info: info!,
      transaksiTerbaru: txs,
      customTemplate:
          'Halo {ortu}, saldo {santri}: {saldo}\n{batas}\n{kamar} - {pondok}\nSalam, {wali}',
      profile: const WaliProfile(
        namaWali: 'Ustadz Maulana',
        namaKamar: 'Kamar Umar',
        namaPondok: 'Pondok Darussalam',
      ),
    );
    expect(custom, contains('Halo Bapak Ali, saldo Fulan: Sisa saldo: *Rp 50.000*'));
    expect(custom, contains('Kamar Umar - Pondok Darussalam'));
    expect(custom, contains('Salam, Ustadz Maulana'));
    expect(custom, isNot(contains('{ortu}')));
    expect(custom, isNot(contains('{wali}')));
    expect(custom, isNot(contains('\n\n\n')));
  });
}
