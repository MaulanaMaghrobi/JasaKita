import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show FileOptions, PostgresChangeEvent, PostgrestException, RealtimeChannel;
import 'backend.dart';
import 'models.dart';

/// State aplikasi. Data utama disimpan di Supabase; class ini menjadi cache
/// yang dibaca UI dan menyegarkan diri lewat Realtime. (Chat masih lokal.)
final store = AppStore();

class AppStore extends ChangeNotifier {
  /// Nama pelanggan yang sedang login (dari tabel profiles).
  String customerName = '';

  /// ID mitra yang sedang login (sama dengan ID akunnya).
  String currentPartnerId = '';

  String userId = '';
  String role = ''; // 'customer' | 'partner'
  bool loaded = false;

  /// Penyebab kegagalan terakhir saat memuat data (untuk ditampilkan di layar masuk).
  String lastError = '';

  /// Statistik mitra dari database: pekerjaan selesai, rata-rata rating, jumlah ulasan.
  final Map<String, ({int completed, double? avg, int reviews})> stats = {};

  /// Ulasan per mitra (dari RPC partner_reviews).
  final Map<String, List<ReviewItem>> reviews = {};

  final Map<String, Uint8List> _photoCache = {};
  RealtimeChannel? _channel;
  Timer? _refreshTimer;
  Timer? _chatTimer;
  bool _loadingThreads = false;
  bool _threadsQueued = false;
  bool _loadingBookings = false;
  bool _reloadQueued = false;

  // ---------- Sesi & data dari Supabase ----------

  /// Muat profil, daftar mitra, dan statistik untuk akun yang sedang login.
  Future<bool> bootstrap() async {
    final user = supabase.auth.currentUser;
    if (user == null) return false;
    try {
      final prof = await supabase.from('profiles').select().eq('id', user.id).single();
      bookings.clear();
      threads.clear();
      myLocation = null;
      userId = user.id;
      role = '${prof['role']}';
      customerName = '${prof['full_name']}';
      await loadPartners();
      if (role == 'partner') {
        currentPartnerId = user.id;
        await loadOwnOffDays();
        await loadReviews(user.id);
      }
      await loadBookings();
      await loadThreads();
      _subscribe();
      loaded = true;
      notifyListeners();
      return true;
    } catch (e) {
      lastError = e is PostgrestException
          ? '${e.message}${e.code == null ? '' : ' (kode ${e.code})'}'
          : '$e';
      debugPrint('bootstrap gagal: $lastError');
      return false;
    }
  }

  /// Dipanggil saat keluar. Sengaja tidak memanggil notifyListeners agar halaman
  /// yang sedang ditutup tidak dibangun ulang dengan data kosong.
  void reset() {
    _unsubscribe();
    loaded = false;
    role = '';
    userId = '';
  }

  Future<void> loadPartners() async {
    final rows = await supabase.from('partners').select();
    partners
      ..clear()
      ..addAll([for (final r in rows) _partnerFromRow(r)]);
    await loadStats();
  }

  Future<void> loadStats() async {
    final st = await supabase.from('partner_stats').select();
    stats.clear();
    for (final r in st) {
      stats['${r['partner_id']}'] = (
        completed: (r['completed'] as num?)?.toInt() ?? 0,
        avg: (r['avg_rating'] as num?)?.toDouble(),
        reviews: (r['review_count'] as num?)?.toInt() ?? 0,
      );
    }
  }

  Future<void> loadReviews(String partnerId) async {
    try {
      final res = await supabase.rpc('partner_reviews', params: {'p_partner': partnerId});
      reviews[partnerId] = [
        for (final r in (res as List))
          ReviewItem(
            rating: (r['rating'] as num).toInt(),
            review: r['review'] as String?,
            customerName: '${r['customer_name']}',
            date: DateTime.parse('${r['reviewed_on']}'),
          ),
      ];
      notifyListeners();
    } catch (e) {
      debugPrint('loadReviews gagal: $e');
    }
  }

