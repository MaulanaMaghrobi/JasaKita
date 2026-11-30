import 'package:supabase_flutter/supabase_flutter.dart';

/// Akses cepat ke klien Supabase.
SupabaseClient get supabase => Supabase.instance.client;

/// Format tanggal untuk kolom `date` di PostgreSQL (YYYY-MM-DD).
String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
