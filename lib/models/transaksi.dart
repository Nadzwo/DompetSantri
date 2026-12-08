enum TipeTransaksi {
  titip('titip', 'Titip Masuk'),
  ambil('ambil', 'Ambil Jajan');

  const TipeTransaksi(this.value, this.label);
  final String value;
  final String label;

  static TipeTransaksi fromValue(String? raw) {
    return TipeTransaksi.values.firstWhere(
      (e) => e.value == raw,
      orElse: () => TipeTransaksi.ambil,
    );
  }
}

enum MetodePembayaran {
  tunai('tunai', 'Tunai'),
  transfer('transfer', 'Transfer');

  const MetodePembayaran(this.value, this.label);
  final String value;
  final String label;

  static MetodePembayaran fromValue(String? raw) {
    return MetodePembayaran.values.firstWhere(
      (e) => e.value == raw,
      orElse: () => MetodePembayaran.tunai,
    );
  }
}

class Transaksi {
  const Transaksi({
    this.id,
    required this.santriId,
    required this.tipe,
    required this.metode,
    required this.nominal,
    this.keterangan = '',
    required this.tanggal,
    required this.createdAt,
  });

  final int? id;
  final int santriId;
  final TipeTransaksi tipe;
  final MetodePembayaran metode;
  final int nominal;
  final String keterangan;
  final DateTime tanggal;
  final DateTime createdAt;

  int get signedAmount =>
      tipe == TipeTransaksi.titip ? nominal : -nominal;

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'santri_id': santriId,
      'tipe': tipe.value,
      'metode': metode.value,
      'nominal': nominal,
      'keterangan': keterangan,
      'tanggal': tanggal.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory Transaksi.fromMap(Map<String, Object?> map) {
    return Transaksi(
      id: map['id'] as int?,
      santriId: (map['santri_id'] as int?) ?? 0,
      tipe: TipeTransaksi.fromValue(map['tipe'] as String?),
      metode: MetodePembayaran.fromValue(map['metode'] as String?),
      nominal: (map['nominal'] as int?) ?? 0,
      keterangan: (map['keterangan'] as String?) ?? '',
      tanggal: DateTime.tryParse((map['tanggal'] as String?) ?? '') ??
          DateTime.now(),
      createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}