  Partner _partnerFromRow(Map<String, dynamic> r) {
    final cat = ServiceCategory.values.firstWhere(
      (c) => c.name == r['category'],
      orElse: () => ServiceCategory.lainnya,
    );
    return Partner(
      id: '${r['id']}',
      name: '${r['name']}',
      category: cat,
      skills: '${r['skills'] ?? ''}',
      area: '${r['area'] ?? ''}',
      rate: (r['rate'] as num).toInt(),
      lat: (r['lat'] as num).toDouble(),
      lng: (r['lng'] as num).toDouble(),
      members: (r['members'] as num?)?.toInt() ?? 1,
      tagline: '${r['tagline'] ?? ''}',
      bio: '${r['bio'] ?? ''}',
      tags: [for (final t in (r['tags'] as List? ?? const [])) '$t'],
    );
  }

  /// Hari libur milik mitra yang sedang login.
  Future<void> loadOwnOffDays() async {
    final rows = await supabase
        .from('partner_off_days')
        .select('day')
        .eq('partner_id', currentPartnerId);
    final off = partner(currentPartnerId).offDays..clear();
    for (final r in rows) {
      final d = DateTime.parse('${r['day']}');
      off.add(dateKey(DateTime(d.year, d.month, d.day)));
    }
  }

  /// Hari libur seorang mitra (untuk kalender pelanggan), 120 hari ke depan.
  Future<void> loadUnavailable(String partnerId) async {
    final match = partners.where((e) => e.id == partnerId);
    if (match.isEmpty) return;
    final from = dateOnly(DateTime.now());
    final to = DateTime(from.year, from.month, from.day + 120);
    try {
      final res = await supabase.rpc('partner_unavailable_days', params: {
        'p_partner': partnerId,
        'p_from': isoDate(from),
        'p_to': isoDate(to),
      });
      final off = match.first.offDays..clear();
      final booked = match.first.bookedDays..clear();
      for (final r in (res as List)) {
        final d = DateTime.parse('${r['day']}');
        final k = dateKey(DateTime(d.year, d.month, d.day));
        if (r['kind'] == 'libur') {
          off.add(k);
        } else {
          booked.add(k);
        }
      }
      notifyListeners();
    } catch (e) {
      debugPrint('loadUnavailable gagal: $e');
    }
  }

  final List<Partner> partners = [];
  final List<Booking> bookings = [];

  /// Lokasi pelanggan (dipilih lewat GPS / pencarian). Dipakai untuk jarak mitra.
  PickedLocation? myLocation;

  void setMyLocation(PickedLocation l) {
    myLocation = l;
    notifyListeners();
  }

  double? distanceTo(Partner p) {
    final l = myLocation;
    if (l == null) return null;
    return distanceMeters(l.lat, l.lng, p.lat, p.lng);
  }

  Partner partner(String id) => partners.firstWhere((p) => p.id == id);
  Booking booking(String id) => bookings.firstWhere((b) => b.id == id);

  // ---------- Ketersediaan ----------

  bool _locks(Booking b) =>
      b.status == BookingStatus.dikonfirmasi ||
      b.status == BookingStatus.berjalan ||
      b.status == BookingStatus.menungguKonfirmasi;

  SlotStatus slotStatus(String partnerId, DateTime d) {
    final booked = bookings.any(
          (b) => b.partnerId == partnerId && _locks(b) && b.covers(d),
        ) ||
        partner(partnerId).bookedDays.contains(dateKey(d));
    if (booked) return SlotStatus.terjadwal;
    if (partner(partnerId).offDays.contains(dateKey(d))) {
      return SlotStatus.tidakTersedia;
    }
    return SlotStatus.tersedia;
  }

  /// Hari-hari yang bentrok (libur mitra / sudah terjadwal).
  List<DateTime> conflictDays(
    String partnerId,
    DateTime start,
    int days, {
    String? ignoreId,
  }) {
    final res = <DateTime>[];
    for (var i = 0; i < days; i++) {
      final d = DateTime(start.year, start.month, start.day + i);
      final off = partner(partnerId).offDays.contains(dateKey(d));
      final booked = bookings.any(
            (b) =>
                b.id != ignoreId &&
                b.partnerId == partnerId &&
                _locks(b) &&
                b.covers(d),
          ) ||
          (ignoreId == null && partner(partnerId).bookedDays.contains(dateKey(d)));
      if (off || booked) res.add(d);
    }
    return res;
  }

  String? toggleOff(String partnerId, DateTime d) {
    if (slotStatus(partnerId, d) == SlotStatus.terjadwal) {
      return 'Tanggal ini sudah terjadwal, tidak bisa diubah.';
    }
    final off = partner(partnerId).offDays;
    final k = dateKey(d);
    final nowOff = !off.contains(k);
    if (nowOff) {
      off.add(k);
    } else {
      off.remove(k);
    }
    notifyListeners();
    _persistOff(partnerId, d, nowOff);
    return null;
  }

