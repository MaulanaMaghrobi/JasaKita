import 'package:flutter/material.dart';
import 'models.dart';
import 'ui.dart';

Color slotColor(SlotStatus s) => switch (s) {
      SlotStatus.tersedia => const Color(0xFFE1F4E9),
      SlotStatus.terjadwal => const Color(0xFFE8F0FC),
      SlotStatus.tidakTersedia => const Color(0xFFEDF1F5),
    };

String slotLabel(SlotStatus s) => switch (s) {
      SlotStatus.tersedia => 'Tersedia',
      SlotStatus.terjadwal => 'Terjadwal',
      SlotStatus.tidakTersedia => 'Tidak tersedia',
    };

class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});
  final BookingStatus status;

  @override
  Widget build(BuildContext context) => Pill(status.label, color: status.color);
}

/// Keterangan simbol kalender: ✓ Tersedia, ◆ Terjadwal, − Tidak tersedia.
class SlotLegend extends StatelessWidget {
  const SlotLegend({super.key});

  @override
  Widget build(BuildContext context) {
    return const Text(
      '\u2713 Tersedia   \u25C6 Terjadwal   \u2212 Tidak tersedia',
      style: TextStyle(fontSize: 12, color: kMuted),
    );
  }
}

/// Kalender bulanan dengan status ketersediaan per hari (✓ ◆ −).
class AvailabilityCalendar extends StatefulWidget {
  const AvailabilityCalendar({super.key, required this.statusOf, this.onDayTap});

  final SlotStatus Function(DateTime day) statusOf;
  final void Function(DateTime day)? onDayTap;

  @override
  State<AvailabilityCalendar> createState() => _AvailabilityCalendarState();
}

class _AvailabilityCalendarState extends State<AvailabilityCalendar> {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  void _shift(int n) => setState(() => _month = DateTime(_month.year, _month.month + n));

  @override
  Widget build(BuildContext context) {
    final today = dateOnly(DateTime.now());
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final offset = _month.weekday - 1; // Senin = 0

    final cells = <Widget?>[
      for (var i = 0; i < offset; i++) null,
      for (var d = 1; d <= daysInMonth; d++)
        _cell(DateTime(_month.year, _month.month, d), today),
    ];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${bulanPanjang[_month.month - 1]} ${_month.year}',
                style: kDisplay(16),
              ),
            ),
            _chevron(Icons.chevron_left_rounded, () => _shift(-1)),
            _chevron(Icons.chevron_right_rounded, () => _shift(1)),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final h in ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'])
              Expanded(
                child: Center(
                  child: Text(
                    h,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: kMuted,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        for (var r = 0; r < cells.length ~/ 7; r++)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              children: [
                for (var c = 0; c < 7; c++) ...[
                  if (c > 0) const SizedBox(width: 8),
                  Expanded(child: cells[r * 7 + c] ?? const SizedBox(height: 36)),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _chevron(IconData icon, VoidCallback onTap) => InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(icon, color: kPrimary, size: 24),
        ),
      );

  Widget _cell(DateTime date, DateTime today) {
    final past = date.isBefore(today);
    final isToday = date == today;
    final status = widget.statusOf(date);
    final (bg, fg, mark) = switch (status) {
      SlotStatus.tersedia => (
          const Color(0xFFE1F4E9),
          const Color(0xFF1D714C),
          '\u2713',
        ),
      SlotStatus.terjadwal => (
          const Color(0xFFE8F0FC),
          const Color(0xFF2563AB),
          '\u25C6',
        ),
      SlotStatus.tidakTersedia => (
          const Color(0xFFEDF1F5),
          const Color(0xFF53697B),
          '\u2212',
        ),
    };
    final color = isToday && status == SlotStatus.tersedia ? kPrimary : fg;
    final cell = Container(
      height: 36,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: isToday ? Border.all(color: kPrimary, width: 2) : null,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '${date.day}',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color),
          ),
          const SizedBox(width: 4),
          Text(mark, style: TextStyle(fontSize: 11, color: color)),
        ],
      ),
    );
    final tappable = !past && widget.onDayTap != null;
    return Opacity(
      opacity: past ? 0.38 : 1,
      child: tappable
          ? InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => widget.onDayTap!(date),
              child: cell,
            )
          : cell,
    );
  }
}
