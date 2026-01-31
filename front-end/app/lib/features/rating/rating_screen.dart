import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/config.dart';
import '../../data/bookings/booking_api_factory.dart';
import '../../data/charging/charging_api_factory.dart';
import '../../data/points/points_refresh_store.dart';

class RatingScreen extends StatefulWidget {
  const RatingScreen({super.key});

  @override
  State<RatingScreen> createState() => _RatingScreenState();
}

class _RatingScreenState extends State<RatingScreen> {
  int _rating = 0;
  bool _loading = false;
  String? _error;

  Future<void> _finishToMap(BuildContext context) async {
    if (_rating <= 0) {
      setState(() => _error = 'Please select a rating');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final extra = GoRouterState.of(context).extra;
      String? stationId;
      String? pointId;
      if (extra is Map<String, dynamic>) {
        stationId = extra['stationId']?.toString();
        pointId = extra['pointId']?.toString();
      }

      if (stationId == null || pointId == null) {
        throw Exception('Missing station/point');
      }

      final api = buildChargingApi();
      await api.submitRating(
        userId: AppConfig.userId,
        stationId: stationId,
        pointId: pointId,
        rating: _rating,
      );

      if (extra is Map<String, dynamic>) {
        final bookingId = extra['bookingId'];
        final bookingEnd = extra['bookingEnd']?.toString();
        final reservationEnd = extra['reservationEnd']?.toString();
        final now = DateTime.now();
        final end = _parseTs(bookingEnd) ?? _parseTs(reservationEnd);
        final hasBooking = bookingId != null && end != null && now.isBefore(end);
        if (hasBooking) {
          final release = await showCupertinoDialog<bool>(
            context: context,
            builder: (context) {
              return CupertinoAlertDialog(
                title: const Text('Release charger?'),
                content: const Text(
                  'You still have time left in your booking. Do you want to release the charger for others or keep it for another charge?',
                ),
                actions: [
                  CupertinoDialogAction(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text('Keep booking'),
                  ),
                  CupertinoDialogAction(
                    isDestructiveAction: true,
                    onPressed: () => Navigator.of(context).pop(true),
                    child: const Text('Release charger'),
                  ),
                ],
              );
            },
          );

          if (release == true) {
            try {
              await buildBookingApi()
                  .cancelBooking(int.parse(bookingId.toString()));
            } catch (_) {}
            PointsRefreshStore.refresh();
          }
        }
      }

      // ✅ γυρνάμε πίσω στον Map χωρίς να τον ξαναφτιάξουμε
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  DateTime? _parseTs(String? s) {
    if (s == null || s.isEmpty) return null;
    var v = s;
    if (v.contains(' ') && !v.contains('T')) {
      v = v.replaceFirst(' ', 'T');
    }
    if (RegExp(r'\\d{4}-\\d{2}-\\d{2}T\\d{2}:\\d{2}$').hasMatch(v)) {
      v = '${v}:00';
    }
    try {
      return DateTime.parse(v);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    children: [
                      const Spacer(),
                      Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            vertical: 40,
                            horizontal: 20,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE0E0E0),
                            borderRadius: BorderRadius.circular(30),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 80,
                                height: 80,
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                                child: const Center(
                                  child: Icon(
                                    Icons.check,
                                    size: 40,
                                    color: Colors.green,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 30),
                              const Text(
                                "Payment Successful!",
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                "How was your charging experience?",
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.black54,
                                ),
                              ),
                              const SizedBox(height: 30),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: List.generate(5, (index) {
                                  return IconButton(
                                    onPressed: () {
                                      setState(() => _rating = index + 1);
                                    },
                                    icon: Icon(
                                      index < _rating
                                          ? Icons.star
                                          : Icons.star_border,
                                      color: Colors.orange,
                                      size: 36,
                                    ),
                                  );
                                }),
                              ),
                              if (_error != null) ...[
                                const SizedBox(height: 10),
                                Text(
                                  _error!,
                                  style: const TextStyle(
                                    color: Color(0xFFB71C1C),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 40),
                              SizedBox(
                                width: double.infinity,
                                height: 50,
                                child: ElevatedButton(
                                  onPressed: _loading
                                      ? null
                                      : () => _finishToMap(context),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    foregroundColor: Colors.black,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(25),
                                    ),
                                    elevation: 0,
                                  ),
                                  child: Text(
                                    _loading
                                        ? "Submitting..."
                                        : "Submit Review",
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Spacer(),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
