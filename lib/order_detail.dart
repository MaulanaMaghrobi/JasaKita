import 'package:flutter/material.dart';
import 'chat.dart';
import 'location.dart';
import 'media.dart';
import 'models.dart';
import 'photos.dart';
import 'store.dart';
import 'ui.dart';

const _kShadow = [
  BoxShadow(color: Color(0x0F14304A), blurRadius: 16, offset: Offset(0, 4)),
];
const _kRed = Color(0xFFB93F43);
const _kGreen = Color(0xFF1D714C);
const _kGreenBg = Color(0xFFE1F4E9);
const _kBlue = Color(0xFF2563AB);
const _kBlueBg = Color(0xFFE8F0FC);
const _kNeutralBg = Color(0xFFEDF1F5);
const _kMint = Color(0xFFE2F3EF);

/// Warna pil status pesanan: (latar, teks).
(Color, Color) statusColors(BookingStatus s) => switch (s) {
      BookingStatus.diajukan => (const Color(0xFFFFF1D0), const Color(0xFF805600)),
      BookingStatus.dikonfirmasi => (_kBlueBg, _kBlue),
      BookingStatus.berjalan => (_kBlueBg, _kBlue),
      BookingStatus.menungguKonfirmasi => (const Color(0xFFF0E9FA), const Color(0xFF7952B3)),
      BookingStatus.selesai => (_kGreenBg, _kGreen),
      BookingStatus.ditolak => (const Color(0xFFFCE8E8), _kRed),
      BookingStatus.dibatalkan => (_kNeutralBg, const Color(0xFF53697B)),
    };

String _short(DateTime d) => '${d.day} ${bulanSingkat[d.month - 1]}';

String _rangeShort(Booking b) {
  if (b.days <= 1) return '${fmtDate(b.start)} · 1 hari';
  if (b.start.month == b.end.month && b.start.year == b.end.year) {
    return '${b.start.day}\u2013${b.end.day} ${bulanSingkat[b.start.month - 1]} ${b.start.year} · ${b.days} hari';
  }
  return '${fmtDate(b.start)} \u2013 ${fmtDate(b.end)} · ${b.days} hari';
}

String _rangeLong(Booking b) {
  if (b.days <= 1) {
    return '${b.start.day} ${bulanPanjang[b.start.month - 1]} ${b.start.year} · 1 hari';
  }
  if (b.start.month == b.end.month && b.start.year == b.end.year) {
    return '${b.start.day}\u2013${b.end.day} ${bulanPanjang[b.start.month - 1]} ${b.start.year} · ${b.days} hari';
  }
  return '${fmtDate(b.start)} \u2013 ${fmtDate(b.end)} · ${b.days} hari';
}

String _payText(Booking b) {
  if (b.payment == PaymentMethod.tunai) return 'Tunai · Dibayar di lokasi';
  return b.status == BookingStatus.selesai ? 'Digital · Lunas' : 'Digital · Belum dibayar';
}

String _timeDot(DateTime d) {
  final h = d.hour.toString().padLeft(2, '0');
  final m = d.minute.toString().padLeft(2, '0');
  return '${fmtDate(d)} · $h.$m';
}

class StatusPill extends StatelessWidget {
  const StatusPill(this.label, {super.key, required this.bg, required this.fg, this.trailing});
  final String label;
  final Color bg;
  final Color fg;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600)),
          if (trailing != null) ...[const SizedBox(width: 2), trailing!],
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.outlined = false,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(20);
    return Container(
      decoration: BoxDecoration(borderRadius: r, boxShadow: outlined ? null : _kShadow),
      foregroundDecoration: outlined
          ? BoxDecoration(borderRadius: r, border: Border.all(color: kBorder))
          : null,
      child: Material(
        color: Colors.white,
        borderRadius: r,
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.partner, this.customerName});
  final Partner partner;
  final String? customerName;

  @override
  Widget build(BuildContext context) {
    if (customerName != null) {
      return Container(
        width: 48,
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: kSoftFill, borderRadius: BorderRadius.circular(14)),
        child: Text(
          customerName!.isEmpty ? '?' : customerName![0].toUpperCase(),
          style: kDisplay(20, color: kPrimary),
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        width: 48,
        height: 48,
        child: Photo(
          id: photoId(partner.category, seedOf(partner.id)),
          fallback: partner.category,
          width: 200,
        ),
      ),
    );
  }
}

