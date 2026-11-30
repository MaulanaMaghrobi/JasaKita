import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth.dart';
import 'backend.dart';
import 'config.dart';
import 'customer.dart';
import 'models.dart';
import 'partner.dart';
import 'photos.dart';
import 'store.dart';
import 'ui.dart';

/// Nama aplikasi belum diputuskan (lihat slide 18) — ganti di sini.
const appName = 'JasaKita';

/// Lebar maksimum tampilan aplikasi (layar HP).
const double _kMaxAppWidth = 430;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
  runApp(const JasaApp());
}

class JasaApp extends StatelessWidget {
  const JasaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: appName,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      // Di layar lebar (Chrome/desktop/tablet) tampil sebagai layar HP di tengah,
      // sesuai desain Figma (390 px). Di HP asli tidak ada perubahan.
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        if (mq.size.width <= _kMaxAppWidth) return child!;
        return ColoredBox(
          color: const Color(0xFFD5DEDC),
          child: Center(
            child: Container(
              width: _kMaxAppWidth,
              decoration: const BoxDecoration(
                boxShadow: [
                  BoxShadow(color: Color(0x33081C2E), blurRadius: 32),
                ],
              ),
              child: ClipRect(
                child: MediaQuery(
                  data: mq.copyWith(size: Size(_kMaxAppWidth, mq.size.height)),
                  child: child!,
                ),
              ),
            ),
          ),
        );
      },
      home: const RoleGate(),
    );
  }
}

/// Layar awal: foto sinematik yang bergeser otomatis + pilih peran.
/// Setelah itu masuk / daftar lewat Supabase (otomatis bila sesi masih tersimpan).
class RoleGate extends StatefulWidget {
  const RoleGate({super.key});

  @override
  State<RoleGate> createState() => _RoleGateState();
}

class _RoleGateState extends State<RoleGate> {
  int _i = 0;
  Timer? _timer;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) setState(() => _i = (_i + 1) % heroPhotoIds.length);
    });
    _autoLogin();
  }

  /// Bila sesi login masih tersimpan, langsung masuk sesuai perannya.
  Future<void> _autoLogin() async {
    if (supabase.auth.currentSession == null) return;
    setState(() => _busy = true);
    final ok = await store.bootstrap();
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) _open(store.role == 'partner' ? const PartnerShell() : const CustomerShell());
  }

  Future<void> _pick(String role) async {
    if (_busy) return;
    if (supabase.auth.currentSession != null) {
      if (!store.loaded) {
        setState(() => _busy = true);
        final ok = await store.bootstrap();
        if (!mounted) return;
        setState(() => _busy = false);
        if (!ok) {
          snack(context, 'Gagal memuat akun. Periksa koneksi internet.');
          return;
        }
      }
      if (store.role == role) {
        _open(role == 'partner' ? const PartnerShell() : const CustomerShell());
      } else {
        final actual = store.role == 'partner' ? 'Mitra' : 'Pelanggan';
        snack(context, 'Kamu masuk sebagai $actual. Keluar dulu untuk ganti peran.');
      }
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => AuthPage(role: role)));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _open(Widget page) {
    Navigator.of(context).push(MaterialPageRoute(
      settings: RouteSettings(name: page is CustomerShell ? '/customer' : '/partner'),
      builder: (_) => page,
    ));
  }

  Widget _roleCard({
    required IconData icon,
    required Color tint,
    required String title,
    required String sub,
    required String role,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _pick(role),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(icon, color: kPrimary, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: kDisplay(17)),
                    const SizedBox(height: 3),
                    Text(
                      sub,
                      style: const TextStyle(color: kMuted, fontSize: 12.5, height: 1.25),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_rounded, color: kInk),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kDeep,
      body: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 1100),
            layoutBuilder: (current, previous) => Stack(
              fit: StackFit.expand,
              children: [...previous, if (current != null) current],
            ),
            child: SizedBox.expand(
              key: ValueKey(_i),
              child: _KenBurns(id: heroPhotoIds[_i], fallback: heroFallbacks[_i]),
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x80081C2E),
                  Color(0x1A081C2E),
                  Color(0xB3081C2E),
                  Color(0xF2081C2E),
                ],
                stops: [0.0, 0.3, 0.62, 1.0],
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, c) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: c.maxHeight),
                  child: IntrinsicHeight(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Reveal(
                            child: Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: kAccent,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(Icons.check_rounded, color: kDeep, size: 24),
                                ),
                                const SizedBox(width: 10),
                                Text(appName, style: kDisplay(24, color: Colors.white)),
                              ],
                            ),
                          ),
                          const Spacer(),
                          Reveal(
                            delayMs: 150,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Text(
                                'JASA LOKAL, KERJA TOTAL',
                                style: TextStyle(
                                  color: kDeep,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Reveal(
                            delayMs: 250,
                            child: Text(
                              'Tenaga andalan.\nPekerjaan tertata.',
                              style: kDisplay(34, color: Colors.white, height: 1.15),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Reveal(
                            delayMs: 350,
                            child: const Text(
                              'Menghubungkan jasa.\nMerapikan pekerjaan.',
                              style: TextStyle(color: Colors.white, fontSize: 15, height: 1.45),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              for (int k = 0; k < heroPhotoIds.length; k++)
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 300),
                                  margin: const EdgeInsets.only(right: 6),
                                  width: k == _i ? 24 : 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: k == _i ? kAccent : Colors.white38,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          Reveal(
                            delayMs: 500,
                            child: Glass(
                              radius: 28,
                              opacity: 0.14,
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Padding(
                                      padding: EdgeInsets.fromLTRB(4, 2, 0, 12),
                                      child: Text(
                                        'Mulai sebagai',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    _roleCard(
                                      icon: Icons.home_outlined,
                                      tint: const Color(0xFFFFF1D0),
                                      title: 'Pelanggan',
                                      sub: 'Cari, pesan, dan pantau pekerjaan',
                                      role: 'customer',
                                    ),
                                    const SizedBox(height: 12),
                                    _roleCard(
                                      icon: Icons.work_outline_rounded,
                                      tint: const Color(0xFFE2F3EF),
                                      title: 'Mitra',
                                      sub: 'Kelola jadwal, pesanan, dan progres',
                                      role: 'partner',
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Center(
                            child: Text(
                              'Mode demo',
                              style: TextStyle(color: Colors.white70, fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (_busy)
            const Positioned.fill(
              child: ColoredBox(
                color: Color(0x66081C2E),
                child: Center(child: CircularProgressIndicator(color: Colors.white)),
              ),
            ),
        ],
      ),
    );
  }
}

/// Foto yang perlahan membesar (efek sinematik "Ken Burns").
class _KenBurns extends StatelessWidget {
  const _KenBurns({required this.id, required this.fallback});
  final int id;
  final ServiceCategory fallback;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 1.0, end: 1.14),
      duration: const Duration(seconds: 9),
      curve: Curves.linear,
      child: Photo(id: id, fallback: fallback, width: 1200),
      builder: (context, v, child) => Transform.scale(scale: v, child: child),
    );
  }
}
