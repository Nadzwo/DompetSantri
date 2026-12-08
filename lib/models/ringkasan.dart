import 'santri.dart';

class SantriWithBalance {
  const SantriWithBalance({
    required this.santri,
    required this.saldo,
    required this.pemakaianHariIni,
    required this.pemakaianMingguIni,
  });

  final Santri santri;
  final int saldo;
  final int pemakaianHariIni;
  final int pemakaianMingguIni;

  bool get isMinus => saldo < 0;

  int get pemakaianPeriodeLimit {
    switch (santri.limitType) {
      case LimitType.daily:
        return pemakaianHariIni;
      case LimitType.weekly:
        return pemakaianMingguIni;
      case LimitType.none:
        return 0;
    }
  }

  bool get isOverLimit {
    if (santri.limitType == LimitType.none || santri.limitAmount <= 0) {
      return false;
    }
    return pemakaianPeriodeLimit > santri.limitAmount;
  }

  bool willExceedLimit(int additionalSpend) {
    if (santri.limitType == LimitType.none || santri.limitAmount <= 0) {
      return false;
    }
    return (pemakaianPeriodeLimit + additionalSpend) > santri.limitAmount;
  }
}

class KasSummary {
  const KasSummary({
    required this.totalSaldo,
    required this.totalTunai,
    required this.totalTransfer,
    required this.jumlahSantri,
    required this.jumlahMinus,
  });

  final int totalSaldo;
  final int totalTunai;
  final int totalTransfer;
  final int jumlahSantri;
  final int jumlahMinus;

  static const empty = KasSummary(
    totalSaldo: 0,
    totalTunai: 0,
    totalTransfer: 0,
    jumlahSantri: 0,
    jumlahMinus: 0,
  );
}