String _partnerSub(Partner p) =>
    p.isTeam ? '${p.category.label} \u2022 Tim ${p.members} orang' : p.category.label;

/// Kartu pesanan pada daftar (Pesanan saya / Pekerjaan).
class BookingTile extends StatelessWidget {
  const BookingTile({super.key, required this.booking, required this.asPartner});
  final Booking booking;
  final bool asPartner;

  @override
  Widget build(BuildContext context) {
    final b = booking;
    final p = store.partner(b.partnerId);
    final (bg, fg) = statusColors(b.status);
    final running =
        b.status == BookingStatus.berjalan || b.status == BookingStatus.menungguKonfirmasi;
    final pending = b.status == BookingStatus.diajukan;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: _Card(
        outlined: !pending,
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => OrderDetailPage(bookingId: b.id, asPartner: asPartner),
        )),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _Avatar(partner: p, customerName: asPartner ? b.customerName : null),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(asPartner ? b.customerName : p.name, style: kDisplay(16)),
                      const SizedBox(height: 3),
                      Text(
                        asPartner ? 'Pelanggan \u2022 ${p.category.label}' : _partnerSub(p),
                        style: const TextStyle(fontSize: 12, color: kMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            StatusPill(b.status.label, bg: bg, fg: fg),
            const SizedBox(height: 12),
            Text(
              _rangeShort(b),
              style: TextStyle(
                fontSize: 14,
                color: kInk,
                fontWeight: pending ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              b.location.address,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: kMuted),
            ),
            const SizedBox(height: 16),
            if (running) ...[
              Row(
                children: [
                  const Expanded(
                    child: Text('Progres pekerjaan',
                        style: TextStyle(fontSize: 12, color: kMuted)),
                  ),
                  Text(
                    '${(b.progress * 100).round()}%',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: kPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: b.progress,
                  minHeight: 4,
                  backgroundColor: const Color(0xFFE7EDF2),
                  valueColor: const AlwaysStoppedAnimation(kPrimary),
                ),
              ),
            ] else
              Row(
                children: [
                  Expanded(child: Text(rupiah(b.price), style: kDisplay(16))),
                  const Icon(Icons.arrow_forward_rounded, color: kPrimary),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Langkah status: Diajukan, Konfirmasi, Berjalan, Selesai.
class StatusStepper extends StatelessWidget {
  const StatusStepper(this.status, {super.key});
  final BookingStatus status;

  static const _labels = ['Diajukan', 'Konfirmasi', 'Berjalan', 'Selesai'];

  int get _index => switch (status) {
        BookingStatus.diajukan => 0,
        BookingStatus.dikonfirmasi => 1,
        BookingStatus.berjalan => 2,
        BookingStatus.menungguKonfirmasi => 2,
        BookingStatus.selesai => 3,
        _ => -1,
      };

  @override
  Widget build(BuildContext context) {
    final idx = _index;
    final done = status == BookingStatus.selesai;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 13, 12, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Stack(
        children: [
          Positioned(
            top: 11,
            left: 41,
            right: 41,
            child: Container(height: 2, color: const Color(0xFFDCE5EB)),
          ),
          Row(
            children: [
              for (var i = 0; i < _labels.length; i++)
                Expanded(
                  child: Column(
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i <= idx ? kPrimary : kBorder,
                        ),
                        child: i < idx || (done && i == idx)
                            ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
                            : Text(
                                '${i + 1}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: i == idx ? Colors.white : kMuted,
                                ),
                              ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _labels[i],
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: i <= idx ? kPrimary : kMuted,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class OrderDetailPage extends StatefulWidget {
  const OrderDetailPage({super.key, required this.bookingId, required this.asPartner});
  final String bookingId;
  final bool asPartner;

  @override
  State<OrderDetailPage> createState() => _OrderDetailPageState();
}

class _OrderDetailPageState extends State<OrderDetailPage> {
  final _scroll = ScrollController();
  final _reportKey = GlobalKey();
  late final bool asPartner = widget.asPartner;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _toReports() {
    final c = _reportKey.currentContext;
    if (c != null) {
      Scrollable.ensureVisible(
        c,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final b = store.booking(widget.bookingId);
        final p = store.partner(b.partnerId);
        final bar = _actionBar(context, b);
        return Scaffold(
          backgroundColor: kBg,
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                _header(context, b),
                Expanded(
                  child: ListView(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    children: [
                      _statusBlock(b),
                      const SizedBox(height: 16),
                      _summary(b, p),
                      const SizedBox(height: 16),
                      _locationCard(b),
                      const SizedBox(height: 16),
                      _timeline(context, b, p),
                      const SizedBox(height: 16),
                      KeyedSubtree(key: _reportKey, child: _reports(context, b, p)),
                      const SizedBox(height: 16),
                      _revisions(context, b, p),
                      const SizedBox(height: 16),
                      _reviewCard(b),
                    ],
                  ),
                ),
                if (bar != null) bar,
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _header(BuildContext context, Booking b) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Row(
        children: [
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => Navigator.of(context).pop(),
              child: const SizedBox(
                width: 48,
                height: 48,
                child: Icon(Icons.arrow_back_rounded, color: kInk),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Detail pesanan', style: kDisplay(19)),
                Text(b.code, style: const TextStyle(fontSize: 12, color: kMuted)),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: kBorder),
            ),
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ChatPage(
                    thread: store.threadWith(b.partnerId, b.customerId, b.customerName),
                    asPartner: asPartner,
                  ),
                )),
                child: const SizedBox(
                  width: 46,
                  height: 46,
                  child: Icon(Icons.chat_bubble_outline_rounded, color: kPrimary),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusBlock(Booking b) {
    if (b.status == BookingStatus.ditolak || b.status == BookingStatus.dibatalkan) {
      final rejected = b.status == BookingStatus.ditolak;
      final title = rejected ? 'Pesanan ditolak' : 'Pesanan dibatalkan';
      final body = rejected
          ? (asPartner ? 'Pelanggan telah diberi tahu.' : 'Mitra belum bisa menerima pekerjaan ini.')
          : (asPartner
              ? 'Pelanggan membatalkan pesanan ini.'
              : 'Mitra tidak perlu menyiapkan jadwal ini.');
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFFCE8E8),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(
                    color: _kRed, fontWeight: FontWeight.w700, fontSize: 15)),
            const SizedBox(height: 4),
            Text(body, style: const TextStyle(color: _kRed, fontSize: 13)),
          ],
        ),
      );
    }
    return StatusStepper(b.status);
  }

  Widget _summary(Booking b, Partner p) {
    final (bg, fg) = statusColors(b.status);
    return _Card(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Avatar(partner: p, customerName: asPartner ? b.customerName : null),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(asPartner ? b.customerName : p.name, style: kDisplay(16)),
                    const SizedBox(height: 3),
                    Text(
                      asPartner
                          ? 'Pelanggan \u2022 Surabaya'
                          : 'Mitra \u2022 ${_partnerSub(p)}',
                      style: const TextStyle(fontSize: 12, color: kMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          StatusPill(b.status.label, bg: bg, fg: fg),
          const SizedBox(height: 12),
          Text(
            _rangeLong(b),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: kInk),
          ),
          const SizedBox(height: 10),
          Text(
            b.notes.isEmpty ? 'Tidak ada catatan.' : b.notes,
            style: const TextStyle(fontSize: 14, height: 1.45, color: kMuted),
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: kBorder),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: Text(rupiah(b.price), style: kDisplay(16))),
              Text(_payText(b), style: const TextStyle(fontSize: 12, color: kMuted)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _locationCard(Booking b) {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Lokasi pengerjaan', style: kDisplay(16)),
          const SizedBox(height: 14),
          MiniMap(lat: b.location.lat, lng: b.location.lng, height: 108, radius: 20),
          const SizedBox(height: 12),
          Text(
            b.location.address,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, height: 1.35, color: kMuted),
          ),
        ],
      ),
    );
  }

  Widget _timeline(BuildContext context, Booking b, Partner p) {
    final canEdit = asPartner && b.status == BookingStatus.berjalan;
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Timeline pekerjaan', style: kDisplay(17)),
          if (b.milestones.isEmpty) ...[
            const SizedBox(height: 10),
            const Text(
              'Timeline dibuat otomatis setelah mitra menerima pesanan.',
              style: TextStyle(color: kMuted, height: 1.4),
            ),
          ] else ...[
            const SizedBox(height: 14),
            Row(
              children: [
                const Expanded(
                  child: Text('Progres keseluruhan',
                      style: TextStyle(fontSize: 12, color: kMuted)),
                ),
                Text(
                  '${(b.progress * 100).round()}%',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: kPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: b.progress,
                minHeight: 7,
                backgroundColor: const Color(0xFFE5ECEF),
                valueColor: const AlwaysStoppedAnimation(kPrimary),
              ),
            ),
          ],
          for (final m in b.milestones) ...[
            for (var i = 0; i < m.tasks.length; i++)
              _taskRow(context, b, p, m, m.tasks[i], i == 0, canEdit),
            if (canEdit)
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 40, top: 6),
                  child: GestureDetector(
                    onTap: () => _addTask(context, b, p, m),
                    behavior: HitTestBehavior.opaque,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        '+ Tambah tugas',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: kPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _taskRow(BuildContext context, Booking b, Partner p, Milestone m, JobTask t,
      bool first, bool canEdit) {
    final (bg, fg) = switch (t.status) {
      TaskStatus.selesai => (_kGreenBg, _kGreen),
      TaskStatus.proses => (_kBlueBg, _kBlue),
      TaskStatus.belum => (_kNeutralBg, const Color(0xFF53697B)),
    };
    final icon = switch (t.status) {
      TaskStatus.selesai => Icons.check_circle_rounded,
      TaskStatus.proses => Icons.schedule_rounded,
      TaskStatus.belum => Icons.event_outlined,
    };
    final iconColor = switch (t.status) {
      TaskStatus.selesai => _kGreen,
      TaskStatus.proses => _kBlue,
      TaskStatus.belum => kMuted,
    };
    final milestoneName = m.title.contains('\u00b7') ? m.title.split('\u00b7').last.trim() : m.title;
    final pill = StatusPill(
      t.status.label,
      bg: bg,
      fg: fg,
      trailing: canEdit ? Icon(Icons.arrow_drop_down_rounded, size: 18, color: fg) : null,
    );
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 32, child: Icon(icon, color: iconColor, size: 24)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (first)
                  Text(
                    milestoneName,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: kInk,
                    ),
                  ),
                if (first) const SizedBox(height: 6),
                Text(t.title, style: const TextStyle(fontSize: 12, color: kMuted)),
                const SizedBox(height: 7),
                Text(
                  '${t.assignee} · Target ${_short(t.due)}',
                  style: const TextStyle(fontSize: 12, color: kMuted),
                ),
                const SizedBox(height: 10),
                if (canEdit)
                  PopupMenuButton<TaskStatus>(
                    onSelected: (s) async {
                      final e = await store.setTaskStatus(t, s);
                      if (e != null && context.mounted) snack(context, e);
                    },
                    itemBuilder: (_) => [
                      for (final s in TaskStatus.values)
                        PopupMenuItem(value: s, child: Text(s.label)),
                    ],
                    child: pill,
                  )
                else
                  Align(alignment: Alignment.centerLeft, child: pill),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _reports(BuildContext context, Booking b, Partner p) {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Laporan & bukti foto', style: kDisplay(17)),
          if (b.reports.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                asPartner
                    ? 'Belum ada laporan. Gunakan "Lapor progres" saat pekerjaan berjalan.'
                    : 'Belum ada laporan dari mitra.',
                style: const TextStyle(color: kMuted, height: 1.4),
              ),
            ),
          for (var k = 0; k < b.reports.length; k++) ...[
            if (k > 0) const Divider(height: 28, color: kBorder),
            if (k == 0) const SizedBox(height: 14),
            _reportItem(context, b, p, b.reports[b.reports.length - 1 - k]),
          ],
        ],
      ),
    );
  }

  Widget _reportItem(BuildContext context, Booking b, Partner p, ProgressReport r) {
    final photos = r.photos;
    final shown = photos.length > 3 ? 3 : photos.length;
    final extra = photos.length - 3;
    final caption = r.note.isEmpty ? 'Bukti pekerjaan' : r.note.split('\n').first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            StatusPill(r.isFinal ? 'Bukti selesai' : 'Progres', bg: _kGreenBg, fg: _kGreen),
            const Spacer(),
            Text(_timeDot(r.time), style: const TextStyle(fontSize: 12, color: kMuted)),
          ],
        ),
        if (r.note.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(r.note, style: const TextStyle(fontSize: 14, height: 1.45, color: kMuted)),
        ],
        if (photos.isNotEmpty) ...[
          const SizedBox(height: 14),
          SizedBox(
            height: 119,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: shown,
              separatorBuilder: (_, __) => const SizedBox(width: 11),
              itemBuilder: (_, i) => GestureDetector(
                onTap: () => openPhotoViewer(
                  context,
                  photos,
                  i,
                  caption: caption,
                  subcaption: '${p.name} · ${_timeDot(r.time).replaceFirst(' · ', ', ')}',
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    width: 119,
                    height: 119,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.memory(photos[i], fit: BoxFit.cover),
                        if (i == 2 && extra > 0) ...[
                          Container(color: const Color(0x73081C2E)),
                          Center(
                            child: Text('+$extra',
                                style: kDisplay(24, color: Colors.white)),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Text(
          '${p.name} · ${r.isFinal ? 'Bukti penyelesaian' : 'Laporan lapangan'}',
          style: const TextStyle(fontSize: 12, color: kMuted),
        ),
      ],
    );
  }

  Widget _revisions(BuildContext context, Booking b, Partner p) {
    final open = b.status != BookingStatus.selesai &&
        b.status != BookingStatus.ditolak &&
        b.status != BookingStatus.dibatalkan;
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Revisi kesepakatan', style: kDisplay(17))),
              if (open)
                Material(
                  color: const Color(0xFFE3F3ED),
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _addRevision(context, b),
                    child: const SizedBox(
                      width: 44,
                      height: 44,
                      child: Icon(Icons.add_rounded, color: kPrimary),
                    ),
                  ),
                ),
            ],
          ),
          for (final r in b.revisions.reversed) _revisionItem(r, b, p),
        ],
      ),
    );
  }

  Widget _revisionItem(String raw, Booking b, Partner p) {
    final i = raw.indexOf(': ');
    var head = i < 0 ? '' : raw.substring(0, i);
    final body = i < 0 ? raw : raw.substring(i + 2);
    head = head
        .replaceAll('Pelanggan', b.customerName)
        .replaceAll('Mitra', p.name);
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (head.isNotEmpty)
            Text(
              head,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: kPrimary,
              ),
            ),
          const SizedBox(height: 4),
          Text(body, style: const TextStyle(fontSize: 14, height: 1.45, color: kMuted)),
        ],
      ),
    );
  }

  Widget _reviewCard(Booking b) {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Ulasan pelanggan', style: kDisplay(17)),
          const SizedBox(height: 12),
          if (b.rating == null)
            const Text(
              'Ulasan dapat diberikan setelah pekerjaan selesai dan dikonfirmasi pelanggan.',
              style: TextStyle(fontSize: 14, height: 1.45, color: kMuted),
            )
          else ...[
            Row(
              children: [
                for (var i = 1; i <= 5; i++)
                  Icon(
                    i <= b.rating! ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: kAccent,
                    size: 24,
                  ),
              ],
            ),
            if (b.review != null) ...[
              const SizedBox(height: 8),
              Text(b.review!,
                  style: const TextStyle(fontSize: 14, height: 1.45, color: kMuted)),
            ],
          ],
        ],
      ),
    );
  }

  // ---------- Bilah aksi bawah ----------

  Widget _btn(String label, VoidCallback onTap,
      {required Color bg, Color fg = kInk, Color? border, int flex = 1}) {
    return Expanded(
      flex: flex,
      child: SizedBox(
        height: 52,
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: bg,
            foregroundColor: fg,
            elevation: 0,
            side: border == null ? null : BorderSide(color: border),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          onPressed: onTap,
          child: Text(label),
        ),
      ),
    );
  }

  Widget? _actionBar(BuildContext context, Booking b) {
    final List<Widget> items;
    if (asPartner) {
      switch (b.status) {
        case BookingStatus.diajukan:
          items = [
            _btn('Tolak', () => _reject(context, b),
                bg: Colors.white, border: kBorder, flex: 2),
            _btn('Terima', () async {
              final e = await store.accept(b.id);
              if (e != null && context.mounted) snack(context, e);
            }, bg: kAccent, flex: 4),
          ];
        case BookingStatus.dikonfirmasi:
          items = [
            _btn('Mulai pekerjaan', () async {
              final e = await store.start(b.id);
              if (e != null && context.mounted) snack(context, e);
            }, bg: kAccent),
          ];
        case BookingStatus.berjalan:
          items = [
            _btn('Lapor progres', () => _report(context, b), bg: _kMint),
            _btn('Selesaikan', () => _finish(context, b), bg: kAccent),
          ];
        case BookingStatus.selesai:
        case BookingStatus.ditolak:
        case BookingStatus.dibatalkan:
          items = [
            _btn('Kembali ke pekerjaan', () => Navigator.of(context).pop(), bg: kAccent),
          ];
        default:
          return null;
      }
    } else {
      switch (b.status) {
        case BookingStatus.diajukan:
        case BookingStatus.dikonfirmasi:
          items = [
            _btn('Batalkan pesanan', () => _cancel(context, b),
                bg: Colors.white, border: kBorder),
          ];
        case BookingStatus.berjalan:
          items = [_btn('Lihat laporan pekerjaan', _toReports, bg: _kMint)];
        case BookingStatus.menungguKonfirmasi:
          items = [
            _btn('Lihat bukti', _toReports, bg: _kMint),
            _btn('Konfirmasi selesai', () => _review(context, b), bg: kAccent),
          ];
        case BookingStatus.selesai:
        case BookingStatus.ditolak:
        case BookingStatus.dibatalkan:
          items = [
            _btn('Kembali ke pesanan', () => Navigator.of(context).pop(), bg: kAccent),
          ];
      }
    }
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: kBorder)),
        boxShadow: [
          BoxShadow(color: Color(0x0F081C2E), blurRadius: 8, offset: Offset(0, -4)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const SizedBox(width: 12),
                items[i],
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ---------- Aksi & dialog ----------

  Future<void> _report(BuildContext context, Booking b) async {
    final r = await showReportSheet(
      context,
      title: 'Lapor progres',
      subtitle: 'Bagikan perkembangan pekerjaan hari ini.',
      noteLabel: 'Catatan pekerjaan',
      hint: 'Apa yang sudah dikerjakan hari ini?',
      requirePhoto: false,
      footnote: 'Foto membantu pelanggan memahami progres.',
    );
    if (r == null || !context.mounted) return;
    snack(context, 'Mengirim laporan\u2026');
    final e = await store.addReport(b.id, r.note, r.photos);
    if (!context.mounted) return;
    snack(context, e ?? 'Laporan terkirim.', icon: e == null ? Icons.check_rounded : null);
  }

  Future<void> _finish(BuildContext context, Booking b) async {
    final pending = store.pendingTasks(b.id);
    if (pending > 0) {
      snack(context, 'Masih ada $pending tugas yang belum selesai.');
      return;
    }
    final r = await showReportSheet(
      context,
      title: 'Bukti penyelesaian',
      subtitle: 'Lampirkan foto hasil pekerjaan untuk pelanggan.',
      noteLabel: 'Ringkasan hasil',
      hint: 'Ringkasan hasil pekerjaan',
      requirePhoto: true,
      footnote: 'Foto bukti wajib sebelum pekerjaan ditandai selesai.',
    );
    if (r == null || !context.mounted) return;
    final ok = await showConfirmDialog(
      context,
      icon: Icons.check_rounded,
      title: 'Selesaikan pekerjaan?',
      message:
          'Bukti foto akan dikirim. ${b.customerName} diminta memeriksa hasil dan mengonfirmasi selesai.',
      primary: 'Selesaikan pekerjaan',
      primaryReturns: true,
      secondary: 'Periksa bukti lagi',
      danger: false,
    );
    if (ok != true) return;
    snack(context, 'Mengirim bukti penyelesaian\u2026');
    final e = await store.markDone(b.id, r.note, r.photos);
    if (!context.mounted) return;
    snack(context, e ?? 'Bukti terkirim. Menunggu konfirmasi pelanggan.',
        icon: e == null ? Icons.check_rounded : null);
  }

  Future<void> _reject(BuildContext context, Booking b) => confirmRejectBooking(context, b);

  Future<void> _cancel(BuildContext context, Booking b) async {
    final ok = await showConfirmDialog(
      context,
      icon: Icons.work_outline_rounded,
      title: 'Batalkan pesanan?',
      message: 'Pesanan akan dibatalkan dan mitra tidak perlu menyiapkan jadwal ini.',
      primary: 'Kembali ke pesanan',
      primaryReturns: false,
      secondary: 'Ya, batalkan',
      danger: true,
    );
    if (ok != true) return;
    final e = await store.cancel(b.id);
    if (e != null && context.mounted) snack(context, e);
  }

  Future<void> _addRevision(BuildContext context, Booking b) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => _DialogShell(
        align: CrossAxisAlignment.start,
        children: [
          _DialogHeader('Tambah revisi', onClose: () => Navigator.pop(ctx, false)),
          const SizedBox(height: 18),
          const Text('Apa yang disepakati?',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: kInk)),
          const SizedBox(height: 8),
          _FieldBox(
            controller: ctrl,
            hint: 'Mis. jadwal mundur 1 hari, harga disesuaikan\u2026',
            lines: 4,
          ),
          const SizedBox(height: 16),
          const Text('Tanggal kesepakatan',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: kInk)),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: kBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              '${DateTime.now().day} ${bulanPanjang[DateTime.now().month - 1]} ${DateTime.now().year}',
              style: const TextStyle(fontSize: 13.5, color: kInk),
            ),
          ),
          const SizedBox(height: 10),
          const Text('Perubahan dicatat untuk kedua pihak.',
              style: TextStyle(fontSize: 12, color: kMuted)),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: kAccent,
                foregroundColor: kInk,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Simpan revisi'),
            ),
          ),
        ],
      ),
    );
    final text = ctrl.text.trim();
    ctrl.dispose();
    if (ok == true && text.isNotEmpty) {
      final e = await store.addRevision(b.id, asPartner ? 'Mitra' : 'Pelanggan', text);
      if (e != null && context.mounted) snack(context, e);
    }
  }

  Future<void> _addTask(BuildContext context, Booking b, Partner p, Milestone m) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => _DialogShell(
        align: CrossAxisAlignment.start,
        children: [
          _DialogHeader('Tambah tugas', onClose: () => Navigator.pop(ctx, false)),
          const SizedBox(height: 18),
          const Text('Nama tugas',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: kInk)),
          const SizedBox(height: 8),
          _FieldBox(controller: ctrl, hint: 'Mis. Pengecatan lapisan akhir', lines: 3),
          const SizedBox(height: 16),
          const Text('Penanggung jawab',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: kInk)),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(color: kBg, borderRadius: BorderRadius.circular(14)),
            child: Text(p.name, style: const TextStyle(fontSize: 13.5, color: kInk)),
          ),
          const SizedBox(height: 10),
          Text('Target \u00b7 ${fmtDate(b.end)}',
              style: const TextStyle(fontSize: 12, color: kMuted)),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: kAccent,
                foregroundColor: kInk,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Simpan tugas'),
            ),
          ),
        ],
      ),
    );
    final text = ctrl.text.trim();
    ctrl.dispose();
    if (ok == true && text.isNotEmpty) {
      final e = await store.addTask(m, text, p.name, b.end);
      if (e != null && context.mounted) snack(context, e);
    }
  }

  static const _ratingLabels = ['Kurang puas', 'Cukup', 'Baik', 'Puas', 'Sangat puas'];

  Future<void> _review(BuildContext context, Booking b) async {
    var stars = 5;
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => _DialogShell(
          children: [
            const _DialogIcon(Icons.verified_user_outlined),
            const SizedBox(height: 16),
            Text('Konfirmasi selesai', textAlign: TextAlign.center, style: kDisplay(20)),
            const SizedBox(height: 8),
            const Text(
              'Sudah sesuai kesepakatan?\nKonfirmasi dan beri ulasan untuk mitramu.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.5, height: 1.45, color: kMuted),
            ),
            const SizedBox(height: 18),
            const Text('Bagaimana hasil pekerjaannya?',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: kInk)),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 1; i <= 5; i++)
                  GestureDetector(
                    onTap: () => setS(() => stars = i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Icon(
                        i <= stars ? Icons.star_rounded : Icons.star_outline_rounded,
                        color: kAccent,
                        size: 34,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              _ratingLabels[stars - 1],
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: kPrimary,
              ),
            ),
            const SizedBox(height: 14),
            _FieldBox(controller: ctrl, hint: 'Tambahkan komentar (opsional)', lines: 3),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: kAccent,
                  foregroundColor: kInk,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Konfirmasi & kirim ulasan'),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Nanti dulu',
                  style: TextStyle(color: kMuted, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      ),
    );
    final text = ctrl.text.trim();
    ctrl.dispose();
    if (ok != true) return;
    final e = await store.confirmDone(b.id, stars, text);
    if (e != null && context.mounted) snack(context, e);
  }
}

