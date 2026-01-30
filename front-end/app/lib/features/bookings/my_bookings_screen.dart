import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/config.dart';
import '../../data/bookings/booking_api_factory.dart';
import '../../data/bookings/booking_models.dart';

class MyBookingsScreen extends StatefulWidget {
  const MyBookingsScreen({super.key});

  @override
  State<MyBookingsScreen> createState() => _MyBookingsScreenState();
}

class _MyBookingsScreenState extends State<MyBookingsScreen> {
  List<MyBooking> _items = const [];
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      _loading = true;
      _error = null;
    });
    buildBookingApi().fetchMyBookings(AppConfig.userId).then((list) {
      if (!mounted) return;
      setState(() {
        _items = list;
        _loading = false;
      });
    }).catchError((e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Booking'),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async => _load(),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (_loading) const Center(child: CircularProgressIndicator()),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: Color(0xFFB71C1C)),
                  ),
                ),
              if (!_loading && _items.isEmpty)
                const Center(child: Text('No upcoming bookings')),
              ..._items.map(
                (b) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _BookingCard(booking: b),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BookingCard extends StatelessWidget {
  final MyBooking booking;

  const _BookingCard({required this.booking});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final active = now.isAfter(booking.start) && now.isBefore(booking.end);
    final remaining = booking.end.difference(now);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            blurRadius: 12,
            offset: Offset(0, 6),
            color: Color(0x14000000),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            booking.stationName,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          ),
          const SizedBox(height: 4),
          Text(
            booking.stationAddress,
            style: const TextStyle(color: Colors.black54, fontSize: 12),
          ),
          const SizedBox(height: 8),
          Text('Charger: ${booking.chargerId}'),
          const SizedBox(height: 6),
          Text('${_fmt(booking.start)} → ${_fmt(booking.end)}'),
          const SizedBox(height: 6),
          if (active)
            Text(
              'Active • ${_fmtRemaining(remaining)} left',
              style: const TextStyle(
                color: Color(0xFF1E40AF),
                fontWeight: FontWeight.w700,
              ),
            ),
        ],
      ),
    );
  }

  String _fmt(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$y-$m-$d $h:$min';
  }

  String _fmtRemaining(Duration d) {
    if (d.isNegative) return '0m';
    final mins = d.inMinutes;
    final h = mins ~/ 60;
    final m = mins % 60;
    if (h > 0) return '${h}h ${m}m';
    return '${m}m';
  }
}
