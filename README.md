# Portal Pembayaran Sekolah (Flutter + Supabase)

Aplikasi pembayaran sekolah berbasis **Flutter** dan **Supabase** (PostgreSQL, Auth, RLS, RPC, dan Edge Functions) untuk pengelolaan tagihan bulanan (SPP), tagihan bebas/cicilan, jurnal kas, laporan keuangan, serta portal siswa dan cek tagihan publik.

![Preview Aplikasi Portal Pembayaran Sekolah](docs/screenshots/preview.jpg)

## Fitur Utama

- **Portal Publik**: Cek status tagihan siswa berdasarkan tahun ajaran dan NIS.
- **Portal Siswa**: Dashboard ringkasan tagihan, daftar tagihan bulanan & bebas, profil siswa, ubah password, serta **simulasi pembayaran Virtual Account** (mode demo/simulasi, bukan payment gateway produksi).
- **Panel Admin (`SUPERUSER` & `USER`)**:
  - Dashboard ringkasan transaksi & kalender hari libur.
  - Manajemen Master Data (Tahun Pelajaran, Kelas, Program Keahlian, Bulan, POS, Jenis Pembayaran & Tarif).
  - Manajemen Siswa (CRUD, import batch, reset password, kenaikan kelas, kelulusan).
  - Transaksi pembayaran bulanan & bebas, jurnal pemasukan/pengeluaran, laporan keuangan, dan rekapitulasi.
  - Manajemen informasi/pengumuman, pengaturan sekolah, manajemen user, log aktivitas, dan snapshot backup.

## Prasyarat

- Flutter SDK (Dart `^3.11.5`)
- Project [Supabase](https://supabase.com/) (untuk database PostgreSQL, Auth, dan Edge Functions)
- Node.js & npm (opsional, untuk Supabase CLI saat deploy migration & Edge Functions)

## Konfigurasi & Menjalankan Aplikasi

1. **Siapkan backend Supabase**
   Ikuti panduan lengkap pada [docs/SUPABASE_SETUP.md](docs/SUPABASE_SETUP.md) untuk menjalankan migration di `supabase/migrations/` dan deploy Edge Functions (`admin-student` & `admin-operations`).

2. **Install dependensi Flutter**
   ```powershell
   flutter pub get
   ```

3. **Siapkan konfigurasi Supabase (tidak di-commit ke Git)**
   Salin file contoh [dart_defines.example.json](dart_defines.example.json) menjadi `dart_defines.json`, lalu isi dengan URL dan publishable key project Supabase Anda:
   ```json
   {
     "SUPABASE_URL": "https://YOUR_PROJECT_REF.supabase.co",
     "SUPABASE_PUBLISHABLE_KEY": "sb_publishable_YOUR_KEY_HERE",
     "SUPABASE_STUDENT_EMAIL_DOMAIN": "student.yps-miftahul-falah-diski.id",
     "SUPABASE_LEGACY_STUDENT_EMAIL_DOMAIN": "student.smp-tq-al-ikhlas.id"
   }
   ```

4. **Jalankan aplikasi**
   ```powershell
   flutter run --dart-define-from-file=dart_defines.json
   ```
   Atau langsung lewat argumen `--dart-define`:
   ```powershell
   flutter run `
     --dart-define=SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co `
     --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_YOUR_KEY_HERE
   ```

## Catatan Keamanan & Simulasi

- Jangan pernah menaruh `SUPABASE_SERVICE_ROLE_KEY`, database password, atau `dart_defines.json` di repository.
- Fitur pembayaran Virtual Account di portal siswa menggunakan RPC simulasi (`student_create_dummy_payment` & `student_complete_dummy_payment`) untuk kebutuhan demo/pengujian, bukan integrasi payment gateway produksi.
- Untuk rilis Android produksi, ganti `applicationId` dan konfigurasi signing release di `android/app/build.gradle.kts`.

## Verifikasi & Testing

```powershell
dart analyze lib test
flutter test
```

## Dokumentasi Tambahan

- [Panduan Setup Supabase](docs/SUPABASE_SETUP.md)
- [Arsitektur & Integrasi Database](docs/DATABASE_INTEGRATION.md)
- [Matriks Traceability UI](docs/PRD_UI_TRACEABILITY.md)

## Lisensi

Proyek ini dilisensikan di bawah [MIT License](LICENSE).
