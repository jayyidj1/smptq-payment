# Traceability UI terhadap PRD Aplikasi SMPTQ

Status dokumen mencakup UI dan integrasi Supabase. Halaman admin yang tercantum
di bawah memakai RPC/Edge Function dan tidak lagi menyimpan perubahan hanya di
state lokal.

## Role dan navigasi

| Area | Public | SUPERUSER | USER | Siswa | Status UI |
| --- | --- | --- | --- | --- | --- |
| Portal awal dan cek pembayaran | Ya | melalui kembali ke portal | melalui kembali ke portal | melalui kembali ke portal | Ada |
| Dashboard admin | - | Ya | Ya | - | Ada |
| Master data | - | Ya | - | - | Ada |
| Data siswa | - | CRUD penuh | lihat/detail/reset/print | - | Ada |
| Pembayaran siswa admin | - | Ya | Ya | - | Ada |
| Keuangan/POS/Jenis pembayaran | - | Ya | - | - | Ada |
| Pemasukan/Pengeluaran | - | Ya | Ya | - | Ada |
| Laporan | - | Ya | Ya | - | Ada |
| Informasi | - | CRUD penuh | tambah/edit/preview tanpa hapus | published | Ada |
| Pengaturan | - | edit | baca saja | - | Ada |
| User, log, dan backup | - | Ya | - | - | Ada |
| Dashboard, pembayaran, profil siswa | - | - | - | Ya | Ada |

Program Keahlian, filter program, dan field program disembunyikan ketika level
sekolah dari tabel `setting` bukan senior.

## Modul halaman

| PRD | Halaman/alur UI | Implementasi |
| --- | --- | --- |
| 4.1 | Login/logout admin, validasi email/password, redirect role | `public_pages.dart`, `admin_shell.dart` |
| 4.2 | Login/logout siswa, validasi NIS/password | `public_pages.dart`, `student_database_pages.dart` |
| 4.3 | Kartu dashboard, informasi published, kalender tambah/hapus | `AdminDashboardPage` |
| 4.4 | Form cek publik dan hasil tagihan bulanan/bebas | `PublicPaymentCheckPage` |
| 4.5 | List/tambah/edit/status/hapus Tahun Pelajaran | `BasicCrudPage` + period spec |
| 4.6 | List/tambah/batch/edit/hapus dan tambah kelas inline | class spec + `StudentFormDialog` |
| 4.7 | List/tambah/batch/edit/hapus Program Keahlian kondisional | major spec |
| 4.8 | List 12 bulan Juli-Juni dan edit nama | `MonthsPage` |
| 4.9 | List/tambah/batch/edit/hapus POS | POS spec |
| 4.10 | Jenis pembayaran dan assignment Bulanan/Bebas | `PaymentTypesPage`, `TariffSetupPage` |
| 4.11 | List/form/detail/import/reset/print siswa | `StudentManagementPage` dan dialog terkait |
| 4.12 | Filter, batch lulus, daftar lulus, batalkan | `GraduationPage` |
| 4.13 | Kelas asal/tujuan dan batch kenaikan | `ClassPromotionPage` |
| 4.14 | Cari/detail, Bulanan/Bebas, bayar/batal/cicilan/hapus, kas, SMS, seluruh aksi print | `AdminStudentPaymentPage` dan panel pembayaran |
| 4.15 | CRUD/batch/search/pagination Pengeluaran | expense spec |
| 4.16 | CRUD/batch/search/pagination Pemasukan | income spec |
| 4.17 | Filter tanggal dan Export Excel Laporan Keuangan | `FinancialReportPage` |
| 4.18 | Filter, matriks, dan Export Excel Rekapitulasi | `RecapPage` |
| 4.19 | List/tambah/edit/preview/hapus role-aware Informasi | `InformationPage` |
| 4.20 | Pengaturan sekolah, logo, dan SMS Gateway | `SchoolSettingsPage` |
| 4.21 | List/tambah/edit/detail/reset/nonaktif user dan log | `UsersPage`, `ActivityLogsPage` |
| 4.22 | Profil/edit/ubah password admin tanpa edit role | `AdminProfilePage` |
| 4.23 | Informasi dan ringkasan sisa tagihan siswa | `StudentDashboardPage` |
| 4.24 | Ringkasan/daftar Bulanan dan Bebas siswa login | `StudentBillsPage` |
| 4.25 | Lihat/edit field yang diizinkan/ubah password siswa | `StudentProfilePage` |
| 4.26 | Kalender, tambah/hapus, import, template, summary | dashboard + `HolidayImportPage` |
| 4.27 | List/search/pagination log aktivitas | `ActivityLogsPage` |
| 4.28 | Maintenance dan download ZIP backup database | `BackupPage` |

## Print, export, dan import

Seluruh aksi UI yang diwajibkan PRD tersedia: kartu siswa tunggal/batch, semua
tagihan, kwitansi per tanggal, slip Bulanan tunggal/multiple, slip Bebas,
Export Excel laporan dan rekapitulasi, import siswa 13/14 kolom, import hari
libur 3 kolom, serta download kedua template.

## Integrasi saat ini

Supabase Auth, PostgreSQL, RLS, RPC admin/siswa, transaksi, import siswa,
pengaturan, audit log, dan snapshot backup sudah terhubung. Ekspor laporan dan
rekap tersedia sebagai CSV yang dapat disalin. Media upload, PDF/barcode,
file Excel native, ZIP SQL, dan pengiriman Zenziva tetap merupakan integrasi
file/provider terpisah; halaman database tidak menampilkan data contoh untuk
menggantikan integrasi tersebut.