/// Dialog konfirmasi. Mengembalikan true bila aksi utama yang dimaksud dipilih.
/// [primaryReturns]=true: tombol amber = lanjutkan; false: tombol amber = batal/kembali
/// dan tombol kedua (merah) = lanjutkan.
Future<bool?> showConfirmDialog(
  BuildContext context, {
  required IconData icon,
  required String title,
  required String message,
  required String primary,
  required bool primaryReturns,
  required String secondary,
  required bool danger,
}) {
  return showDialog<bool>(
    context: context,
    builder: (ctx) => _DialogShell(
      children: [
        _DialogIcon(icon),
        const SizedBox(height: 16),
        Text(title, textAlign: TextAlign.center, style: kDisplay(20)),
        const SizedBox(height: 8),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13.5, height: 1.45, color: kMuted),
        ),
        const SizedBox(height: 22),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: kAccent,
              foregroundColor: kInk,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            onPressed: () => Navigator.pop(ctx, primaryReturns),
            child: Text(primary),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: danger ? _kRed : kInk,
              side: BorderSide(color: danger ? const Color(0xFFE5A9AB) : kBorder),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            onPressed: () => Navigator.pop(ctx, !primaryReturns),
            child: Text(secondary),
          ),
        ),
      ],
    ),
  );
}

