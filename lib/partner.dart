import 'package:flutter/material.dart';
import 'chat.dart';
import 'models.dart';
import 'order_detail.dart';
import 'session.dart';
import 'shared.dart';
import 'store.dart';
import 'ui.dart';

const _kShadow = [
  BoxShadow(color: Color(0x0F14304A), blurRadius: 16, offset: Offset(0, 4)),
];
const _kGreen = Color(0xFF1D714C);
const _kGreenBg = Color(0xFFE1F4E9);
const _kRed = Color(0xFFB93F43);

String _shortPlace(String address) =>
    address.split(',').take(2).map((e) => e.trim()).join(', ');

String _rangeLongNoDays(Booking b) {
  if (b.days <= 1) {
    return '${b.start.day} ${bulanPanjang[b.start.month - 1]} ${b.start.year}';
  }
  if (b.start.month == b.end.month && b.start.year == b.end.year) {
    return '${b.start.day}\u2013${b.end.day} ${bulanPanjang[b.start.month - 1]} ${b.start.year}';
  }
  return '${fmtDate(b.start)} \u2013 ${fmtDate(b.end)}';
}

String _rangeShortNoDays(Booking b) {
  if (b.days <= 1) return fmtDate(b.start);
  if (b.start.month == b.end.month && b.start.year == b.end.year) {
    return '${b.start.day}\u2013${b.end.day} ${bulanSingkat[b.start.month - 1]} ${b.start.year}';
  }
  return '${fmtDate(b.start)} \u2013 ${fmtDate(b.end)}';
}

class PartnerShell extends StatefulWidget {
  const PartnerShell({super.key});

  @override
  State<PartnerShell> createState() => _PartnerShellState();
}

class _PartnerShellState extends State<PartnerShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: switch (_tab) {
        0 => const _JobsTab(),
        1 => const _ScheduleTab(),
        2 => const ChatInbox(asPartner: true),
        _ => const _PerformanceTab(),
      },
      bottomNavigationBar: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final newReq = store.bookings
              .where((b) =>
                  b.partnerId == store.currentPartnerId &&
                  b.status == BookingStatus.diajukan)
              .length;
          return FloatNav(
            index: _tab,
            onChanged: (i) => setState(() => _tab = i),
            items: [
              NavItem(
                Icons.work_outline_rounded,
                Icons.work_rounded,
                'Pekerjaan',
                badge: newReq,
              ),
              const NavItem(
                Icons.calendar_month_outlined,
                Icons.calendar_month,
                'Jadwal',
              ),
              NavItem(
                Icons.chat_bubble_outline,
                Icons.chat_bubble,
                'Chat',
                badge: store.unreadFor(true),
              ),
              const NavItem(
                Icons.workspace_premium_outlined,
                Icons.workspace_premium,
                'Performa',
              ),
            ],
          );
        },
      ),
    );
  }
}

// ---------- Pekerjaan ----------

class _JobsTab extends StatelessWidget {
  const _JobsTab();