  Future<void> _persistOff(String partnerId, DateTime d, bool off) async {
    try {
      if (off) {
        await supabase
            .from('partner_off_days')
            .insert({'partner_id': partnerId, 'day': isoDate(d)});
      } else {
        await supabase
            .from('partner_off_days')
            .delete()
            .eq('partner_id', partnerId)
            .eq('day', isoDate(d));
      }
    } catch (e) {
      debugPrint('Gagal menyimpan hari libur: $e');
      final set = partner(partnerId).offDays;
      final k = dateKey(d);
      if (off) {
        set.remove(k);
      } else {
        set.add(k);
      }
      notifyListeners();
    }
  }

  // ---------- Pesanan (Supabase) ----------

  static const _bookingSelect = '*, customer:profiles!customer_id(full_name), '
      'booking_milestones(id, title, position, '
      'booking_tasks(id, title, assignee, due_date, status, position)), '
      'booking_revisions(author_role, text, created_at), '
      'booking_reports(note, photos, is_final, created_at)';

  Future<void> loadBookings() async {
    if (_loadingBookings) {
      _reloadQueued = true;
      return;
    }
    _loadingBookings = true;
    try {
      do {
        _reloadQueued = false;
        final rows = await _fetchBookingRows();
        final list = await Future.wait([for (final r in rows) _bookingFromRow(r)]);
        bookings
          ..clear()
          ..addAll(list);
        notifyListeners();
      } while (_reloadQueued);
    } catch (e) {
      debugPrint('loadBookings gagal: $e');
    } finally {
      _loadingBookings = false;
    }
  }

  static const _bookingSelectPlain = '*, '
      'booking_milestones(id, title, position, '
      'booking_tasks(id, title, assignee, due_date, status, position)), '
      'booking_revisions(author_role, text, created_at), '
      'booking_reports(note, photos, is_final, created_at)';

  /// Ambil pesanan beserta relasinya. Bila embed nama pelanggan gagal, pakai cadangan.
  Future<List<Map<String, dynamic>>> _fetchBookingRows() async {
    try {
      return await supabase
          .from('bookings')
          .select(_bookingSelect)
          .order('start_date', ascending: false);
    } on PostgrestException catch (e) {
      debugPrint('Embed profil gagal (${e.code}): ${e.message}. Pakai kueri cadangan.');
      final rows = await supabase
          .from('bookings')
          .select(_bookingSelectPlain)
          .order('start_date', ascending: false);
      final ids = {for (final r in rows) '${r['customer_id']}'}.toList();
      final prof = ids.isEmpty
          ? <Map<String, dynamic>>[]
          : await supabase.from('profiles').select('id, full_name').inFilter('id', ids);
      final names = {for (final p in prof) '${p['id']}': '${p['full_name']}'};
      for (final r in rows) {
        r['customer'] = {'full_name': names['${r['customer_id']}'] ?? ''};
      }
      return rows;
    }
  }

  DateTime _dateOf(Object? v) {
    final d = DateTime.parse('$v');
    return DateTime(d.year, d.month, d.day);
  }

  BookingStatus _statusFromDb(String s) => switch (s) {
        'diajukan' => BookingStatus.diajukan,
        'dikonfirmasi' => BookingStatus.dikonfirmasi,
        'berjalan' => BookingStatus.berjalan,
        'menunggu_konfirmasi' => BookingStatus.menungguKonfirmasi,
        'selesai' => BookingStatus.selesai,
        'ditolak' => BookingStatus.ditolak,
        _ => BookingStatus.dibatalkan,
      };

  TaskStatus _taskStatus(String s) => switch (s) {
        'proses' => TaskStatus.proses,
        'selesai' => TaskStatus.selesai,
        _ => TaskStatus.belum,
      };

