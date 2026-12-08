import 'package:shared_preferences/shared_preferences.dart';

class WaliProfile {
  const WaliProfile({
    this.namaWali = '',
    this.namaKamar = '',
    this.namaPondok = '',
  });

  final String namaWali;
  final String namaKamar;
  final String namaPondok;

  bool get isEmpty =>
      namaWali.trim().isEmpty &&
      namaKamar.trim().isEmpty &&
      namaPondok.trim().isEmpty;

  String get subtitleRingkas {
    final parts = <String>[
      if (namaKamar.trim().isNotEmpty) namaKamar.trim(),
      if (namaPondok.trim().isNotEmpty) namaPondok.trim(),
      if (namaKamar.trim().isEmpty &&
          namaPondok.trim().isEmpty &&
          namaWali.trim().isNotEmpty)
        namaWali.trim(),
    ];
    return parts.join(' · ');
  }
}

class ProfileService {
  ProfileService._();
  static final ProfileService instance = ProfileService._();

  static const _namaWaliKey = 'profile_nama_wali';
  static const _namaKamarKey = 'profile_nama_kamar';
  static const _namaPondokKey = 'profile_nama_pondok';

  Future<WaliProfile> loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    return WaliProfile(
      namaWali: prefs.getString(_namaWaliKey) ?? '',
      namaKamar: prefs.getString(_namaKamarKey) ?? '',
      namaPondok: prefs.getString(_namaPondokKey) ?? '',
    );
  }

  Future<void> saveProfile(WaliProfile profile) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_namaWaliKey, profile.namaWali.trim());
    await prefs.setString(_namaKamarKey, profile.namaKamar.trim());
    await prefs.setString(_namaPondokKey, profile.namaPondok.trim());
  }
}
