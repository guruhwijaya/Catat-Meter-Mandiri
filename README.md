# Meter Mandiri — Panduan Setup

Ini bagian yang harus kamu lakukan sendiri lewat website, satu kali di awal.

## 1. Buat proyek Supabase (gratis)
1. Buka https://supabase.com, daftar/masuk, klik **New Project**.
2. Isi nama proyek (misal "meter-mandiri"), buat password database (simpan baik-baik), pilih region **Singapore** (paling dekat).
3. Tunggu beberapa menit sampai proyek selesai dibuat.

## 2. Jalankan skema database
1. Di dashboard Supabase, buka menu **SQL Editor** di sisi kiri.
2. Buka file `schema.sql` di folder ini, salin semua isinya, tempel ke SQL Editor, klik **Run**.
3. Kalau muncul error soal bucket storage belum ada, lanjut ke langkah 3 dulu, baru jalankan ulang bagian storage policy di paling bawah file.

## 3. Buat tempat penyimpanan foto
1. Di dashboard, buka menu **Storage** → **New bucket**.
2. Nama bucket: `foto-meter` (harus persis ini, huruf kecil semua).
3. Set **Public bucket** = aktif (supaya foto bisa ditampilkan di halaman admin tanpa ribet).

## 4. Isi data pelanggan
1. Buka menu **Table Editor** → tabel `pelanggan`.
2. Isi baris untuk tiap pelanggan: `nomor_pelanggan`, `nama`, dst. Bisa juga impor dari file CSV lewat tombol **Insert** → **Import data from CSV** kalau datamu sudah rapi dari Google Sheet lama.
3. Untuk nama kembar, kasih akhiran huruf di `nomor_pelanggan`, contoh `045A` dan `045B`.

## 5. Daftarkan email admin
1. Masih di **Table Editor**, buka tabel `admin_whitelist`.
2. Tambah baris baru, isi kolom `email` dengan email kamu (dan email petugas lain yang boleh jadi admin).

## 6. Ambil kunci API
1. Buka menu **Project Settings** → **API**.
2. Salin **Project URL** dan **anon public key**.
3. Buka file `supabase-client.js` di folder ini, ganti:
   - `GANTI_DENGAN_SUPABASE_URL` dengan Project URL tadi
   - `GANTI_DENGAN_SUPABASE_ANON_KEY` dengan anon public key tadi

## 7. Aktifkan login lewat email
1. Di dashboard, buka **Authentication** → **Providers**, pastikan **Email** aktif.
2. Buka **Authentication** → **Email Templates**, biarkan default (sudah otomatis mengirim kode 6 angka + link).
3. (Opsional, tapi disarankan) Di **Authentication** → **URL Configuration**, isi **Site URL** dengan alamat GitHub Pages kamu nanti (langkah 8), supaya link di email mengarah ke tempat yang benar.

## 8. Pasang ke GitHub Pages
1. Buat repo baru di GitHub, upload semua file di folder `meter-mandiri` ini ke repo tersebut (jangan masukkan folder, isinya saja).
2. Buka **Settings** → **Pages** di repo, pilih branch `main` folder `/ (root)`, simpan.
3. Tunggu beberapa menit, GitHub akan kasih alamat seperti `https://namauser.github.io/nama-repo/`.
4. Pelanggan buka `index.html` di alamat itu, admin buka `admin.html`.

## 9. Buat kode klaim pertama untuk tes
1. Masuk ke `admin.html` pakai email yang sudah didaftarkan di langkah 5.
2. Di bagian **Buat kode klaim**, ketik satu nomor pelanggan, klik **Buat kode**.
3. Buka `index.html` di HP lain (atau mode penyamaran), login pakai email berbeda, masukkan kode itu untuk menautkan.

## Catatan tentang biaya
- Semua di atas gratis untuk skala ~200 pengguna selama kamu memakai paket Free Supabase dan GitHub Pages.
- Batas paket gratis Supabase yang relevan: database 500 MB, penyimpanan file 1 GB, lalu lintas data keluar sekitar 5 GB/bulan. Dengan foto terkompresi ~300 KB dan 200 pelanggan kirim 1 foto per bulan, ini jauh di bawah batas.
- Kalau nanti proyek berkembang (lebih banyak foto, histori lebih lama) dan kena batas, Supabase punya paket berbayar mulai sekitar $25/bulan — tapi untuk skala saat ini belum perlu.
- Login lewat nomor HP (SMS) sengaja **tidak** dipakai karena berbayar per pesan; nomor HP hanya disimpan sebagai data profil pelanggan.

## Yang sudah jadi (irisan tipis) vs yang menyusul
Sudah berfungsi di kode ini: login email, tautkan nomor pelanggan, catat satu bacaan per bulan (dengan cek angka turun & lonjakan janggal), koreksi sebelum disetujui, admin menyetujui/menolak/minta ulang, buat kode klaim dengan nama otomatis muncul, daftar belum kirim, ekspor CSV.

Yang masih bisa disempurnakan menyusul: ikon PWA yang proper (saat ini `icon.png` belum ada — tinggal taruh file PNG 512×512 di folder ini), notifikasi pengingat otomatis, dan halaman khusus untuk admin menghapus/mengedit data pelanggan (saat ini lewat Table Editor Supabase langsung).
