# Integrasi Database `spps` ke Supabase

Aplikasi Flutter sekarang menggunakan Supabase PostgreSQL, Supabase Auth, dan
RPC. Laragon serta API CodeIgniter tidak dipakai oleh runtime aplikasi.

## Sumber struktur

Sumber kebenaran skema database berada pada seluruh file migration di folder
`supabase/migrations/`. (Dump SQL legacy di folder `db/` tidak digunakan oleh
runtime aplikasi dan diabaikan dari version control.)

Tabel yang dipetakan di PostgreSQL: `user_roles`, `users`, `logs`,
`class`, `majors`, `student`, `period`, `pos`, `payment`, `month`, `bulan`,
`bebas`, `bebas_pay`, `setting`, `kredit`, `debit`, `holiday`, `letter`,
`information`, dan `log_trx`.

## RPC database

RPC yang dipakai Flutter:

```text
POST /rest/v1/rpc/get_bootstrap
POST /rest/v1/rpc/admin_get_resource
POST /rest/v1/rpc/admin_mutate
```

Migration database berada di:

```text
supabase/migrations/
```

RPC bootstrap hanya mengirim data master non-sensitif:

- branding sekolah;
- periode;
- kelas;
- bulan;
- POS;
- jenis pembayaran;
- informasi published.

Data siswa, user, transaksi, nomor telepon orang tua, hash password, serta
kredensial SMS tidak diekspos dari RPC bootstrap. Akses siswa/admin diperiksa
oleh Supabase Auth, RPC security checks, RLS, dan Edge Function.

`admin_get_resource` menyediakan data dashboard, seluruh master, tarif,
jurnal, laporan, informasi, pengaturan, user, kalender, log, profil, dan
ringkasan backup. `admin_mutate` menangani CRUD, assignment tarif, kelulusan,
kenaikan kelas, pembayaran bulanan/bebas, jurnal, pengaturan, dan kalender.
Keduanya hanya dapat dipanggil pengguna `authenticated` dan tetap memeriksa
role pada database.

Edge Function yang dipakai:

- `admin-student`: membuat/mengubah/menghapus akun siswa dan reset password;
- `admin-operations`: akun admin, import siswa, dan snapshot backup database.

Project Supabase Flutter bisa diganti saat build:

```powershell
flutter run -d chrome `
  --dart-define=SUPABASE_URL=https://PROJECT.supabase.co `
  --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_xxx
```

Petunjuk deployment lengkap tersedia di `docs/SUPABASE_SETUP.md`.