Future<void> confirmRejectBooking(BuildContext context, Booking b) async {
  final ok = await showConfirmDialog(
    context,
    icon: Icons.chat_bubble_outline_rounded,
    title: 'Tolak permintaan?',
    message: 'Pelanggan akan diberi tahu bahwa kamu belum bisa menerima pekerjaan ini.',
    primary: 'Periksa lagi',
    primaryReturns: false,
    secondary: 'Tolak permintaan',
    danger: true,
  );
  if (ok != true) return;
  final e = await store.reject(b.id);
  if (e != null && context.mounted) snack(context, e);
}

// ---------- Komponen dialog ----------

class _DialogShell extends StatelessWidget {
  const _DialogShell({required this.children, this.align = CrossAxisAlignment.center});
  final List<Widget> children;
  final CrossAxisAlignment align;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          22,
          24,
          22,
          18 + MediaQuery.of(context).viewInsets.bottom * 0,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: align,
          children: children,
        ),
      ),
    );
  }
}

class _DialogIcon extends StatelessWidget {
  const _DialogIcon(this.icon);
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(color: _kMint, borderRadius: BorderRadius.circular(16)),
      child: Icon(icon, color: kPrimary, size: 26),
    );
  }
}

class _DialogHeader extends StatelessWidget {
  const _DialogHeader(this.title, {required this.onClose});
  final String title;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(title, style: kDisplay(20))),
        IconButton(
          onPressed: onClose,
          icon: const Icon(Icons.close_rounded, color: kInk),
          tooltip: 'Tutup',
        ),
      ],
    );
  }
}

class _FieldBox extends StatelessWidget {
  const _FieldBox({required this.controller, required this.hint, this.lines = 3});
  final TextEditingController controller;
  final String hint;
  final int lines;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      minLines: lines,
      maxLines: lines + 2,
      style: const TextStyle(fontSize: 13.5, height: 1.4, color: kInk),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 13.5, color: kMuted),
        filled: true,
        fillColor: kBg,
        contentPadding: const EdgeInsets.all(14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: kPrimary, width: 1.2),
        ),
      ),
    );
  }
}
