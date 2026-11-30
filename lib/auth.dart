import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'backend.dart';
import 'customer.dart';
import 'models.dart';
import 'partner.dart';
import 'store.dart';
import 'ui.dart';

/// Masuk / daftar untuk satu peran ('customer' atau 'partner').
class AuthPage extends StatefulWidget {
  const AuthPage({super.key, required this.role});
  final String role;

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  bool _register = false;
  bool _busy = false;
  bool _hidePass = true;
  String? _error;
  String? _info;

  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _rate = TextEditingController(text: '150000');
  final _area = TextEditingController();
  final _skills = TextEditingController();
  ServiceCategory _cat = ServiceCategory.bangunan;

  bool get _isPartner => widget.role == 'partner';
  String get _roleLabel => _isPartner ? 'Mitra' : 'Pelanggan';

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _pass.dispose();
    _rate.dispose();
    _area.dispose();
    _skills.dispose();
    super.dispose();
  }

  void _fail(String msg) => setState(() {
        _error = msg;
        _info = null;
        _busy = false;
      });

  String _authMessage(AuthException e) {
    final m = e.message.toLowerCase();
    if (m.contains('invalid login')) return 'Email atau kata sandi salah.';
    if (m.contains('already registered') || m.contains('already been registered')) {
      return 'Email ini sudah terdaftar. Silakan masuk.';
    }
    if (m.contains('at least')) return 'Kata sandi minimal 6 karakter.';
    if (m.contains('email not confirmed')) {
      return 'Email belum diverifikasi. Cek kotak masukmu.';
    }
    if (m.contains('rate limit') || m.contains('too many')) {
      return 'Terlalu banyak percobaan. Coba lagi beberapa saat lagi.';
    }
    return 'Gagal: ${e.message}';
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    final pass = _pass.text;
    if (email.isEmpty || !email.contains('@')) return _fail('Masukkan email yang valid.');
    if (pass.length < 6) return _fail('Kata sandi minimal 6 karakter.');
    if (_register && _name.text.trim().isEmpty) return _fail('Nama lengkap wajib diisi.');
    final rate = int.tryParse(_rate.text.replaceAll('.', '').trim()) ?? 0;
    if (_register && _isPartner && rate <= 0) return _fail('Isi tarif per hari.');

    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      if (_register) {
        final res = await supabase.auth.signUp(
          email: email,
          password: pass,
          data: {
            'role': widget.role,
            'full_name': _name.text.trim(),
            if (_isPartner) ...{
              'category': _cat.name,
              'rate': rate,
              'area': _area.text.trim(),
              'skills': _skills.text.trim(),
            },
          },
        );
        if (res.session == null) {
          setState(() {
            _busy = false;
            _register = false;
            _info = 'Akun dibuat. Cek emailmu untuk verifikasi, lalu masuk.';
          });
          return;
        }
      } else {
        await supabase.auth.signInWithPassword(email: email, password: pass);
      }

      final ok = await store.bootstrap();
      if (!ok) {
        await supabase.auth.signOut();
        return _fail('Gagal memuat akun: ${store.lastError}');
      }
      if (store.role != widget.role) {
        final actual = store.role == 'partner' ? 'Mitra' : 'Pelanggan';
        await supabase.auth.signOut();
        store.reset();
        return _fail('Akun ini terdaftar sebagai $actual. Pilih peran $actual di layar awal.');
      }
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          settings: RouteSettings(name: _isPartner ? '/partner' : '/customer'),
          builder: (_) => _isPartner ? const PartnerShell() : const CustomerShell(),
        ),
        (r) => r.isFirst,
      );
    } on AuthException catch (e) {
      _fail(_authMessage(e));
    } catch (e) {
      debugPrint('auth gagal: $e');
      _fail('Terjadi kesalahan. Periksa koneksi internet lalu coba lagi.');
    }
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 16),
        child: Text(
          t,
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: kInk),
        ),
      );

  Widget _tab(String label, bool selected, VoidCallback onTap) => Expanded(
        child: GestureDetector(
          onTap: _busy ? null : onTap,
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? Colors.white : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: selected ? kPrimary : const Color(0xFF53697B),
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      body: Column(
        children: [
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              gradient: kGradient,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _register ? 'Daftar sebagai $_roleLabel' : 'Masuk sebagai $_roleLabel',
                            style: kDisplay(26, color: Colors.white),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _isPartner
                                ? 'Kelola jadwal, pesanan, dan progres pekerjaan.'
                                : 'Cari, pesan, dan pantau pekerjaan.',
                            style: const TextStyle(color: Colors.white70, fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
              children: [
                Container(
                  height: 46,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8EEF3),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Row(
                    children: [
                      _tab('Masuk', !_register, () => setState(() {
                            _register = false;
                            _error = null;
                          })),
                      _tab('Daftar', _register, () => setState(() {
                            _register = true;
                            _error = null;
                            _info = null;
                          })),
                    ],
                  ),
                ),
                if (_info != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE3F2EF),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(_info!,
                        style: const TextStyle(color: kPrimary, fontSize: 13.5, height: 1.4)),
                  ),
                ],
                if (_register) ...[
                  _label('Nama lengkap'),
                  TextField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(hintText: 'Mis. Budi Santoso'),
                  ),
                ],
                _label('Email'),
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autocorrect: false,
                  decoration: const InputDecoration(hintText: 'nama@email.com'),
                ),
                _label('Kata sandi'),
                TextField(
                  controller: _pass,
                  obscureText: _hidePass,
                  onSubmitted: (_) => _busy ? null : _submit(),
                  decoration: InputDecoration(
                    hintText: 'Minimal 6 karakter',
                    suffixIcon: IconButton(
                      icon: Icon(
                        _hidePass ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                        color: kMuted,
                      ),
                      onPressed: () => setState(() => _hidePass = !_hidePass),
                    ),
                  ),
                ),
                if (_register && _isPartner) ...[
                  _label('Kategori jasa'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final c in ServiceCategory.values)
                        ChoiceChip(
                          label: Text(c.label),
                          selected: _cat == c,
                          onSelected: (_) => setState(() => _cat = c),
                        ),
                    ],
                  ),
                  _label('Tarif per hari (Rp)'),
                  TextField(
                    controller: _rate,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(hintText: '150000'),
                  ),
                  _label('Area / kecamatan'),
                  TextField(
                    controller: _area,
                    decoration: const InputDecoration(hintText: 'Mis. Rungkut'),
                  ),
                  _label('Keahlian singkat'),
                  TextField(
                    controller: _skills,
                    decoration: const InputDecoration(
                      hintText: 'Mis. Tukang bangunan: renovasi, cat',
                    ),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFCE8E8),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      _error!,
                      style: const TextStyle(
                        color: Color(0xFFB93F43),
                        fontSize: 13.5,
                        height: 1.4,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                SizedBox(
                  height: 52,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: kAccent,
                      foregroundColor: kInk,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.5, color: kInk),
                          )
                        : Text(_register ? 'Daftar' : 'Masuk'),
                  ),
                ),
                const SizedBox(height: 12),
                Center(
                  child: TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                              _register = !_register;
                              _error = null;
                              _info = null;
                            }),
                    child: Text(
                      _register ? 'Sudah punya akun? Masuk' : 'Belum punya akun? Daftar',
                      style: const TextStyle(color: kPrimary, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
