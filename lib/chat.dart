import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'media.dart';
import 'models.dart';
import 'store.dart';
import 'ui.dart';

const _kTealSoft = Color(0xFFE4F4EE);
const _kNeutralSoft = Color(0xFFEDF1F5);
const _kGreen = Color(0xFF1D714C);

String _hhmm(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

String _dayLabel(DateTime d) {
  final today = dateOnly(DateTime.now());
  if (d == today) return 'Hari ini';
  if (d == DateTime(today.year, today.month, today.day - 1)) return 'Kemarin';
  return fmtDate(d);
}

bool _isActiveStatus(BookingStatus s) =>
    s == BookingStatus.diajukan ||
    s == BookingStatus.dikonfirmasi ||
    s == BookingStatus.berjalan ||
    s == BookingStatus.menungguKonfirmasi;

/// Daftar percakapan (tab "Chat") untuk pelanggan maupun mitra.
class ChatInbox extends StatefulWidget {
  const ChatInbox({super.key, required this.asPartner, this.bookingBuilder});
  final bool asPartner;
  final Widget Function(String partnerId)? bookingBuilder;

  @override
  State<ChatInbox> createState() => _ChatInboxState();
}

class _ChatInboxState extends State<ChatInbox> {
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) setState(() => _loading = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final asPartner = widget.asPartner;
    return Column(
      children: [
        Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [kDeep, kPrimary],
              stops: [0, 0.725],
            ),
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
          ),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Chat', style: kDisplay(28, color: Colors.white)),
                  const SizedBox(height: 10),
                  Text(
                    asPartner
                        ? 'Pertanyaan dari calon pelanggan'
                        : 'Tanya mitra dulu sebelum memesan',
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: ListenableBuilder(
            listenable: store,
            builder: (context, _) {
              final list = store.threadsFor(asPartner);
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: [
                  if (_loading)
                    const _InboxSkeleton()
                  else if (list.isEmpty)
                    _emptyState(asPartner)
                  else ...[
                    for (final t in list) _threadTile(context, t),
                    if (!asPartner) _infoCard(),
                  ],
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _emptyState(bool asPartner) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: _kTealSoft,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(Icons.chat_bubble_outline_rounded, color: kPrimary, size: 30),
          ),
          const SizedBox(height: 16),
          Text('Belum ada percakapan', style: kDisplay(18)),
          const SizedBox(height: 6),
          Text(
            asPartner
                ? 'Pesan dari calon pelanggan akan muncul di sini.'
                : 'Buka profil mitra lalu ketuk ikon chat untuk bertanya sebelum memesan.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13.5, height: 1.45, color: kMuted),
          ),
        ],
      ),
    );
  }

  Widget _infoCard() {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
      decoration: BoxDecoration(
        color: _kTealSoft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, color: kPrimary),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Percakapan tetap tersimpan setelah kamu memesan.',
              style: TextStyle(fontSize: 14, height: 1.45, color: kPrimary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _threadTile(BuildContext context, ChatThread t) {
    final asPartner = widget.asPartner;
    final p = store.partner(t.partnerId);
    final last = t.last!;
    final unread = asPartner ? t.partnerUnread : t.customerUnread;
    final mine = asPartner ? !last.fromCustomer : last.fromCustomer;
    final preview = last.text.isNotEmpty ? last.text : 'Mengirim foto';
    final name = asPartner ? t.customerName : p.name;
    final isUnread = unread > 0;
    final r = BorderRadius.circular(20);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        borderRadius: r,
        child: InkWell(
          borderRadius: r,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => ChatPage(
              thread: t,
              asPartner: asPartner,
              bookingBuilder: widget.bookingBuilder,
            ),
          )),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: r,
              border: Border.all(color: isUnread ? _kTealSoft : kBorder),
            ),
            padding: const EdgeInsets.all(15),
            child: SizedBox(
              height: 72,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  asPartner
                      ? Container(
                          width: 52,
                          height: 52,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: kSoftFill,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            name.isEmpty ? '?' : name[0].toUpperCase(),
                            style: kDisplay(20, color: kPrimary),
                          ),
                        )
                      : CategoryAvatar(p.category, size: 52),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: kDisplay(
                                  16,
                                  weight: isUnread ? FontWeight.w600 : FontWeight.w400,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              dateOnly(last.time) == dateOnly(DateTime.now())
                                  ? _hhmm(last.time)
                                  : _short(last.time),
                              style: const TextStyle(fontSize: 12, color: kMuted),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Text(
                                '${mine ? 'Kamu: ' : ''}$preview',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  height: 1.4,
                                  color: isUnread ? kInk : kMuted,
                                  fontWeight: isUnread ? FontWeight.w600 : FontWeight.w400,
                                ),
                              ),
                            ),
                            if (isUnread) ...[
                              const SizedBox(width: 8),
                              Container(
                                width: 24,
                                height: 24,
                                alignment: Alignment.center,
                                decoration: const BoxDecoration(
                                  color: kPrimary,
                                  shape: BoxShape.circle,
                                ),
                                child: Text(
                                  '$unread',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _short(DateTime d) => '${d.day} ${bulanSingkat[d.month - 1]}';
}

class _InboxSkeleton extends StatefulWidget {
  const _InboxSkeleton();

  @override
  State<_InboxSkeleton> createState() => _InboxSkeletonState();
}

class _InboxSkeletonState extends State<_InboxSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _bar(double w, double h) => Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          color: _kNeutralSoft,
          borderRadius: BorderRadius.circular(8),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.45, end: 1).animate(_c),
      child: Column(
        children: [
          for (var i = 0; i < 3; i++)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(15),
              height: 104,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: kBorder),
              ),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: _kNeutralSoft,
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _bar(140, 14),
                        const SizedBox(height: 12),
                        _bar(double.infinity, 12),
                      ],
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

/// Halaman percakapan pelanggan <-> mitra (teks + foto).
class ChatPage extends StatefulWidget {
  const ChatPage({
    super.key,
    required this.thread,
    required this.asPartner,
    this.bookingBuilder,
  });

  final ChatThread thread;
  final bool asPartner;

  /// Bila diisi (sisi pelanggan), tampil tombol "Pesan sekarang".
  final Widget Function(String partnerId)? bookingBuilder;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _ctrl = TextEditingController();
  final List<Uint8List> _pending = [];

  static const _customerQuick = [
    'Apakah tersedia di tanggal \u2026?',
    'Berapa estimasi biayanya?',
    'Boleh survei lokasi dulu?',
    'Pernah mengerjakan yang serupa?',
  ];
  static const _partnerQuick = [
    'Siap, tanggal itu masih kosong.',
    'Estimasi biayanya sekitar Rp\u2026',
    'Boleh kirim foto kondisinya?',
    'Silakan ajukan pesanan lewat aplikasi ya.',
  ];

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _insertQuick(String text) {
    _ctrl.text = text;
    _ctrl.selection = TextSelection.collapsed(offset: text.length);
    setState(() {});
  }

  void _send() {
    final text = _ctrl.text.trim();
    if (text.isEmpty && _pending.isEmpty) return;
    final photos = List<Uint8List>.of(_pending);
    _ctrl.clear();
    setState(() => _pending.clear());
    store
        .sendMessage(
          widget.thread,
          fromCustomer: !widget.asPartner,
          text: text,
          photos: photos,
        )
        .then((err) {
      if (err != null && mounted) snack(context, err);
    });
  }

  Future<void> _attach() async {
    final p = await pickPhotos(context);
    if (p.isEmpty) return;
    setState(() {
      _pending.addAll(p);
      if (_pending.length > 4) _pending.removeRange(4, _pending.length);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.thread;
    final p = store.partner(t.partnerId);
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final unread = widget.asPartner ? t.partnerUnread : t.customerUnread;
        if (unread > 0) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) store.markRead(t, widget.asPartner);
          });
        }
        return Scaffold(
          backgroundColor: kBg,
          body: Column(
            children: [
              _topBar(context, t, p),
              if (!widget.asPartner && widget.bookingBuilder != null)
                _bookStrip(context, t, p),
              Expanded(child: _messages(context, t)),
              _quickReplies(),
              if (_pending.isNotEmpty)
                Container(
                  width: double.infinity,
                  color: Colors.white,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  alignment: Alignment.centerLeft,
                  child: PhotoThumbs(
                    photos: _pending,
                    size: 64,
                    onRemove: (i) => setState(() => _pending.removeAt(i)),
                  ),
                ),
              _inputBar(),
            ],
          ),
        );
      },
    );
  }

  Widget _topBar(BuildContext context, ChatThread t, Partner p) {
    final free =
        store.slotStatus(p.id, dateOnly(DateTime.now())) == SlotStatus.tersedia;
    return Container(
      color: Colors.white,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => Navigator.of(context).pop(),
                child: const SizedBox(
                  width: 48,
                  height: 48,
                  child: Icon(Icons.arrow_back_ios_new_rounded, color: kInk, size: 20),
                ),
              ),
              const SizedBox(width: 8),
              widget.asPartner
                  ? Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: kSoftFill,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        t.customerName.isEmpty ? '?' : t.customerName[0].toUpperCase(),
                        style: kDisplay(17, color: kPrimary),
                      ),
                    )
                  : CategoryAvatar(p.category, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.asPartner ? t.customerName : p.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: kDisplay(16),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.asPartner
                          ? 'Calon pelanggan'
                          : (free ? 'Tersedia hari ini' : 'Sibuk hari ini'),
                      style: TextStyle(
                        fontSize: 12,
                        color: widget.asPartner ? kMuted : (free ? _kGreen : kMuted),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bookStrip(BuildContext context, ChatThread t, Partner p) {
    final hasActive = store.bookings.any((b) =>
        b.partnerId == p.id &&
        b.customerId == t.customerId &&
        _isActiveStatus(b.status));
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Column(
        children: [
          const Divider(height: 1, color: kBorder),
          const SizedBox(height: 12),
          const Row(
            children: [
              Icon(Icons.info_outline_rounded, color: kPrimary),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Tanya dulu, kalau cocok baru pesan.',
                  style: TextStyle(fontSize: 14, color: kInk),
                ),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  hasActive ? 'Ada pesanan aktif' : 'Belum ada pesanan',
                  style: const TextStyle(fontSize: 12, color: kMuted),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => widget.bookingBuilder!(p.id),
                )),
                child: const Text(
                  'Pesan sekarang',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: kPrimary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _messages(BuildContext context, ChatThread t) {
    if (t.messages.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: _kTealSoft,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(Icons.forum_outlined, size: 30, color: kPrimary),
              ),
              const SizedBox(height: 14),
              Text(
                widget.asPartner ? 'Belum ada pesan' : 'Mulai percakapan',
                style: kDisplay(18),
              ),
              const SizedBox(height: 6),
              Text(
                widget.asPartner
                    ? 'Pesan dari pelanggan akan muncul di sini.'
                    : 'Tanyakan ketersediaan, estimasi biaya, atau detail pekerjaan sebelum memesan.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13.5, height: 1.45, color: kMuted),
              ),
            ],
          ),
        ),
      );
    }
    final items = <Object>[];
    DateTime? lastDay;
    for (final m in t.messages) {
      final d = dateOnly(m.time);
      if (lastDay == null || d != lastDay) {
        items.add(d);
        lastDay = d;
      }
      items.add(m);
    }
    final rev = items.reversed.toList();
    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.all(16),
      itemCount: rev.length,
      itemBuilder: (context, i) {
        final it = rev[i];
        if (it is DateTime) return _dayChip(it);
        return _bubble(context, it as ChatMessage);
      },
    );
  }

  Widget _dayChip(DateTime d) => Center(
        child: Container(
          height: 32,
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _kNeutralSoft,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(
            _dayLabel(d),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF53697B),
            ),
          ),
        ),
      );

  Widget _bubble(BuildContext context, ChatMessage m) {
    if (!m.failed) return _bubbleBody(context, m);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        _bubbleBody(context, m, bottom: 8),
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            decoration: BoxDecoration(
              color: const Color(0xFFFCE8E8),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Pesan gagal terkirim.',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFB93F43),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => store.retryMessage(widget.thread, m).then((err) {
                    if (err != null && mounted) snack(context, err);
                  }),
                  child: const Text(
                    'Coba lagi',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: kPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _bubbleBody(BuildContext context, ChatMessage m, {double bottom = 16}) {
    final mine = widget.asPartner ? !m.fromCustomer : m.fromCustomer;
    final fg = mine ? Colors.white : kInk;
    final maxW = (MediaQuery.of(context).size.width * 0.8).clamp(0.0, 298.0);
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxW),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: mine ? kPrimary : Colors.white,
              border: mine ? null : Border.all(color: kBorder),
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(20),
                topRight: const Radius.circular(20),
                bottomLeft: Radius.circular(mine ? 20 : 4),
                bottomRight: Radius.circular(mine ? 4 : 20),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (m.photos.isNotEmpty)
                  Padding(
                    padding: EdgeInsets.only(bottom: m.text.isEmpty ? 6 : 8),
                    child: Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        for (var i = 0; i < m.photos.length; i++)
                          GestureDetector(
                            onTap: () => openPhotoViewer(context, m.photos, i),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.memory(
                                m.photos[i],
                                width: 130,
                                height: 130,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                if (m.text.isNotEmpty)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      m.text,
                      style: TextStyle(fontSize: 14, height: 20 / 14, color: fg),
                    ),
                  ),
                const SizedBox(height: 8),
                Text(
                  m.sending ? 'Mengirim\u2026' : _hhmm(m.time),
                  style: TextStyle(
                    fontSize: 10,
                    height: 14 / 10,
                    color: mine ? Colors.white : kMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _quickReplies() {
    final list = widget.asPartner ? _partnerQuick : _customerQuick;
    return Container(
      color: kBg,
      height: 64,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        itemCount: list.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) => Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          child: InkWell(
            borderRadius: BorderRadius.circular(24),
            onTap: () => _insertQuick(list[i]),
            child: Ink(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: kBorder),
              ),
              child: Center(
                child: Text(
                  list[i],
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: kPrimary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _inputBar() {
    final canSend = _ctrl.text.trim().isNotEmpty || _pending.isNotEmpty;
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: kBorder)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Material(
                color: _kNeutralSoft,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: _pending.length >= 4 ? null : _attach,
                  child: const SizedBox(
                    width: 48,
                    height: 48,
                    child: Icon(Icons.image_outlined, color: kPrimary),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  constraints: const BoxConstraints(minHeight: 52),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: kBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: kBorder),
                  ),
                  alignment: Alignment.center,
                  child: TextField(
                    controller: _ctrl,
                    minLines: 1,
                    maxLines: 4,
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(fontSize: 14, height: 20 / 14, color: kInk),
                    decoration: const InputDecoration(
                      hintText: 'Tulis pesan\u2026',
                      hintStyle: TextStyle(fontSize: 14, color: kMuted),
                      filled: false,
                      isCollapsed: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 14),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: canSend ? kPrimary : _kNeutralSoft,
                borderRadius: BorderRadius.circular(24),
                child: InkWell(
                  borderRadius: BorderRadius.circular(24),
                  onTap: canSend ? _send : null,
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Icon(
                      Icons.send_rounded,
                      size: 22,
                      color: canSend ? Colors.white : kMuted,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
