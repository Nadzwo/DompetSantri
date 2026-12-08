import 'dart:convert';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../models/ringkasan.dart';
import '../models/santri.dart';
import '../models/transaksi.dart';

class DatabaseHelper {
  DatabaseHelper({this.customDbPath});

  static DatabaseHelper instance = DatabaseHelper();

  final String? customDbPath;
  Database? _database;

  Future<Database> get database async {
    if (_database != null && _database!.isOpen) {
      return _database!;
    }
    _database = await _initDb();
    return _database!;
  }

  Future<Database> _initDb() async {
    final dbPath = customDbPath ?? p.join(await getDatabasesPath(), 'dompet_santri.db');
    return openDatabase(
      dbPath,
      version: 1,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE santri (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            nama TEXT NOT NULL,
            nama_ortu TEXT NOT NULL DEFAULT '',
            no_wa_ortu TEXT NOT NULL DEFAULT '',
            limit_type TEXT NOT NULL DEFAULT 'none',
            limit_amount INTEGER NOT NULL DEFAULT 0,
            catatan TEXT NOT NULL DEFAULT '',
            created_at TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE transaksi (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            santri_id INTEGER NOT NULL,
            tipe TEXT NOT NULL,
            metode TEXT NOT NULL,
            nominal INTEGER NOT NULL,
            keterangan TEXT NOT NULL DEFAULT '',
            tanggal TEXT NOT NULL,
            created_at TEXT NOT NULL,
            FOREIGN KEY (santri_id) REFERENCES santri (id) ON DELETE CASCADE
          )
        ''');

        await db.execute(
          'CREATE INDEX idx_transaksi_santri_tanggal ON transaksi (santri_id, tanggal DESC)',
        );
      },
    );
  }

  Future<void> close() async {
    if (_database != null && _database!.isOpen) {
      await _database!.close();
      _database = null;
    }
  }

  // --- Santri CRUD ---

  Future<int> insertSantri(Santri santri) async {
    final db = await database;
    return db.insert('santri', santri.toMap());
  }

  Future<int> updateSantri(Santri santri) async {
    if (santri.id == null) {
      throw ArgumentError('Santri ID tidak boleh kosong saat update.');
    }
    final db = await database;
    return db.update(
      'santri',
      santri.toMap(),
      where: 'id = ?',
      whereArgs: [santri.id],
    );
  }

  Future<int> deleteSantri(int id) async {
    final db = await database;
    return db.delete('santri', where: 'id = ?', whereArgs: [id]);
  }

  Future<Santri?> getSantriById(int id) async {
    final db = await database;
    final rows = await db.query('santri', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return Santri.fromMap(rows.first);
  }

  // --- Transaksi CRUD ---

  Future<int> insertTransaksi(Transaksi transaksi) async {
    final db = await database;
    return db.insert('transaksi', transaksi.toMap());
  }

  Future<int> updateTransaksi(Transaksi transaksi) async {
    if (transaksi.id == null) {
      throw ArgumentError('Transaksi ID tidak boleh kosong saat update.');
    }
    final db = await database;
    return db.update(
      'transaksi',
      transaksi.toMap(),
      where: 'id = ?',
      whereArgs: [transaksi.id],
    );
  }

  Future<int> deleteTransaksi(int id) async {
    final db = await database;
    return db.delete('transaksi', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<Transaksi>> getTransaksiBySantri(int santriId) async {
    final db = await database;
    final rows = await db.query(
      'transaksi',
      where: 'santri_id = ?',
      whereArgs: [santriId],
      orderBy: 'tanggal DESC, id DESC',
    );
    return rows.map(Transaksi.fromMap).toList();
  }

  Future<List<Transaksi>> getAllTransaksi() async {
    final db = await database;
    final rows = await db.query(
      'transaksi',
      orderBy: 'tanggal DESC, id DESC',
    );
    return rows.map(Transaksi.fromMap).toList();
  }

  // --- Aggregations ---

  DateTime _startOfToday(DateTime now) => DateTime(now.year, now.month, now.day);

  DateTime _startOfWeek(DateTime now) {
    final today = _startOfToday(now);
    // Senin = weekday 1
    return today.subtract(Duration(days: today.weekday - 1));
  }

  Future<List<SantriWithBalance>> getAllSantriWithBalance({DateTime? now}) async {
    final db = await database;
    final refNow = now ?? DateTime.now();
    final todayStartIso = _startOfToday(refNow).toIso8601String();
    final weekStartIso = _startOfWeek(refNow).toIso8601String();

    final rows = await db.rawQuery('''
      SELECT
        s.*,
        COALESCE(SUM(CASE WHEN t.tipe = 'titip' THEN t.nominal WHEN t.tipe = 'ambil' THEN -t.nominal ELSE 0 END), 0) AS saldo,
        COALESCE(SUM(CASE WHEN t.tipe = 'ambil' AND t.tanggal >= ? THEN t.nominal ELSE 0 END), 0) AS pemakaian_hari_ini,
        COALESCE(SUM(CASE WHEN t.tipe = 'ambil' AND t.tanggal >= ? THEN t.nominal ELSE 0 END), 0) AS pemakaian_minggu_ini
      FROM santri s
      LEFT JOIN transaksi t ON t.santri_id = s.id
      GROUP BY s.id
      ORDER BY LOWER(s.nama) ASC
    ''', [todayStartIso, weekStartIso]);

    return rows.map((row) {
      return SantriWithBalance(
        santri: Santri.fromMap(row),
        saldo: (row['saldo'] as int?) ?? 0,
        pemakaianHariIni: (row['pemakaian_hari_ini'] as int?) ?? 0,
        pemakaianMingguIni: (row['pemakaian_minggu_ini'] as int?) ?? 0,
      );
    }).toList();
  }

  Future<SantriWithBalance?> getSantriWithBalance(int santriId, {DateTime? now}) async {
    final list = await getAllSantriWithBalance(now: now);
    for (final item in list) {
      if (item.santri.id == santriId) return item;
    }
    return null;
  }

  Future<KasSummary> getKasSummary() async {
    final db = await database;
    final kasRows = await db.rawQuery('''
      SELECT
        COALESCE(SUM(CASE WHEN tipe = 'titip' THEN nominal WHEN tipe = 'ambil' THEN -nominal ELSE 0 END), 0) AS total_saldo,
        COALESCE(SUM(CASE WHEN metode = 'tunai' AND tipe = 'titip' THEN nominal WHEN metode = 'tunai' AND tipe = 'ambil' THEN -nominal ELSE 0 END), 0) AS total_tunai,
        COALESCE(SUM(CASE WHEN metode = 'transfer' AND tipe = 'titip' THEN nominal WHEN metode = 'transfer' AND tipe = 'ambil' THEN -nominal ELSE 0 END), 0) AS total_transfer
      FROM transaksi
    ''');

    final santriList = await getAllSantriWithBalance();
    final minusCount = santriList.where((s) => s.saldo < 0).length;

    final row = kasRows.first;
    return KasSummary(
      totalSaldo: (row['total_saldo'] as int?) ?? 0,
      totalTunai: (row['total_tunai'] as int?) ?? 0,
      totalTransfer: (row['total_transfer'] as int?) ?? 0,
      jumlahSantri: santriList.length,
      jumlahMinus: minusCount,
    );
  }

  // --- Backup & Restore JSON ---

  Future<String> exportBackupJson() async {
    final db = await database;
    final santriRows = await db.query('santri', orderBy: 'id ASC');
    final transaksiRows = await db.query('transaksi', orderBy: 'id ASC');
    final payload = {
      'app': 'dompet_santri',
      'version': 1,
      'exported_at': DateTime.now().toIso8601String(),
      'santri': santriRows,
      'transaksi': transaksiRows,
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  Future<int> importBackupJson(String jsonString) async {
    final decoded = jsonDecode(jsonString);
    if (decoded is! Map<String, dynamic> || decoded['app'] != 'dompet_santri') {
      throw const FormatException('Format file backup tidak valid untuk Dompet Santri.');
    }

    final santriList = decoded['santri'];
    final transaksiList = decoded['transaksi'];
    if (santriList is! List || transaksiList is! List) {
      throw const FormatException('Struktur data backup rusak.');
    }

    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('transaksi');
      await txn.delete('santri');

      for (final raw in santriList) {
        if (raw is! Map<String, dynamic> || (raw['nama'] as String?)?.trim().isEmpty != false) {
          throw const FormatException('Data santri pada file backup tidak valid.');
        }
        await txn.insert('santri', raw);
      }
      for (final raw in transaksiList) {
        if (raw is! Map<String, dynamic> ||
            raw['santri_id'] is! int ||
            raw['nominal'] is! int) {
          throw const FormatException('Data transaksi pada file backup tidak valid.');
        }
        await txn.insert('transaksi', raw);
      }
    });

    return santriList.length;
  }
}
