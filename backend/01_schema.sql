-- =====================================================================
-- JasaKita - Skema database (Supabase / PostgreSQL)
-- Jalankan SEKALI di: Supabase > SQL Editor > New query > Run
-- =====================================================================

create extension if not exists btree_gist;

-- ---------------------------------------------------------------------
-- 1. PROFIL & MITRA
-- ---------------------------------------------------------------------

create table public.profiles (
  id          uuid primary key references auth.users(id) on delete cascade,
  role        text not null default 'customer' check (role in ('customer', 'partner')),
  full_name   text not null default '',
  created_at  timestamptz not null default now()
);

create table public.partners (
  id          uuid primary key references public.profiles(id) on delete cascade,
  name        text not null,
  category    text not null default 'lainnya'
              check (category in ('pertanian', 'bangunan', 'angkut', 'elektronik', 'lainnya')),
  skills      text not null default '',
  area        text not null default '',
  rate        integer not null default 100000 check (rate >= 0),   -- Rp per hari
  lat         double precision not null default -7.2575,
  lng         double precision not null default 112.7521,
  members     integer not null default 1 check (members between 1 and 2),
  tagline     text not null default '',
  bio         text not null default '',
  tags        text[] not null default '{}',
  created_at  timestamptz not null default now()
);

create table public.partner_off_days (
  partner_id  uuid not null references public.partners(id) on delete cascade,
  day         date not null,
  primary key (partner_id, day)
);

-- Saat akun baru dibuat, otomatis buat profil (+ baris mitra bila role = partner).
-- Data diambil dari user metadata yang dikirim aplikasi saat daftar.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_role text := coalesce(new.raw_user_meta_data ->> 'role', 'customer');
  v_name text := coalesce(nullif(new.raw_user_meta_data ->> 'full_name', ''), split_part(new.email, '@', 1));
  v_cat  text := coalesce(nullif(new.raw_user_meta_data ->> 'category', ''), 'lainnya');
  v_rate integer := 100000;
begin
  if v_role not in ('customer', 'partner') then v_role := 'customer'; end if;
  if v_cat not in ('pertanian', 'bangunan', 'angkut', 'elektronik', 'lainnya') then v_cat := 'lainnya'; end if;
  begin
    v_rate := coalesce(nullif(new.raw_user_meta_data ->> 'rate', '')::integer, 100000);
  exception when others then
    v_rate := 100000;
  end;

  insert into public.profiles (id, role, full_name) values (new.id, v_role, v_name);

  if v_role = 'partner' then
    insert into public.partners (id, name, category, skills, area, rate)
    values (
      new.id, v_name, v_cat,
      coalesce(new.raw_user_meta_data ->> 'skills', ''),
      coalesce(new.raw_user_meta_data ->> 'area', ''),
      v_rate
    );
  end if;
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------------------------------------------------------------------
-- 2. PESANAN
-- ---------------------------------------------------------------------

create sequence public.booking_seq;

create table public.bookings (
  id           uuid primary key default gen_random_uuid(),
  code         text not null unique,
  customer_id  uuid not null references public.profiles(id),
  partner_id   uuid not null references public.partners(id),
  start_date   date not null,
  days         integer not null check (days between 1 and 30),
  loc_lat      double precision not null,
  loc_lng      double precision not null,
  loc_address  text not null,
  notes        text not null default '',
  payment      text not null check (payment in ('digital', 'tunai')),
  price        integer not null check (price >= 0),
  status       text not null default 'diajukan'
               check (status in ('diajukan', 'dikonfirmasi', 'berjalan', 'menunggu_konfirmasi',
                                 'selesai', 'ditolak', 'dibatalkan')),
  rating       integer check (rating between 1 and 5),
  review       text,
  created_at   timestamptz not null default now(),

  -- Pengaman terakhir terhadap double booking: satu mitra tidak boleh punya
  -- dua pesanan terkunci yang tanggalnya tumpang tindih.
  constraint bookings_no_overlap exclude using gist (
    partner_id with =,
    daterange(start_date, start_date + days, '[)') with &&
  ) where (status in ('dikonfirmasi', 'berjalan', 'menunggu_konfirmasi'))
);

