import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'chat.dart';
import 'location.dart';
import 'models.dart';
import 'order_detail.dart';
import 'session.dart';
import 'photos.dart';
import 'shared.dart';
import 'store.dart';
import 'ui.dart';

/// Meminta CustomerShell pindah tab (0 = Beranda, 1 = Pesanan, 2 = Chat).
final ValueNotifier<int?> customerTabRequest = ValueNotifier<int?>(null);

class CustomerShell extends StatefulWidget {
  const CustomerShell({super.key});

  @override
  State<CustomerShell> createState() => _CustomerShellState();
}

class _CustomerShellState extends State<CustomerShell> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    customerTabRequest.addListener(_onTabRequest);
  }

  @override
  void dispose() {
    customerTabRequest.removeListener(_onTabRequest);
    super.dispose();
  }

  void _onTabRequest() {
    final t = customerTabRequest.value;
    if (t == null) return;
    customerTabRequest.value = null;
    if (mounted) setState(() => _tab = t);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: switch (_tab) {
        0 => const _BrowseTab(),
        1 => const _OrdersTab(),
        _ => ChatInbox(
            asPartner: false,
            bookingBuilder: (id) => BookingPage(partnerId: id),
          ),
      },
      bottomNavigationBar: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final active = store.bookings
              .where((b) =>
                  b.customerId == store.userId &&
                  (b.status == BookingStatus.diajukan ||
                      b.status == BookingStatus.dikonfirmasi ||
                      b.status == BookingStatus.berjalan ||
                      b.status == BookingStatus.menungguKonfirmasi))
              .length;
          return FloatNav(
            index: _tab,
            onChanged: (i) => setState(() => _tab = i),
            items: [
              const NavItem(Icons.home_outlined, Icons.home_rounded, 'Beranda'),
              NavItem(
                Icons.receipt_long_outlined,
                Icons.receipt_long,
                'Pesanan',
                badge: active,
              ),
              NavItem(
                Icons.chat_bubble_outline,
                Icons.chat_bubble,
                'Chat',
                badge: store.unreadFor(false),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ---------- Beranda ----------

class _Promo {
  const _Promo(this.title, this.subtitle, this.category, this.photo);
  final String title;
  final String subtitle;
  final ServiceCategory category;
  final int photo;
}

const _promos = [
  _Promo('Rumah rapi,\nhati pun tenang.', 'Temukan tenaga bangunan andalan',
      ServiceCategory.bangunan, 13930482),
  _Promo('Pindahan ringan,\ntanpa kerepotan.', 'Andalkan mitra angkut di dekatmu',
      ServiceCategory.angkut, 16392127),
  _Promo('Panen lancar,\npekerjaan kelar.', 'Temukan tenaga tani berpengalaman',
      ServiceCategory.pertanian, 35544010),
];

const _kGreenBg = Color(0xFFE1F4E9);
const _kGreenFg = Color(0xFF1D714C);

class _BrowseTab extends StatefulWidget {
  const _BrowseTab();

  @override
  State<_BrowseTab> createState() => _BrowseTabState();
}

class _BrowseTabState extends State<_BrowseTab> {
  String _query = '';
  ServiceCategory? _category;
  bool _onlyAvailable = false;
  bool _loading = true;
  int _promoIndex = 0;
  final _searchCtrl = TextEditingController();
  final _promoCtrl = PageController(viewportFraction: 0.92);

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) setState(() => _loading = false);
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _promoCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickLocation() async {
    final r = await Navigator.of(context).push<PickedLocation>(MaterialPageRoute(
      builder: (_) => LocationPickerPage(initial: store.myLocation),
    ));
    if (r != null) store.setMyLocation(r);
  }

  void _resetFilters() {
    _searchCtrl.clear();
    setState(() {
      _query = '';
      _category = null;
      _onlyAvailable = false;
    });
  }

  String _shortAddress(PickedLocation? l) {
    if (l == null) return 'Atur lokasimu';
    return l.address.split(',').take(2).map((e) => e.trim()).join(', ');
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final today = dateOnly(DateTime.now());
        final list = store.partners.where((p) {
          if (_category != null && p.category != _category) return false;
          final hay = '${p.name} ${p.skills} ${p.category.label}'.toLowerCase();
          if (_query.isNotEmpty && !hay.contains(_query.toLowerCase())) return false;
          if (_onlyAvailable && store.slotStatus(p.id, today) != SlotStatus.tersedia) {
            return false;
          }
          return true;
        }).toList();
        if (store.myLocation != null) {
          list.sort((a, b) => store.distanceTo(a)!.compareTo(store.distanceTo(b)!));
        }
        final title = _category?.label ??
            (store.myLocation == null ? 'Mitra tersedia' : 'Mitra terdekat');

        return ListView(
          padding: EdgeInsets.zero,
          children: [
            _header(context),
            const SizedBox(height: 16),
            _promoCarousel(),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (int k = 0; k < _promos.length; k++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: k == _promoIndex ? 22 : 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: k == _promoIndex ? kPrimary : kBorder,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            _categories(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(title, style: kDisplay(20))),
                      _availChip(),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_loading)
                    const _SkeletonCard()
                  else if (list.isEmpty)
                    _emptyCard()
                  else
                    for (final p in list) _PartnerCard(partner: p, today: today),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _availChip() {
    return GestureDetector(
      onTap: () => setState(() => _onlyAvailable = !_onlyAvailable),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: _onlyAvailable ? _kGreenFg : _kGreenBg,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_onlyAvailable) ...[
              const Icon(Icons.check_rounded, size: 14, color: Colors.white),
              const SizedBox(width: 4),
            ],
            Text(
              'Tersedia hari ini',
              style: TextStyle(
                color: _onlyAvailable ? Colors.white : _kGreenFg,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyCard() {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
      child: Column(
        children: [
          const Icon(Icons.search_rounded, size: 30, color: kMuted),
          const SizedBox(height: 12),
          Text('Tidak ada mitra yang cocok.', style: kDisplay(15)),
          const SizedBox(height: 4),
          const Text(
            'Coba kategori lain atau ubah lokasi.',
            textAlign: TextAlign.center,
            style: TextStyle(color: kMuted, fontSize: 13),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: kSoftFill,
                foregroundColor: kPrimary,
                elevation: 0,
              ),
              onPressed: _resetFilters,
              child: const Text('Ubah pencarian'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context) {
    final first = store.customerName.split(' ').first;
    return Container(
      decoration: const BoxDecoration(
        gradient: kGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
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
                        Text('Halo, $first', style: kDisplay(30, color: Colors.white)),
                        const SizedBox(height: 4),
                        const Text(
                          'Mau cari jasa apa hari ini?',
                          style: TextStyle(color: Colors.white, fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: () => logout(context),
                    child: CircleAvatar(
                      radius: 24,
                      backgroundColor: kAccent,
                      child: Text(
                        first.isEmpty ? '?' : first[0].toUpperCase(),
                        style: const TextStyle(
                          color: kDeep,
                          fontWeight: FontWeight.w800,
                          fontSize: 20,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              InkWell(
                onTap: _pickLocation,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      const Icon(Icons.location_on_outlined, color: kSage, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _shortAddress(store.myLocation),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search_rounded),
                  hintText: 'Cari jasa atau nama mitra',
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close_rounded, color: kMuted),
                          tooltip: 'Hapus',
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _query = '');
                          },
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _promoCarousel() {
    return SizedBox(
      height: 190,
      child: PageView.builder(
        controller: _promoCtrl,
        itemCount: _promos.length,
        onPageChanged: (i) => setState(() => _promoIndex = i),
        itemBuilder: (context, i) {
          final p = _promos[i];
          void pick() => setState(() => _category = p.category);
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Photo(id: p.photo, fallback: p.category, width: 1000),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x1A081C2E), Color(0x80081C2E)],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 14,
                    top: 14,
                    child: Glass(
                      radius: 14,
                      opacity: 0.28,
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        child: Text(
                          'MITRA PILIHAN',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 14,
                    top: 14,
                    child: Material(
                      color: kAccent,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: pick,
                        child: const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                          child: Text(
                            'Cari mitra',
                            style: TextStyle(
                              color: kDeep,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 12,
                    child: Glass(
                      radius: 22,
                      opacity: 0.22,
                      onTap: pick,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.title,
                              style: kDisplay(20, color: Colors.white, height: 1.15),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${p.subtitle} \u2192',
                              style: const TextStyle(color: Colors.white, fontSize: 12.5),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _categories() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final c in ServiceCategory.values)
            Expanded(
              child: _CategoryBubble(
                category: c,
                selected: _category == c,
                onTap: () => setState(() => _category = _category == c ? null : c),
              ),
            ),
        ],
      ),
    );
  }
}

class _CategoryBubble extends StatelessWidget {
  const _CategoryBubble({
    required this.category,
    required this.selected,
    required this.onTap,
  });

  final ServiceCategory category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 62,
            height: 62,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: selected ? kPrimary : Colors.transparent,
                width: 2,
              ),
            ),
            child: Container(
              decoration: BoxDecoration(
                color: category.tint.withOpacity(0.14),
                borderRadius: BorderRadius.circular(17),
              ),
              child: Icon(category.icon, color: category.tint, size: 26),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            category.label,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.2,
              color: selected ? kPrimary : kInk,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Kerangka kartu saat data masih dimuat.
class _SkeletonCard extends StatefulWidget {
  const _SkeletonCard();

  @override
  State<_SkeletonCard> createState() => _SkeletonCardState();
}

class _SkeletonCardState extends State<_SkeletonCard>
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
          color: const Color(0xFFEDF1F5),
          borderRadius: BorderRadius.circular(8),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.45, end: 1).animate(_c),
      child: AppCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _bar(70, 18),
            const SizedBox(height: 14),
            _bar(double.infinity, 14),
            const SizedBox(height: 10),
            _bar(double.infinity, 14),
            const SizedBox(height: 10),
            _bar(180, 14),
          ],
        ),
      ),
    );
  }
}

class _PartnerCard extends StatelessWidget {
  const _PartnerCard({required this.partner, required this.today});
  final Partner partner;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final free = store.slotStatus(partner.id, today) == SlotStatus.tersedia;
    final dist = store.distanceTo(partner);
    final verified = store.badge(partner.id) == 'Mitra Terpercaya';
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: AppCard(
        padding: EdgeInsets.zero,
        onTap: () {
          store.loadUnavailable(partner.id);
          store.loadReviews(partner.id);
          Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => PartnerDetailPage(partnerId: partner.id),
          ));
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 176,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Photo(
                    id: photoId(partner.category, seedOf(partner.id)),
                    fallback: partner.category,
                    width: 900,
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x00081C2E), Color(0xE6081C2E)],
                        stops: [0.35, 1.0],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 12,
                    top: 12,
                    child: Glass(
                      radius: 14,
                      opacity: 0.22,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: free ? const Color(0xFF34D399) : Colors.white54,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              free ? 'Tersedia hari ini' : 'Sibuk hari ini',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 12,
                    top: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.star_rounded, size: 16, color: kAccent),
                          const SizedBox(width: 3),
                          Text(
                            store.ratingText(partner.id),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: kInk,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 12,
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            partner.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: kDisplay(20, color: Colors.white),
                          ),
                        ),
                        if (verified)
                          const Padding(
                            padding: EdgeInsets.only(left: 6),
                            child: Icon(Icons.verified, size: 19, color: kAccent),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    partner.skills,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: kMuted, fontSize: 13, height: 1.35),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      Pill(
                        partner.category.label,
                        color: partner.category.tint,
                        icon: partner.category.icon,
                      ),
                      if (dist != null)
                        Pill(fmtDistance(dist), color: kMuted, icon: Icons.near_me),
                      if (partner.isTeam)
                        Pill('Tim ${partner.members} orang', color: kMuted, icon: Icons.group),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: rupiah(partner.rate),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 18,
                                  color: kPrimary,
                                ),
                              ),
                              const TextSpan(
                                text: ' /hari',
                                style: TextStyle(color: kMuted, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        decoration: BoxDecoration(
                          color: kPrimary,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Lihat',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                            SizedBox(width: 6),
                            Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 16),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------- Detail mitra ----------

class PartnerDetailPage extends StatelessWidget {
  const PartnerDetailPage({super.key, required this.partnerId});
  final String partnerId;

  Widget _stat(String value, String label) => Expanded(
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
          ],
        ),
      );

  Widget _statDivider() => const SizedBox(
        height: 34,
        child: VerticalDivider(color: Colors.white24, width: 1),
      );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final p = store.partner(partnerId);
        final reviews = store.reviewsOf(p.id);
        final dist = store.distanceTo(p);
        return Scaffold(
          body: ListView(
            padding: EdgeInsets.zero,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
                child: SizedBox(
                  height: 372,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Photo(
                        id: photoId(p.category, seedOf(p.id)),
                        fallback: p.category,
                        width: 1200,
                      ),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0x99081C2E), Color(0x00081C2E), Color(0xF2081C2E)],
                            stops: [0.0, 0.32, 1.0],
                          ),
                        ),
                      ),
                      SafeArea(
                        bottom: false,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 8, 14, 18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Glass(
                                    radius: 22,
                                    onTap: () => Navigator.of(context).pop(),
                                    child: const SizedBox(
                                      width: 44,
                                      height: 44,
                                      child: Icon(Icons.arrow_back_rounded, color: Colors.white),
                                    ),
                                  ),
                                  const Expanded(
                                    child: Center(
                                      child: Text(
                                        'Profil mitra',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 44),
                                ],
                              ),
                              const Spacer(),
                              Text(p.name, style: kDisplay(28, color: Colors.white)),
                              const SizedBox(height: 4),
                              Text(
                                '${p.category.label} \u2022 ${p.area}, Surabaya',
                                style: const TextStyle(color: Colors.white70),
                              ),
                              const SizedBox(height: 16),
                              Glass(
                                radius: 20,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  child: Row(
                                    children: [
                                      _stat(store.ratingText(p.id), 'Rating'),
                                      _statDivider(),
                                      _stat('${store.completedCount(p.id)}', 'Pekerjaan\nselesai'),
                                      _statDivider(),
                                      _stat(dist == null ? '-' : fmtDistance(dist), 'Jarak'),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        Pill(store.badge(p.id), icon: Icons.verified),
                        Pill(
                          p.isTeam ? 'Tim ${p.members} orang' : 'Individu',
                          color: const Color(0xFFC68600),
                          icon: p.isTeam ? Icons.group : Icons.person,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.tagline.isEmpty ? p.name : p.tagline,
                            style: kDisplay(20),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            p.bio.isEmpty ? p.skills : p.bio,
                            style: const TextStyle(color: kMuted, height: 1.45),
                          ),
                          if (p.tags.isNotEmpty) ...[
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final t in p.tags)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: kBg,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(color: kBorder),
                                    ),
                                    child: Text(
                                      t,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: kInk,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SectionTitle('Kalender ketersediaan'),
                    AppCard(
                      child: Column(
                        children: [
                          AvailabilityCalendar(statusOf: (d) => store.slotStatus(p.id, d)),
                          const SizedBox(height: 8),
                          const Align(alignment: Alignment.centerLeft, child: SlotLegend()),
                        ],
                      ),
                    ),
                    if (reviews.isNotEmpty) ...[
                      const SectionTitle('Ulasan'),
                      for (final r in reviews)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: AppCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    for (var i = 1; i <= 5; i++)
                                      Icon(
                                        i <= r.rating
                                            ? Icons.star_rounded
                                            : Icons.star_outline_rounded,
                                        color: Colors.amber,
                                        size: 18,
                                      ),
                                    const SizedBox(width: 8),
                                    Text(r.customerName,
                                        style: const TextStyle(color: kMuted, fontSize: 12)),
                                  ],
                                ),
                                if (r.review != null) ...[
                                  const SizedBox(height: 6),
                                  Text(r.review!),
                                ],
                              ],
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          bottomNavigationBar: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: kBorder)),
            ),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Tarif harian', style: TextStyle(color: kMuted, fontSize: 12)),
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: rupiah(p.rate),
                                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
                              ),
                              const TextSpan(
                                text: '\n/hari',
                                style: TextStyle(color: kMuted, fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 12),
                    Tooltip(
                      message: 'Tanya via chat',
                      child: SizedBox(
                        width: 52,
                        height: 52,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
                          onPressed: () => openCustomerChat(context, p.id),
                          child: Badge(
                            isLabelVisible: store
                                    .threadWith(p.id, store.userId, store.customerName)
                                    .customerUnread >
                                0,
                            child: const Icon(Icons.chat_bubble_outline),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => BookingPage(partnerId: p.id),
                        )),
                        child: const Text('Ajukan Pesanan'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// ---------- Form pemesanan ----------

class BookingPage extends StatefulWidget {
  const BookingPage({super.key, required this.partnerId});
  final String partnerId;

  @override
  State<BookingPage> createState() => _BookingPageState();
}

class _BookingPageState extends State<BookingPage> {
  final _notes = TextEditingController();
  DateTime _start = _tomorrow();
  int _days = 1;
  PaymentMethod _pay = PaymentMethod.digital;
  PickedLocation? _place = store.myLocation;
  bool _showLocError = false;
  bool _busy = false;

  static DateTime _tomorrow() {
    final t = dateOnly(DateTime.now());
    return DateTime(t.year, t.month, t.day + 1);
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = dateOnly(DateTime.now());
    final d = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: today,
      lastDate: DateTime(today.year + 1, today.month, today.day),
    );
    if (d != null) setState(() => _start = dateOnly(d));
  }

  Future<void> _pickPlace() async {
    final r = await Navigator.of(context).push<PickedLocation>(MaterialPageRoute(
      builder: (_) => LocationPickerPage(initial: _place),
    ));
    if (r != null) {
      setState(() {
        _place = r;
        _showLocError = false;
      });
      if (store.myLocation == null) store.setMyLocation(r);
    }
  }

  Future<void> _submit() async {
    if (_busy) return;
    final place = _place;
    if (place == null) {
      setState(() => _showLocError = true);
      return;
    }
    setState(() => _busy = true);
    final err = await store.createBooking(
      partnerId: widget.partnerId,
      start: _start,
      days: _days,
      location: place,
      notes: _notes.text.trim(),
      payment: _pay,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) {
      snack(context, err);
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).popUntil((r) => r.settings.name == '/customer' || r.isFirst);
    customerTabRequest.value = 1; // buka tab Pesanan
    showToast(
      messenger,
      'Pesanan diajukan.\nMenunggu respon mitra.',
      icon: Icons.check_rounded,
    );
  }

  static const _kRed = Color(0xFFB93F43);

  String _longDate(DateTime d) => '${d.day} ${bulanPanjang[d.month - 1]} ${d.year}';

  String _conflictText(List<DateTime> c) {
    final contiguous = c.length > 1 &&
        c.last.difference(c.first).inDays == c.length - 1 &&
        c.first.month == c.last.month;
    if (contiguous) {
      return '${c.first.day}\u2013${c.last.day} ${bulanSingkat[c.first.month - 1]}';
    }
    return c.map(fmtDate).join(', ');
  }

  Widget _section(String no, String title, Widget child) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(color: Color(0x0F14304A), blurRadius: 16, offset: Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 38,
                child: Text(
                  no,
                  style: const TextStyle(
                    color: kPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(title, style: kDisplay(17)),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _stepButton(String label, bool enabled, VoidCallback onTap) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: enabled ? onTap : null,
      child: SizedBox(
        width: 60,
        height: 54,
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w600,
              color: enabled ? kPrimary : kBorder,
            ),
          ),
        ),
      ),
    );
  }

  Widget _payCard(PaymentMethod m, IconData icon, String sub) {
    final sel = _pay == m;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _pay = m),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 130,
          decoration: BoxDecoration(
            color: sel ? const Color(0xFFE4F4EE) : kBg,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: sel ? kPrimary : kBorder),
          ),
          child: Stack(
            children: [
              Positioned(
                left: 11,
                top: 11,
                child: Icon(icon, color: kPrimary, size: 26),
              ),
              Positioned(
                right: 11,
                top: 11,
                child: Icon(
                  sel ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                  color: sel ? kPrimary : kMuted,
                  size: 20,
                ),
              ),
              Positioned(
                left: 11,
                right: 11,
                top: 54,
                child: Text(
                  m.label,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: kInk,
                  ),
                ),
              ),
              Positioned(
                left: 11,
                right: 11,
                top: 81,
                child: Text(sub, style: const TextStyle(fontSize: 12, color: kMuted)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _locationBody(PickedLocation? place) {
    if (place == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: _pickPlace,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: kBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _showLocError ? _kRed : kBorder),
              ),
              child: const Row(
                children: [
                  Icon(Icons.location_on_outlined, color: kPrimary),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Pilih lokasi pengerjaan\n(GPS / cari alamat / peta)',
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                        color: kInk,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_showLocError)
            const Padding(
              padding: EdgeInsets.only(top: 8, left: 2),
              child: Text(
                'Lokasi wajib dipilih.',
                style: TextStyle(color: _kRed, fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
        ],
      );
    }
    final parts = place.address
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final name = parts.isEmpty ? place.address : parts.first;
    final rest = parts.length > 1 ? parts.skip(1).join(', ') : '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MiniMap(lat: place.lat, lng: place.lng, height: 118, radius: 20),
        const SizedBox(height: 12),
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: kInk),
        ),
        if (rest.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            rest,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, height: 1.35, color: kMuted),
          ),
        ],
        Align(
          alignment: Alignment.centerRight,
          child: GestureDetector(
            onTap: _pickPlace,
            behavior: HitTestBehavior.opaque,
            child: const Padding(
              padding: EdgeInsets.fromLTRB(16, 10, 0, 2),
              child: Text(
                'Ubah lokasi',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: kPrimary,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = store.partner(widget.partnerId);
    final conflicts = store.conflictDays(p.id, _start, _days);
    final price = p.rate * _days;
    final end = DateTime(_start.year, _start.month, _start.day + _days - 1);

    return Scaffold(
      backgroundColor: kBg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
              child: Row(
                children: [
                  Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(13),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(13),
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
                    child: Text(
                      'Pesan ${p.name}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: kDisplay(18),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                children: [
                  _section(
                    '01',
                    'Kapan?',
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: _pickDate,
                          child: Container(
                            height: 50,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: kBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.calendar_month_outlined,
                                    color: kPrimary, size: 24),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    _longDate(_start),
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: kInk,
                                    ),
                                  ),
                                ),
                                const Icon(Icons.keyboard_arrow_down_rounded, color: kMuted),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          height: 54,
                          decoration: BoxDecoration(
                            color: kBg,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              _stepButton('\u2212', _days > 1, () => setState(() => _days--)),
                              Expanded(
                                child: Center(
                                  child: Text(
                                    '$_days hari',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: kInk,
                                    ),
                                  ),
                                ),
                              ),
                              _stepButton('+', _days < 30, () => setState(() => _days++)),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          's/d ${_longDate(end)}',
                          style: const TextStyle(fontSize: 12, color: kMuted),
                        ),
                        if (conflicts.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFCE8E8),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'Mitra tidak tersedia pada: ${_conflictText(conflicts)}.\n'
                              'Pilih tanggal/durasi lain.',
                              style: const TextStyle(
                                color: _kRed,
                                fontSize: 12.5,
                                height: 1.4,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  _section('02', 'Di mana?', _locationBody(_place)),
                  _section(
                    '03',
                    'Catatan kebutuhan',
                    Container(
                      decoration: BoxDecoration(
                        color: kBg,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          TextField(
                            controller: _notes,
                            minLines: 4,
                            maxLines: 6,
                            inputFormatters: [LengthLimitingTextInputFormatter(500)],
                            onChanged: (_) => setState(() {}),
                            style: const TextStyle(fontSize: 14, height: 1.4, color: kInk),
                            decoration: const InputDecoration(
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              hintText: 'Mis. renovasi dinding ruang tamu \u00b112 m\u00b2\u2026',
                              contentPadding: EdgeInsets.fromLTRB(0, 8, 0, 0),
                            ),
                          ),
                          Text(
                            '${_notes.text.length}/500',
                            style: const TextStyle(fontSize: 12, color: kMuted),
                          ),
                        ],
                      ),
                    ),
                  ),
                  _section(
                    '04',
                    'Pembayaran',
                    Row(
                      children: [
                        _payCard(PaymentMethod.digital, Icons.verified_user_outlined,
                            'via payment gateway'),
                        const SizedBox(width: 24),
                        _payCard(PaymentMethod.tunai, Icons.shopping_bag_outlined,
                            'dicatat di aplikasi'),
                      ],
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Text(
                      'Jadwal belum terkunci sampai mitra menerima pesanan.',
                      style: TextStyle(fontSize: 12, color: kMuted),
                    ),
                  ),
                ],
              ),
            ),
            Container(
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
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('Estimasi',
                                style: TextStyle(fontSize: 12, color: kMuted)),
                            const SizedBox(height: 2),
                            Text(rupiah(price), style: kDisplay(18)),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: 174,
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
                          onPressed: (conflicts.isEmpty && !_busy) ? _submit : null,
                          child: _busy
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(strokeWidth: 2.5, color: kInk),
                                )
                              : const Text('Kirim Pesanan'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------- Pesanan saya ----------

class _OrdersTab extends StatefulWidget {
  const _OrdersTab();

  @override
  State<_OrdersTab> createState() => _OrdersTabState();
}

class _OrdersTabState extends State<_OrdersTab> {
  bool _history = false;

  bool _isActive(Booking b) =>
      b.status == BookingStatus.diajukan ||
      b.status == BookingStatus.dikonfirmasi ||
      b.status == BookingStatus.berjalan ||
      b.status == BookingStatus.menungguKonfirmasi;

  Widget _tab(String label, bool selected, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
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
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: selected ? kPrimary : const Color(0xFF53697B),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final mine = store.bookings
              .where((b) => b.customerId == store.userId)
              .toList();
          final activeCount = mine.where(_isActive).length;
          final list = mine.where((b) => _isActive(b) != _history).toList()
            ..sort((a, b) => b.start.compareTo(a.start));
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              Text('Pesanan Saya', style: kDisplay(25)),
              const SizedBox(height: 6),
              const Text(
                'Semua pekerjaan, satu tempat.',
                style: TextStyle(fontSize: 14, color: kMuted),
              ),
              const SizedBox(height: 20),
              Container(
                height: 46,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8EEF3),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Row(
                  children: [
                    _tab('Aktif ($activeCount)', !_history, () => setState(() => _history = false)),
                    _tab('Riwayat', _history, () => setState(() => _history = true)),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
                  child: Column(
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE2F3EF),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Icon(Icons.work_outline_rounded,
                            color: kPrimary, size: 30),
                      ),
                      const SizedBox(height: 16),
                      Text(_history ? 'Belum ada riwayat' : 'Belum ada pesanan',
                          style: kDisplay(18)),
                      const SizedBox(height: 6),
                      Text(
                        _history
                            ? 'Pesanan yang sudah selesai akan muncul di sini.'
                            : 'Cari mitra di Beranda, lalu ajukan pesanan pertamamu.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 13.5, height: 1.45, color: kMuted),
                      ),
                    ],
                  ),
                ),
              for (final b in list) BookingTile(booking: b, asPartner: false),
              if (!_history && list.isNotEmpty)
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE3F2EF),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.verified_user_outlined, color: kPrimary),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Progres transparan, hati tenang.\nPantau bukti pekerjaan dari mitramu.',
                          style: TextStyle(fontSize: 14, height: 1.45, color: kPrimary),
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

/// Buka chat pelanggan dengan seorang mitra (dari profil mitra).
void openCustomerChat(BuildContext context, String partnerId) {
  Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => ChatPage(
      thread: store.threadWith(partnerId, store.userId, store.customerName),
      asPartner: false,
      bookingBuilder: (id) => BookingPage(partnerId: id),
    ),
  ));
}
