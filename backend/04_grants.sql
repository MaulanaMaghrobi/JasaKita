-- =====================================================================
-- JasaKita - Hak akses tabel (GRANT) untuk pengguna yang sudah login
--
-- Gejala yang diperbaiki: "permission denied for table profiles (kode 42501)".
-- Project Supabase baru tidak otomatis memberi hak akses pada tabel yang dibuat
-- lewat SQL, sehingga peran "authenticated" ditolak sebelum aturan RLS diperiksa.
--
-- Aman dijalankan berulang. Jalankan di: SQL Editor > New query > Run
-- =====================================================================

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

-- Cek: hasilnya harus berisi baris untuk 'authenticated' pada tabel profiles.
select grantee, privilege_type
  from information_schema.role_table_grants
 where table_schema = 'public' and table_name = 'profiles' and grantee = 'authenticated';