create index bookings_customer_idx on public.bookings (customer_id);
create index bookings_partner_idx  on public.bookings (partner_id, start_date);

create table public.booking_milestones (
  id          uuid primary key default gen_random_uuid(),
  booking_id  uuid not null references public.bookings(id) on delete cascade,
  title       text not null,
  position    integer not null default 1
);

create table public.booking_tasks (
  id            uuid primary key default gen_random_uuid(),
  milestone_id  uuid not null references public.booking_milestones(id) on delete cascade,
  booking_id    uuid not null references public.bookings(id) on delete cascade,
  title         text not null,
  assignee      text not null default '',
  due_date      date not null,
  status        text not null default 'belum' check (status in ('belum', 'proses', 'selesai')),
  position      integer not null default 1
);

create table public.booking_revisions (
  id           uuid primary key default gen_random_uuid(),
  booking_id   uuid not null references public.bookings(id) on delete cascade,
  author_id    uuid not null references public.profiles(id),
  author_role  text not null check (author_role in ('customer', 'partner')),
  text         text not null,
  created_at   timestamptz not null default now()
);

create table public.booking_reports (
  id          uuid primary key default gen_random_uuid(),
  booking_id  uuid not null references public.bookings(id) on delete cascade,
  author_id   uuid not null references public.profiles(id),
  note        text not null default '',
  photos      text[] not null default '{}',   -- path file di Storage bucket 'report-photos'
  is_final    boolean not null default false,
  created_at  timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- 3. CHAT
-- ---------------------------------------------------------------------

create table public.chat_threads (
  id           uuid primary key default gen_random_uuid(),
  customer_id  uuid not null references public.profiles(id) on delete cascade,
  partner_id   uuid not null references public.partners(id) on delete cascade,
  created_at   timestamptz not null default now(),
  unique (customer_id, partner_id)
);

create table public.chat_messages (
  id          uuid primary key default gen_random_uuid(),
  thread_id   uuid not null references public.chat_threads(id) on delete cascade,
  sender_id   uuid not null references public.profiles(id),
  body        text not null default '',
  photos      text[] not null default '{}',   -- path file di Storage bucket 'chat-photos'
  created_at  timestamptz not null default now(),
  read_at     timestamptz,
  constraint chat_messages_not_empty check (length(body) > 0 or coalesce(array_length(photos, 1), 0) > 0)
);

create index chat_messages_thread_idx on public.chat_messages (thread_id, created_at);

-- ---------------------------------------------------------------------
-- 4. FUNGSI BANTU (security definer supaya tidak kena rekursi RLS)
-- ---------------------------------------------------------------------

create or replace function public.is_booking_party(p_booking uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from bookings b
    where b.id = p_booking and (b.customer_id = auth.uid() or b.partner_id = auth.uid())
  );
$$;

create or replace function public.partner_can_edit_tasks(p_booking uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from bookings b
    where b.id = p_booking and b.partner_id = auth.uid() and b.status = 'berjalan'
  );
$$;

create or replace function public.is_thread_party(p_thread uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from chat_threads t
    where t.id = p_thread and (t.customer_id = auth.uid() or t.partner_id = auth.uid())
  );
$$;

-- Melempar error 'JADWAL_BENTROK:<tanggal>' bila ada hari yang libur / sudah terkunci.
create or replace function public.assert_available(p_partner uuid, p_start date, p_days integer, p_ignore uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_day date;
begin
  select p_start + g.i
    into v_day
    from generate_series(0, p_days - 1) as g(i)
   where exists (
           select 1 from partner_off_days o
            where o.partner_id = p_partner and o.day = p_start + g.i
         )
      or exists (
           select 1 from bookings b
            where b.partner_id = p_partner
              and (p_ignore is null or b.id <> p_ignore)
              and b.status in ('dikonfirmasi', 'berjalan', 'menunggu_konfirmasi')
              and p_start + g.i >= b.start_date
              and p_start + g.i <  b.start_date + b.days
         )
   order by g.i
   limit 1;

  if v_day is not null then
    raise exception 'JADWAL_BENTROK:%', v_day;
  end if;
end;
$$;

-- ---------------------------------------------------------------------
-- 5. TRIGGER
-- ---------------------------------------------------------------------

-- Saat pesanan dibuat: isi kode, harga (dihitung server), pelanggan, dan cek jadwal.
create or replace function public.bookings_before_insert()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_rate integer;
begin
  if auth.uid() is null then
    raise exception 'Harus login';
  end if;
  if not exists (select 1 from profiles where id = auth.uid() and role = 'customer') then
    raise exception 'Hanya pelanggan yang dapat membuat pesanan';
  end if;

  select rate into v_rate from partners where id = new.partner_id;
  if v_rate is null then
    raise exception 'Mitra tidak ditemukan';
  end if;
  if new.start_date < current_date then
    raise exception 'Tanggal mulai sudah lewat';
  end if;

  perform public.assert_available(new.partner_id, new.start_date, new.days, null);

  new.customer_id := auth.uid();
  new.price  := v_rate * new.days;
  new.status := 'diajukan';
  new.rating := null;
  new.review := null;
  new.code   := '#JK-' || to_char(new.start_date, 'YYMMDD') || '-' ||
                lpad(nextval('public.booking_seq')::text, 3, '0');
  return new;
end;
$$;

create trigger bookings_before_insert_trg
  before insert on public.bookings
  for each row execute function public.bookings_before_insert();

create or replace function public.bookings_after_insert()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into booking_revisions (booking_id, author_id, author_role, text)
  values (new.id, new.customer_id, 'customer', 'Pesanan diajukan.');
  return new;
end;
$$;

create trigger bookings_after_insert_trg
  after insert on public.bookings
  for each row execute function public.bookings_after_insert();

-- Revisi yang ditulis langsung dari aplikasi: pengirim & perannya diisi server.
create or replace function public.revisions_before_insert()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  new.author_id := auth.uid();
  select role into new.author_role from profiles where id = auth.uid();
  return new;
end;
$$;

create trigger revisions_before_insert_trg
  before insert on public.booking_revisions
  for each row execute function public.revisions_before_insert();

-- ---------------------------------------------------------------------
-- 6. RPC: perubahan status pesanan (dipanggil dari aplikasi)
-- ---------------------------------------------------------------------

create or replace function public.accept_booking(p_booking uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  b     bookings;
  v_end date;
  v_name text;
  m1 uuid; m2 uuid; m3 uuid;
begin
  select * into b from bookings where id = p_booking for update;
  if not found or b.partner_id <> auth.uid() then
    raise exception 'Tidak diizinkan';
  end if;
  if b.status <> 'diajukan' then
    raise exception 'Status pesanan tidak valid';
  end if;

  perform public.assert_available(b.partner_id, b.start_date, b.days, b.id);

  update bookings set status = 'dikonfirmasi' where id = b.id;

  select name into v_name from partners where id = b.partner_id;
  v_end := b.start_date + b.days - 1;

  insert into booking_milestones (booking_id, title, position) values (b.id, 'Persiapan', 1)  returning id into m1;
  insert into booking_milestones (booking_id, title, position) values (b.id, 'Pengerjaan', 2) returning id into m2;
  insert into booking_milestones (booking_id, title, position) values (b.id, 'Finalisasi', 3) returning id into m3;

  insert into booking_tasks (milestone_id, booking_id, title, assignee, due_date, position) values
    (m1, b.id, 'Survei lokasi & siapkan alat', v_name, b.start_date, 1),
    (m2, b.id, 'Pengerjaan utama',             v_name, v_end,        1),
    (m3, b.id, 'Rapikan & dokumentasi hasil',  v_name, v_end,        1);

  insert into booking_revisions (booking_id, author_id, author_role, text)
  values (b.id, auth.uid(), 'partner', 'Pesanan diterima, jadwal dikunci.');
end;
$$;

create or replace function public.reject_booking(p_booking uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  b bookings;
begin
  select * into b from bookings where id = p_booking for update;
  if not found or b.partner_id <> auth.uid() then
    raise exception 'Tidak diizinkan';
  end if;
  if b.status <> 'diajukan' then
    raise exception 'Status pesanan tidak valid';
  end if;
  update bookings set status = 'ditolak' where id = b.id;
  insert into booking_revisions (booking_id, author_id, author_role, text)
  values (b.id, auth.uid(), 'partner', 'Pesanan ditolak.');
end;
$$;

create or replace function public.cancel_booking(p_booking uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  b bookings;
begin
  select * into b from bookings where id = p_booking for update;
  if not found or b.customer_id <> auth.uid() then
    raise exception 'Tidak diizinkan';
  end if;
  if b.status not in ('diajukan', 'dikonfirmasi') then
    raise exception 'Pesanan tidak dapat dibatalkan';
  end if;
  update bookings set status = 'dibatalkan' where id = b.id;
  insert into booking_revisions (booking_id, author_id, author_role, text)
  values (b.id, auth.uid(), 'customer', 'Pesanan dibatalkan.');
end;
$$;

create or replace function public.start_booking(p_booking uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  b bookings;
begin
  select * into b from bookings where id = p_booking for update;
  if not found or b.partner_id <> auth.uid() then
    raise exception 'Tidak diizinkan';
  end if;
  if b.status <> 'dikonfirmasi' then
    raise exception 'Status pesanan tidak valid';
  end if;
  update bookings set status = 'berjalan' where id = b.id;
end;
$$;

-- Laporan progres (foto opsional) saat pekerjaan berjalan.
create or replace function public.add_report(p_booking uuid, p_note text, p_photos text[])
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  b bookings;
begin
  select * into b from bookings where id = p_booking;
  if not found or b.partner_id <> auth.uid() then
    raise exception 'Tidak diizinkan';
  end if;
  if b.status <> 'berjalan' then
    raise exception 'Laporan hanya bisa dikirim saat pekerjaan berjalan';
  end if;
  if length(coalesce(p_note, '')) = 0 and coalesce(array_length(p_photos, 1), 0) = 0 then
    raise exception 'Isi catatan atau lampirkan foto';
  end if;
  insert into booking_reports (booking_id, author_id, note, photos, is_final)
  values (b.id, auth.uid(), coalesce(p_note, ''), coalesce(p_photos, '{}'), false);
end;
$$;

-- Mitra menandai selesai: semua tugas selesai + minimal 1 foto bukti.
create or replace function public.finish_booking(p_booking uuid, p_note text, p_photos text[])
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  b bookings;
begin
  select * into b from bookings where id = p_booking for update;
  if not found or b.partner_id <> auth.uid() then
    raise exception 'Tidak diizinkan';
  end if;
  if b.status <> 'berjalan' then
    raise exception 'Status pesanan tidak valid';
  end if;
  if exists (select 1 from booking_tasks where booking_id = b.id and status <> 'selesai') then
    raise exception 'Masih ada tugas yang belum selesai';
  end if;
  if coalesce(array_length(p_photos, 1), 0) = 0 then
    raise exception 'Tambahkan minimal 1 foto bukti penyelesaian';
  end if;

  insert into booking_reports (booking_id, author_id, note, photos, is_final)
  values (b.id, auth.uid(), coalesce(p_note, ''), p_photos, true);

  update bookings set status = 'menunggu_konfirmasi' where id = b.id;

  insert into booking_revisions (booking_id, author_id, author_role, text)
  values (b.id, auth.uid(), 'partner', 'Pekerjaan ditandai selesai (disertai bukti foto).');
end;
$$;

create or replace function public.confirm_booking(p_booking uuid, p_rating integer, p_review text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  b bookings;
begin
  select * into b from bookings where id = p_booking for update;
  if not found or b.customer_id <> auth.uid() then
    raise exception 'Tidak diizinkan';
  end if;
  if b.status <> 'menunggu_konfirmasi' then
    raise exception 'Status pesanan tidak valid';
  end if;
  if p_rating is null or p_rating < 1 or p_rating > 5 then
    raise exception 'Rating harus 1 sampai 5';
  end if;

  update bookings
     set status = 'selesai',
         rating = p_rating,
         review = nullif(trim(coalesce(p_review, '')), '')
   where id = b.id;

  insert into booking_revisions (booking_id, author_id, author_role, text)
  values (b.id, auth.uid(), 'customer', 'Menyelesaikan pesanan (rating ' || p_rating || '/5).');
end;
$$;

-- ---------------------------------------------------------------------
-- 7. RPC & VIEW untuk tampilan publik (tanpa membuka data pesanan orang lain)
-- ---------------------------------------------------------------------

-- Hari yang tidak tersedia untuk seorang mitra (libur / sudah terjadwal).
create or replace function public.partner_unavailable_days(p_partner uuid, p_from date, p_to date)
returns table (day date, kind text)
language sql stable security definer set search_path = public as $$
  select o.day, 'libur'::text
    from partner_off_days o
   where o.partner_id = p_partner and o.day between p_from and p_to
  union
  select b.start_date + g.i, 'terjadwal'::text
    from bookings b
   cross join generate_series(0, 29) as g(i)
   where b.partner_id = p_partner
     and b.status in ('dikonfirmasi', 'berjalan', 'menunggu_konfirmasi')
     and g.i < b.days
     and b.start_date + g.i between p_from and p_to;
$$;

-- Statistik mitra: pekerjaan selesai, rata-rata rating, jumlah ulasan.
create or replace view public.partner_stats as
select p.id as partner_id,
       count(*) filter (where b.status = 'selesai')       as completed,
       round(avg(b.rating)::numeric, 1)                    as avg_rating,
       count(b.rating)                                     as review_count
  from public.partners p
  left join public.bookings b on b.partner_id = p.id
 group by p.id;

create or replace function public.partner_reviews(p_partner uuid)
returns table (rating integer, review text, customer_name text, reviewed_on date)
language sql stable security definer set search_path = public as $$
  select b.rating, b.review, pr.full_name, b.start_date + b.days - 1
    from bookings b
    join profiles pr on pr.id = b.customer_id
   where b.partner_id = p_partner and b.rating is not null
   order by b.created_at desc;
$$;

-- Tandai pesan lawan bicara sebagai sudah dibaca.
create or replace function public.mark_thread_read(p_thread uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_thread_party(p_thread) then
    raise exception 'Tidak diizinkan';
  end if;
  update chat_messages
     set read_at = now()
   where thread_id = p_thread and sender_id <> auth.uid() and read_at is null;
end;
$$;

-- ---------------------------------------------------------------------
-- 8. ROW LEVEL SECURITY
-- ---------------------------------------------------------------------

alter table public.profiles          enable row level security;
alter table public.partners          enable row level security;
alter table public.partner_off_days  enable row level security;
alter table public.bookings          enable row level security;
alter table public.booking_milestones enable row level security;
alter table public.booking_tasks     enable row level security;
alter table public.booking_revisions enable row level security;
alter table public.booking_reports   enable row level security;
alter table public.chat_threads      enable row level security;
alter table public.chat_messages     enable row level security;

-- profiles: semua pengguna login boleh melihat nama; hanya diri sendiri yang boleh mengubah.
create policy profiles_select on public.profiles
  for select to authenticated using (true);
create policy profiles_update_own on public.profiles
  for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

-- Pengguna hanya boleh mengubah nama; kolom role tidak boleh diubah dari aplikasi.
revoke update on public.profiles from authenticated;
grant update (full_name) on public.profiles to authenticated;

-- partners: daftar mitra terbuka untuk pengguna login; hanya pemilik yang boleh mengubah.
create policy partners_select on public.partners
  for select to authenticated using (true);
create policy partners_update_own on public.partners
  for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

-- hari libur: mitra mengelola sendiri (pelanggan memakai RPC partner_unavailable_days).
create policy off_days_select_own on public.partner_off_days
  for select to authenticated using (partner_id = auth.uid());
create policy off_days_insert_own on public.partner_off_days
  for insert to authenticated with check (partner_id = auth.uid());
create policy off_days_delete_own on public.partner_off_days
  for delete to authenticated using (partner_id = auth.uid());

-- bookings: hanya pelanggan & mitra pada pesanan itu. Perubahan status lewat RPC.
create policy bookings_select_party on public.bookings
  for select to authenticated using (customer_id = auth.uid() or partner_id = auth.uid());
create policy bookings_insert_customer on public.bookings
  for insert to authenticated with check (customer_id = auth.uid());

create policy milestones_select_party on public.booking_milestones
  for select to authenticated using (public.is_booking_party(booking_id));

create policy tasks_select_party on public.booking_tasks
  for select to authenticated using (public.is_booking_party(booking_id));
create policy tasks_insert_partner on public.booking_tasks
  for insert to authenticated
  with check (
    public.partner_can_edit_tasks(booking_id)
    and exists (select 1 from public.booking_milestones m
                 where m.id = milestone_id and m.booking_id = booking_tasks.booking_id)
  );
create policy tasks_update_partner on public.booking_tasks
  for update to authenticated
  using (public.partner_can_edit_tasks(booking_id))
  with check (public.partner_can_edit_tasks(booking_id));

create policy revisions_select_party on public.booking_revisions
  for select to authenticated using (public.is_booking_party(booking_id));
create policy revisions_insert_party on public.booking_revisions
  for insert to authenticated with check (public.is_booking_party(booking_id));

create policy reports_select_party on public.booking_reports
  for select to authenticated using (public.is_booking_party(booking_id));

-- chat: hanya dua pihak dalam percakapan. Pelanggan yang memulai percakapan.
create policy threads_select_party on public.chat_threads
  for select to authenticated using (customer_id = auth.uid() or partner_id = auth.uid());
create policy threads_insert_customer on public.chat_threads
  for insert to authenticated with check (customer_id = auth.uid());

create policy messages_select_party on public.chat_messages
  for select to authenticated using (public.is_thread_party(thread_id));
create policy messages_insert_party on public.chat_messages
  for insert to authenticated
  with check (sender_id = auth.uid() and public.is_thread_party(thread_id));

-- ---------------------------------------------------------------------
-- 9. HAK AKSES FUNGSI (hanya pengguna login)
-- ---------------------------------------------------------------------

revoke all on function public.accept_booking(uuid)                    from public, anon;
revoke all on function public.reject_booking(uuid)                    from public, anon;
revoke all on function public.cancel_booking(uuid)                    from public, anon;
revoke all on function public.start_booking(uuid)                     from public, anon;
revoke all on function public.add_report(uuid, text, text[])          from public, anon;
revoke all on function public.finish_booking(uuid, text, text[])      from public, anon;
revoke all on function public.confirm_booking(uuid, integer, text)    from public, anon;
revoke all on function public.partner_unavailable_days(uuid, date, date) from public, anon;
revoke all on function public.partner_reviews(uuid)                   from public, anon;
revoke all on function public.mark_thread_read(uuid)                  from public, anon;
revoke execute on function public.assert_available(uuid, date, integer, uuid) from public, anon, authenticated;
revoke execute on function public.is_booking_party(uuid)              from public, anon;
revoke execute on function public.partner_can_edit_tasks(uuid)        from public, anon;
revoke execute on function public.is_thread_party(uuid)               from public, anon;

grant execute on function public.accept_booking(uuid)                 to authenticated;
grant execute on function public.reject_booking(uuid)                 to authenticated;
grant execute on function public.cancel_booking(uuid)                 to authenticated;
grant execute on function public.start_booking(uuid)                  to authenticated;
grant execute on function public.add_report(uuid, text, text[])       to authenticated;
grant execute on function public.finish_booking(uuid, text, text[])   to authenticated;
grant execute on function public.confirm_booking(uuid, integer, text) to authenticated;
grant execute on function public.partner_unavailable_days(uuid, date, date) to authenticated;
grant execute on function public.partner_reviews(uuid)                to authenticated;
grant execute on function public.mark_thread_read(uuid)               to authenticated;

revoke all on public.partner_stats from anon;
grant select on public.partner_stats to authenticated;

-- ---------------------------------------------------------------------
-- 10. STORAGE (foto bukti pekerjaan & foto chat)
-- ---------------------------------------------------------------------

insert into storage.buckets (id, name, public)
values ('report-photos', 'report-photos', false),
       ('chat-photos',   'chat-photos',   false)
on conflict (id) do nothing;

-- Unggah hanya ke folder bernama ID pengguna sendiri: <user-id>/<nama-file>
create policy photos_insert_own_folder on storage.objects
  for insert to authenticated
  with check (
    bucket_id in ('report-photos', 'chat-photos')
    and (storage.foldername(name))[1] = auth.uid()::text
  );

-- Catatan: untuk MVP, pengguna login boleh membaca foto di dua bucket ini
-- (nama file berupa UUID acak). Untuk produksi, batasi per pesanan / percakapan.
create policy photos_select_authenticated on storage.objects
  for select to authenticated
  using (bucket_id in ('report-photos', 'chat-photos'));

-- ---------------------------------------------------------------------
-- 10b. HAK AKSES TABEL (GRANT) - wajib di project Supabase baru
-- ---------------------------------------------------------------------

grant usage on schema public to anon, authenticated;

grant select                 on public.profiles           to authenticated;
grant update (full_name)     on public.profiles           to authenticated;

grant select, update         on public.partners           to authenticated;
grant select, insert, delete on public.partner_off_days   to authenticated;

grant select, insert         on public.bookings           to authenticated;
grant select                 on public.booking_milestones to authenticated;
grant select, insert, update on public.booking_tasks      to authenticated;
grant select, insert         on public.booking_revisions  to authenticated;
grant select                 on public.booking_reports    to authenticated;

grant select, insert         on public.chat_threads       to authenticated;
grant select, insert         on public.chat_messages      to authenticated;

grant select                 on public.partner_stats      to authenticated;

-- Fungsi bantu yang dipakai di dalam aturan RLS.
grant execute on function public.is_booking_party(uuid)         to authenticated;
grant execute on function public.partner_can_edit_tasks(uuid)   to authenticated;
grant execute on function public.is_thread_party(uuid)          to authenticated;

-- Fungsi RPC (diulang agar aman bila bagian 9 di 01_schema.sql belum sempat jalan).
grant execute on function public.accept_booking(uuid)                       to authenticated;
grant execute on function public.reject_booking(uuid)                       to authenticated;
grant execute on function public.cancel_booking(uuid)                       to authenticated;
grant execute on function public.start_booking(uuid)                        to authenticated;
grant execute on function public.add_report(uuid, text, text[])             to authenticated;
grant execute on function public.finish_booking(uuid, text, text[])         to authenticated;
grant execute on function public.confirm_booking(uuid, integer, text)       to authenticated;
grant execute on function public.partner_unavailable_days(uuid, date, date) to authenticated;
grant execute on function public.partner_reviews(uuid)                      to authenticated;
grant execute on function public.mark_thread_read(uuid)                     to authenticated;

-- Server-side (service_role) boleh semuanya; kunci ini tidak pernah dipakai di aplikasi.
grant all on all tables    in schema public to service_role;
grant all on all sequences in schema public to service_role;
grant all on all functions in schema public to service_role;

-- ---------------------------------------------------------------------
-- 11. REALTIME (agar chat & status pesanan muncul langsung)
-- ---------------------------------------------------------------------

do $$
begin
  begin alter publication supabase_realtime add table public.chat_messages;   exception when others then null; end;
  begin alter publication supabase_realtime add table public.chat_threads;    exception when others then null; end;
  begin alter publication supabase_realtime add table public.bookings;        exception when others then null; end;
  begin alter publication supabase_realtime add table public.booking_tasks;   exception when others then null; end;
  begin alter publication supabase_realtime add table public.booking_reports; exception when others then null; end;
end $$;