  Future<Booking> _bookingFromRow(Map<String, dynamic> r) async {
    final b = Booking(
      id: '${r['id']}',
      customerId: '${r['customer_id']}',
      customerName: '${(r['customer'] as Map?)?['full_name'] ?? ''}',
      partnerId: '${r['partner_id']}',
      start: _dateOf(r['start_date']),
      days: (r['days'] as num).toInt(),
      location: PickedLocation(
        lat: (r['loc_lat'] as num).toDouble(),
        lng: (r['loc_lng'] as num).toDouble(),
        address: '${r['loc_address']}',
      ),
      notes: '${r['notes'] ?? ''}',
      payment: r['payment'] == 'tunai' ? PaymentMethod.tunai : PaymentMethod.digital,
      price: (r['price'] as num).toInt(),
      status: _statusFromDb('${r['status']}'),
    );
    b.serverCode = '${r['code']}';
    b.rating = (r['rating'] as num?)?.toInt();
    b.review = r['review'] as String?;

    final ms = [...(r['booking_milestones'] as List? ?? const [])]
      ..sort((x, y) => (x['position'] as num).compareTo(y['position'] as num));
    b.milestones = [
      for (final m in ms)
        Milestone(
          '${m['title']}',
          [
            for (final t in ([...(m['booking_tasks'] as List? ?? const [])]
              ..sort((x, y) => (x['position'] as num).compareTo(y['position'] as num))))
              JobTask(
                id: '${t['id']}',
                title: '${t['title']}',
                assignee: '${t['assignee'] ?? ''}',
                due: _dateOf(t['due_date']),
                status: _taskStatus('${t['status']}'),
              ),
          ],
          id: '${m['id']}',
          bookingId: b.id,
        ),
    ];

    final revs = [...(r['booking_revisions'] as List? ?? const [])]
      ..sort((x, y) => '${x['created_at']}'.compareTo('${y['created_at']}'));
    b.revisions = [
      for (final v in revs)
        '${fmtDate(DateTime.parse('${v['created_at']}').toLocal())} · '
            '${v['author_role'] == 'partner' ? 'Mitra' : 'Pelanggan'}: ${v['text']}',
    ];

    final reps = [...(r['booking_reports'] as List? ?? const [])]
      ..sort((x, y) => '${x['created_at']}'.compareTo('${y['created_at']}'));
    final built = <ProgressReport>[];
    for (final rep in reps) {
      final paths = [for (final p in (rep['photos'] as List? ?? const [])) '$p'];
      final bytes = await Future.wait([for (final p in paths) _photo('report-photos', p)]);
      built.add(ProgressReport(
        time: DateTime.parse('${rep['created_at']}').toLocal(),
        note: '${rep['note'] ?? ''}',
        photos: [
          for (final x in bytes)
            if (x != null) x,
        ],
        isFinal: rep['is_final'] == true,
      ));
    }
    b.reports = built;
    return b;
  }

  // ----- Foto (Supabase Storage) -----

  Future<Uint8List?> _photo(String bucket, String path) async {
    final key = '$bucket/$path';
    final cached = _photoCache[key];
    if (cached != null) return cached;
    try {
      final bytes = await supabase.storage.from(bucket).download(path);
      _photoCache[key] = bytes;
      return bytes;
    } catch (e) {
      debugPrint('Gagal mengunduh foto $key: $e');
      return null;
    }
  }

  Future<List<String>> _uploadPhotos(String bucket, List<Uint8List> photos) async {
    final paths = <String>[];
    final stamp = DateTime.now().microsecondsSinceEpoch;
    for (var i = 0; i < photos.length; i++) {
      final path = '$userId/${stamp}_$i.jpg';
      await supabase.storage.from(bucket).uploadBinary(
            path,
            photos[i],
            fileOptions: const FileOptions(contentType: 'image/jpeg'),
          );
      _photoCache['$bucket/$path'] = photos[i];
      paths.add(path);
    }
    return paths;
  }

  // ----- Realtime -----

