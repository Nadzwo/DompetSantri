<p align="center">
  <img src="assets/icon/app_icon_full.png" alt="Logo Dompet Santri" width="96" />
</p>

<h1 align="center">Dompet Santri</h1>

<p align="center">
  Aplikasi Android <strong>offline-first</strong> untuk Wali Kamar pesantren dalam mencatat uang titipan orangtua santri, pengeluaran jajan harian, talangan, hingga laporan ke wali santri.
</p>

<p align="center">
  <strong>Versi 1.1.0</strong> · Dibangun dengan Flutter & SQLite
</p>

---

## Fitur Utama

- **Ringkasan Kas Real-Time**: Memantau total saldo titipan seluruh santri dengan pemisahan kas **Tunai (di tangan)** dan **Transfer (rekening)**.
- **Manajemen Data Santri**: Catat nama santri, nama orangtua, nomor WhatsApp orangtua, catatan khusus, serta **batas jajan opsional** (Harian / Mingguan).
- **Pencatatan & Edit Transaksi Cepat**:
  - Pilihan transaksi **Titip Masuk** atau **Ambil Jajan** dengan metode **Tunai / Transfer** dan tombol nominal cepat.
  - **Peringatan Lembut**: Memberi notifikasi otomatis jika penarikan melebihi batas jajan atau membuat saldo menjadi minus (**Talangan / Kasbon**), tetap bisa dilanjutkan untuk kondisi darurat, dan otomatis terpotong saat orangtua menitipkan uang kembali.
  - **Edit Transaksi**: Tap baris riwayat transaksi di detail santri untuk mengubah nominal, metode, keterangan, atau tanggal.
- **Laporan ke Orangtua**:
  - **1-Klik Kirim Rekap WhatsApp** dengan **Template Pesan Custom** (mendukung kode otomatis `{ortu}`, `{santri}`, `{saldo}`, `{batas}`, `{riwayat}`, `{tanggal}`, `{wali}`, `{kamar}`, `{pondok}`).
  - **Opsional WhatsApp Otomatis (Fonnte)**: Dukungan API Token Fonnte dan jadwal kirim mingguan di latar belakang.
  - **Export PDF & CSV**: Cetak laporan mutasi per santri maupun rekap seluruh santri ke PDF, serta ekspor seluruh transaksi ke CSV.
- **Profil Wali Kamar**: Simpan nama wali kamar, nama kamar/asrama, dan nama pondok pesantren untuk tampil di Beranda, kop laporan PDF, dan template WhatsApp.
- **Keamanan & Backup Data**:
  - Opsional kunci aplikasi dengan **PIN (4-6 digit)** dan **Sidik Jari (Biometrik)**.
  - **Backup & Restore JSON** berbasis database SQLite lokal.

---

## Struktur Proyek

```text
lib/
├── data/
│   └── database_helper.dart       # SQLite schema, CRUD, agregasi kas, backup/restore JSON
├── models/
│   ├── ringkasan.dart             # Model KasSummary dan SantriWithBalance
│   ├── santri.dart                # Model data Santri dan LimitType
│   └── transaksi.dart             # Model Transaksi, TipeTransaksi, MetodePembayaran
├── screens/
│   ├── about_screen.dart          # Informasi versi, credits, dan patch notes
│   ├── home_screen.dart           # Beranda, ringkasan kas, pencarian, dan daftar santri
│   ├── pin_lock_screen.dart       # Layar kunci PIN & biometrik
│   ├── santri_detail_screen.dart  # Saldo, progress batas jajan, laporan, dan riwayat
│   ├── santri_form_sheet.dart     # Formulir tambah/edit santri
│   ├── settings_screen.dart       # Profil, keamanan, template WA, Fonnte, export, backup
│   └── transaksi_form_sheet.dart  # Formulir catat/edit transaksi + peringatan lembut
├── services/
│   ├── export_service.dart        # Generator PDF, CSV, dan backup/restore file
│   ├── fonnte_service.dart        # Integrasi Fonnte API & penjadwal mingguan WorkManager
│   ├── format_helper.dart         # Format Rupiah, tanggal, normalisasi WA, template pesan
│   ├── profile_service.dart       # Penyimpanan profil wali kamar
│   └── security_service.dart      # Manajemen PIN & autentikasi biometrik
├── theme/
│   └── app_theme.dart             # Tema Material 3 dan palet warna
└── main.dart                      # Entry point aplikasi dan gerbang kunci PIN
```

---

## Menjalankan & Build Lokal

Pastikan **Flutter SDK** dan **Android SDK** sudah terpasang, lalu jalankan perintah berikut di direktori proyek:

```bash
# 1. Unduh dependensi
flutter pub get

# 2. Jalankan analisis statis & pengujian unit/widget
dart analyze
flutter test

# 3. Jalankan di perangkat atau emulator Android
flutter run

# 4. Build APK release
flutter build apk --release
```

Hasil build APK akan tersimpan di `build/app/outputs/flutter-apk/app-release.apk`.

---

## Catatan Pembaruan (Patch Notes)

### v1.1.0
- Penambahan **Profil Wali Kamar** (Nama Wali, Nama Kamar, Nama Pondok) yang terhubung ke Beranda, kop PDF, dan template WhatsApp.
- Penambahan **Custom Template Pesan WhatsApp** dengan kode sisipan otomatis.
- Penambahan fitur **Edit Transaksi** langsung dari halaman Detail Santri.
- Penambahan halaman **Tentang Aplikasi**, informasi versi, credits, dan patch notes.
- Perbaikan *SafeArea* pada *bottom sheet*, kontras border WCAG 1.4.11, dan akurasi panjang PIN.

### v1.0.0
- Rilis awal pencatatan uang titipan & jajan santri offline berbasis SQLite.
- Ringkasan kas Tunai vs Transfer, peringatan batas jajan & talangan, kirim rekap WhatsApp, Export PDF/CSV, Backup/Restore JSON, dan Kunci PIN/Sidik Jari.

---

## Pengembang

- **Nama**: Maulana Hafidz Wibowo
- **Email**: [maulanahafidzwibowo@gmail.com](mailto:maulanahafidzwibowo@gmail.com)
- **Instagram**: [@maulhdz](https://instagram.com/maulhdz)
