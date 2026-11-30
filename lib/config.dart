/// Konfigurasi Supabase.
/// Kunci "publishable" (anon) memang dirancang untuk dipakai di aplikasi klien;
/// keamanan data dijaga oleh aturan RLS di database. JANGAN pernah menaruh
/// kunci "secret" / "service_role" di sini.
const supabaseUrl = 'https://ntuwhscirwndynqaagsj.supabase.co';
const supabaseAnonKey = 'sb_publishable_C0CV5Hr3KzE_Z2bzf8RwoA_XyhMHp4z';