  void _subscribe() {
    _unsubscribe();
    final ch = supabase.channel('jk-sync-$userId');
    for (final t in const [
      'bookings',
      'booking_tasks',
      'booking_reports',
      'booking_revisions',
    ]) {
      ch.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: t,
        callback: (_) => _scheduleRefresh(),
      );
    }
    for (final t in const ['chat_messages', 'chat_threads']) {
      ch.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: t,
        callback: (_) => _scheduleChatRefresh(),
      );
    }
    ch.subscribe();
    _channel = ch;
  }

  void _unsubscribe() {
    _refreshTimer?.cancel();
    _chatTimer?.cancel();
    final ch = _channel;
    _channel = null;
    if (ch != null) supabase.removeChannel(ch);
  }

  void _scheduleChatRefresh() {
    _chatTimer?.cancel();
    _chatTimer = Timer(const Duration(milliseconds: 200), loadThreads);
  }

  void _scheduleRefresh() {
    _refreshTimer?.cancel();
    _refreshTimer = Timer(const Duration(milliseconds: 400), () async {
      await loadBookings();
      try {
        await loadStats();
        notifyListeners();
      } catch (_) {}
    });
  }

  // ----- Aksi -----

  String _explain(Object e) {
    if (e is PostgrestException) {
      final m = e.message;
      final i = m.indexOf('JADWAL_BENTROK:');
      if (i >= 0) {
        final raw = m.substring(i + 'JADWAL_BENTROK:'.length).trim().split(RegExp(r'\s')).first;
        final d = DateTime.tryParse(raw);
        return d == null
            ? 'Jadwal bentrok. Pilih tanggal lain.'
            : 'Jadwal bentrok pada ${fmtDate(d)}. Pilih tanggal lain.';
      }
      if (e.code == '23P01') return 'Jadwal bentrok dengan pesanan lain.';
      return m;
    }
    return 'Gagal terhubung. Periksa koneksi internet lalu coba lagi.';
  }

  /// Panggil fungsi RPC lalu segarkan pesanan. Mengembalikan pesan error (atau null).
  Future<String?> _rpc(String fn, Map<String, dynamic> params) async {
    try {
      await supabase.rpc(fn, params: params);
      await loadBookings();
      return null;
    } catch (e) {
      debugPrint('$fn gagal: $e');
      return _explain(e);
    }
  }

  Future<String?> createBooking({
    required String partnerId,
    required DateTime start,
    required int days,
    required PickedLocation location,
    required String notes,
    required PaymentMethod payment,
  }) async {
    final s = dateOnly(start);
    final c = conflictDays(partnerId, s, days);
    if (c.isNotEmpty) {
      return 'Jadwal bentrok pada ${fmtDate(c.first)}. Pilih tanggal lain.';
    }
    try {
      await supabase.from('bookings').insert({
        'partner_id': partnerId,
        'start_date': isoDate(s),
        'days': days,
        'loc_lat': location.lat,
        'loc_lng': location.lng,
        'loc_address': location.address,
        'notes': notes,
        'payment': payment.name,
      });
      await loadBookings();
      return null;
    } catch (e) {
      debugPrint('createBooking gagal: $e');
      return _explain(e);
    }
  }

  Future<String?> accept(String id) async {
    final b = booking(id);
    final c = conflictDays(b.partnerId, b.start, b.days, ignoreId: id);
    if (c.isNotEmpty) {
      return 'Tidak bisa diterima: jadwal bentrok pada ${fmtDate(c.first)}.';
    }
    return _rpc('accept_booking', {'p_booking': id});
  }

  Future<String?> reject(String id) => _rpc('reject_booking', {'p_booking': id});

  Future<String?> cancel(String id) => _rpc('cancel_booking', {'p_booking': id});

  Future<String?> start(String id) => _rpc('start_booking', {'p_booking': id});

  int pendingTasks(String id) => booking(id)
      .milestones
      .expand((m) => m.tasks)
      .where((t) => t.status != TaskStatus.selesai)
      .length;

  /// Laporan progres (foto opsional) saat pekerjaan berjalan.
  Future<String?> addReport(String id, String note, List<Uint8List> photos) async {
    try {
      final paths = await _uploadPhotos('report-photos', photos);
      return _rpc('add_report', {'p_booking': id, 'p_note': note, 'p_photos': paths});
    } catch (e) {
      debugPrint('addReport gagal: $e');
      return _explain(e);
    }
  }

  /// Mitra menandai selesai: semua tugas harus selesai + minimal 1 foto bukti.
  Future<String?> markDone(String id, String note, List<Uint8List> photos) async {
    final pending = pendingTasks(id);
    if (pending > 0) return 'Masih ada $pending tugas yang belum selesai.';
    if (photos.isEmpty) return 'Tambahkan minimal 1 foto bukti penyelesaian.';
    try {
      final paths = await _uploadPhotos('report-photos', photos);
      return _rpc('finish_booking', {'p_booking': id, 'p_note': note, 'p_photos': paths});
    } catch (e) {
      debugPrint('markDone gagal: $e');
      return _explain(e);
    }
  }

  Future<String?> confirmDone(String id, int rating, String review) async {
    final err = await _rpc('confirm_booking', {
      'p_booking': id,
      'p_rating': rating,
      'p_review': review,
    });
    if (err == null) {
      try {
        await loadStats();
        notifyListeners();
      } catch (_) {}
    }
    return err;
  }

  Future<String?> addRevision(String id, String who, String text) async {
    try {
      await supabase.from('booking_revisions').insert({'booking_id': id, 'text': text});
      await loadBookings();
      return null;
    } catch (e) {
      debugPrint('addRevision gagal: $e');
      return _explain(e);
    }
  }

  // ---------- Tugas ----------

  Future<String?> setTaskStatus(JobTask t, TaskStatus s) async {
    final id = t.id;
    if (id == null) return null;
    final old = t.status;
    t.status = s;
    notifyListeners();
    try {
      await supabase.from('booking_tasks').update({'status': s.name}).eq('id', id);
      return null;
    } catch (e) {
      t.status = old;
      notifyListeners();
      return _explain(e);
    }
  }

  Future<String?> addTask(Milestone m, String title, String assignee, DateTime due) async {
    final mid = m.id;
    final bid = m.bookingId;
    if (mid == null || bid == null) return 'Milestone tidak valid.';
    try {
      await supabase.from('booking_tasks').insert({
        'milestone_id': mid,
        'booking_id': bid,
        'title': title,
        'assignee': assignee,
        'due_date': isoDate(due),
        'position': m.tasks.length + 1,
      });
      await loadBookings();
      return null;
    } catch (e) {
      debugPrint('addTask gagal: $e');
      return _explain(e);
    }
  }

  // ---------- Performa mitra ----------

  List<ReviewItem> reviewsOf(String pid) => List.of(reviews[pid] ?? const []);

  double? avgRating(String pid) => stats[pid]?.avg;

  int reviewCount(String pid) => stats[pid]?.reviews ?? 0;

  int completedCount(String pid) => stats[pid]?.completed ?? 0;

  String badge(String pid) {
    final done = completedCount(pid);
    final avg = avgRating(pid) ?? 0;
    if (done >= 3 && avg >= 4.5) return 'Mitra Terpercaya';
    if (done >= 1) return 'Mitra Aktif';
    return 'Mitra Baru';
  }

  String ratingText(String pid) {
    final avg = avgRating(pid);
    if (avg == null) return 'Baru';
    return avg.toStringAsFixed(1);
  }

  // ---------- Chat (Supabase) ----------

  final List<ChatThread> threads = [];

  /// Ambil percakapan pelanggan-mitra; dibuat (hanya di memori) bila belum ada.
  /// Baris di database baru dibuat saat pesan pertama dikirim.
  ChatThread threadWith(String partnerId, String customerId, String customerName) {
    for (final t in threads) {
      if (t.partnerId == partnerId && t.customerId == customerId) return t;
    }
    final t = ChatThread(
      partnerId: partnerId,
      customerId: customerId,
      customerName: customerName,
    );
    threads.add(t);
    return t;
  }

  Future<void> loadThreads() async {
    if (_loadingThreads) {
      _threadsQueued = true;
      return;
    }
    _loadingThreads = true;
    try {
      do {
        _threadsQueued = false;
        final rows = await supabase.from('chat_threads').select(
              'id, customer_id, partner_id, customer:profiles!customer_id(full_name), '
              'chat_messages(id, sender_id, body, photos, created_at, read_at)',
            );
        final seen = <ChatThread>{};
        for (final r in rows) {
          final customerId = '${r['customer_id']}';
          final t = threadWith(
            '${r['partner_id']}',
            customerId,
            '${(r['customer'] as Map?)?['full_name'] ?? ''}',
          );
          t.id = '${r['id']}';
          seen.add(t);

          final raw = [...(r['chat_messages'] as List? ?? const [])]
            ..sort((x, y) => '${x['created_at']}'.compareTo('${y['created_at']}'));
          final msgs = <ChatMessage>[];
          for (final m in raw) {
            final paths = [for (final p in (m['photos'] as List? ?? const [])) '$p'];
            final bytes = await Future.wait([for (final p in paths) _photo('chat-photos', p)]);
            msgs.add(ChatMessage(
              id: '${m['id']}',
              fromCustomer: '${m['sender_id']}' == customerId,
              text: '${m['body'] ?? ''}',
              time: DateTime.parse('${m['created_at']}').toLocal(),
              photos: [
                for (final x in bytes)
                  if (x != null) x,
              ],
              readAt: m['read_at'] == null ? null : DateTime.parse('${m['read_at']}'),
            ));
          }
          // Pesan lokal yang belum terkirim / gagal tetap dipertahankan.
          final pending = t.messages.where((m) => m.id == null && !m.delivered).toList();
          t.messages
            ..clear()
            ..addAll(msgs)
            ..addAll(pending);
          t.customerUnread = msgs.where((m) => !m.fromCustomer && m.readAt == null).length;
          t.partnerUnread = msgs.where((m) => m.fromCustomer && m.readAt == null).length;
        }
        threads.removeWhere((t) => t.id != null && !seen.contains(t));
        notifyListeners();
      } while (_threadsQueued);
    } catch (e) {
      debugPrint('loadThreads gagal: $e');
    } finally {
      _loadingThreads = false;
    }
  }

  /// Kirim pesan (teks dan/atau foto). Mengembalikan pesan error bila ditolak
  /// sebelum dikirim; kegagalan jaringan ditandai pada pesannya (bisa dicoba lagi).
  Future<String?> sendMessage(
    ChatThread t, {
    required bool fromCustomer,
    String text = '',
    List<Uint8List> photos = const [],
  }) async {
    if (t.id == null && role != 'customer') {
      return 'Percakapan baru hanya bisa dimulai oleh pelanggan.';
    }
    final msg = ChatMessage(
      fromCustomer: fromCustomer,
      text: text,
      time: DateTime.now(),
      photos: List.of(photos),
    )..sending = true;
    t.messages.add(msg);
    notifyListeners();
    return _deliver(t, msg);
  }

  Future<String?> retryMessage(ChatThread t, ChatMessage m) {
    m
      ..failed = false
      ..sending = true;
    notifyListeners();
    return _deliver(t, m);
  }

  Future<String?> _deliver(ChatThread t, ChatMessage m) async {
    try {
      var tid = t.id;
      if (tid == null) {
        try {
          final row = await supabase
              .from('chat_threads')
              .insert({'customer_id': userId, 'partner_id': t.partnerId})
              .select('id')
              .single();
          tid = '${row['id']}';
        } on PostgrestException catch (e) {
          if (e.code != '23505') rethrow;
          // Percakapan sudah ada (mis. dibuat dari perangkat lain).
          final row = await supabase
              .from('chat_threads')
              .select('id')
              .eq('customer_id', userId)
              .eq('partner_id', t.partnerId)
              .single();
          tid = '${row['id']}';
        }
        t.id = tid;
      }
      final paths = m.photos.isEmpty
          ? <String>[]
          : await _uploadPhotos('chat-photos', m.photos);
      await supabase.from('chat_messages').insert({
        'thread_id': tid,
        'sender_id': userId,
        'body': m.text,
        'photos': paths,
      });
      m
        ..sending = false
        ..delivered = true;
      await loadThreads();
      return null;
    } catch (e) {
      debugPrint('kirim pesan gagal: $e');
      m
        ..sending = false
        ..failed = true;
      notifyListeners();
      return _explain(e);
    }
  }

  void markRead(ChatThread t, bool asPartner) {
    final had = asPartner ? t.partnerUnread : t.customerUnread;
    if (had == 0) return;
    if (asPartner) {
      t.partnerUnread = 0;
    } else {
      t.customerUnread = 0;
    }
    notifyListeners();
    final id = t.id;
    if (id != null) _markReadRemote(id);
  }

  Future<void> _markReadRemote(String threadId) async {
    try {
      await supabase.rpc('mark_thread_read', params: {'p_thread': threadId});
    } catch (e) {
      debugPrint('mark_thread_read gagal: $e');
    }
  }

  /// Percakapan yang sudah ada isinya, terbaru di atas.
  List<ChatThread> threadsFor(bool asPartner) {
    final list = threads
        .where((t) =>
            t.messages.isNotEmpty &&
            (asPartner
                ? t.partnerId == currentPartnerId
                : t.customerId == userId))
        .toList()
      ..sort((a, b) => b.last!.time.compareTo(a.last!.time));
    return list;
  }

  int unreadFor(bool asPartner) => threadsFor(asPartner)
      .fold<int>(0, (s, t) => s + (asPartner ? t.partnerUnread : t.customerUnread));
}