  Widget _title(String text, {Widget? trailing}) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 24, 0, 14),
        child: Row(
          children: [
            Expanded(child: Text(text, style: kDisplay(20))),
            if (trailing != null) trailing,
          ],
        ),
      );

  Widget _stat(String value, String label) => Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Glass(
            radius: 20,
            opacity: 0.14,
            blur: 10,
            child: SizedBox(
              height: 80,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(value, style: kDisplay(24, color: Colors.white, height: 1.15)),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final me = store.partner(store.currentPartnerId);
        final mine = store.bookings.where((b) => b.partnerId == me.id).toList()
          ..sort((a, b) => a.start.compareTo(b.start));
        final requests = mine.where((b) => b.status == BookingStatus.diajukan).toList();
        final active = mine
            .where((b) =>
                b.status == BookingStatus.dikonfirmasi ||
                b.status == BookingStatus.berjalan ||
                b.status == BookingStatus.menungguKonfirmasi)
            .toList();
        final history = mine
            .where((b) =>
                b.status == BookingStatus.selesai ||
                b.status == BookingStatus.ditolak ||
                b.status == BookingStatus.dibatalkan)
            .toList()
          ..sort((a, b) => b.start.compareTo(a.start));

        Widget empty(String t) => Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: Text(t, style: const TextStyle(color: kMuted, fontSize: 13.5)),
            );

        return ListView(
          padding: EdgeInsets.zero,
          children: [
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [kDeep, kPrimary],
                  stops: [0, 0.714],
                ),
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
              ),
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Halo,',
                                  style: TextStyle(color: Color(0xFFB9DED8), fontSize: 16),
                                ),
                                const SizedBox(height: 2),
                                Text(me.name, style: kDisplay(24, color: Colors.white)),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Keluar',
                            onPressed: () => logout(context),
                            icon: const Icon(Icons.logout_rounded, color: Colors.white70),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          StatusPill(store.badge(me.id), bg: _kGreenBg, fg: _kGreen),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              me.isTeam
                                  ? '${me.category.label} \u00b7 Tim ${me.members} orang'
                                  : me.category.label,
                              style: const TextStyle(
                                color: Color(0xFFCCE9E1),
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          _stat('${requests.length}', 'Permintaan'),
                          _stat('${active.length}', 'Aktif'),
                          _stat('${store.completedCount(me.id)}', 'Selesai'),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _title(
                    'Permintaan baru',
                    trailing: requests.isEmpty
                        ? null
                        : StatusPill(
                            '${requests.length} baru',
                            bg: const Color(0xFFFFF1D0),
                            fg: const Color(0xFF805600),
                          ),
                  ),
                  if (requests.isEmpty) empty('Belum ada permintaan baru.'),
                  for (final b in requests) _RequestCard(booking: b),
                  _title('Pekerjaan aktif'),
                  if (active.isEmpty) empty('Belum ada pekerjaan aktif.'),
                  for (final b in active) BookingTile(booking: b, asPartner: true),
                  _title('Riwayat'),
                  if (history.isEmpty) empty('Belum ada riwayat.'),
                  for (final b in history) _HistoryCard(booking: b),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.booking});
  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final b = booking;
    final conflict = store.conflictDays(b.partnerId, b.start, b.days, ignoreId: b.id);
    final hasConflict = conflict.isNotEmpty;
    final initial = b.customerName.isEmpty ? '?' : b.customerName[0].toUpperCase();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: _kShadow,
        ),
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => OrderDetailPage(bookingId: b.id, asPartner: true),
            )),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: kSoftFill,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(initial, style: kDisplay(18, color: kPrimary)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(b.customerName, style: kDisplay(16)),
                            const SizedBox(height: 3),
                            Text(
                              '${b.days} hari \u00b7 ${b.payment.label}',
                              style: const TextStyle(fontSize: 12, color: kMuted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(rupiah(b.price), style: kDisplay(23)),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      const Icon(Icons.event_outlined, color: kPrimary, size: 22),
                      const SizedBox(width: 10),
                      Text(
                        _rangeLongNoDays(b),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: kInk,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined, color: kPrimary, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _shortPlace(b.location.address),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: kMuted),
                        ),
                      ),
                    ],
                  ),
                  if (b.notes.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      b.notes,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, height: 1.35, color: kMuted),
                    ),
                  ],
                  if (hasConflict) ...[
                    const SizedBox(height: 14),
                    const StatusPill(
                      'Bentrok dengan jadwal/liburmu',
                      bg: Color(0xFFFDEBED),
                      fg: _kRed,
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      SizedBox(
                        width: 100,
                        height: 52,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: kInk,
                            backgroundColor: Colors.white,
                            side: const BorderSide(color: kBorder),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          onPressed: () => confirmRejectBooking(context, b),
                          child: const Text('Tolak'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SizedBox(
                          height: 52,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: kAccent,
                              foregroundColor: kInk,
                              disabledBackgroundColor: const Color(0xFFE2E8F0),
                              disabledForegroundColor: kMuted,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              textStyle: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            onPressed: hasConflict
                                ? null
                                : () async {
                                    final e = await store.accept(b.id);
                                    if (e != null && context.mounted) snack(context, e);
                                  },
                            child: const Text('Terima'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.booking});
  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final b = booking;
    final (bg, fg) = statusColors(b.status);
    final title = b.notes.isEmpty ? 'Pekerjaan ${b.customerName}' : b.notes.split('\n').first;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: _kShadow,
        ),
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => OrderDetailPage(bookingId: b.id, asPartner: true),
            )),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  StatusPill(b.status.label, bg: bg, fg: fg),
                  const SizedBox(height: 14),
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: kInk,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${_rangeShortNoDays(b)} \u00b7 ${b.customerName}',
                    style: const TextStyle(fontSize: 12, color: kMuted),
                  ),
                  const SizedBox(height: 12),
                  Text(rupiah(b.price), style: kDisplay(16)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------- Jadwal ----------

class _ScheduleTab extends StatelessWidget {
  const _ScheduleTab();

  String _offDaysText(Set<String> off) {
    final today = dateOnly(DateTime.now());
    final days = <DateTime>[];
    for (final k in off) {
      final p = k.split('-').map(int.parse).toList();
      final d = DateTime(p[0], p[1], p[2]);
      if (!d.isBefore(today)) days.add(d);
    }
    days.sort();
    final byMonth = <String, List<int>>{};
    for (final d in days) {
      byMonth.putIfAbsent('${bulanPanjang[d.month - 1]} ${d.year}', () => []).add(d.day);
    }
    return byMonth.entries.map((e) => '${e.value.join(', ')} ${e.key}').join('; ');
  }

  @override
  Widget build(BuildContext context) {
    final pid = store.currentPartnerId;
    return SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final upcoming = store.bookings
              .where((b) =>
                  b.partnerId == pid &&
                  (b.status == BookingStatus.dikonfirmasi ||
                      b.status == BookingStatus.berjalan))
              .toList()
            ..sort((a, b) => a.start.compareTo(b.start));
          final offText = _offDaysText(store.partner(pid).offDays);
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              Text('Jadwal &\nKetersediaan', style: kDisplay(26, height: 1.3)),
              const SizedBox(height: 10),
              const Text(
                'Ketuk tanggal untuk menandai libur atau membuka jadwal.',
                style: TextStyle(fontSize: 14, height: 1.4, color: kMuted),
              ),
              const SizedBox(height: 22),
              Container(
                padding: const EdgeInsets.fromLTRB(15, 15, 15, 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: kBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AvailabilityCalendar(
                      statusOf: (d) => store.slotStatus(pid, d),
                      onDayTap: (d) {
                        final err = store.toggleOff(pid, d);
                        if (err != null) snack(context, err);
                      },
                    ),
                    const SlotLegend(),
                    const SizedBox(height: 14),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                decoration: BoxDecoration(
                  color: const Color(0xFFE3F3ED),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.verified_user_outlined, color: kPrimary),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Tanggal terjadwal terkunci.\nJadwal baru terkunci setelah kamu terima.',
                        style: TextStyle(fontSize: 12, height: 1.45, color: kPrimary),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 24, 0, 14),
                child: Text('Jadwal terkonfirmasi', style: kDisplay(18)),
              ),
              if (upcoming.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text('Belum ada jadwal terkonfirmasi.',
                      style: TextStyle(color: kMuted)),
                ),
              for (final b in upcoming) BookingTile(booking: b, asPartner: true),
              if (offText.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: _kShadow,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const StatusPill(
                        'Tidak tersedia',
                        bg: Color(0xFFEDF1F5),
                        fg: Color(0xFF53697B),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        offText,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: kInk,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

// ---------- Performa ----------

class _PerformanceTab extends StatelessWidget {
  const _PerformanceTab();

  Widget _stat(String value, String label) => Expanded(
        child: Column(
          children: [
            Text(value, style: kDisplay(24)),
            const SizedBox(height: 4),
            Text(label,
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w600, color: kInk)),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final pid = store.currentPartnerId;
    return SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final reviews = store.reviewsOf(pid)
            ..sort((a, b) => b.date.compareTo(a.date));
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              Text('Performa', style: kDisplay(26)),
              const SizedBox(height: 8),
              const Text(
                'Kepercayaan tumbuh dari setiap pekerjaan.',
                style: TextStyle(fontSize: 14, color: kMuted),
              ),
              const SizedBox(height: 22),
              Container(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [kDeep, kPrimary],
                    stops: [0, 0.714],
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  children: [
                    Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        color: kAccent,
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: const Icon(Icons.workspace_premium_rounded,
                          color: kDeep, size: 34),
                    ),
                    const SizedBox(height: 14),
                    Text(store.badge(pid), style: kDisplay(24, color: Colors.white)),
                    const SizedBox(height: 6),
                    const Text(
                      'Kerja nyata. Kepercayaan terjaga.',
                      style: TextStyle(color: Color(0xFFC9E6DE), fontSize: 12),
                    ),
                    const SizedBox(height: 18),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEDF1F5),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Text(
                        'Terus bertumbuh bersama JasaKita',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF53697B),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: _kShadow,
                ),
                child: Row(
                  children: [
                    _stat('${store.completedCount(pid)}', 'Selesai'),
                    _stat(store.ratingText(pid).replaceAll('.', ','), 'Rating'),
                    _stat('${store.reviewCount(pid)}', 'Ulasan'),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
                decoration: BoxDecoration(
                  color: const Color(0xFFE3F3ED),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.verified_user_outlined, color: kPrimary),
                        const SizedBox(width: 10),
                        Text('Penilaian yang adil', style: kDisplay(14, color: kPrimary)),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Skor bukan hukuman otomatis: penilaian mempertimbangkan konteks keterlambatan, bukti, dan konfirmasi kedua pihak.',
                      style: TextStyle(fontSize: 14, height: 1.45, color: kPrimary),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 24, 0, 14),
                child: Text('Kata pelanggan', style: kDisplay(19)),
              ),
              if (reviews.isEmpty)
                const Text('Belum ada ulasan.', style: TextStyle(color: kMuted)),
              for (final r in reviews) _ReviewCard(booking: r),
            ],
          );
        },
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.booking});
  final ReviewItem booking;

  @override
  Widget build(BuildContext context) {
    final r = booking;
    final initial = r.customerName.isEmpty ? '?' : r.customerName[0].toUpperCase();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: _kShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: kSoftFill,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(initial, style: kDisplay(16, color: kPrimary)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r.customerName,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: kInk,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${r.date.day} ${bulanPanjang[r.date.month - 1]} ${r.date.year}',
                        style: const TextStyle(fontSize: 12, color: kMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                for (var i = 1; i <= 5; i++)
                  Icon(
                    i <= r.rating ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: kAccent,
                    size: 28,
                  ),
              ],
            ),
            if (r.review != null) ...[
              const SizedBox(height: 12),
              Text(
                '\u201c${r.review!}\u201d',
                style: const TextStyle(fontSize: 14, height: 1.45, color: kMuted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
