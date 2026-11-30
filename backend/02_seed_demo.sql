-- =====================================================================
-- JasaKita - Data contoh mitra (OPSIONAL, untuk demo)
--
-- Jalankan SETELAH kamu membuat 5 akun mitra di:
--   Authentication > Users > Add user > Create new user
--   (centang "Auto Confirm User"), dengan email persis seperti di bawah.
--     slamet@demo.com, karya@demo.com, dimas@demo.com, rudi@demo.com, andi@demo.com
-- Akun pelanggan contoh: budi@demo.com (buat dengan cara yang sama, tanpa seed).
-- =====================================================================

do $$
declare
  r record;
  v_id uuid;
begin
  for r in
    select * from (values
      ('slamet@demo.com', 'Pak Slamet',             'pertanian',  'Buruh tani: tanam, panen, olah lahan',               'Sukolilo',  150000, -7.2905, 112.7950, 1,
       'Lahan tergarap, panen lancar.',
       'Berpengalaman belasan tahun di sawah dan ladang. Siap membantu tanam, perawatan, hingga panen dengan hasil rapi.',
       array['Tanam', 'Panen', 'Olah lahan']),
      ('karya@demo.com',  'Tim Karya Bangun',      'bangunan',   'Tukang bangunan: renovasi, cat, pasang keramik',      'Rungkut',   350000, -7.3290, 112.7690, 2,
       'Beres dari fondasi.',
       'Kami tukang berpengalaman 8 tahun. Siap membantu renovasi kecil hingga perbaikan rumah dengan hasil rapi dan jadwal jelas.',
       array['Renovasi', 'Pengecatan', 'Bata']),
      ('dimas@demo.com',  'Mas Dimas Angkut',      'angkut',     'Pindahan rumah, angkut barang (pickup)',              'Gubeng',    250000, -7.2755, 112.7490, 1,
       'Pindahan ringan, tanpa repot.',
       'Pickup siap mengantar barang dan membantu pindahan rumah di seluruh Surabaya, barang aman sampai tujuan.',
       array['Pindahan', 'Antar barang', 'Pickup']),
      ('rudi@demo.com',   'Rudi Servis Elektronik','elektronik', 'Servis TV, kulkas, mesin cuci, AC',                   'Wonokromo', 100000, -7.3050, 112.7370, 1,
       'Rusak hari ini, nyala lagi besok.',
       'Teknisi berpengalaman untuk servis TV, kulkas, mesin cuci, dan AC dengan garansi pengerjaan.',
       array['TV', 'Kulkas', 'Mesin cuci', 'AC']),
      ('andi@demo.com',   'Andi Kuli Panggul',     'lainnya',    'Kuli angkut, bongkar muat',                           'Tambaksari',120000, -7.2570, 112.7660, 1,
       'Tenaga kuat, kerja cepat.',
       'Membantu bongkar muat dan mengangkut barang berat dengan aman dan tepat waktu.',
       array['Bongkar muat', 'Angkut barang'])
    ) as t(email, name, category, skills, area, rate, lat, lng, members, tagline, bio, tags)
  loop
    select id into v_id from auth.users where email = r.email;
    if v_id is null then
      raise notice 'Akun % belum dibuat, dilewati.', r.email;
      continue;
    end if;

    update public.profiles set role = 'partner', full_name = r.name where id = v_id;

    insert into public.partners (id, name, category, skills, area, rate, lat, lng, members, tagline, bio, tags)
    values (v_id, r.name, r.category, r.skills, r.area, r.rate, r.lat, r.lng, r.members, r.tagline, r.bio, r.tags)
    on conflict (id) do update set
      name = excluded.name, category = excluded.category, skills = excluded.skills,
      area = excluded.area, rate = excluded.rate, lat = excluded.lat, lng = excluded.lng,
      members = excluded.members, tagline = excluded.tagline, bio = excluded.bio, tags = excluded.tags;
  end loop;

  -- Pelanggan contoh
  update public.profiles set full_name = 'Budi Santoso'
   where id = (select id from auth.users where email = 'budi@demo.com');
end $$;
