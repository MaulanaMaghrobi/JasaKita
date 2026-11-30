-- =====================================================================
-- JasaKita - Diagnosa & perbaikan jika "Gagal memuat akun" saat daftar/masuk
-- Jalankan BLOK 1 dulu, lihat hasilnya, baru lanjut ke BLOK 2 bila perlu.
-- =====================================================================

-- ---------- BLOK 1: DIAGNOSA ----------
-- Semua kolom di bawah HARUS terisi (bukan kosong/null).
select
  to_regclass('public.profiles')     as tabel_profiles,
  to_regclass('public.partners')     as tabel_partners,
  to_regclass('public.partner_stats') as view_partner_stats,
  (select tgname from pg_trigger where tgname = 'on_auth_user_created') as trigger_akun_baru;

-- Akun terbaru dan apakah profilnya sudah terbentuk (kolom profile_id harus terisi).
select u.id, u.email, p.id as profile_id, p.role, pa.id as partner_id
  from auth.users u
  left join public.profiles p on p.id = u.id
  left join public.partners pa on pa.id = u.id
 order by u.created_at desc
 limit 5;

-- ---------- BLOK 2: PERBAIKAN AKUN YANG TERLANJUR TIDAK PUNYA PROFIL ----------
-- Hanya jalankan bila BLOK 1 menunjukkan tabel & trigger ada, tetapi profile_id kosong
-- (artinya akun dibuat sebelum trigger terpasang). Aman dijalankan berulang.

insert into public.profiles (id, role, full_name)
select u.id,
       case when u.raw_user_meta_data ->> 'role' in ('customer', 'partner')
            then u.raw_user_meta_data ->> 'role' else 'customer' end,
       coalesce(nullif(u.raw_user_meta_data ->> 'full_name', ''), split_part(u.email, '@', 1))
  from auth.users u
 where not exists (select 1 from public.profiles p where p.id = u.id);

insert into public.partners (id, name, category, skills, area, rate)
select p.id,
       p.full_name,
       case when u.raw_user_meta_data ->> 'category' in ('pertanian', 'bangunan', 'angkut', 'elektronik', 'lainnya')
            then u.raw_user_meta_data ->> 'category' else 'lainnya' end,
       coalesce(u.raw_user_meta_data ->> 'skills', ''),
       coalesce(u.raw_user_meta_data ->> 'area', ''),
       coalesce(nullif(regexp_replace(coalesce(u.raw_user_meta_data ->> 'rate', ''), '[^0-9]', '', 'g'), '')::integer, 100000)
  from public.profiles p
  join auth.users u on u.id = p.id
 where p.role = 'partner'
   and not exists (select 1 from public.partners x where x.id = p.id);
