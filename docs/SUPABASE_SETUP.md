# Setup Supabase

Aplikasi Flutter membaca konfigurasi Supabase melalui `--dart-define` atau file
`dart_defines.json` (lihat template di `dart_defines.example.json`).

- `SUPABASE_URL`: `https://<PROJECT_REF>.supabase.co`
- `SUPABASE_PUBLISHABLE_KEY`: publishable key dari Supabase Dashboard

Publishable key aman digunakan pada aplikasi klien selama RLS dan validasi RPC
aktif. Jangan pernah menaruh database password, secret key, atau
`service_role` key di source Flutter maupun repository Git.

## 1. Deploy schema dan data awal

Dari folder `smptq_payment`, jalankan:

```powershell
npm install
npx supabase login
npx supabase link --project-ref <PROJECT_REF>
npx supabase db push
```

Perintah tersebut akan menjalankan seluruh migration secara berurutan di folder:

```text
supabase/migrations/
```

Alternatif tanpa CLI: buka Supabase Dashboard > SQL Editor, lalu jalankan file
migration di `supabase/migrations/` sesuai urutan tanggalnya.

## 2. Deploy Edge Function

Edge Function diperlukan untuk membuat akun siswa/admin, mengganti password
Auth, import siswa, backup snapshot, dan menghapus akun tanpa membocorkan
`service_role` key ke Flutter.

```powershell
npx supabase functions deploy admin-student --no-verify-jwt
npx supabase functions deploy admin-operations --no-verify-jwt
```

`verify_jwt` dimatikan pada gateway karena project memakai publishable key
baru. Function tetap memvalidasi access token pengguna dan role admin secara
eksplisit di dalam kode sebelum menjalankan operasi apa pun.

## 3. Buat akun SUPERUSER pertama

1. Buka Supabase Dashboard > Authentication > Users.
2. Pilih **Add user > Create new user**.
3. Gunakan email `admin@admin.com` (atau sesuaikan dengan baris seed pada tabel `public.users`).
4. Buat password baru yang kuat (minimal 6 karakter).
5. Aktifkan **Auto Confirm User**.
6. Setelah akun dibuat, matikan pendaftaran publik pada **Authentication > Providers > Email** karena aplikasi ini tidak mempunyai menu registrasi publik.

Saat login pertama dari Flutter, RPC `get_or_link_current_admin` otomatis
menghubungkan UUID Supabase Auth ke baris `public.users` berdasarkan email.

## 4. Aktifkan login siswa

Password lama dari MySQL tidak dimigrasikan. Setelah login sebagai
`SUPERUSER`/`USER`:

1. Buka **Data Siswa**.
2. Pilih **Reset Password** pada siswa terkait.
3. Masukkan password baru minimal 6 karakter.

Edge Function akan membuat akun Auth internal dengan pola:

```text
<NIS>@student.yps-miftahul-falah-diski.id
```

Siswa tetap memasukkan NIS dan password di UI; konversi ke email internal
dilakukan otomatis oleh repository Flutter.

## 5. Menjalankan Flutter

Salin `dart_defines.example.json` menjadi `dart_defines.json`, isi dengan URL
dan publishable key project Anda, lalu jalankan:

```powershell
flutter run --dart-define-from-file=dart_defines.json
```

Atau kirim langsung via `--dart-define`:

```powershell
flutter run `
  --dart-define=SUPABASE_URL=https://<PROJECT_REF>.supabase.co `
  --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_xxx
```

## 6. Verifikasi

```powershell
dart analyze lib test
flutter test
```

Setelah migration aktif, portal akan memuat konfigurasi sekolah, kelas,
periode, jenis pembayaran, informasi, serta data awal dari migration.
