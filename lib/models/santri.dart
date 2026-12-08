enum LimitType {
  none('none', 'Tanpa Batas'),
  daily('daily', 'Harian'),
  weekly('weekly', 'Mingguan');

  const LimitType(this.value, this.label);
  final String value;
  final String label;

  static LimitType fromValue(String? raw) {
    return LimitType.values.firstWhere(
      (e) => e.value == raw,
      orElse: () => LimitType.none,
    );
  }
}

class Santri {
  const Santri({
    this.id,
    required this.nama,
    this.namaOrtu = '',
    this.noWaOrtu = '',
    this.limitType = LimitType.none,
    this.limitAmount = 0,
    this.catatan = '',
    required this.createdAt,
  });

  final int? id;
  final String nama;
  final String namaOrtu;
  final String noWaOrtu;
  final LimitType limitType;
  final int limitAmount;
  final String catatan;
  final DateTime createdAt;

  String get inisial {
    final parts = nama.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'S';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts[1][0]).toUpperCase();
  }

  Santri copyWith({
    int? id,
    String? nama,
    String? namaOrtu,
    String? noWaOrtu,
    LimitType? limitType,
    int? limitAmount,
    String? catatan,
    DateTime? createdAt,
  }) {
    return Santri(
      id: id ?? this.id,
      nama: nama ?? this.nama,
      namaOrtu: namaOrtu ?? this.namaOrtu,
      noWaOrtu: noWaOrtu ?? this.noWaOrtu,
      limitType: limitType ?? this.limitType,
      limitAmount: limitAmount ?? this.limitAmount,
      catatan: catatan ?? this.catatan,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'nama': nama,
      'nama_ortu': namaOrtu,
      'no_wa_ortu': noWaOrtu,
      'limit_type': limitType.value,
      'limit_amount': limitAmount,
      'catatan': catatan,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory Santri.fromMap(Map<String, Object?> map) {
    return Santri(
      id: map['id'] as int?,
      nama: (map['nama'] as String?) ?? '',
      namaOrtu: (map['nama_ortu'] as String?) ?? '',
      noWaOrtu: (map['no_wa_ortu'] as String?) ?? '',
      limitType: LimitType.fromValue(map['limit_type'] as String?),
      limitAmount: (map['limit_amount'] as int?) ?? 0,
      catatan: (map['catatan'] as String?) ?? '',
      createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}
