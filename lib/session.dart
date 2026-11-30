import 'package:flutter/material.dart';
import 'backend.dart';
import 'order_detail.dart';
import 'store.dart';

/// Konfirmasi lalu keluar dari akun, kembali ke layar pilih peran.
Future<void> logout(BuildContext context) async {
  final ok = await showConfirmDialog(
    context,
    icon: Icons.logout_rounded,
    title: 'Keluar dari akun?',
    message: 'Kamu perlu masuk lagi untuk memakai aplikasi.',
    primary: 'Batal',
    primaryReturns: false,
    secondary: 'Keluar',
    danger: true,
  );
  if (ok != true) return;
  try {
    await supabase.auth.signOut();
  } catch (_) {}
  store.reset();
  if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
}
