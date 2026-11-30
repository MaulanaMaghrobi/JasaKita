# Setup Backend JasaKita (Supabase)

Estimasi waktu: 15-20 menit. Semua langkah di bawah dilakukan di browser.

## 1. Buat project Supabase
1. Buka https://supabase.com lalu daftar / login (bisa pakai akun GitHub).
2. Klik **New project**.
   - Name: `jasakita`
   - Database password: buat yang kuat, **simpan** (jangan dibagikan).
   - Region: **Southeast Asia (Singapore)** agar cepat dari Indonesia.
   - Plan: Free.
3. Tunggu sampai project selesai dibuat (sekitar 1-2 menit).

## 2. Jalankan skema database
1. Menu kiri: **SQL Editor** -> **New query**.
2. Buka file `01_schema.sql`, salin seluruh isinya, tempel, lalu klik **Run**.
3. Harus muncul `Success. No rows returned`.
   Kalau muncul error merah, **salin pesannya dan kirim ke saya** (jangan jalankan ulang
   sebelum kita perbaiki, supaya tidak tertinggal setengah jalan).
4. Cek di **Table Editor**: ada tabel `profiles`, `partners`, `bookings`, `chat_messages`, dst.
5. Cek di **Storage**: ada bucket `report-photos` dan `chat-photos`.

> Kalau di aplikasi muncul `permission denied for table ... (kode 42501)`, jalankan juga
> `04_grants.sql` (hak akses tabel untuk pengguna login). Versi terbaru `01_schema.sql`
> sudah memuatnya, tapi project yang skemanya dipasang dari versi lama perlu menjalankannya.

## 3. Pengaturan login (untuk pengembangan)
1. **Authentication** -> **Sign In / Providers** -> **Email**.
2. Matikan **Confirm email** (agar kamu bisa langsung login saat uji coba, tanpa verifikasi email).
   Nyalakan lagi sebelum aplikasi dipakai orang lain.

## 4. Buat akun contoh
1. **Authentication** -> **Users** -> **Add user** -> **Create new user**.
2. Centang **Auto Confirm User**. Buat 6 akun (password bebas, mis. `Demo12345`):
   - `budi@demo.com` (pelanggan)
   - `slamet@demo.com`, `karya@demo.com`, `dimas@demo.com`, `rudi@demo.com`, `andi@demo.com` (mitra)
3. Kembali ke **SQL Editor**, jalankan isi `02_seed_demo.sql`.
   Ini mengubah lima akun tadi menjadi mitra lengkap dengan kategori, tarif, dan lokasi.
4. Cek **Table Editor** -> `partners`: harus ada 5 baris.

## 5. Ambil URL dan kunci untuk aplikasi
1. **Project Settings** (ikon roda gigi) -> **API Keys** (atau **API**).
2. Salin dua hal ini dan kirim ke saya:
   - **Project URL** (bentuknya `https://xxxx.supabase.co`)
   - **anon / publishable key** (kunci publik, memang dirancang dipakai di aplikasi)
3. **JANGAN** kirim `service_role` / secret key atau password database ke siapa pun.
   Kunci itu melewati semua aturan keamanan.

## 6. Uji cepat aturan keamanan (opsional tapi disarankan)
Setelah login ada di aplikasi, uji dengan dua akun berbeda:
- Pelanggan A tidak boleh melihat pesanan pelanggan B.
- Mitra X tidak boleh menerima / mengubah pesanan milik mitra Y.
- Pesanan di tanggal yang sudah terkunci harus ditolak dengan pesan `JADWAL_BENTROK`.

## Langkah berikutnya (saya kerjakan setelah kamu selesai)
- B2: login/daftar (pelanggan & mitra), daftar mitra dari database.
- B3: pesanan, jadwal, timeline, revisi.
- B4: foto bukti ke Storage.
- B5: chat realtime.
